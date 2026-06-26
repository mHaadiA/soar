const net = require('net');
const dns = require('dns').promises;
const crypto = require('crypto');
const { execFile } = require('child_process');
const { promisify } = require('util');
const db = require('../config/database');
const logger = require('../utils/logger');

const execFileAsync = promisify(execFile);
const DEFAULT_PORTS = [22, 80, 135, 139, 443, 445, 3389, 8080, 8443];
const MAX_HOSTS = 512;
const CONCURRENCY = 32;

function ipToInt(ip) {
  const parts = String(ip || '')
    .trim()
    .split('.')
    .map((part) => Number(part));

  if (parts.length !== 4 || parts.some((part) => !Number.isInteger(part) || part < 0 || part > 255)) {
    throw new Error('Invalid IPv4 address');
  }

  return ((parts[0] << 24) >>> 0) + (parts[1] << 16) + (parts[2] << 8) + parts[3];
}

function intToIp(value) {
  return [
    (value >>> 24) & 255,
    (value >>> 16) & 255,
    (value >>> 8) & 255,
    value & 255
  ].join('.');
}

function parseCidr(cidr) {
  const match = String(cidr || '').trim().match(/^(\d{1,3}(?:\.\d{1,3}){3})\/(\d{1,2})$/);
  if (!match) {
    throw new Error('Subnet must be in CIDR format like 192.168.1.0/24');
  }

  const baseIp = match[1];
  const prefix = Number(match[2]);
  if (!Number.isInteger(prefix) || prefix < 0 || prefix > 32) {
    throw new Error('CIDR prefix must be between 0 and 32');
  }

  const base = ipToInt(baseIp);
  const mask = prefix === 0 ? 0 : (0xffffffff << (32 - prefix)) >>> 0;
  const network = base & mask;
  const broadcast = network | (~mask >>> 0);
  const hostCount = prefix >= 31 ? broadcast - network + 1 : Math.max(0, broadcast - network - 1);

  if (hostCount > MAX_HOSTS) {
    throw new Error(`Subnet too large. Maximum ${MAX_HOSTS} hosts per scan.`);
  }

  const start = prefix >= 31 ? network : network + 1;
  const end = prefix >= 31 ? broadcast : broadcast - 1;
  const hosts = [];

  for (let current = start; current <= end; current += 1) {
    hosts.push(intToIp(current >>> 0));
  }

  return {
    network: intToIp(network >>> 0),
    broadcast: intToIp(broadcast >>> 0),
    prefix,
    hosts
  };
}

function normalizePorts(value) {
  if (Array.isArray(value)) {
    return value
      .map((item) => Number(item))
      .filter((port) => Number.isInteger(port) && port > 0 && port <= 65535);
  }

  if (typeof value === 'string') {
    return value
      .split(/[\n,]/)
      .map((item) => Number(item.trim()))
      .filter((port) => Number.isInteger(port) && port > 0 && port <= 65535);
  }

  return [];
}

function unique(values) {
  return [...new Set(values)];
}

function normalizeMode(value) {
  const mode = String(value || 'tcp').toLowerCase();
  if (mode === 'icmp' || mode === 'hybrid' || mode === 'tcp') {
    return mode;
  }

  return 'tcp';
}

function withTimeout(ms, executor) {
  return new Promise((resolve) => {
    const timer = setTimeout(() => resolve(false), ms);

    executor((value) => {
      clearTimeout(timer);
      resolve(value);
    });
  });
}

function probePort(host, port, timeoutMs = 800) {
  return withTimeout(timeoutMs, (done) => {
    const socket = new net.Socket();
    let settled = false;

    const finish = (result) => {
      if (settled) {
        return;
      }
      settled = true;
      socket.destroy();
      done(result);
    };

    socket.setTimeout(timeoutMs);
    socket.once('connect', () => finish(true));
    socket.once('timeout', () => finish(false));
    socket.once('error', () => finish(false));

    socket.connect(port, host);
  });
}

async function reverseLookup(host) {
  try {
    const names = await dns.reverse(host);
    return names[0] || null;
  } catch {
    return null;
  }
}

async function probeIcmp(host, timeoutMs = 1800) {
  try {
    await Promise.race([
      execFileAsync('ping', ['-n', '-c', '1', '-W', '1', host], { timeout: timeoutMs }),
      new Promise((_, reject) => setTimeout(() => reject(new Error('ICMP timeout')), timeoutMs + 250))
    ]);
    return true;
  } catch {
    return false;
  }
}

