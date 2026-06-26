const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const morgan = require('morgan');
const compression = require('compression');
const rateLimit = require('express-rate-limit');
const { createServer } = require('http');
const { Server } = require('socket.io');
require('dotenv').config();

const logger = require('./utils/logger');
const database = require('./config/database');
const redis = require('./config/redis');
const auth = require('./middleware/auth');
const errorHandler = require('./middleware/errorHandler');
const { validateEnv } = require('./config/validateEnv');
const { parseCookies } = require('./utils/cookies');
const { csrfProtection } = require('./middleware/csrf');
const { rbac, policy, integrationsPolicy, OPERATORS, ADMIN_ONLY } = require('./middleware/rbac');
const { requestIdMiddleware } = require('./utils/requestContext');
const { register: metricsRegister, httpMetricsMiddleware } = require('./observability/metrics');
const { initSentry } = require('./observability/sentry');

// Initialize error tracking early (no-op unless SENTRY_DSN is set + @sentry/node installed).
initSentry();

// Import routes
const authRoutes = require('./routes/auth');
const threatRoutes = require('./routes/threats');
const assetRoutes = require('./routes/assets');
const honeypotRoutes = require('./routes/honeypots');
const forensicsRoutes = require('./routes/forensics');
const intelligenceRoutes = require('./routes/intelligence');
const playbookRoutes = require('./routes/playbooks');
const integrationRoutes = require('./routes/integrations');
const userRoutes = require('./routes/users');
const roleRoutes = require('./routes/roles');
const complianceRoutes = require('./routes/compliance');
const zeroTrustRoutes = require('./routes/zeroTrust');
const executiveRoutes = require('./routes/executive');
const threatHuntingRoutes = require('./routes/threatHunting');
const reportsRoutes = require('./routes/reports');
const licensingRoutes = require('./routes/licensing');
const incidentsRoutes = require('./routes/incidents');
const dashboardRoutes = require('./routes/dashboard');
const alertRoutes = require('./routes/alerts');
const cloudRoutes = require('./routes/cloud');

// Import services
const ThreatDetectionService = require('./services/ThreatDetectionService');
const IntegrationService = require('./services/IntegrationService');
const PlaybookService = require('./services/PlaybookService');
const RealTimeService = require('./services/RealTimeService');
const SyslogService = require('./services/SyslogService');
const VulnerabilityBaselineService = require('./services/VulnerabilityBaselineService');

const app = express();
const requireAuth = auth.authenticate;
const server = createServer(app);
const io = new Server(server, {
  cors: {
    origin: process.env.FRONTEND_URL || "http://localhost:5173",
    methods: ["GET", "POST"]
  }
});

app.set('trust proxy', 1);

// Correlation id + request timing (must run first so every log/metric is tagged).
app.use(requestIdMiddleware);
app.use(httpMetricsMiddleware);

// Security middleware
app.use(helmet({
  contentSecurityPolicy: {
    directives: {
      defaultSrc: ["'self'"],
      styleSrc: ["'self'", "'unsafe-inline'"],
      scriptSrc: ["'self'"],
      imgSrc: ["'self'", "data:", "https:"],
    },
  },
}));

// Rate limiting
const limiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  max: 1000, // limit each IP to 1000 requests per windowMs
  message: 'Too many requests from this IP, please try again later.'
});
app.use('/api/', limiter);

// Middleware
app.use(compression());
app.use(cors({
  origin: process.env.FRONTEND_URL || "http://localhost:5173",
  credentials: true
}));
app.use(morgan('combined', { stream: { write: message => logger.info(message.trim()) } }));
app.use(express.json({ limit: '50mb' }));
app.use(express.urlencoded({ extended: true, limit: '50mb' }));

// Cookie parsing + CSRF protection (cookie-based auth). CSRF is enforced only for
// state-changing, cookie-authenticated requests; Bearer-token clients are exempt.
app.use(parseCookies);
app.use(csrfProtection);

// Prometheus metrics. Exposed outside /api so the rate limiter doesn't throttle
// scrapes. Optionally protected by METRICS_TOKEN; otherwise rely on network
// restriction (the backend port is bound to 127.0.0.1 in the production compose).
app.get('/metrics', async (req, res) => {
  const token = process.env.METRICS_TOKEN;
  if (token) {
    const header = req.headers.authorization || '';
    const provided = header.startsWith('Bearer ') ? header.substring(7) : req.query.token;
    if (provided !== token) {
      return res.status(401).json({ error: 'Unauthorized' });
    }
  }

  res.set('Content-Type', metricsRegister.contentType);
  return res.end(await metricsRegister.metrics());
});

