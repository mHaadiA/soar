(function () {
  async function getLive() {
    try {
      const r = await fetch('/wazuh-live-api/overview', { headers: { Accept: 'application/json' } });
      return await r.json();
    } catch (e) {
      return { success: false, error: e.message };
    }
  }

  function h(x) {
    return String(x ?? '').replace(/[&<>"']/g, (m) => ({
      '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#039;'
    }[m]));
  }

  function c(title, value, detail, status) {
    return `
      <div class="kpi">
        <div class="label">${h(title)}</div>
        <div class="value">${h(value)}</div>
        <div class="small">${h(detail || '')}</div>
        <div style="margin-top:10px"><span class="badge ${status === 'good' ? 'good' : status === 'bad' ? 'bad' : 'warn'}">${h(status || 'partial')}</span></div>
      </div>
    `;
  }

  async function renderLivePanel() {
    const root = document.getElementById('live-wazuh-panel');
    if (!root) return;

    root.innerHTML = '<div class="empty">Loading live Wazuh data...</div>';

    const payload = await getLive();
    const d = payload.data || {};
    const alerts = d.alerts || {};
    const agents = d.agents || {};
    const indexer = d.indexer || {};
    const indices = d.indices || {};

    const warnings = payload.freshness?.warnings || [];

    root.innerHTML = `
      <section class="hero">
        <div class="eyebrow">Live Wazuh Data</div>
        <h2>Real-Time Wazuh SIEM Summary</h2>
        <p>Data is queried server-side from Wazuh Indexer and Wazuh Manager API. Secrets are not exposed to the browser.</p>
      </section>

      <section class="grid cols-4">
        ${c('Indexer Cluster', indexer.status || 'unknown', `Nodes: ${indexer.numberOfNodes ?? 'N/A'}`, indexer.status === 'green' || indexer.status === 'yellow' ? 'good' : 'warn')}
        ${c('wazuh-alerts-* Indices', indices.count ?? 0, 'Real index count from Wazuh Indexer', Number(indices.count || 0) > 0 ? 'good' : 'warn')}
        ${c('Alerts Last 24h', alerts.last24h ?? 0, 'Real count from wazuh-alerts-*', Number(alerts.last24h || 0) > 0 ? 'good' : 'warn')}
        ${c('Alerts Last 7d', alerts.last7d ?? 0, 'Real count from wazuh-alerts-*', Number(alerts.last7d || 0) > 0 ? 'good' : 'warn')}
      </section>

      <section class="grid cols-2" style="margin-top:18px">
        <div class="table-card">
          <table>
            <thead><tr><th>Latest Alert</th><th>Agent</th><th>Level</th><th>Time</th></tr></thead>
            <tbody>
              ${(alerts.latest || []).slice(0, 10).map(a => `
                <tr>
                  <td>${h(a.ruleDescription || a.ruleId || 'N/A')}</td>
                  <td>${h(a.agentName || a.agentId || 'N/A')}</td>
                  <td>${h(a.ruleLevel ?? 'N/A')}</td>
                  <td>${h(a.timestamp || 'N/A')}</td>
                </tr>
              `).join('') || '<tr><td colspan="4">No live Wazuh alerts found.</td></tr>'}
            </tbody>
          </table>
        </div>

        <div class="table-card">
          <table>
            <thead><tr><th>Agent</th><th>Status</th><th>IP</th><th>OS</th></tr></thead>
            <tbody>
              ${(agents.latest || []).slice(0, 10).map(a => `
                <tr>
                  <td>${h(a.name || a.id || 'N/A')}</td>
                  <td>${h(a.status || 'N/A')}</td>
                  <td>${h(a.ip || 'N/A')}</td>
                  <td>${h(a.os || 'N/A')}</td>
                </tr>
              `).join('') || '<tr><td colspan="4">No Wazuh agents returned by API.</td></tr>'}
            </tbody>
          </table>
        </div>
      </section>

      ${warnings.length ? `<div class="empty" style="margin-top:18px"><h3>Live Data Warnings</h3><p>${h(warnings.join('; '))}</p></div>` : ''}
    `;
  }

  window.renderLiveWazuhPanel = renderLivePanel;
})();