async function scanTcpHost(host, ports) {
  const openPorts = [];

  for (const port of ports) {
    // Sequential probing keeps the scan lighter for small staging networks.
    // The concurrency envelope is applied at the host level instead.
    // If one port opens, the host is considered alive even if the rest time out.
    // This avoids relying on ICMP, which is often blocked.
    // It also keeps the implementation dependency-free.
    // eslint-disable-next-line no-await-in-loop
    const open = await probePort(host, port);
    if (open) {
      openPorts.push(port);
    }
  }

  const alive = openPorts.length > 0;
  const hostname = alive ? await reverseLookup(host) : null;

  return {
    host,
    alive,
    hostname,
    openPorts
  };
}

async function scanIcmpHost(host) {
  const alive = await probeIcmp(host);
  const hostname = alive ? await reverseLookup(host) : null;

  return {
    host,
    alive,
    hostname,
    openPorts: []
  };
}

async function scanHybridHost(host, ports) {
  const [icmpAlive, tcpResult] = await Promise.all([
    probeIcmp(host),
    scanTcpHost(host, ports)
  ]);

  return {
    host,
    alive: icmpAlive || tcpResult.alive,
    hostname: tcpResult.hostname || (icmpAlive ? await reverseLookup(host) : null),
    openPorts: tcpResult.openPorts
  };
}

async function mapWithConcurrency(items, limit, worker) {
  const results = [];
  let index = 0;

  async function runWorker() {
    while (index < items.length) {
      const currentIndex = index;
      index += 1;
      // eslint-disable-next-line no-await-in-loop
      results[currentIndex] = await worker(items[currentIndex]);
    }
  }

  const workers = Array.from({ length: Math.min(limit, items.length) }, () => runWorker());
  await Promise.all(workers);
  return results;
}

class AssetDiscoveryService {
  async scanSubnet({ subnet, ports = DEFAULT_PORTS, createAssets = true, owner = 'Discovery', criticality = 'medium', location = '', os = 'Unknown', type = 'server', mode = 'tcp' }) {
    const parsed = parseCidr(subnet);
    const probePorts = unique(normalizePorts(ports).length ? normalizePorts(ports) : DEFAULT_PORTS);
    const scanMode = normalizeMode(mode);

    logger.info(`Starting subnet scan for ${subnet} with ${parsed.hosts.length} hosts using ${scanMode}`);

    const scanResults = await mapWithConcurrency(parsed.hosts, CONCURRENCY, async (host) => {
      if (scanMode === 'icmp') {
        return scanIcmpHost(host);
      }

      if (scanMode === 'hybrid') {
        return scanHybridHost(host, probePorts);
      }

      return scanTcpHost(host, probePorts);
    });
    const discovered = scanResults.filter((result) => result && result.alive);

    const discoveredAssets = [];

    for (const result of discovered) {
      const name = result.hostname || `host-${result.host.replace(/\./g, '-')}`;
      const existing = await db('assets').where('ip', result.host).first();
      const assetData = {
        id: existing?.id || `asset-${Date.now()}-${crypto.randomBytes(4).toString('hex')}`,
        name: existing?.name || name,
        type: existing?.type || type,
        ip: result.host,
        status: 'online',
        risk_score: existing?.risk_score || 50,
        last_seen: new Date(),
        os: existing?.os || os,
        location: existing?.location || location,
        owner: existing?.owner || owner,
        criticality: existing?.criticality || criticality,
        vulnerabilities: existing?.vulnerabilities || 0,
        updated_at: new Date(),
        created_at: existing?.created_at || new Date()
      };

      let saved = existing;
      if (createAssets) {
        if (existing) {
          [saved] = await db('assets').where('id', existing.id).update(assetData).returning('*');
        } else {
          [saved] = await db('assets').insert(assetData).returning('*');
        }
      }

      discoveredAssets.push(saved || assetData);
    }

    return {
      subnet: parsed.network + '/' + parsed.prefix,
      mode: scanMode,
      scannedHosts: parsed.hosts.length,
      discoveredHosts: discovered.length,
      ports: probePorts,
      results: scanResults,
      assets: discoveredAssets
    };
  }
}

module.exports = AssetDiscoveryService;
module.exports.parseCidr = parseCidr;
