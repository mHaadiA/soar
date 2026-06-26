import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen } from '@testing-library/react';

vi.mock('../../services/api', () => ({
  api: {
    getIncidents: vi.fn(),
    updateIncidentStatus: vi.fn(),
    updateIncident: vi.fn(),
    addIncidentNote: vi.fn(),
  },
}));

import { api } from '../../services/api';
import Incidents from './Incidents';

const mockedApi = api as unknown as { getIncidents: ReturnType<typeof vi.fn> };

describe('Incidents', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('shows the loading state then the empty state', async () => {
    let resolve!: (value: unknown[]) => void;
    mockedApi.getIncidents.mockReturnValue(new Promise((r) => { resolve = r; }));

    render(<Incidents />);
    expect(screen.getByText(/Loading incidents/)).toBeInTheDocument();

    resolve([]);
    expect(await screen.findByText(/No incidents yet/)).toBeInTheDocument();
  });

  it('falls back to the empty state when the api call fails', async () => {
    mockedApi.getIncidents.mockRejectedValue(new Error('nope'));
    render(<Incidents />);
    expect(await screen.findByText(/No incidents yet/)).toBeInTheDocument();
  });

  it('renders the module heading', async () => {
    mockedApi.getIncidents.mockResolvedValue([]);
    render(<Incidents />);
    expect(await screen.findByRole('heading', { name: 'Incidents' })).toBeInTheDocument();
  });
});
