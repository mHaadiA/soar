#!/usr/bin/env bash
set -euo pipefail

TARGET="src/components/Modules/soc/CommandDashboard.tsx"

if [ ! -f "$TARGET" ]; then
  echo "[ERROR] $TARGET not found. Run this from the cybersoc-platform repo root."
  exit 1
fi

STAMP="$(date +%Y%m%d_%H%M%S)"
cp "$TARGET" "$TARGET.bak_$STAMP"
echo "[OK] Backup created: $TARGET.bak_$STAMP"

cat > "$TARGET" <<'TSX'
import React, { useEffect, useMemo, useState } from "react";

type AnyRecord = Record<string, any>;

type ApiState = {
  loading: boolean;
  lastUpdated: string | null;
  errors: string[];
  alerts: AnyRecord[];
  assets: AnyRecord[];
  vulnerabilities: AnyRecord[];
  cases: AnyRecord[];
  topologyNodes: AnyRecord[];
  topologyEdges: AnyRecord[];
  decisionPackets: AnyRecord[];
  watchlist: AnyRecord[];
  responses: AnyRecord[];
  integrations: AnyRecord[];
};

const INITIAL_STATE: ApiState = {
  loading: true,
  lastUpdated: null,
  errors: [],
  alerts: [],
  assets: [],
  vulnerabilities: [],
  cases: [],
  topologyNodes: [],
  topologyEdges: [],
  decisionPackets: [],
  watchlist: [],
  responses: [],
  integrations: [],
};

const API_GROUPS = {
  alerts: ["/api/v1/unified/alerts?limit=250", "/api/alerts", "/api/events/recent"],
  assets: ["/api/v1/unified/assets?limit=500", "/api/assets"],
  vulnerabilities: [
    "/api/v1/unified/vulnerabilities?limit=250",
    "/api/vulnerabilities?limit=250",
    "/api/vulns",
  ],
  cases: ["/api/cases/prioritized", "/api/cases"],
  topology: ["/api/topology"],
  decisions: ["/api/v1/unified/decision-packets?limit=50"],
  watchlist: ["/api/v1/unified/watchlist", "/api/assets/top-risk"],
  responses: ["/api/v1/unified/responses?limit=50", "/api/response"],
  integrations: ["/api/integrations/status", "/api/integrations"],
};

function asArray(value: any): AnyRecord[] {
  if (Array.isArray(value)) return value;
  if (!value || typeof value !== "object") return [];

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
    if (Array.isArray(value[key])) return value[key];
  }

  if (value.data && typeof value.data === "object") return asArray(value.data);
  if (value.payload && typeof value.payload === "object") return asArray(value.payload);

  return [];
}

function unwrap(value: any): any {
  if (!value) return value;
  if (value.data && value.data.data) return value.data.data;
  if (value.data) return value.data;
  return value;
}

async function fetchJson(path: string): Promise<any> {
  const response = await fetch(path, {
    credentials: "include",
    headers: { Accept: "application/json" },
  });

  const text = await response.text();
  const body = text ? JSON.parse(text) : {};

  if (!response.ok) {
    throw new Error(`${response.status} ${path}`);
  }

  return unwrap(body);
}

async function fetchMany(paths: string[]): Promise<{ rows: AnyRecord[]; errors: string[]; raw: any[] }> {
  const settled = await Promise.allSettled(paths.map((path) => fetchJson(path)));
  const rows: AnyRecord[] = [];
  const errors: string[] = [];
  const raw: any[] = [];

  settled.forEach((result, index) => {
    if (result.status === "fulfilled") {
      raw.push(result.value);
      rows.push(...asArray(result.value));
    } else {
      errors.push(`${paths[index]} unavailable`);
    }
  });

  return { rows: uniqueRows(rows), errors, raw };
}

function uniqueRows(rows: AnyRecord[]): AnyRecord[] {
  const seen = new Set<string>();
  const out: AnyRecord[] = [];

  rows.forEach((row, index) => {
    const key = String(
      row.id ||
        row.alert_id ||
        row.event_id ||
        row.case_id ||
        row.asset_id ||
        row.hostname ||
        row.ip ||
        row.name ||
        row.title ||
        row.timestamp ||
        index
    );

    if (!seen.has(key)) {
      seen.add(key);
      out.push(row);
    }
  });

  return out;
}

