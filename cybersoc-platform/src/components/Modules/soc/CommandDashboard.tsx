import React, { useEffect, useState } from "react";

type AnyRecord = Record<string, unknown>;

type ApiState = {
  loading: boolean;
  lastUpdated: string | null;
  errors: string[];
  summary: AnyRecord;
  attackSurface: AnyRecord;
  alerts: AnyRecord[];
  assets: AnyRecord[];
  vulnerabilities: AnyRecord[];
  cases: AnyRecord[];
  topology: AnyRecord;
  topologyNodes: AnyRecord[];
  topologyEdges: AnyRecord[];
  decisionPackets: AnyRecord[];
  watchlist: AnyRecord[];
  responses: AnyRecord[];
  integrations: AnyRecord[];
  telemetry: AnyRecord;
  backendStatus: AnyRecord;
};

const INITIAL_STATE: ApiState = {
  loading: true,
  lastUpdated: null,
  errors: [],
  summary: {},
  attackSurface: {},
  alerts: [],
  assets: [],
  vulnerabilities: [],
  cases: [],
  topology: {},
  topologyNodes: [],
  topologyEdges: [],
  decisionPackets: [],
  watchlist: [],
  responses: [],
  integrations: [],
  telemetry: {},
  backendStatus: {},
};

function isRecord(value: unknown): value is AnyRecord {
  return Boolean(value && typeof value === "object" && !Array.isArray(value));
}

function nestedValue(row: AnyRecord, key: string, nestedKey: string): unknown {
  const value = row[key];
  return isRecord(value) ? value[nestedKey] : undefined;
}

function asArray(value: unknown): AnyRecord[] {
  if (Array.isArray(value)) return value.filter(isRecord);
  if (!isRecord(value)) return [];

  const keys = [
    "data",
    "items",
    "rows",
    "alerts",
    "events",
    "assets",
    "vulnerabilities",
    "vulns",
    "cases",
    "nodes",
    "edges",
    "links",
    "packets",
    "decision_packets",
    "watchlist",
    "entities",
    "responses",
    "integrations",
    "connectors",
  ];

  for (const key of keys) {
    const child = value[key];
    if (Array.isArray(child)) return child.filter(isRecord);
  }

  if (isRecord(value.data)) return asArray(value.data);
  if (isRecord(value.payload)) return asArray(value.payload);

  return [];
}

function unwrap(value: unknown): unknown {
  if (!isRecord(value)) return value;
  if (isRecord(value.data) && value.data.data) return value.data.data;
  if (value.data) return value.data;
  return value;
}

function getAuthToken(): string {
  return (
    window.localStorage.getItem("cybersoc_token") ||
    window.localStorage.getItem("token") ||
    window.localStorage.getItem("authToken") ||
    ""
  );
}

async function fetchJson(path: string): Promise<AnyRecord> {
  const token = getAuthToken();
  const response = await fetch(path, {
    credentials: "include",
    headers: {
      Accept: "application/json",
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
    },
  });

  const text = await response.text();
  const body = text ? JSON.parse(text) : {};

  if (!response.ok) {
    throw new Error(`${response.status} ${path}`);
  }

  const unwrapped = unwrap(body);
  return isRecord(unwrapped) ? unwrapped : {};
}

function severityOf(row: AnyRecord): "critical" | "high" | "medium" | "low" | "info" {
  const text = String(row.severity || row.level || row.priority || row.status || "").toLowerCase();
  const numeric = Number(row.rule_level || nestedValue(row, "rule", "level") || row.level || row.score || 0);

  if (text.includes("critical") || numeric >= 12) return "critical";
  if (text.includes("high") || numeric >= 8) return "high";
  if (text.includes("medium") || text.includes("med") || numeric >= 4) return "medium";
  if (text.includes("low") || numeric > 0) return "low";
  return "info";
}

function riskScore(row: AnyRecord): number {
  const direct = Number(
    row.risk_score ||
      row.risk ||
      row.score ||
      row.asset_risk ||
      row.entity_risk ||
      row.cvss ||
      row.cvss_score ||
      0
  );

  if (Number.isFinite(direct) && direct > 0) {
    return Math.max(0, Math.min(100, Math.round(direct)));
  }

  const severity = severityOf(row);
  if (severity === "critical") return 95;
  if (severity === "high") return 78;
  if (severity === "medium") return 52;
  if (severity === "low") return 24;
  return 0;
}

function titleOf(row: AnyRecord, fallback = "Security item"): string {
  return String(
    row.title ||
      row.name ||
      row.summary ||
      row.message ||
      row.description ||
      nestedValue(row, "rule", "description") ||
      row.alert ||
      fallback
  );
}

function entityOf(row: AnyRecord): string {
  return String(
    row.hostname ||
      row.agent_name ||
      nestedValue(row, "agent", "name") ||
      row.asset ||
      row.host ||
      row.ip ||
      row.src_ip ||
      row.source_ip ||
      row.user ||
      row.target ||
      "unknown entity"
  );
}

function timeOf(row: AnyRecord): string {
  return String(
    row.timestamp ||
      row.ts ||
      row.time ||
      row.created_at ||
      row.updated_at ||
      row.last_seen ||
      row.last_activity_at ||
      ""
  );
}

