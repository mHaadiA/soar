const express = require('express');
const request = require('supertest');

const mockScanSubnet = jest.fn();

jest.mock('../services/dataStore', () => ({
  listRows: jest.fn(async () => ({ rows: [], source: 'test' }))
}));

jest.mock('../services/AssetDiscoveryService', () =>
  jest.fn().mockImplementation(() => ({
    scanSubnet: mockScanSubnet
  }))
);

jest.mock('../config/database', () => jest.fn());

const assetsRoutes = require('./assets');

function createApp() {
  const app = express();
  app.use(express.json());
  app.use('/assets', assetsRoutes);
  return app;
}

describe('assets routes', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('scans a subnet and returns discovered assets', async () => {
    mockScanSubnet.mockResolvedValue({
      subnet: '192.168.1.0/24',
      scannedHosts: 254,
      discoveredHosts: 2,
      ports: [22, 80],
      results: [
        { host: '192.168.1.10', alive: true, hostname: 'host-a', openPorts: [22] },
        { host: '192.168.1.11', alive: true, hostname: null, openPorts: [80] }
      ],
      assets: [
        { id: 'asset-1', ip: '192.168.1.10', name: 'host-a', type: 'server', status: 'online', risk_score: 50, last_seen: new Date(), os: 'Unknown', location: '', owner: 'Discovery', criticality: 'medium', vulnerabilities: 0 },
        { id: 'asset-2', ip: '192.168.1.11', name: 'host-192-168-1-11', type: 'server', status: 'online', risk_score: 50, last_seen: new Date(), os: 'Unknown', location: '', owner: 'Discovery', criticality: 'medium', vulnerabilities: 0 }
      ]
    });

    const response = await request(createApp())
      .post('/assets/scan')
      .send({
        subnet: '192.168.1.0/24',
        ports: '22,80',
        mode: 'hybrid',
        createAssets: true
      });

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(response.body.discoveredHosts).toBe(2);
    expect(mockScanSubnet).toHaveBeenCalledWith(
      expect.objectContaining({
        subnet: '192.168.1.0/24',
        ports: '22,80',
        mode: 'hybrid',
        createAssets: true
      })
    );
  });

  it('accepts icmp ping sweep mode', async () => {
    mockScanSubnet.mockResolvedValue({
      subnet: '10.0.0.0/24',
      mode: 'icmp',
      scannedHosts: 254,
      discoveredHosts: 1,
      ports: [22, 80],
      results: [
        { host: '10.0.0.10', alive: true, hostname: 'host-a', openPorts: [] }
      ],
      assets: []
    });

    const response = await request(createApp())
      .post('/assets/scan')
      .send({
        subnet: '10.0.0.0/24',
        mode: 'icmp',
        createAssets: false
      });

    expect(response.status).toBe(200);
    expect(response.body.mode).toBe('icmp');
    expect(mockScanSubnet).toHaveBeenCalledWith(
      expect.objectContaining({
        subnet: '10.0.0.0/24',
        mode: 'icmp',
        createAssets: false
      })
    );
  });
});
