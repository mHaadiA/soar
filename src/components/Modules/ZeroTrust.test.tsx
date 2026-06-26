import { describe, it, expect, vi, beforeEach } from 'vitest';
import { render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';

vi.mock('../../services/api', () => ({
  api: {
    getZeroTrust: vi.fn(),
    createZeroTrustPolicy: vi.fn(),
  },
}));

import { api } from '../../services/api';
import ZeroTrust from './ZeroTrust';

const mockedApi = api as unknown as {
  getZeroTrust: ReturnType<typeof vi.fn>;
  createZeroTrustPolicy: ReturnType<typeof vi.fn>;
};

describe('ZeroTrust', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('renders empty states when there is no data', async () => {
    mockedApi.getZeroTrust.mockResolvedValue({ policies: [], devices: [] });
    render(<ZeroTrust />);
    expect(await screen.findByText('No policies configured yet.')).toBeInTheDocument();
    expect(screen.getByText('No registered devices yet.')).toBeInTheDocument();
  });

  it('renders policies returned by the api', async () => {
    mockedApi.getZeroTrust.mockResolvedValue({
      policies: [
        { id: 'p1', name: 'Require MFA', description: 'admins', policyType: 'user', conditions: {}, actions: {}, trustScoreThreshold: 80, enabled: true, createdAt: new Date() },
      ],
      devices: [],
    });
    render(<ZeroTrust />);
    expect(await screen.findByText('Require MFA')).toBeInTheDocument();
  });

  it('falls back to the empty state when the api call fails', async () => {
    mockedApi.getZeroTrust.mockRejectedValue(new Error('boom'));
    render(<ZeroTrust />);
    expect(await screen.findByText('No policies configured yet.')).toBeInTheDocument();
  });

  it('creates a policy through the form and refetches the list', async () => {
    mockedApi.getZeroTrust.mockResolvedValue({ policies: [], devices: [] });
    mockedApi.createZeroTrustPolicy.mockResolvedValue({});
    const user = userEvent.setup();

    render(<ZeroTrust />);
    await screen.findByText('No policies configured yet.');

    await user.click(screen.getByRole('button', { name: /New Policy/i }));
    await user.type(screen.getByPlaceholderText('Require MFA for admins'), 'Block legacy auth');
    await user.click(screen.getByRole('button', { name: /Create policy/i }));

    await waitFor(() => expect(mockedApi.createZeroTrustPolicy).toHaveBeenCalledTimes(1));
    expect(mockedApi.createZeroTrustPolicy).toHaveBeenCalledWith(
      expect.objectContaining({ name: 'Block legacy auth', policyType: 'user' })
    );
    // initial load + reload after a successful create
    expect(mockedApi.getZeroTrust).toHaveBeenCalledTimes(2);
  });
});