function severityOf(row: AnyRecord): "critical" | "high" | "medium" | "low" | "info" {
  const text = String(row.severity || row.level || row.priority || row.status || "").toLowerCase();
  const numeric = Number(row.rule_level || row.rule?.level || row.level || row.score || 0);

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
      row.rule?.description ||
      row.alert ||
      fallback
  );
}

function entityOf(row: AnyRecord): string {
  return String(
    row.hostname ||
      row.agent_name ||
      row.agent?.name ||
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

function countBySeverity(rows: AnyRecord[], severity: string): number {
  return rows.filter((row) => severityOf(row) === severity).length;
}

function geoPoint(row: AnyRecord): { lat: number; lon: number } | null {
  const candidates = [
    row.geo,
    row.src_geo,
    row.source_geo,
    row.destination_geo,
    row.source?.geo,
    row.destination?.geo,
    row.src?.geo,
    row.dst?.geo,
  ].filter(Boolean);

  for (const geo of candidates) {
    const lat = Number(geo.lat ?? geo.latitude ?? geo.location?.lat);
    const lon = Number(geo.lon ?? geo.lng ?? geo.longitude ?? geo.location?.lon ?? geo.location?.lng);

    if (
      Number.isFinite(lat) &&
      Number.isFinite(lon) &&
      lat >= -90 &&
      lat <= 90 &&
      lon >= -180 &&
      lon <= 180 &&
      (lat !== 0 || lon !== 0)
    ) {
      return { lat, lon };
    }
  }

  return null;
}

function deriveWatchlist(state: ApiState): AnyRecord[] {
  if (state.watchlist.length) {
    return state.watchlist
      .map((row) => ({
        name: row.name || row.hostname || row.entity || row.ip || row.user || "entity",
        meta: row.owner || row.team || row.type || row.category || row.reason || "Backend watchlist",
        score: riskScore(row),
        reason: row.reason || row.summary || "Returned by backend watchlist API",
      }))
      .sort((a, b) => b.score - a.score)
      .slice(0, 7);
  }

  const alertMap = new Map<string, { name: string; count: number; critical: number; high: number }>();

  state.alerts.forEach((alert) => {
    const key = entityOf(alert);
    if (!key || key === "unknown entity") return;

    const current = alertMap.get(key) || { name: key, count: 0, critical: 0, high: 0 };
    current.count += 1;

    if (severityOf(alert) === "critical") current.critical += 1;
    if (severityOf(alert) === "high") current.high += 1;

    alertMap.set(key, current);
  });

  const fromAlerts = Array.from(alertMap.values()).map((item) => ({
    name: item.name,
    meta: `${item.count} alerts, ${item.critical} critical, ${item.high} high`,
    score: Math.min(100, item.critical * 25 + item.high * 15 + item.count * 2),
    reason: "Derived from real alert concentration",
  }));

  const fromAssets = state.assets
    .filter((asset) => riskScore(asset) > 0)
    .map((asset) => ({
      name: asset.hostname || asset.name || asset.ip || "asset",
      meta: [asset.ip, asset.owner || asset.team || asset.group || asset.type].filter(Boolean).join(" / ") || "Asset risk",
      score: riskScore(asset),
      reason: "Derived from real asset risk fields",
    }));

  return [...fromAlerts, ...fromAssets]
    .sort((a, b) => b.score - a.score)
    .slice(0, 7);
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

function KpiCard({ label, value, hint }: { label: string; value: React.ReactNode; hint: string }) {
  return (
    <div className="gcc-kpi">
      <div className="gcc-kpi-label">{label}</div>
      <div className="gcc-kpi-value">{value}</div>
      <div className="gcc-kpi-hint">{hint}</div>
    </div>
  );
}

function GlobalAttackSurface({ state }: { state: ApiState }) {
  const geoRows = state.alerts
    .map((alert) => ({ alert, geo: geoPoint(alert), severity: severityOf(alert) }))
    .filter((item) => item.geo)
    .slice(0, 80);

  return (
    <section className="gcc-panel gcc-attack-panel">
      <div className="gcc-panel-header">
        <div>
          <div className="gcc-eyebrow">Global Attack Surface</div>
          <h2>Live Threat Activity</h2>
          <p>
            {geoRows.length
              ? `${geoRows.length} geo-enriched alert locations rendered from live telemetry.`
              : "Live alert telemetry is available, but geospatial rendering is not configured."}
          </p>
        </div>
        <span className={`gcc-chip ${state.alerts.length ? "gcc-chip-live" : "gcc-chip-warn"}`}>
          <i />
          {state.alerts.length} recent alerts
        </span>
      </div>

      <div className="gcc-globe-stage">
        <div className="gcc-globe" />

        {geoRows.map((item, index) => {
          const geo = item.geo!;
          const left = ((geo.lon + 180) / 360) * 100;
          const top = ((90 - geo.lat) / 180) * 100;

          return (
            <span
              key={`${titleOf(item.alert)}-${index}`}
              className={`gcc-geo-point gcc-point-${item.severity}`}
              style={{ left: `${left}%`, top: `${top}%` }}
              title={titleOf(item.alert)}
            />
          );
        })}

        <div className="gcc-floating-card">
          <strong>Operational telemetry</strong>
          <div className="gcc-mini-chip-row">
            <span>{state.alerts.length} alerts</span>
            <span className="danger">{countBySeverity(state.alerts, "critical")} critical</span>
            <span className="warn">{countBySeverity(state.alerts, "high")} high</span>
            <span className="good">{state.assets.length} assets</span>
          </div>
          <p>No attack arcs are drawn unless real geospatial source and destination fields exist.</p>
        </div>
      </div>
    </section>
  );
}

function DigitalTwin({ state }: { state: ApiState }) {
  const nodes = state.topologyNodes.slice(0, 60);
  const edges = state.topologyEdges.slice(0, 120);

  if (!nodes.length) {
    return (
      <section className="gcc-panel gcc-topology-panel">
        <div className="gcc-panel-header">
          <div>
            <div className="gcc-eyebrow">Digital Twin</div>
            <h2>Network Topology</h2>
            <p>Graph-backed topology panel.</p>
          </div>
          <span className="gcc-chip gcc-chip-warn">
            <i />
            No graph
          </span>
        </div>
        <EmptyState title="No topology graph returned" detail="Run asset discovery or topology sync to populate real nodes and edges." />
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
          <p>Real nodes and relationships from the backend topology API.</p>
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
  const rows = state.decisionPackets.length
    ? state.decisionPackets.slice(0, 7).map((packet) => ({
        source: "decision-packets",
        title: titleOf(packet, "Decision packet"),
        entity: entityOf(packet),
        severity: severityOf(packet),
        confidence: Number(packet.confidence || packet.ai_confidence || packet.score || 0),
        detail: packet.recommendation || packet.next_step || packet.summary || packet.description || "Review decision packet.",
      }))
    : state.alerts
        .filter((alert) => ["critical", "high"].includes(severityOf(alert)))
        .slice(0, 7)
        .map((alert) => ({
          source: "alert-triage",
          title: titleOf(alert, "High-priority alert"),
          entity: entityOf(alert),
          severity: severityOf(alert),
          confidence: 0,
          detail: "Real alert telemetry. No AI decision packet was returned by backend.",
        }));

  return (
    <section className="gcc-panel">
      <div className="gcc-panel-header">
        <div>
          <div className="gcc-eyebrow">AI Investigation Engine</div>
          <h2>Autonomous Decision Center</h2>
          <p>Decision packets first; otherwise real high-priority alert triage.</p>
        </div>
        <span className={`gcc-chip ${rows.length ? "gcc-chip-live" : "gcc-chip-warn"}`}>
          <i />
          {rows.length} items
        </span>
      </div>

      <div className="gcc-list">
        {rows.length ? (
          rows.map((item, index) => (
            <article className="gcc-decision-card" key={`${item.title}-${index}`}>
              <div>
                <SeverityBadge severity={item.severity} />
                <h3>{item.title}</h3>
                <p>{item.entity}</p>
                <span>{item.detail}</span>
                <small>Source: {item.source}</small>
              </div>
              <div className="gcc-ring" style={{ ["--pct" as string]: `${Math.max(0, Math.min(100, item.confidence))}%` }}>
                {item.confidence ? `${Math.round(item.confidence)}%` : "LIVE"}
              </div>
            </article>
          ))
        ) : (
          <EmptyState title="No active decision items" detail="No decision packets or critical/high alerts were returned by live APIs." />
        )}
      </div>
    </section>
  );
}

function HighRiskWatchlist({ state }: { state: ApiState }) {
  const rows = deriveWatchlist(state);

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
            <article className="gcc-watch-card" key={`${row.name}-${index}`} title={row.reason}>
              <div>
                <strong>{row.name}</strong>
                <span>{row.meta}</span>
              </div>
              <b>{row.score}</b>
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

    const [
      alerts,
      assets,
      vulnerabilities,
      cases,
      topology,
      decisions,
      watchlist,
      responses,
      integrations,
    ] = await Promise.all([
      fetchMany(API_GROUPS.alerts),
      fetchMany(API_GROUPS.assets),
      fetchMany(API_GROUPS.vulnerabilities),
      fetchMany(API_GROUPS.cases),
      fetchMany(API_GROUPS.topology),
      fetchMany(API_GROUPS.decisions),
      fetchMany(API_GROUPS.watchlist),
      fetchMany(API_GROUPS.responses),
      fetchMany(API_GROUPS.integrations),
    ]);

    const topologyRaw = topology.raw.find((item) => item && typeof item === "object") || {};
    const topologyNodes = uniqueRows([...asArray(topologyRaw.nodes), ...asArray(topologyRaw.items)]);
    const topologyEdges = uniqueRows([...asArray(topologyRaw.edges), ...asArray(topologyRaw.links), ...asArray(topologyRaw.relationships)]);

    setState({
      loading: false,
      lastUpdated: new Date().toISOString(),
      errors: [
        ...alerts.errors,
        ...assets.errors,
        ...vulnerabilities.errors,
        ...cases.errors,
        ...topology.errors,
        ...decisions.errors,
        ...watchlist.errors,
        ...responses.errors,
        ...integrations.errors,
      ],
      alerts: alerts.rows,
      assets: assets.rows,
      vulnerabilities: vulnerabilities.rows,
      cases: cases.rows,
      topologyNodes,
      topologyEdges,
      decisionPackets: decisions.rows,
      watchlist: watchlist.rows,
      responses: responses.rows,
      integrations: integrations.rows,
    });
  }

  useEffect(() => {
    load();
    const timer = window.setInterval(load, 60000);
    return () => window.clearInterval(timer);
  }, []);

  const disconnectedAssets = useMemo(
    () =>
      state.assets.filter((asset) => {
        const status = String(asset.status || asset.agent_status || asset.health || "").toLowerCase();
        return status.includes("disconnect") || status.includes("offline");
      }).length,
    [state.assets]
  );

  const criticalVulnerabilities = useMemo(
    () => state.vulnerabilities.filter((vuln) => severityOf(vuln) === "critical").length,
    [state.vulnerabilities]
  );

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

      <nav className="gcc-nav-strip" aria-label="SOC modules">
        {["Guardian", "Dashboard", "Alerts", "Assets", "Cases", "Response", "Topology", "GRC", "CERT", "Integrations", "Copilot", "Help", "Settings"].map(
          (item) => (
            <span key={item} className={item === "Dashboard" ? "active" : ""}>
              {item}
            </span>
          )
        )}
      </nav>

      <div className="gcc-kpi-grid">
        <KpiCard label="Active alerts" value={state.alerts.length} hint="live SIEM/backend feed" />
        <KpiCard label="Critical alerts" value={countBySeverity(state.alerts, "critical")} hint="severity-derived" />
        <KpiCard label="Monitored assets" value={state.assets.length} hint="asset/agent APIs" />
        <KpiCard label="Disconnected" value={disconnectedAssets} hint="only if backend reports status" />
        <KpiCard label="Open cases" value={state.cases.length} hint="case management APIs" />
        <KpiCard label="Vulnerabilities" value={state.vulnerabilities.length} hint="vulnerability APIs" />
        <KpiCard label="Critical vulns" value={criticalVulnerabilities} hint="severity-derived" />
        <KpiCard label="Topology nodes" value={state.topologyNodes.length} hint="topology API" />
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

.gcc-nav-strip {
  position: relative;
  z-index: 1;
  display: flex;
  gap: 10px;
  overflow-x: auto;
  padding: 2px 0 14px;
}

.gcc-nav-strip span {
  padding: 10px 18px;
  border-radius: 999px;
  background: rgba(10,20,40,.78);
  border: 1px solid rgba(148,163,184,.16);
  color: #dbeafe;
  font-size: 13px;
  font-weight: 900;
  white-space: nowrap;
}

.gcc-nav-strip span.active {
  background: linear-gradient(180deg, rgba(14,165,233,.24), rgba(8,47,73,.46));
  border-color: rgba(94,231,255,.40);
  box-shadow: 0 0 28px rgba(94,231,255,.16);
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
TSX

echo "[OK] Replaced $TARGET"
echo
echo "Now run:"
echo "  npm run build"
echo
echo "Then restart your frontend/backend containers or service."