function formatTime(value?: string | null): string {
  if (!value) return "not reported";
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return value;
  return date.toLocaleString();
}

function displayValue(value: unknown): React.ReactNode {
  if (value === null || value === undefined || value === "") return "0";
  if (typeof value === "string" || typeof value === "number" || typeof value === "boolean") return String(value);
  return JSON.stringify(value);
}

function EmptyState({ title, detail }: { title: string; detail: string }) {
  return (
    <div className="gcc-empty">
      <strong>{title}</strong>
      <span>{detail}</span>
    </div>
  );
}

function SeverityBadge({ severity }: { severity: string }) {
  return <span className={`gcc-sev gcc-sev-${severity}`}>{severity}</span>;
}

function KpiCard({ label, value, hint }: { label: string; value: unknown; hint: string }) {
  return (
    <div className="gcc-kpi">
      <div className="gcc-kpi-label">{label}</div>
      <div className="gcc-kpi-value">{displayValue(value)}</div>
      <div className="gcc-kpi-hint">{hint}</div>
    </div>
  );
}

function GlobalAttackSurface({ state }: { state: ApiState }) {
  const attackSurface = state.attackSurface || {};
  const geoRows = asArray(attackSurface.geo_points).slice(0, 80);
  const detections = asArray(attackSurface.detections).length ? asArray(attackSurface.detections).slice(0, 8) : state.alerts.slice(0, 8);
  const activeEntities = asArray(attackSurface.most_active_entities).slice(0, 6);
  const recentCount = Number(attackSurface.recent_alerts_count ?? state.alerts.length ?? 0);
  const criticalHigh = Number(attackSurface.critical_high_count ?? 0);

  return (
    <section className="gcc-panel gcc-attack-panel">
      <div className="gcc-panel-header">
        <div>
          <div className="gcc-eyebrow">Global Attack Surface</div>
          <h2>Live Threat Activity</h2>
          <p>
            {geoRows.length
              ? `${geoRows.length} geo-enriched alert locations rendered from live telemetry.`
              : "No geo fields were returned; showing recent live detections instead of fabricated arcs."}
          </p>
        </div>
        <span className={`gcc-chip ${recentCount ? "gcc-chip-live" : "gcc-chip-warn"}`}>
          <i />
          {recentCount} recent alerts
        </span>
      </div>

      <div className="gcc-globe-stage">
        <div className="gcc-globe" />

        {geoRows.map((item, index) => {
          const geo = isRecord(item.geo) ? item.geo : item;
          const lat = Number(geo.lat ?? geo.latitude);
          const lon = Number(geo.lon ?? geo.lng ?? geo.longitude);
          if (!Number.isFinite(lat) || !Number.isFinite(lon)) return null;
          const left = ((lon + 180) / 360) * 100;
          const top = ((90 - lat) / 180) * 100;
          const alert = isRecord(item.alert) ? item.alert : item;
          const severity = severityOf(alert);

          return (
            <span
              key={`${item.alert_id || item.id || titleOf(item)}-${index}`}
              className={`gcc-geo-point gcc-point-${severity}`}
              style={{ left: `${left}%`, top: `${top}%` }}
              title={titleOf(alert)}
            />
          );
        })}

        <div className="gcc-floating-card">
          <strong>Operational telemetry</strong>
          <div className="gcc-mini-chip-row">
            <span>{recentCount} alerts</span>
            <span className="danger">{criticalHigh} critical/high</span>
            <span className="good">{displayValue(state.summary.monitored_assets ?? state.telemetry.assets ?? 0)} assets</span>
          </div>
          <p>Last updated: {formatTime(String(attackSurface.last_updated || state.lastUpdated || ""))}</p>
        </div>
      </div>

      {!geoRows.length && (
        <div className="gcc-detection-fallback">
          <div>
            <strong>Recent live detections</strong>
            <span>Rendered because no geospatial alert fields are available.</span>
          </div>
          {detections.length ? detections.map((alert, index) => (
            <article key={`${titleOf(alert)}-${index}`}>
              <SeverityBadge severity={severityOf(alert)} />
              <span>{titleOf(alert)}</span>
              <small>{entityOf(alert)} / {formatTime(timeOf(alert))}</small>
            </article>
          )) : <EmptyState title="No alert activity" detail="The backend returned no recent alerts or detections." />}
        </div>
      )}

      {activeEntities.length > 0 && (
        <div className="gcc-entity-strip">
          {activeEntities.map((item, index) => (
            <span key={`${String(item.entity || item.name || index)}`}>{String(item.entity || item.name || "entity")}: {displayValue(item.count)}</span>
          ))}
        </div>
      )}
    </section>
  );
}

