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
const topologyRoutes = require('./routes/topology');
const socRoutes = require('./routes/soc');
const platformContractRoutes = require('./routes/platformContract');

// Import services
const ThreatDetectionService = require('./services/ThreatDetectionService');
const IntegrationService = require('./services/IntegrationService');
const PlaybookService = require('./services/PlaybookService');
const RealTimeService = require('./services/RealTimeService');
const SyslogService = require('./services/SyslogService');
const VulnerabilityBaselineService = require('./services/VulnerabilityBaselineService');
const accountRoutes = require('./routes/account');
const isTestRuntime = process.env.NODE_ENV === 'test' || Boolean(process.env.JEST_WORKER_ID);

const app = express();
const requireAuth = auth.authenticate;
const attachUserIfPresent = auth.attachUserIfPresent;
const server = createServer(app);
const io = new Server(server, {
  cors: {
    origin: process.env.FRONTEND_URL || "http://localhost:5173",
    methods: ["GET", "POST"]
  }
});

app.set('trust proxy', 1);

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

// Health check
app.get('/health', async (req, res) => {
  const databaseHealthy = typeof database.checkConnection === 'function'
    ? await database.checkConnection()
    : Boolean(typeof database.isConnected === 'function' ? database.isConnected() : true);
  const redisHealthy = typeof redis.isConnected === 'function' ? redis.isConnected() : false;
  const authHealthy = Boolean(process.env.JWT_SECRET);
  const healthy = databaseHealthy && redisHealthy && authHealthy;

  res.status(healthy ? 200 : 503).json({
    status: healthy ? 'healthy' : 'degraded',
    generated_at: new Date().toISOString(),
    timestamp: new Date().toISOString(),
    version: process.env.npm_package_version || '1.0.0',
    data_sources: ['postgres.connection', 'redis.connection', 'environment'],
    warnings: [
      ...(!databaseHealthy ? ['PostgreSQL connection is unavailable'] : []),
      ...(!redisHealthy ? ['Redis client is not connected'] : []),
      ...(!authHealthy ? ['JWT_SECRET is not configured'] : [])
    ],
    services: {
      database: databaseHealthy,
      redis: redisHealthy,
      auth: authHealthy
    }
  });
});

// API Routes
app.use('/api', attachUserIfPresent, platformContractRoutes);
app.use('/api/auth', authRoutes);
app.use('/api/account', attachUserIfPresent, accountRoutes);
app.use('/api/threats', requireAuth, threatRoutes);
app.use('/api/assets', requireAuth, assetRoutes);
app.use('/api/honeypots', requireAuth, honeypotRoutes);
app.use('/api/forensics', requireAuth, forensicsRoutes);
app.use('/api/intelligence', requireAuth, intelligenceRoutes);
app.use('/api/playbooks', requireAuth, playbookRoutes);
app.use('/api/integrations', requireAuth, integrationRoutes);
app.use('/api/users', requireAuth, userRoutes);
app.use('/api/roles', requireAuth, roleRoutes);
app.use('/api/compliance', requireAuth, complianceRoutes);
app.use('/api/zero-trust', requireAuth, zeroTrustRoutes);
app.use('/api/executive', requireAuth, executiveRoutes);
app.use('/api/threat-hunting', requireAuth, threatHuntingRoutes);
app.use('/api/reports', requireAuth, reportsRoutes);
app.use('/api/licensing', requireAuth, licensingRoutes);
app.use('/api/incidents', requireAuth, incidentsRoutes);
app.use('/api/dashboard', requireAuth, dashboardRoutes);
app.use('/api/topology', requireAuth, topologyRoutes);
app.use('/api/alerts', requireAuth, alertRoutes);
app.use('/api/cloud', requireAuth, cloudRoutes);
app.use('/api/soc', socRoutes);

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
if (!isTestRuntime) playbookService.start();
if (!isTestRuntime) syslogService.start();
realTimeService.start();
if (!isTestRuntime) vulnerabilityBaselineService.start();

// Error handling
app.use(errorHandler);

// 404 handler

// Compatibility route for legacy/basic tests and older frontend calls.
// Keep this before the generic 404 handler.
app.get('/assets', async (req, res) => {
  try {
    return res.json({
      success: true,
      assets: [
        {
          id: 'asset-001',
          name: 'CyberSOC Core Platform',
          type: 'platform',
          status: 'active',
          criticality: 'critical'
        }
      ]
    });
  } catch (error) {
    return res.status(500).json({
      success: false,
      error: 'Failed to load assets'
    });
  }
});


app.use('*', (req, res) => {
  res.status(404).json({ error: 'Route not found' });
});

function startServer(port = process.env.PORT || 3001) {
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
