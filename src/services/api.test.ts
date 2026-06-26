import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { api } from './api';

function jsonResponse(body: unknown, init: { ok?: boolean; status?: number } = {}): Response {
  const ok = init.ok ?? true;
  const status = init.status ?? 200;
  return {
    ok,
    status,
    statusText: ok ? 'OK' : 'Error',
    json: async () => body,
  } as Response;
}

const row = {
  id: 'x1',
  name: 'Sample',
  title: 'Sample',
  type: 'siem',
  vendor: 'custom',
  status: 'active',
  severity: 'high',
  ip: '10.0.0.1',
  email: 'a@b.io',
  role: 'admin',
  role_name: 'admin',
  ioc: '1.2.3.4',
  created_at: new Date().toISOString(),
};

let fetchMock: ReturnType<typeof vi.fn>;

function headersOf(call: unknown[]): Record<string, string> {
  return (call[1] as RequestInit).headers as Record<string, string>;
}

beforeEach(() => {
  fetchMock = vi.fn();
  vi.stubGlobal('fetch', fetchMock);
  window.localStorage.clear();
  document.cookie.split(';').forEach((entry) => {
    const name = entry.split('=')[0].trim();
    if (name) {
      document.cookie = `${name}=;expires=Thu, 01 Jan 1970 00:00:00 GMT;path=/`;
    }
  });
});

afterEach(() => {
  vi.unstubAllGlobals();
  vi.unstubAllEnvs();
  vi.restoreAllMocks();
});

describe('api auth', () => {
  it('login posts with credentials and never writes a token to localStorage', async () => {
    fetchMock.mockResolvedValueOnce(
      jsonResponse({ success: true, token: 'jwt', csrfToken: 'csrf', user: { id: 'u1', email: 'a@b.io', role: 'admin', name: 'A' } })
    );

    const result = await api.login('a@b.io', 'pw');

    expect(result.user.email).toBe('a@b.io');
    expect(result.token).toBe('jwt');
    const call = fetchMock.mock.calls[0];
    expect(call[0]).toBe('/api/auth/login');
    expect((call[1] as RequestInit).method).toBe('POST');
    expect((call[1] as RequestInit).credentials).toBe('include');
    expect(window.localStorage.getItem('cybersoc_token')).toBeNull();
    expect(window.localStorage.getItem('token')).toBeNull();
    expect(window.localStorage.getItem('authToken')).toBeNull();
  });

  it('attaches X-CSRF-Token from the csrf cookie and sends credentials', async () => {
    document.cookie = 'csrf_token=tok123';
    fetchMock.mockResolvedValueOnce(jsonResponse({ data: { id: 'i1' } }));

    await api.createIncident({ title: 't', description: 'd' });

    const call = fetchMock.mock.calls[0];
    expect(headersOf(call)['X-CSRF-Token']).toBe('tok123');
    expect((call[1] as RequestInit).credentials).toBe('include');
  });

  it('getSession returns the user on 200 and null on 401', async () => {
    fetchMock.mockResolvedValueOnce(jsonResponse({ success: true, user: { id: 'u1', email: 'a@b.io', role: 'admin', name: 'A' } }));
    const user = await api.getSession();
    expect(user?.email).toBe('a@b.io');
    expect(fetchMock.mock.calls[0][0]).toBe('/api/auth/me');

    fetchMock.mockResolvedValueOnce(jsonResponse({}, { ok: false, status: 401 }));
    expect(await api.getSession()).toBeNull();
  });

  it('restoreSession returns the cookie session when present', async () => {
    fetchMock.mockResolvedValueOnce(jsonResponse({ user: { id: 'u1', email: 'a@b.io', role: 'admin', name: 'A' } }));
    const user = await api.restoreSession();
    expect(user?.id).toBe('u1');
  });

  it('restoreSession migrates a legacy localStorage token via /auth/exchange then clears it', async () => {
    window.localStorage.setItem('cybersoc_token', 'legacy');
    fetchMock
      .mockResolvedValueOnce(jsonResponse({}, { ok: false, status: 401 })) // /auth/me
      .mockResolvedValueOnce(jsonResponse({ user: { id: 'u2', email: 'c@d.io', role: 'analyst', name: 'C' } })); // /auth/exchange

    const user = await api.restoreSession();

    expect(user?.email).toBe('c@d.io');
    expect(window.localStorage.getItem('cybersoc_token')).toBeNull();
    const exchangeCall = fetchMock.mock.calls[1];
    expect(exchangeCall[0]).toBe('/api/auth/exchange');
    expect(headersOf(exchangeCall).Authorization).toBe('Bearer legacy');
  });

  it('logout posts to /auth/logout and clears local auth state', async () => {
    window.localStorage.setItem('cybersoc_user', '{"id":"u1"}');
    fetchMock.mockResolvedValueOnce(jsonResponse({ success: true }));
    const handler = vi.fn();
    window.addEventListener('cybersoc-auth-change', handler);

    await api.logout();

    expect(fetchMock.mock.calls[0][0]).toBe('/api/auth/logout');
    expect(window.localStorage.getItem('cybersoc_user')).toBeNull();
    expect(handler).toHaveBeenCalled();
    window.removeEventListener('cybersoc-auth-change', handler);
  });

  it('a 401 on a normal request clears auth state and signals re-login', async () => {
    const handler = vi.fn();
    window.addEventListener('cybersoc-auth-change', handler);
    fetchMock.mockResolvedValueOnce(jsonResponse({}, { ok: false, status: 401 }));

    await expect(api.createIncident({ title: 't', description: 'd' })).rejects.toThrow(/sign in again/i);
    expect(handler).toHaveBeenCalled();
    window.removeEventListener('cybersoc-auth-change', handler);
  });
});