function DigitalTwin({ state }: { state: ApiState }) {
  const nodes = state.topologyNodes.slice(0, 60);
  const edges = state.topologyEdges.slice(0, 120);

  if (!nodes.length) {
    const inventory = isRecord(state.topology.inventory_summary) ? state.topology.inventory_summary : {};
    return (
      <section className="gcc-panel gcc-topology-panel">
        <div className="gcc-panel-header">
          <div>
            <div className="gcc-eyebrow">Digital Twin</div>
            <h2>Network Topology</h2>
            <p>No graph nodes were returned. Showing live inventory summary instead.</p>
          </div>
          <span className="gcc-chip gcc-chip-warn">
            <i />
            No graph
          </span>
        </div>
        {Object.keys(inventory).length ? (
          <div className="gcc-telemetry-grid">
            <KpiCard label="Assets" value={inventory.assets ?? 0} hint="asset inventory" />
            <KpiCard label="Integrations" value={inventory.integrations ?? 0} hint="integration records" />
            <KpiCard label="Observed entities" value={inventory.observed_entities ?? 0} hint="alert-derived" />
          </div>
        ) : (
          <EmptyState title="No topology or inventory" detail="The backend returned no graph nodes and no asset inventory summary." />
        )}
      </section>
    );
  }

  const width = 760;
  const height = 360;
  const cx = width / 2;
  const cy = height / 2;

  const sorted = [...nodes].sort((a, b) => riskScore(b) - riskScore(a));
  const positions = new Map<string, { x: number; y: number }>();
  const aliases = new Map<string, string>();

  sorted.forEach((node, index) => {
    const id = String(node.id || node.node_id || node.hostname || node.ip || node.label || index);
    const ring = index <= 12 ? 125 : 165;
    const angle = index === 0 ? 0 : (2 * Math.PI * (index - 1)) / Math.max(1, sorted.length - 1);

    positions.set(id, index === 0 ? { x: cx, y: cy } : { x: cx + ring * Math.cos(angle), y: cy + ring * Math.sin(angle) });

    [id, node.id, node.node_id, node.hostname, node.ip, node.label].forEach((value) => {
      if (value) aliases.set(String(value), id);
    });
  });

  return (
    <section className="gcc-panel gcc-topology-panel">
      <div className="gcc-panel-header">
        <div>
          <div className="gcc-eyebrow">Digital Twin</div>
          <h2>Network Topology</h2>
          <p>Real topology graph or asset/alert-derived relationships from backend aggregation.</p>
        </div>
        <span className="gcc-chip gcc-chip-live">
          <i />
          {nodes.length} nodes / {edges.length} edges
        </span>
      </div>

      <div className="gcc-topology-canvas">
        <svg viewBox={`0 0 ${width} ${height}`} role="img" aria-label="Network topology">
          {edges.map((edge, index) => {
            const sourceId = aliases.get(String(edge.source || edge.from || edge.src || ""));
            const targetId = aliases.get(String(edge.target || edge.to || edge.dst || ""));
            if (!sourceId || !targetId) return null;

            const source = positions.get(sourceId);
            const target = positions.get(targetId);
            if (!source || !target) return null;

            const relation = String(edge.type || edge.label || "").toLowerCase();
            const color =
              relation.includes("alert") || relation.includes("attack")
                ? "rgba(251,113,133,.68)"
                : relation.includes("lateral")
                  ? "rgba(251,146,60,.62)"
                  : "rgba(94,231,255,.28)";

            return (
              <line
                key={`edge-${index}`}
                x1={source.x}
                y1={source.y}
                x2={target.x}
                y2={target.y}
                stroke={color}
                strokeWidth="1.4"
              />
            );
          })}

          {sorted.map((node, index) => {
            const id = String(node.id || node.node_id || node.hostname || node.ip || node.label || index);
            const point = positions.get(id);
            if (!point) return null;

            const risk = riskScore(node);
            const color = risk >= 85 ? "#fb7185" : risk >= 70 ? "#fb923c" : risk >= 40 ? "#facc15" : risk > 0 ? "#3b82f6" : "#22f3a4";
            const radius = risk >= 70 ? 13 : 10;
            const label = String(node.label || node.hostname || node.ip || node.id || "node").slice(0, 20);

            return (
              <g key={`node-${id}`}>
                <circle cx={point.x} cy={point.y} r={radius} fill="rgba(2,7,16,.94)" stroke={color} strokeWidth="2.5" />
                <circle cx={point.x} cy={point.y} r="3.4" fill={color} />
                <text x={point.x} y={point.y + radius + 14} textAnchor="middle" className="gcc-node-label">
                  {label}
                </text>
              </g>
            );
          })}
        </svg>
      </div>
    </section>
  );
}

function DecisionCenter({ state }: { state: ApiState }) {
  const rows = state.decisionPackets.slice(0, 7);

  return (
    <section className="gcc-panel">
      <div className="gcc-panel-header">
        <div>
          <div className="gcc-eyebrow">Decision Center</div>
          <h2>Prioritized Alerts / Incidents</h2>
          <p>AI decision packets when available; otherwise real prioritized alerts or incidents from backend.</p>
        </div>
        <span className={`gcc-chip ${rows.length ? "gcc-chip-live" : "gcc-chip-warn"}`}>
          <i />
          {rows.length} items
        </span>
      </div>

      <div className="gcc-list">
        {rows.length ? (
          rows.map((item, index) => (
            <article className="gcc-decision-card" key={`${titleOf(item)}-${index}`}>
              <div>
                <SeverityBadge severity={severityOf(item)} />
                <h3>{titleOf(item, "Decision item")}</h3>
                <p>{entityOf(item)}</p>
                <span>{displayValue(item.detail || item.recommendation || item.summary || item.description || "Review live backend item.")}</span>
                <small>Source: {String(item.source || "backend")}</small>
              </div>
              <div className="gcc-ring" style={{ ["--pct" as string]: `${Math.max(0, Math.min(100, Number(item.confidence || item.score || 0)))}%` }}>
                {item.confidence || item.score ? `${Math.round(Number(item.confidence || item.score))}%` : "LIVE"}
              </div>
            </article>
          ))
        ) : (
          <EmptyState title="No active decision items" detail="No decision packets, prioritized incidents, or critical/high alerts were returned by the backend." />
        )}
      </div>
    </section>
  );
}

