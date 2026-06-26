#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

FRONTEND_CONTAINER="cybersoc-platform-frontend-1"

mkdir -p ui-bridge ui-published reports/ui-wiring

echo "============================================================"
echo "CyberSOC Complete Frontend UI Wiring"
echo "============================================================"

echo
echo "=== 1. Create UI scorecard publisher ==="

cat > publish-ui-scorecards.sh <<'PUBLISH'
#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

mkdir -p ui-published

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "Publishing CyberSOC UI scorecards..."

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL' >/tmp/cybersoc-ui-functions.out
create or replace function cybersoc_ui_view_one(p_view text)
returns jsonb
language plpgsql
as $$
declare
  result jsonb;
begin
  if to_regclass('public.' || p_view) is null then
    return jsonb_build_object('_missing', true, 'view', p_view);
  end if;

  execute format(
    'select coalesce(to_jsonb(t), ''{}''::jsonb) from (select * from %I limit 1) t',
    p_view
  )
  into result;

  return coalesce(result, '{}'::jsonb);

exception when others then
  return jsonb_build_object('_error', SQLERRM, 'view', p_view);
end;
$$;

create or replace function cybersoc_ui_view_rows(p_view text, p_limit integer default 20)
returns jsonb
language plpgsql
as $$
declare
  result jsonb;
begin
  if to_regclass('public.' || p_view) is null then
    return jsonb_build_array(jsonb_build_object('_missing', true, 'view', p_view));
  end if;

  execute format(
    'select coalesce(jsonb_agg(to_jsonb(t)), ''[]''::jsonb) from (select * from %I limit %s) t',
    p_view,
    greatest(1, least(coalesce(p_limit, 20), 200))
  )
  into result;

  return coalesce(result, '[]'::jsonb);

exception when others then
  return jsonb_build_array(jsonb_build_object('_error', SQLERRM, 'view', p_view));
end;
$$;
SQL