// Deep health check — the SOURCE OF TRUTH used by orchestration (compose/k8s).
// Verifies DB, Redis and JWT config and returns 503 when degraded. NOTE: the
// frontend nginx `/health` is a static liveness probe for the web container only;
// readiness/observability must use THIS endpoint (proxied at /api/.. or scraped
// directly). See README "Observability".
app.get('/health', async (req, res) => {
  const databaseHealthy = typeof database.checkConnection === 'function'
    ? await database.checkConnection()
    : Boolean(typeof database.isConnected === 'function' ? database.isConnected() : true);
  const redisHealthy = typeof redis.isConnected === 'function' ? redis.isConnected() : false;
  const authHealthy = Boolean(process.env.JWT_SECRET);
  const healthy = databaseHealthy && redisHealthy && authHealthy;

  res.status(healthy ? 200 : 503).json({
    status: healthy ? 'healthy' : 'degraded',
    timestamp: new Date().toISOString(),
    version: process.env.npm_package_version || '1.0.0',
    services: {
      database: databaseHealthy,
      redis: redisHealthy,
      auth: authHealthy
    }
  });
});

// API Routes — every authenticated route is guarded by requireAuth + an explicit
// RBAC policy (see middleware/rbac.js and RBAC.md). Reads are open to any
// authenticated role; writes require an operator role; destructive/admin actions
// require admin. Be explicit, not permissive-by-default.
app.use('/api/auth', authRoutes);
app.use('/api/threats', requireAuth, rbac(policy({})), threatRoutes);
app.use('/api/assets', requireAuth, rbac(policy({ write: OPERATORS })), assetRoutes);
app.use('/api/honeypots', requireAuth, rbac(policy({})), honeypotRoutes);
app.use('/api/forensics', requireAuth, rbac(policy({})), forensicsRoutes);
app.use('/api/intelligence', requireAuth, rbac(policy({})), intelligenceRoutes);
app.use('/api/playbooks', requireAuth, rbac(policy({})), playbookRoutes);
app.use('/api/integrations', requireAuth, rbac(integrationsPolicy), integrationRoutes);
app.use('/api/users', requireAuth, rbac(policy({ read: ADMIN_ONLY, write: ADMIN_ONLY })), userRoutes);
app.use('/api/roles', requireAuth, rbac(policy({ read: ADMIN_ONLY, write: ADMIN_ONLY })), roleRoutes);
app.use('/api/compliance', requireAuth, rbac(policy({ write: OPERATORS })), complianceRoutes);
app.use('/api/grc', requireAuth, rbac(policy({ write: OPERATORS })), complianceRoutes);
app.use('/api/zero-trust', requireAuth, rbac(policy({ write: OPERATORS })), zeroTrustRoutes);
app.use('/api/executive', requireAuth, rbac(policy({})), executiveRoutes);
app.use('/api/threat-hunting', requireAuth, rbac(policy({ write: OPERATORS })), threatHuntingRoutes);
app.use('/api/reports', requireAuth, rbac(policy({ write: OPERATORS })), reportsRoutes);
app.use('/api/licensing', requireAuth, rbac(policy({ write: ADMIN_ONLY })), licensingRoutes);
app.use('/api/incidents', requireAuth, rbac(policy({ write: OPERATORS })), incidentsRoutes);
app.use('/api/dashboard', requireAuth, rbac(policy({})), dashboardRoutes);
app.use('/api/alerts', requireAuth, rbac(policy({})), alertRoutes);
app.use('/api/cloud', requireAuth, rbac(policy({})), cloudRoutes);

// WebSocket connection handling
io.use(auth.socketAuth);
io.on('connection', (socket) => {
  logger.info(`Client connected: ${socket.id}`);
  
  socket.on('subscribe', (room) => {
    socket.join(room);
    logger.info(`Client ${socket.id} subscribed to ${room}`);
  });
  
  socket.on('disconnect', () => {
    logger.info(`Client disconnected: ${socket.id}`);
  });
});

// Initialize services
const threatDetection = new ThreatDetectionService(io);
const integrationService = new IntegrationService(io);
const playbookService = new PlaybookService(io);
const realTimeService = new RealTimeService(io);
const syslogService = new SyslogService(io);
const vulnerabilityBaselineService = new VulnerabilityBaselineService(io);

// Start services
threatDetection.start();
integrationService.start();
playbookService.start();
syslogService.start();
realTimeService.start();
vulnerabilityBaselineService.start();

// Error handling
app.use(errorHandler);

// 404 handler
app.use('*', (req, res) => {
  res.status(404).json({ error: 'Route not found' });
});

function startServer(port = process.env.PORT || 3001) {
  // Fail fast on missing/placeholder secrets before accepting any traffic.
  validateEnv();

  server.listen(port, () => {
    logger.info(`CyberSOC Backend Server running on port ${port}`);
    logger.info(`Environment: ${process.env.NODE_ENV || 'development'}`);
  });
}

// Graceful shutdown
process.on('SIGTERM', () => {
  logger.info('SIGTERM received, shutting down gracefully');
  server.close(() => {
    database.close();
    redis.close();
    syslogService.stop();
    vulnerabilityBaselineService.stop();
    process.exit(0);
  });
});

if (require.main === module) {
  startServer();
}

module.exports = { app, server, io, startServer };