function HighRiskWatchlist({ state }: { state: ApiState }) {
  const rows = state.watchlist.slice(0, 7);

  return (
    <section className="gcc-panel">
      <div className="gcc-panel-header">
        <div>
          <div className="gcc-eyebrow">Predictive Risk Engine</div>
          <h2>High-Risk Watchlist</h2>
          <p>Backend watchlist or transparent derivation from real alerts/assets.</p>
        </div>
        <span className={`gcc-chip ${rows.length ? "gcc-chip-warn" : "gcc-chip-live"}`}>
          <i />
          {rows.length} entities
        </span>
      </div>

      <div className="gcc-list">
        {rows.length ? (
          rows.map((row, index) => (
            <article className="gcc-watch-card" key={`${String(row.name)}-${index}`} title={String(row.reason || "")}>
              <div>
                <strong>{displayValue(row.name)}</strong>
                <span>{displayValue(row.meta)}</span>
              </div>
              <b>{displayValue(row.score)}</b>
            </article>
          ))
        ) : (
          <EmptyState title="No high-risk entities identified" detail="No backend watchlist and no real risk concentration were available." />
        )}
      </div>
    </section>
  );
}

function RecentAlerts({ state }: { state: ApiState }) {
  const rows = state.alerts.slice(0, 8);

  return (
    <section className="gcc-panel">
      <div className="gcc-panel-header">
        <div>
          <div className="gcc-eyebrow">Detection Stream</div>
          <h2>Recent Alerts</h2>
          <p>Live SIEM/backend alert stream.</p>
        </div>
        <span className="gcc-chip">{rows.length} shown</span>
      </div>

      {rows.length ? (
        <div className="gcc-table-wrap">
          <table className="gcc-table">
            <thead>
              <tr>
                <th>Time</th>
                <th>Severity</th>
                <th>Alert</th>
                <th>Entity</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((alert, index) => (
                <tr key={`${titleOf(alert)}-${index}`}>
                  <td>{formatTime(timeOf(alert))}</td>
                  <td>
                    <SeverityBadge severity={severityOf(alert)} />
                  </td>
                  <td>{titleOf(alert)}</td>
                  <td>{entityOf(alert)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : (
        <EmptyState title="No recent alerts" detail="Alert APIs returned no records." />
      )}
    </section>
  );
}

function TelemetryFabric({ state }: { state: ApiState }) {
  return (
    <section className="gcc-panel">
      <div className="gcc-panel-header">
        <div>
          <div className="gcc-eyebrow">Live Telemetry</div>
          <h2>Operational Fabric</h2>
          <p>Every value is returned or derived from live backend APIs.</p>
        </div>
        <span className={`gcc-chip ${state.errors.length ? "gcc-chip-warn" : "gcc-chip-live"}`}>
          <i />
          {state.errors.length ? "Partial telemetry" : "Telemetry live"}
        </span>
      </div>

      <div className="gcc-telemetry-grid">
        <KpiCard label="Recent alerts" value={state.alerts.length} hint="alert APIs" />
        <KpiCard label="Assets" value={state.assets.length} hint="asset inventory" />
        <KpiCard label="Cases" value={state.cases.length} hint="case APIs" />
        <KpiCard label="Responses" value={state.responses.length} hint="response APIs" />
      </div>

      {state.errors.length > 0 && (
        <div className="gcc-warning-row">
          {state.errors.slice(0, 8).map((error) => (
            <span key={error}>{error}</span>
          ))}
        </div>
      )}
    </section>
  );
}

export function CommandDashboard() {
  const [state, setState] = useState<ApiState>(INITIAL_STATE);

  async function load() {
    setState((current) => ({ ...current, loading: true }));

    try {
      const payload = await fetchJson("/api/dashboard/command-center");
      const topology = isRecord(payload.topology) ? payload.topology : {};
      setState({
        loading: false,
        lastUpdated: String(payload.last_updated || new Date().toISOString()),
        errors: Array.isArray(payload.warnings) ? payload.warnings.map(String) : [],
        summary: isRecord(payload.summary) ? payload.summary : {},
        attackSurface: isRecord(payload.attack_surface) ? payload.attack_surface : {},
        alerts: asArray(payload.recent_alerts),
        assets: asArray(payload.assets),
        vulnerabilities: asArray(payload.vulnerabilities),
        cases: asArray(payload.cases),
        topology,
        topologyNodes: asArray(topology.nodes),
        topologyEdges: asArray(topology.edges),
        decisionPackets: asArray(payload.decision_center),
        watchlist: asArray(payload.watchlist),
        responses: asArray(payload.responses),
        integrations: asArray(payload.integrations),
        telemetry: isRecord(payload.telemetry) ? payload.telemetry : {},
        backendStatus: isRecord(payload.backend_status) ? payload.backend_status : {},
      });
    } catch (error) {
      setState((current) => ({
        ...current,
        loading: false,
        errors: [error instanceof Error ? error.message : "Command-center backend unavailable"],
        backendStatus: { status: "unavailable" },
        lastUpdated: new Date().toISOString(),
      }));
    }
  }

  useEffect(() => {
    load();
    const timer = window.setInterval(load, 60000);
    return () => window.clearInterval(timer);
  }, []);

  return (
    <div className="gcc-shell">
      <style>{COMMAND_CENTER_CSS}</style>

      <div className="gcc-topbar">
        <div>
          <h1>Guardian Command Center</h1>
          <p>Real-time SOC command dashboard using live alerts, assets, topology, decisions, watchlist and response telemetry.</p>
        </div>

        <div className="gcc-status-row">
          <span className={`gcc-chip ${state.errors.length ? "gcc-chip-warn" : "gcc-chip-live"}`}>
            <i />
            {state.errors.length ? "Partial telemetry" : "Telemetry live"}
          </span>
          <span className="gcc-chip">
            <i />
            Last refresh: {formatTime(state.lastUpdated)}
          </span>
          <button className="gcc-refresh" onClick={load} disabled={state.loading}>
            {state.loading ? "Refreshing..." : "Refresh live data"}
          </button>
        </div>
      </div>

      {state.loading && (
        <div className="gcc-loading-grid" aria-label="Loading command center data">
          {Array.from({ length: 8 }).map((_, index) => <span key={index} />)}
        </div>
      )}

      <div className="gcc-kpi-grid">
        <KpiCard label="Active alerts" value={state.summary.recent_alerts ?? state.alerts.length} hint="normalized backend feed" />
        <KpiCard label="Critical/high" value={state.summary.critical_high_alerts ?? 0} hint="severity-derived backend count" />
        <KpiCard label="Monitored assets" value={state.summary.monitored_assets ?? state.telemetry.assets ?? 0} hint="asset inventory" />
        <KpiCard label="Disconnected" value={state.summary.disconnected_assets ?? 0} hint="backend asset status" />
        <KpiCard label="Open cases" value={state.summary.open_cases ?? state.cases.length} hint="incident/case records" />
        <KpiCard label="Vulnerabilities" value={state.summary.vulnerabilities ?? state.telemetry.vulnerabilities ?? 0} hint="asset vulnerability records" />
        <KpiCard label="Critical vulns" value={state.summary.critical_vulnerabilities ?? 0} hint="severity-derived backend count" />
        <KpiCard label="Topology nodes" value={state.summary.topology_nodes ?? state.topologyNodes.length} hint={String(state.topology.mode || "topology")} />
      </div>

      <main className="gcc-layout">
        <div className="gcc-main-stack">
          <GlobalAttackSurface state={state} />

          <div className="gcc-two-col">
            <DecisionCenter state={state} />
            <HighRiskWatchlist state={state} />
          </div>

          <RecentAlerts state={state} />
        </div>

        <aside className="gcc-side-stack">
          <DigitalTwin state={state} />
          <TelemetryFabric state={state} />
        </aside>
      </main>
    </div>
  );
}

const COMMAND_CENTER_CSS = `
.gcc-shell {
  position: relative;
  min-height: 100%;
  padding: 18px;
  color: #eef7ff;
  background:
    radial-gradient(circle at 24% 5%, rgba(37, 99, 235, .24), transparent 30%),
    radial-gradient(circle at 76% 18%, rgba(34, 243, 164, .10), transparent 28%),
    linear-gradient(180deg, #061226, #020713);
  overflow: hidden;
}

.gcc-shell:before {
  content: "";
  position: fixed;
  inset: 0;
  pointer-events: none;
  opacity: .15;
  background-image:
    linear-gradient(rgba(94,231,255,.12) 1px, transparent 1px),
    linear-gradient(90deg, rgba(94,231,255,.10) 1px, transparent 1px);
  background-size: 44px 44px;
  mask-image: radial-gradient(circle at 50% 20%, black 0%, transparent 72%);
}

.gcc-topbar {
  position: relative;
  z-index: 1;
  display: flex;
  justify-content: space-between;
  align-items: flex-start;
  gap: 16px;
  margin-bottom: 14px;
}

.gcc-topbar h1 {
  margin: 0;
  font-size: clamp(26px, 2.3vw, 42px);
  line-height: 1;
  letter-spacing: -.055em;
  font-weight: 950;
}

.gcc-topbar p {
  margin: 7px 0 0;
  color: #9fb3d1;
  font-size: 13px;
}

.gcc-status-row {
  display: flex;
  flex-wrap: wrap;
  justify-content: flex-end;
  gap: 8px;
}

.gcc-chip,
.gcc-refresh {
  display: inline-flex;
  align-items: center;
  gap: 7px;
  border: 1px solid rgba(92,205,255,.18);
  background: rgba(5,14,30,.76);
  color: #9fb3d1;
  border-radius: 999px;
  padding: 7px 11px;
  font-size: 11px;
  font-weight: 850;
  letter-spacing: .02em;
  white-space: nowrap;
}

.gcc-chip i {
  width: 8px;
  height: 8px;
  border-radius: 999px;
  background: currentColor;
  box-shadow: 0 0 16px currentColor;
}

.gcc-chip-live {
  color: #a7f3d0;
  border-color: rgba(34,243,164,.34);
  background: rgba(22,163,74,.12);
}

.gcc-chip-warn {
  color: #fde68a;
  border-color: rgba(250,204,21,.34);
  background: rgba(250,204,21,.10);
}

.gcc-refresh {
  cursor: pointer;
  color: #5ee7ff;
  border-color: rgba(94,231,255,.30);
}

.gcc-refresh:disabled {
  opacity: .65;
  cursor: wait;
}

.gcc-loading-grid {
  position: relative;
  z-index: 1;
  display: grid;
  grid-template-columns: repeat(4, minmax(120px, 1fr));
  gap: 10px;
  margin-bottom: 16px;
}

.gcc-loading-grid span {
  height: 92px;
  border-radius: 17px;
  border: 1px solid rgba(92,205,255,.14);
  background: linear-gradient(90deg, rgba(20,43,82,.45), rgba(94,231,255,.10), rgba(20,43,82,.45));
  background-size: 200% 100%;
  animation: gcc-shimmer 1.4s ease-in-out infinite;
}

@keyframes gcc-shimmer {
  0% { background-position: 200% 0; }
  100% { background-position: -200% 0; }
}

.gcc-kpi-grid {
  position: relative;
  z-index: 1;
  display: grid;
  grid-template-columns: repeat(8, minmax(120px, 1fr));
  gap: 10px;
  margin-bottom: 16px;
}

.gcc-kpi {
  min-height: 92px;
  padding: 13px;
  border: 1px solid rgba(92,205,255,.17);
  border-radius: 17px;
  background: linear-gradient(180deg, rgba(20,43,82,.82), rgba(5,14,30,.82));
  box-shadow: inset 0 1px 0 rgba(255,255,255,.05), 0 14px 42px rgba(0,0,0,.25);
  position: relative;
  overflow: hidden;
}

.gcc-kpi:before {
  content: "";
  position: absolute;
  top: 0;
  left: 10%;
  right: 10%;
  height: 2px;
  background: linear-gradient(90deg, transparent, #5ee7ff, transparent);
  opacity: .55;
}

.gcc-kpi-label {
  font-size: 10px;
  color: #9fb3d1;
  text-transform: uppercase;
  letter-spacing: .09em;
  font-weight: 950;
}

.gcc-kpi-value {
  margin-top: 8px;
  font-size: 27px;
  line-height: 1;
  font-weight: 950;
  letter-spacing: -.045em;
}

.gcc-kpi-hint {
  margin-top: 8px;
  color: #607796;
  font-size: 11px;
}

.gcc-layout {
  position: relative;
  z-index: 1;
  display: grid;
  grid-template-columns: minmax(0, 1.55fr) minmax(360px, .95fr);
  gap: 16px;
}

.gcc-main-stack,
.gcc-side-stack {
  display: grid;
  gap: 16px;
  align-content: start;
}

.gcc-two-col {
  display: grid;
  grid-template-columns: minmax(0, 1.35fr) minmax(310px, .85fr);
  gap: 16px;
}

.gcc-panel {
  position: relative;
  border: 1px solid rgba(92,205,255,.17);
  border-radius: 22px;
  background: linear-gradient(145deg, rgba(13,28,58,.90), rgba(4,11,25,.92));
  box-shadow: inset 0 1px 0 rgba(255,255,255,.05), 0 18px 60px rgba(0,0,0,.34);
  overflow: hidden;
}

.gcc-panel:after {
  content: "";
  position: absolute;
  inset: 0;
  pointer-events: none;
  background:
    linear-gradient(90deg, rgba(255,255,255,.04), transparent 22%, transparent 78%, rgba(255,255,255,.025)),
    radial-gradient(circle at 80% 0%, rgba(94,231,255,.10), transparent 36%);
}

.gcc-panel-header {
  position: relative;
  z-index: 1;
  padding: 17px 18px 11px;
  display: flex;
  justify-content: space-between;
  gap: 12px;
}

.gcc-eyebrow {
  color: #5ee7ff;
  text-transform: uppercase;
  letter-spacing: .16em;
  font-size: 10px;
  font-weight: 950;
}

.gcc-panel h2 {
  margin: 4px 0 0;
  font-size: 18px;
  letter-spacing: -.035em;
  font-weight: 950;
}

.gcc-panel p {
  margin: 4px 0 0;
  color: #9fb3d1;
  font-size: 12px;
}

.gcc-attack-panel {
  min-height: 430px;
}

.gcc-globe-stage {
  position: relative;
  z-index: 1;
  min-height: 345px;
  margin: 0 18px 18px;
  border-radius: 18px;
  overflow: hidden;
  border: 1px solid rgba(92,205,255,.08);
  background:
    radial-gradient(circle at 50% 50%, rgba(23,97,179,.28), transparent 34%),
    radial-gradient(circle at 50% 50%, rgba(94,231,255,.08), transparent 49%),
    linear-gradient(180deg, rgba(8,25,54,.38), rgba(2,8,20,.30));
}

.gcc-globe {
  position: absolute;
  width: min(56vw, 520px);
  height: min(56vw, 520px);
  max-width: 88%;
  max-height: 94%;
  left: 50%;
  top: 50%;
  transform: translate(-50%, -50%);
  border-radius: 50%;
  opacity: .72;
  background:
    repeating-linear-gradient(0deg, transparent 0 23px, rgba(94,231,255,.10) 24px),
    repeating-linear-gradient(60deg, transparent 0 28px, rgba(94,231,255,.08) 29px),
    repeating-linear-gradient(120deg, transparent 0 28px, rgba(94,231,255,.06) 29px),
    radial-gradient(circle at 45% 42%, rgba(11,83,154,.72), rgba(6,28,65,.30) 60%, transparent 68%);
  border: 1px solid rgba(94,231,255,.18);
  box-shadow: inset 0 0 60px rgba(94,231,255,.10), 0 0 80px rgba(59,130,246,.10);
}

.gcc-geo-point {
  position: absolute;
  z-index: 2;
  width: 10px;
  height: 10px;
  border-radius: 999px;
  background: #5ee7ff;
  box-shadow: 0 0 18px #5ee7ff;
  transform: translate(-50%, -50%);
}

.gcc-point-critical {
  background: #fb7185;
  box-shadow: 0 0 18px #fb7185;
}

.gcc-point-high {
  background: #fb923c;
  box-shadow: 0 0 18px #fb923c;
}

.gcc-point-medium {
  background: #facc15;
  box-shadow: 0 0 18px #facc15;
}

.gcc-floating-card {
  position: absolute;
  z-index: 3;
  top: 20px;
  left: 20px;
  width: min(310px, calc(100% - 40px));
  padding: 15px;
  border-radius: 15px;
  background: rgba(2,7,16,.78);
  border: 1px solid rgba(92,205,255,.14);
  backdrop-filter: blur(10px);
}

.gcc-floating-card strong {
  display: block;
  font-size: 13px;
  margin-bottom: 9px;
}

.gcc-floating-card p {
  margin-top: 10px;
  line-height: 1.45;
}

.gcc-mini-chip-row {
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
}

.gcc-mini-chip-row span {
  border-radius: 999px;
  padding: 3px 8px;
  font-size: 10px;
  font-weight: 900;
  color: #5ee7ff;
  border: 1px solid rgba(94,231,255,.18);
  background: rgba(94,231,255,.10);
}

.gcc-mini-chip-row .danger {
  color: #fb7185;
  border-color: rgba(251,113,133,.24);
  background: rgba(251,113,133,.10);
}

.gcc-mini-chip-row .warn {
  color: #facc15;
  border-color: rgba(250,204,21,.24);
  background: rgba(250,204,21,.10);
}

.gcc-mini-chip-row .good {
  color: #22f3a4;
  border-color: rgba(34,243,164,.24);
  background: rgba(34,243,164,.10);
}

.gcc-detection-fallback {
  margin-top: 12px;
  display: grid;
  gap: 8px;
}

.gcc-detection-fallback > div {
  display: flex;
  justify-content: space-between;
  gap: 12px;
  color: #9fb3d1;
  font-size: 12px;
}

.gcc-detection-fallback article {
  display: grid;
  grid-template-columns: auto minmax(0, 1fr);
  gap: 6px 10px;
  align-items: center;
  padding: 9px 10px;
  border: 1px solid rgba(148,163,184,.13);
  border-radius: 13px;
  background: rgba(5,14,30,.64);
}

.gcc-detection-fallback article span:not(.gcc-sev) {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
  color: #eef7ff;
  font-weight: 800;
}

.gcc-detection-fallback article small {
  grid-column: 2;
  color: #607796;
}

.gcc-entity-strip {
  margin-top: 12px;
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.gcc-entity-strip span {
  border: 1px solid rgba(94,231,255,.16);
  border-radius: 999px;
  padding: 6px 9px;
  color: #9fb3d1;
  background: rgba(5,14,30,.62);
  font-size: 11px;
}

.gcc-topology-panel {
  min-height: 430px;
}

.gcc-topology-canvas {
  position: relative;
  z-index: 1;
  min-height: 360px;
  margin: 0 18px 18px;
  border-radius: 18px;
  overflow: hidden;
  border: 1px solid rgba(92,205,255,.08);
  background:
    radial-gradient(circle at 50% 50%, rgba(59,130,246,.18), transparent 44%),
    linear-gradient(180deg, rgba(10,24,50,.52), rgba(4,10,24,.42));
}

.gcc-topology-canvas svg {
  width: 100%;
  height: 360px;
  display: block;
}

.gcc-node-label {
  fill: #cbd5e1;
  font-size: 10px;
  font-weight: 850;
  pointer-events: none;
}

.gcc-list {
  position: relative;
  z-index: 1;
  display: grid;
  gap: 10px;
  padding: 0 18px 18px;
}

.gcc-decision-card {
  display: grid;
  grid-template-columns: 1fr 74px;
  gap: 12px;
  align-items: center;
  padding: 14px;
  border-radius: 15px;
  border: 1px solid rgba(92,205,255,.12);
  background: rgba(9,22,45,.72);
}

.gcc-decision-card h3 {
  margin: 8px 0 3px;
  font-size: 13px;
  line-height: 1.28;
}

.gcc-decision-card p,
.gcc-decision-card span,
.gcc-decision-card small {
  display: block;
  color: #9fb3d1;
  font-size: 12px;
  margin-top: 3px;
}

.gcc-decision-card small {
  color: #607796;
}

.gcc-sev {
  display: inline-flex;
  border-radius: 999px;
  padding: 2px 8px;
  font-size: 10px;
  font-weight: 950;
  text-transform: uppercase;
  border: 1px solid rgba(148,163,184,.24);
  color: #cbd5e1;
  background: rgba(148,163,184,.08);
}

.gcc-sev-critical {
  color: #fecdd3;
  border-color: rgba(251,113,133,.38);
  background: rgba(251,113,133,.12);
}

.gcc-sev-high {
  color: #fed7aa;
  border-color: rgba(251,146,60,.38);
  background: rgba(251,146,60,.12);
}

.gcc-sev-medium {
  color: #fef3c7;
  border-color: rgba(250,204,21,.38);
  background: rgba(250,204,21,.10);
}

.gcc-sev-low {
  color: #bfdbfe;
  border-color: rgba(59,130,246,.32);
  background: rgba(59,130,246,.10);
}

.gcc-ring {
  width: 58px;
  height: 58px;
  border-radius: 50%;
  display: grid;
  place-items: center;
  margin-left: auto;
  font-size: 13px;
  font-weight: 950;
  border: 1px solid rgba(94,231,255,.18);
  background:
    radial-gradient(circle at 50% 50%, rgba(2,7,16,.96) 0 47%, transparent 49%),
    conic-gradient(#5ee7ff var(--pct, 0%), rgba(38,58,94,.62) 0);
}

.gcc-watch-card {
  display: grid;
  grid-template-columns: 1fr 62px;
  gap: 12px;
  align-items: center;
  padding: 14px;
  border-radius: 15px;
  border: 1px solid rgba(92,205,255,.12);
  background: rgba(9,22,45,.72);
}

.gcc-watch-card strong {
  display: block;
  font-size: 13px;
  font-weight: 950;
}

.gcc-watch-card span {
  display: block;
  margin-top: 4px;
  color: #9fb3d1;
  font-size: 12px;
}

.gcc-watch-card b {
  text-align: right;
  color: #fb7185;
  font-size: 22px;
  font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
}

.gcc-telemetry-grid {
  position: relative;
  z-index: 1;
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 10px;
  padding: 0 18px 18px;
}

.gcc-warning-row {
  position: relative;
  z-index: 1;
  display: flex;
  flex-wrap: wrap;
  gap: 6px;
  padding: 0 18px 18px;
}

.gcc-warning-row span {
  color: #fde68a;
  border: 1px solid rgba(250,204,21,.24);
  background: rgba(250,204,21,.08);
  border-radius: 999px;
  padding: 5px 9px;
  font-size: 11px;
}

.gcc-empty {
  position: relative;
  z-index: 1;
  margin: 0 18px 18px;
  padding: 28px 18px;
  text-align: center;
  border: 1px dashed rgba(148,163,184,.25);
  border-radius: 18px;
  background: rgba(2,7,16,.30);
  color: #9fb3d1;
}

.gcc-empty strong {
  display: block;
  color: #eef7ff;
  margin-bottom: 6px;
}

.gcc-empty span {
  display: block;
  line-height: 1.45;
}

.gcc-table-wrap {
  position: relative;
  z-index: 1;
  padding: 0 18px 18px;
  overflow-x: auto;
}

.gcc-table {
  width: 100%;
  border-collapse: collapse;
  font-size: 12px;
}

.gcc-table th,
.gcc-table td {
  padding: 10px 8px;
  border-bottom: 1px solid rgba(92,205,255,.10);
  text-align: left;
  vertical-align: top;
}

.gcc-table th {
  color: #9fb3d1;
  text-transform: uppercase;
  letter-spacing: .08em;
  font-size: 10px;
}

@media (max-width: 1480px) {
  .gcc-kpi-grid {
    grid-template-columns: repeat(4, minmax(130px, 1fr));
  }

  .gcc-layout {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 900px) {
  .gcc-topbar {
    display: block;
  }

  .gcc-status-row {
    justify-content: flex-start;
    margin-top: 12px;
  }

  .gcc-kpi-grid,
  .gcc-two-col,
  .gcc-telemetry-grid {
    grid-template-columns: 1fr;
  }
}
`;

export default CommandDashboard;
