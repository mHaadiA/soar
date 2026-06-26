const axios = require('axios');

const mockDb = jest.fn();

jest.mock('../config/database', () => mockDb);
jest.mock('../config/redis', () => ({
  isConnected: jest.fn(() => false)
}));
jest.mock('../utils/logger', () => ({
  info: jest.fn(),
  warn: jest.fn(),
  error: jest.fn()
}));
jest.mock('axios');

const IntegrationService = require('./IntegrationService');

describe('IntegrationService', () => {
  beforeEach(() => {
    jest.clearAllMocks();
  });

  it('loads integrations with parsed config values', async () => {
    mockDb.mockImplementation((table) => {
      if (table !== 'integrations') {
        throw new Error(`Unexpected table: ${table}`);
      }

      return {
        where: jest.fn().mockResolvedValue([
          {
            id: 11,
            name: 'Example SIEM',
            type: 'siem',
            status: 'active',
            poll_interval: 30000,
            config: '{"endpoint":"https://siem.example.test","api_key":"abc"}'
          },
          {
            id: 12,
            name: 'Parsed Config',
            type: 'edr',
            status: 'active',
            poll_interval: 30000,
            config: {
              endpoint: 'https://edr.example.test',
              api_key: 'def'
            }
          }
        ])
      };
    });

    const service = new IntegrationService();
    await service.loadIntegrations();

    expect(service.integrations.get(11)).toEqual(
      expect.objectContaining({
        config: {
          endpoint: 'https://siem.example.test',
          api_key: 'abc'
        }
      })
    );
    expect(service.integrations.get(12)).toEqual(
      expect.objectContaining({
        config: {
          endpoint: 'https://edr.example.test',
          api_key: 'def'
        }
      })
    );
  });

  it('accepts string or object config when testing an integration', async () => {
    axios.get.mockResolvedValue({ status: 200, data: {} });
    const service = new IntegrationService();

    const stringResult = await service.testIntegration({
      id: 1,
      type: 'siem',
      config: '{"endpoint":"https://siem.example.test","api_key":"abc"}'
    });

    const objectResult = await service.testIntegration({
      id: 2,
      type: 'edr',
      config: {
        endpoint: 'https://edr.example.test',
        api_key: 'def'
      }
    });

    expect(stringResult).toEqual({
      success: true,
      message: 'Connection successful'
    });
    expect(objectResult).toEqual({
      success: true,
      message: 'Connection successful'
    });
    expect(axios.get).toHaveBeenCalledWith(
      'https://siem.example.test/api/health',
      expect.any(Object)
    );
    expect(axios.get).toHaveBeenCalledWith(
      'https://edr.example.test/api/v1/status',
      expect.any(Object)
    );
  });
});