$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -t -A' <<'SQL' > ui-published/scorecards.json
select jsonb_pretty(
  jsonb_build_object(
    'generated_at', now(),
    'product', 'CyberSOC',
    'ui_bundle', 'day20_day29_complete_wiring',
    'frontend_message', 'CyberSOC Day 20-29 operational, governance, compliance, DR, and performance components are published for UI consumption.',
    'grafana_base_url', 'http://' || coalesce(inet_server_addr()::text, '10.50.35.186') || ':3002',
    'sections', jsonb_build_array(

      jsonb_build_object(
        'id', 'day20',
        'order', 20,
        'title', 'Day 20 Go-Live Handover and SOC Operations',
        'module', 'Go-Live Operations',
        'grafana_uid', 'cybersoc-go-live-handover',
        'score_view', 'vw_day20_go_live_score',
        'score', cybersoc_ui_view_one('vw_day20_go_live_score'),
        'rows_view', 'vw_daily_operations_summary',
        'rows', cybersoc_ui_view_rows('vw_daily_operations_summary', 20)
      ),

      jsonb_build_object(
        'id', 'day21',
        'order', 21,
        'title', 'Day 21 Steady-State SOC Operations',
        'module', 'SOC Operations',
        'grafana_uid', 'cybersoc-day21-steady-state',
        'score_view', 'vw_day21_steady_state_score',
        'score', cybersoc_ui_view_one('vw_day21_steady_state_score'),
        'rows_view', 'vw_sla_monitoring_queue',
        'rows', cybersoc_ui_view_rows('vw_sla_monitoring_queue', 20)
      ),

      jsonb_build_object(
        'id', 'phase22',
        'order', 22,
        'title', 'Phase 22 Governance, Audit Evidence, and Signoffs',
        'module', 'Governance',
        'grafana_uid', 'cybersoc-phase22-governance',
        'score_view', 'vw_phase22_governance_score',
        'score', cybersoc_ui_view_one('vw_phase22_governance_score'),
        'rows_view', 'vw_management_signoff_queue',
        'rows', cybersoc_ui_view_rows('vw_management_signoff_queue', 20)
      ),

      jsonb_build_object(
        'id', 'day23',
        'order', 23,
        'title', 'Day 23 Source Expansion and Endpoint Rollout',
        'module', 'Rollout',
        'grafana_uid', 'cybersoc-day23-source-expansion-rollout',
        'score_view', 'vw_day23_rollout_score',
        'score', cybersoc_ui_view_one('vw_day23_rollout_score'),
        'rows_view', 'vw_rollout_wave_status',
        'rows', cybersoc_ui_view_rows('vw_rollout_wave_status', 20)
      ),

      jsonb_build_object(
        'id', 'day24',
        'order', 24,
        'title', 'Day 24 Detection Engineering QA and MITRE Coverage',
        'module', 'Detection QA',
        'grafana_uid', 'cybersoc-day24-detection-engineering-qa',
        'score_view', 'vw_day24_detection_qa_score',
        'score', cybersoc_ui_view_one('vw_day24_detection_qa_score'),
        'rows_view', 'vw_detection_qa_latest_results',
        'rows', cybersoc_ui_view_rows('vw_detection_qa_latest_results', 20)
      ),

      jsonb_build_object(
        'id', 'day25',
        'order', 25,
        'title', 'Day 25 Data Quality and Parser Hardening',
        'module', 'Data Quality',
        'grafana_uid', 'cybersoc-day25-data-quality',
        'score_view', 'vw_day25_data_quality_score',
        'score', cybersoc_ui_view_one('vw_day25_data_quality_score'),
        'rows_view', 'vw_data_quality_by_source',
        'rows', cybersoc_ui_view_rows('vw_data_quality_by_source', 30)
      ),

      jsonb_build_object(
        'id', 'day26',
        'order', 26,
        'title', 'Day 26 Compliance Evidence and Regulator Reporting',
        'module', 'Compliance',
        'grafana_uid', 'cybersoc-day26-compliance',
        'score_view', 'vw_day26_compliance_score',
        'score', cybersoc_ui_view_one('vw_day26_compliance_score'),
        'rows_view', 'vw_compliance_gap_queue',
        'rows', cybersoc_ui_view_rows('vw_compliance_gap_queue', 30)
      ),

      jsonb_build_object(
        'id', 'day27',
        'order', 27,
        'title', 'Day 27 Executive Management Pack and SLA Scorecards',
        'module', 'Executive Pack',
        'grafana_uid', 'cybersoc-day27-exec-pack',
        'score_view', 'vw_day27_executive_pack_score',
        'score', cybersoc_ui_view_one('vw_day27_executive_pack_score'),
        'rows_view', 'vw_management_decision_queue',
        'rows', cybersoc_ui_view_rows('vw_management_decision_queue', 30)
      ),

      jsonb_build_object(
        'id', 'day28',
        'order', 28,
        'title', 'Day 28 Backup Restore Drill and DR Resilience',
        'module', 'DR Resilience',
        'grafana_uid', 'cybersoc-day28-dr',
        'score_view', 'vw_day28_dr_resilience_score',
        'score', cybersoc_ui_view_one('vw_day28_dr_resilience_score'),
        'rows_view', 'vw_dr_action_queue',
        'rows', cybersoc_ui_view_rows('vw_dr_action_queue', 30)
      ),

      jsonb_build_object(
        'id', 'day29',
        'order', 29,
        'title', 'Day 29 Performance, Retention, and Capacity',
        'module', 'Performance',
        'grafana_uid', 'cybersoc-day29-performance',
        'score_view', 'vw_day29_performance_score',
        'score', cybersoc_ui_view_one('vw_day29_performance_score'),
        'rows_view', 'vw_performance_action_queue',
        'rows', cybersoc_ui_view_rows('vw_performance_action_queue', 30)
      ),

      jsonb_build_object(
        'id', 'alert_tuning',
        'order', 30,
        'title', 'Alert Tuning and Operational Acceptance',
        'module', 'Alert Tuning',
        'grafana_uid', 'cybersoc-alert-tuning',
        'score_view', 'soc_alert_tuning_candidates',
        'score', jsonb_build_object(
          'candidate_rows', jsonb_array_length(cybersoc_ui_view_rows('soc_alert_tuning_candidates', 200))
        ),
        'rows_view', 'soc_alert_tuning_candidates',
        'rows', cybersoc_ui_view_rows('soc_alert_tuning_candidates', 30)
      )
    )
  )
);
SQL

python3 -m json.tool ui-published/scorecards.json >/tmp/cybersoc-ui-scorecards-valid.json
mv /tmp/cybersoc-ui-scorecards-valid.json ui-published/scorecards.json