describe('api list endpoints', () => {
  it('return [] when the request fails (no throw)', async () => {
    fetchMock.mockRejectedValue(new Error('network down'));
    expect(await api.getAlerts()).toEqual([]);
    expect(await api.getThreatEvents()).toEqual([]);
    expect(await api.getIncidents()).toEqual([]);
    expect(await api.getIntegrations()).toEqual([]);
  });

  it('normalize rows from the API envelope', async () => {
    fetchMock.mockResolvedValue(
      jsonResponse({
        data: [row],
        alerts: [row],
        threats: [row],
        integrations: [row],
        users: [row],
        roles: [row],
        honeypots: [row],
        intelligence: [row],
        resources: [row],
        frameworks: [row],
        controls: [row],
        assessments: [row],
        evidence: [row],
        vulnerabilities: [row],
        deviations: [row],
      })
    );
    expect((await api.getAlerts())[0].id).toBe('x1');
    expect((await api.getThreatEvents())[0].id).toBe('x1');
    expect((await api.getCorrelatedAlerts()).length).toBe(1);
    expect((await api.getIntegrations())[0].name).toBe('Sample');
    expect((await api.getUsers())[0].email).toBe('a@b.io');
    expect((await api.getRoles())[0].roleName).toBe('admin');
    expect((await api.getHoneypots()).length).toBe(1);
    expect((await api.getThreatIntelligence())[0].ioc).toBe('1.2.3.4');
    expect((await api.getAssets()).length).toBe(1);
    expect((await api.getCloudResources()).length).toBe(1);
    expect((await api.getAssetVulnerabilities()).length).toBe(1);
    expect((await api.getAssetBaselineDeviations()).length).toBe(1);

    const compliance = await api.getCompliance();
    expect(compliance.frameworks.length).toBe(1);
    expect(compliance.controls.length).toBe(1);

    const grc = await api.getGrcDashboard();
    expect(grc.success).toBe(true);
  });

  it('getZeroTrust normalizes policies and devices', async () => {
    fetchMock.mockResolvedValueOnce(
      jsonResponse({
        policies: [{ id: 'p1', name: 'Require MFA', policy_type: 'user', trust_score_threshold: 70, enabled: true }],
        devices: [{ id: 'd1', device_name: 'Laptop', device_type: 'laptop', trust_score: 90, status: 'active' }],
      })
    );
    const { policies, devices } = await api.getZeroTrust();
    expect(policies[0].name).toBe('Require MFA');
    expect(devices[0].trustScore).toBe(90);
  });
});

describe('api create + url building', () => {
  it('createIntegration posts the payload to /integrations and returns the record', async () => {
    fetchMock.mockResolvedValueOnce(jsonResponse({ data: { id: 'int1', name: 'EDR', type: 'siem', vendor: 'custom', status: 'connected' } }));
    const created = await api.createIntegration({ name: 'EDR', type: 'siem', vendor: 'custom', config: {} });
    expect(created.id).toBe('int1');
    const call = fetchMock.mock.calls[0];
    expect(call[0]).toBe('/api/integrations');
    expect((call[1] as RequestInit).method).toBe('POST');
  });

  it('builds request URLs from VITE_API_URL with the trailing slash stripped', async () => {
    vi.resetModules();
    vi.stubEnv('VITE_API_URL', 'https://api.example.com/');
    const mod = await import('./api');
    const freshFetch = vi.fn().mockResolvedValue(jsonResponse({ data: [] }));
    vi.stubGlobal('fetch', freshFetch);

    await mod.api.getAlerts();

    expect(freshFetch.mock.calls[0][0]).toBe('https://api.example.com/alerts');
  });
});
