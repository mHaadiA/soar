import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen } from '@testing-library/react';

vi.mock('../../services/api', () => ({
  api: {
    getIntegrations: vi.fn(),
    createIntegration: vi.fn(),
    testIntegration: vi.fn(),
    syncIntegration: vi.fn(),
    updateIntegration: vi.fn(),
    deleteIntegration: vi.fn(),
    sendTestSyslog: vi.fn(),
  },
}));

import { api } from '../../services/api';
import Integrations from './Integrations';

const mockedApi = api as unknown as { getIntegrations: ReturnType<typeof vi.fn> };

function integration(overrides: Record<string, unknown> = {}) {
  return {
    id: 'i1',
    name: 'Sangfor EDR',
    type: 'edr',
    vendor: 'sangfor',
    status: 'connected',
    lastSync: new Date(),
    eventsReceived: 12,
    healthScore: 100,
    pollInterval: 60000,
    config: {},
    ...overrides,
  };
}

describe('Integrations', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('shows the loading state then the empty state', async () => {
    let resolve!: (value: unknown[]) => void;
    mockedApi.getIntegrations.mockReturnValue(new Promise((r) => { resolve = r; }));

    render(<Integrations />);
    expect(screen.getByText(/Loading integrations/)).toBeInTheDocument();

    resolve([]);
    expect(await screen.findByText(/No integrations configured/)).toBeInTheDocument();
  });

  it('renders integrations returned by the api', async () => {
    mockedApi.getIntegrations.mockResolvedValue([integration()]);
    render(<Integrations />);
    expect(await screen.findByText('Sangfor EDR')).toBeInTheDocument();
  });
});