echo "Published: ui-published/scorecards.json"
ls -lh ui-published/scorecards.json
PUBLISH

chmod +x publish-ui-scorecards.sh

echo
echo "=== 2. Create CyberSOC Management Center page ==="

cat > ui-bridge/management-index.html <<'HTML'
<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <title>CyberSOC Management Center</title>
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <style>
    :root {
      --bg: #050817;
      --panel: #0e1325;
      --panel2: #101a2f;
      --border: rgba(123, 164, 255, .18);
      --text: #eef5ff;
      --muted: #9aa8c7;
      --cyan: #2fe7ff;
      --green: #38d996;
      --amber: #ffd166;
      --red: #ff647c;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: Inter, Segoe UI, Arial, sans-serif;
      background: radial-gradient(circle at top right, rgba(0, 194, 255, .12), transparent 34%), var(--bg);
      color: var(--text);
    }
    .shell { max-width: 1440px; margin: 0 auto; padding: 28px; }
    .hero {
      border: 1px solid var(--border);
      background: linear-gradient(135deg, rgba(14, 19, 37, .96), rgba(4, 22, 45, .96));
      border-radius: 24px;
      padding: 28px;
      box-shadow: 0 28px 90px rgba(0,0,0,.35);
    }
    .eyebrow { color: var(--cyan); letter-spacing: .32em; font-size: 11px; text-transform: uppercase; }
    h1 { margin: 12px 0 8px; font-size: 34px; }
    .muted { color: var(--muted); }
    .actions { display: flex; gap: 12px; flex-wrap: wrap; margin-top: 20px; }
    .btn {
      border: 1px solid var(--border);
      background: #11182d;
      color: var(--text);
      padding: 11px 14px;
      border-radius: 12px;
      text-decoration: none;
      font-size: 14px;
    }
    .btn.primary { background: linear-gradient(135deg, #13bfe8, #2fe7ff); color: #00101a; font-weight: 700; }
    .grid { display: grid; grid-template-columns: repeat(12, minmax(0, 1fr)); gap: 16px; margin-top: 18px; }
    .card {
      grid-column: span 4;
      border: 1px solid var(--border);
      background: rgba(14, 19, 37, .92);
      border-radius: 18px;
      padding: 18px;
      min-height: 160px;
    }
    .wide { grid-column: span 12; }
    .card h2 { margin: 0 0 8px; font-size: 18px; }
    .tag {
      display: inline-block;
      border: 1px solid rgba(47,231,255,.25);
      color: var(--cyan);
      padding: 4px 8px;
      border-radius: 999px;
      font-size: 11px;
      margin-bottom: 10px;
    }
    .metrics { display: grid; grid-template-columns: repeat(2, minmax(0,1fr)); gap: 8px; margin-top: 12px; }
    .metric { background: rgba(255,255,255,.035); border: 1px solid rgba(255,255,255,.07); border-radius: 12px; padding: 10px; }
    .metric .name { color: var(--muted); font-size: 11px; text-transform: uppercase; letter-spacing: .08em; }
    .metric .value { margin-top: 5px; font-size: 20px; font-weight: 800; overflow-wrap: anywhere; }
    table { width: 100%; border-collapse: collapse; font-size: 12px; margin-top: 10px; }
    th, td { border-bottom: 1px solid rgba(255,255,255,.08); padding: 8px; text-align: left; vertical-align: top; }
    th { color: var(--cyan); font-weight: 700; background: rgba(47,231,255,.04); }
    td { color: #dbe7ff; max-width: 280px; overflow-wrap: anywhere; }
    .status-ok { color: var(--green); }
    .status-warn { color: var(--amber); }
    .status-bad { color: var(--red); }
    .section-actions { display: flex; gap: 8px; flex-wrap: wrap; margin-top: 12px; }
    .small { font-size: 12px; }
    @media (max-width: 1000px) {
      .card { grid-column: span 12; }
      .metrics { grid-template-columns: 1fr; }
    }
  </style>
</head>
<body>
  <div class="shell">
    <section class="hero">
      <div class="eyebrow">CyberSOC Command Center</div>
      <h1>Management Center</h1>
      <p class="muted">
        Consolidated frontend view for Day 20-29: go-live operations, steady-state SOC, governance,
        rollout, detection QA, data quality, compliance, executive pack, DR resilience, and performance capacity.
      </p>
      <div class="actions">
        <a class="btn primary" href="/">Back to CyberSOC App</a>
        <a class="btn" id="grafanaHome" target="_blank">Open Grafana</a>
        <button class="btn" onclick="location.reload()">Refresh</button>
      </div>
      <p class="muted small" id="generatedAt">Loading...</p>
    </section>

    <div class="grid" id="summaryGrid"></div>
    <div class="grid" id="sectionsGrid"></div>
  </div>

  <script>
    const DATA_URL = "/cybersoc-data/scorecards.json?v=" + Date.now();

    function esc(value) {
      return String(value ?? "")
        .replace(/&/g, "&amp;")
        .replace(/</g, "&lt;")
        .replace(/>/g, "&gt;")
        .replace(/"/g, "&quot;");
    }

    function displayValue(value) {
      if (value === null || value === undefined) return "-";
      if (typeof value === "boolean") return value ? "Yes" : "No";
      if (typeof value === "number") return Number.isInteger(value) ? value : value.toFixed(2);
      if (typeof value === "object") return JSON.stringify(value).slice(0, 180);
      return String(value).slice(0, 180);
    }

    function metricEntries(score) {
      if (!score || typeof score !== "object") return [];
      return Object.entries(score)
        .filter(([k, v]) => !String(k).startsWith("_") && typeof v !== "object")
        .slice(0, 8);
    }

    function statusClass(section) {
      const s = JSON.stringify(section.score || {}).toLowerCase();
      if (s.includes("failed") || s.includes("attention") || s.includes("overdue") || s.includes("breach")) return "status-bad";
      if (s.includes("warning") || s.includes("watch") || s.includes("partial")) return "status-warn";
      return "status-ok";
    }

    function grafanaUrl(base, uid) {
      const host = location.hostname || "10.50.35.186";
      if (!uid) return "http://" + host + ":3002";
      return "http://" + host + ":3002/d/" + encodeURIComponent(uid);
    }

    function renderTable(rows) {
      if (!Array.isArray(rows) || rows.length === 0) {
        return '<p class="muted small">No row data available.</p>';
      }

      const first = rows[0] || {};
      const keys = Object.keys(first).slice(0, 8);

      if (keys.includes("_missing")) {
        return '<p class="status-warn small">Missing view: ' + esc(first.view || "unknown") + '</p>';
      }

      if (keys.includes("_error")) {
        return '<p class="status-bad small">View error: ' + esc(first._error || "unknown") + '</p>';
      }

      const head = keys.map(k => "<th>" + esc(k) + "</th>").join("");
      const body = rows.slice(0, 8).map(row => {
        return "<tr>" + keys.map(k => "<td>" + esc(displayValue(row[k])) + "</td>").join("") + "</tr>";
      }).join("");

      return "<table><thead><tr>" + head + "</tr></thead><tbody>" + body + "</tbody></table>";
    }

    function renderSection(section, data) {
      const metrics = metricEntries(section.score);
      const metricHtml = metrics.length
        ? '<div class="metrics">' + metrics.map(([k, v]) => `
            <div class="metric">
              <div class="name">${esc(k)}</div>
              <div class="value">${esc(displayValue(v))}</div>
            </div>
          `).join("") + '</div>'
        : '<p class="muted small">No scorecard values available.</p>';

      return `
        <article class="card wide" id="${esc(section.id)}">
          <span class="tag">${esc(section.module || section.id)}</span>
          <h2>${esc(section.title)}</h2>
          <p class="muted small">
            Score view: ${esc(section.score_view || "-")} | Detail view: ${esc(section.rows_view || "-")}
          </p>
          ${metricHtml}
          <div class="section-actions">
            <a class="btn small" target="_blank" href="${grafanaUrl(data.grafana_base_url, section.grafana_uid)}">Open Grafana Dashboard</a>
            <a class="btn small" href="#top" onclick="window.scrollTo({top:0,behavior:'smooth'});return false;">Top</a>
          </div>
          ${renderTable(section.rows)}
        </article>
      `;
    }

    async function init() {
      const res = await fetch(DATA_URL, { cache: "no-store" });
      const data = await res.json();

      document.getElementById("generatedAt").textContent =
        "Generated: " + (data.generated_at || "unknown");

      document.getElementById("grafanaHome").href =
        "http://" + (location.hostname || "10.50.35.186") + ":3002";

      const sections = (data.sections || []).sort((a, b) => (a.order || 0) - (b.order || 0));

      const summary = document.getElementById("summaryGrid");
      summary.innerHTML = sections.map(section => {
        const cls = statusClass(section);
        const metrics = metricEntries(section.score);
        const mainMetric = metrics[0] ? displayValue(metrics[0][1]) : "Open";
        const mainName = metrics[0] ? metrics[0][0] : section.module;
        return `
          <article class="card">
            <span class="tag">${esc(section.module)}</span>
            <h2>${esc(section.title.replace("CyberSOC ", ""))}</h2>
            <div class="metric">
              <div class="name">${esc(mainName)}</div>
              <div class="value ${cls}">${esc(mainMetric)}</div>
            </div>
            <div class="section-actions">
              <a class="btn small" href="#${esc(section.id)}">Details</a>
              <a class="btn small" target="_blank" href="${grafanaUrl(data.grafana_base_url, section.grafana_uid)}">Grafana</a>
            </div>
          </article>
        `;
      }).join("");

      document.getElementById("sectionsGrid").innerHTML =
        sections.map(section => renderSection(section, data)).join("");
    }

    init().catch(err => {
      document.getElementById("generatedAt").innerHTML =
        '<span class="status-bad">Failed to load UI scorecards: ' + esc(err.message) + '</span>';
    });
  </script>
</body>
</html>
HTML

echo
echo "=== 3. Create frontend bridge script for existing CyberSOC UI ==="

cat > ui-bridge/cybersoc-command-bridge.js <<'JS'
(function () {
  "use strict";

  const DATA_URL = "/cybersoc-data/scorecards.json";
  const CENTER_URL = "/cybersoc-management/";
  const BRIDGE_ID = "cybersoc-ui-bridge-v1";

  if (window[BRIDGE_ID]) return;
  window[BRIDGE_ID] = true;

  function css() {
    if (document.getElementById("cybersoc-ui-bridge-style")) return;
    const style = document.createElement("style");
    style.id = "cybersoc-ui-bridge-style";
    style.textContent = `
      #cybersoc-management-fab {
        position: fixed;
        right: 22px;
        bottom: 22px;
        z-index: 99999;
        border: 1px solid rgba(47,231,255,.35);
        background: linear-gradient(135deg,#10bde8,#2fe7ff);
        color: #00111a;
        font-family: Inter, Segoe UI, Arial, sans-serif;
        font-weight: 800;
        border-radius: 999px;
        padding: 12px 16px;
        box-shadow: 0 16px 60px rgba(0,0,0,.45);
        cursor: pointer;
      }
      #cybersoc-management-status-strip {
        position: fixed;
        right: 22px;
        bottom: 76px;
        z-index: 99998;
        width: 360px;
        max-width: calc(100vw - 44px);
        border: 1px solid rgba(123,164,255,.18);
        background: rgba(9,14,30,.96);
        color: #eaf3ff;
        border-radius: 18px;
        padding: 12px;
        box-shadow: 0 16px 60px rgba(0,0,0,.42);
        font-family: Inter, Segoe UI, Arial, sans-serif;
      }
      #cybersoc-management-status-strip .title {
        color: #2fe7ff;
        font-size: 11px;
        letter-spacing: .18em;
        text-transform: uppercase;
        margin-bottom: 8px;
      }
      #cybersoc-management-status-strip .row {
        display: flex;
        justify-content: space-between;
        gap: 8px;
        border-top: 1px solid rgba(255,255,255,.07);
        padding: 7px 0;
        font-size: 12px;
      }
      #cybersoc-management-status-strip .name {
        color: #9aa8c7;
      }
      #cybersoc-management-status-strip .value {
        color: #eef5ff;
        font-weight: 800;
      }
      #cybersoc-management-status-strip .links {
        display: flex;
        gap: 8px;
        margin-top: 8px;
      }
      #cybersoc-management-status-strip a {
        color: #2fe7ff;
        text-decoration: none;
        font-size: 12px;
      }
      .cybersoc-sidebar-management-link {
        margin: 8px 10px;
        padding: 11px 14px;
        border-radius: 13px;
        border: 1px solid rgba(47,231,255,.25);
        background: rgba(47,231,255,.08);
        color: #eef5ff;
        font-family: Inter, Segoe UI, Arial, sans-serif;
        font-size: 13px;
        font-weight: 800;
        cursor: pointer;
      }
    `;
    document.head.appendChild(style);
  }

  function metricValue(score) {
    if (!score || typeof score !== "object") return "-";
    const entries = Object.entries(score).filter(([k, v]) => !k.startsWith("_") && typeof v !== "object");
    if (!entries.length) return "-";
    const v = entries[0][1];
    if (typeof v === "boolean") return v ? "Yes" : "No";
    if (typeof v === "number") return Number.isInteger(v) ? String(v) : v.toFixed(2);
    return String(v).slice(0, 18);
  }

  async function loadData() {
    const res = await fetch(DATA_URL + "?v=" + Date.now(), { cache: "no-store" });
    return await res.json();
  }

  function injectFab() {
    if (document.getElementById("cybersoc-management-fab")) return;

    const btn = document.createElement("button");
    btn.id = "cybersoc-management-fab";
    btn.textContent = "Management Center";
    btn.onclick = function () {
      window.location.href = CENTER_URL;
    };
    document.body.appendChild(btn);
  }

  function injectSidebarLink() {
    if (document.querySelector(".cybersoc-sidebar-management-link")) return;

    const candidates = Array.from(document.querySelectorAll("aside, nav, div"))
      .filter(el => {
        const text = (el.textContent || "");
        const rect = el.getBoundingClientRect();
        return text.includes("Command Center") &&
               text.includes("Reports") &&
               rect.width > 120 &&
               rect.width < 320 &&
               rect.height > 400;
      })
      .sort((a, b) => a.getBoundingClientRect().width - b.getBoundingClientRect().width);

    const nav = candidates[0];
    if (!nav) return;

    const link = document.createElement("div");
    link.className = "cybersoc-sidebar-management-link";
    link.textContent = "Management Center";
    link.onclick = function () {
      window.location.href = CENTER_URL;
    };

    const settings = Array.from(nav.querySelectorAll("*"))
      .find(el => (el.textContent || "").trim() === "Settings");

    if (settings && settings.parentElement) {
      settings.parentElement.parentElement.insertBefore(link, settings.parentElement);
    } else {
      nav.appendChild(link);
    }
  }

  function injectStatusStrip(data) {
    if (document.getElementById("cybersoc-management-status-strip")) return;

    const sections = (data.sections || []).filter(s =>
      ["day25", "day26", "day27", "day28", "day29"].includes(s.id)
    );

    const strip = document.createElement("div");
    strip.id = "cybersoc-management-status-strip";

    strip.innerHTML = `
      <div class="title">Governance and Readiness</div>
      ${sections.map(s => `
        <div class="row">
          <span class="name">${s.module || s.id}</span>
          <span class="value">${metricValue(s.score)}</span>
        </div>
      `).join("")}
      <div class="links">
        <a href="${CENTER_URL}">Open Management Center</a>
        <a href="http://${location.hostname}:3002" target="_blank">Grafana</a>
      </div>
    `;

    document.body.appendChild(strip);
  }

  async function run() {
    css();
    injectFab();
    injectSidebarLink();

    try {
      const data = await loadData();
      injectStatusStrip(data);
    } catch (e) {
      console.warn("CyberSOC UI bridge data load failed", e);
    }
  }

  run();
  setInterval(run, 5000);
})();
JS

echo
echo "=== 4. Create frontend bridge apply script ==="

cat > apply-frontend-ui-bridge.sh <<'APPLY'
#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

FRONTEND_CONTAINER="cybersoc-platform-frontend-1"

echo "Applying CyberSOC frontend UI bridge..."

if ! docker ps --format '{{.Names}}' | grep -qx "$FRONTEND_CONTAINER"; then
  echo "ERROR: frontend container is not running: $FRONTEND_CONTAINER"
  exit 1
fi

docker exec "$FRONTEND_CONTAINER" sh -lc '
mkdir -p /usr/share/nginx/html/cybersoc-management
mkdir -p /usr/share/nginx/html/cybersoc-ui
mkdir -p /usr/share/nginx/html/cybersoc-data
'

docker cp ui-bridge/management-index.html "$FRONTEND_CONTAINER":/usr/share/nginx/html/cybersoc-management/index.html
docker cp ui-bridge/cybersoc-command-bridge.js "$FRONTEND_CONTAINER":/usr/share/nginx/html/cybersoc-ui/cybersoc-command-bridge.js
docker cp ui-published/scorecards.json "$FRONTEND_CONTAINER":/usr/share/nginx/html/cybersoc-data/scorecards.json

docker exec "$FRONTEND_CONTAINER" sh -lc '
if [ -f /usr/share/nginx/html/index.html ]; then
  if ! grep -q "cybersoc-command-bridge.js" /usr/share/nginx/html/index.html; then
    cp /usr/share/nginx/html/index.html /usr/share/nginx/html/index.html.before-ui-bridge
    sed -i "s#</body>#<script src=\"/cybersoc-ui/cybersoc-command-bridge.js?v=day20day29\"></script></body>#" /usr/share/nginx/html/index.html
  fi
else
  echo "WARNING: /usr/share/nginx/html/index.html not found"
fi
'

echo "Frontend UI bridge applied."
APPLY

chmod +x apply-frontend-ui-bridge.sh

echo
echo "=== 5. Create complete UI verification script ==="

cat > verify-complete-ui-wiring.sh <<'VERIFY'
#!/usr/bin/env bash
set -e

cd /home/sajjad/cybersoc-platform

FRONTEND_CONTAINER="cybersoc-platform-frontend-1"

COMPOSE="docker compose \
  -f docker-compose.production.yml \
  -f docker-compose.fix.yml \
  -f docker-compose.grafana.yml \
  -f docker-compose.frontend.yml \
  -f docker-compose.performance.yml \
  -f docker-compose.api-shim.yml \
  -f docker-compose.api-shim-network.yml"

echo "============================================================"
echo "CyberSOC Complete UI Wiring Verification"
echo "============================================================"

MISSING=0

echo
echo "=== 1. Frontend static route checks ==="

for url in \
  https://127.0.0.1/cybersoc-management/ \
  https://127.0.0.1/cybersoc-data/scorecards.json \
  https://127.0.0.1/cybersoc-ui/cybersoc-command-bridge.js
do
  echo "--- $url ---"
  CODE=$(curl -k -s -o /tmp/cybersoc-ui-check.out -w "%{http_code}" "$url" || true)
  SIZE=$(wc -c < /tmp/cybersoc-ui-check.out 2>/dev/null || echo 0)
  echo "HTTP $CODE | bytes $SIZE"
  if [ "$CODE" != "200" ]; then
    MISSING=$((MISSING + 1))
  fi
done

echo
echo "=== 2. Confirm bridge injected into main app index ==="
if docker exec "$FRONTEND_CONTAINER" sh -lc 'grep -q cybersoc-command-bridge.js /usr/share/nginx/html/index.html'; then
  echo "OK: bridge script injected into main frontend index.html"
else
  echo "MISSING: bridge script not injected into main frontend index.html"
  MISSING=$((MISSING + 1))
fi

echo
echo "=== 3. Confirm mounted files inside frontend container ==="
docker exec "$FRONTEND_CONTAINER" sh -lc '
for f in \
  /usr/share/nginx/html/cybersoc-management/index.html \
  /usr/share/nginx/html/cybersoc-ui/cybersoc-command-bridge.js \
  /usr/share/nginx/html/cybersoc-data/scorecards.json
do
  if [ -f "$f" ]; then
    echo "FOUND: $f"
  else
    echo "MISSING: $f"
  fi
done
'

echo
echo "=== 4. Validate scorecard JSON contains all UI sections ==="
python3 - <<'PY'
import json
from pathlib import Path

p = Path("ui-published/scorecards.json")
data = json.loads(p.read_text())
sections = {s.get("id"): s for s in data.get("sections", [])}
required = [
  "day20", "day21", "phase22", "day23", "day24",
  "day25", "day26", "day27", "day28", "day29",
  "alert_tuning"
]
missing = [x for x in required if x not in sections]

print("generated_at:", data.get("generated_at"))
print("section_count:", len(sections))
print("missing_sections:", missing)

for sid in required:
    s = sections.get(sid)
    if not s:
        continue
    score = s.get("score", {})
    rows = s.get("rows", [])
    state = "OK"
    if isinstance(score, dict) and score.get("_missing"):
        state = "MISSING_SCORE_VIEW"
    if isinstance(score, dict) and score.get("_error"):
        state = "SCORE_ERROR"
    if isinstance(rows, list) and rows and isinstance(rows[0], dict) and rows[0].get("_missing"):
        state = state + "_MISSING_ROWS_VIEW"
    print(f"{sid:12s} | {state:28s} | title={s.get('title')}")

if missing:
    raise SystemExit(1)
PY

echo
echo "=== 5. Verify dashboard support views/tables ==="
$COMPOSE exec -T postgres sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB" -P pager=off' <<'SQL'
select table_name
from information_schema.views
where table_schema = 'public'
  and table_name in (
    'vw_day21_steady_state_score',
    'vw_phase22_governance_score',
    'vw_day23_rollout_score',
    'vw_day24_detection_qa_score',
    'vw_day25_data_quality_score',
    'vw_day26_compliance_score',
    'vw_day27_executive_pack_score',
    'vw_day28_dr_resilience_score',
    'vw_day29_performance_score',
    'vw_rollout_wave_status',
    'vw_detection_qa_latest_results',
    'vw_data_quality_by_source',
    'vw_compliance_gap_queue',
    'vw_management_decision_queue',
    'vw_dr_action_queue',
    'vw_performance_action_queue'
  )
order by table_name;
SQL

echo
echo "=== 6. Confirm Grafana dashboards expected by UI ==="
GRAFANA_USER="${GRAFANA_USER:-admin}"
GRAFANA_PASS="${GRAFANA_PASS:-admin}"
GRAFANA_URL="${GRAFANA_URL:-http://127.0.0.1:3002}"

for uid in \
  cybersoc-go-live-handover \
  cybersoc-day21-steady-state \
  cybersoc-phase22-governance \
  cybersoc-day23-source-expansion-rollout \
  cybersoc-day24-detection-engineering-qa \
  cybersoc-day25-data-quality \
  cybersoc-day26-compliance \
  cybersoc-day27-exec-pack \
  cybersoc-day28-dr \
  cybersoc-day29-performance \
  cybersoc-alert-tuning
do
  CODE=$(curl -s -u "$GRAFANA_USER:$GRAFANA_PASS" -o /tmp/grafana-dashboard-check.out -w "%{http_code}" "$GRAFANA_URL/api/dashboards/uid/$uid" || true)
  if [ "$CODE" = "200" ]; then
    echo "FOUND: $uid"
  else
    echo "NOT FOUND: $uid HTTP $CODE"
  fi
done

echo
echo "=== 7. Final short summary ==="
if [ "$MISSING" -eq 0 ]; then
  echo "PASS: Frontend Management Center route, UI bridge, static scorecards, and dashboard links are wired."
else
  echo "ATTENTION: $MISSING frontend wiring item(s) failed. Review sections above."
  exit 1
fi

echo
echo "Open these URLs:"
echo "Main UI: https://10.50.35.186/"
echo "Management Center: https://10.50.35.186/cybersoc-management/"
echo "Grafana: http://10.50.35.186:3002"
VERIFY

chmod +x verify-complete-ui-wiring.sh

echo
echo "=== 6. Publish scorecards and apply frontend bridge ==="

./publish-ui-scorecards.sh
./apply-frontend-ui-bridge.sh

echo
echo "=== 7. Install refresh cron ==="

(
  crontab -l 2>/dev/null | grep -v 'publish-ui-scorecards.sh' | grep -v 'apply-frontend-ui-bridge.sh'
  echo "*/5 * * * * cd /home/sajjad/cybersoc-platform && ./publish-ui-scorecards.sh >> /tmp/cybersoc-ui-scorecards.log 2>&1 && ./apply-frontend-ui-bridge.sh >> /tmp/cybersoc-ui-bridge.log 2>&1"
) | crontab -

echo
echo "=== 8. Run final verification ==="

./verify-complete-ui-wiring.sh

echo
echo "============================================================"
echo "COMPLETE FRONTEND UI WIRING FINISHED"
echo "============================================================"
echo "Main UI should now show:"
echo "- floating Management Center button"
echo "- Governance and Readiness status strip"
echo "- Management Center link in sidebar where DOM allows injection"
echo
echo "Direct Management Center:"
echo "https://10.50.35.186/cybersoc-management/"
echo "============================================================"
