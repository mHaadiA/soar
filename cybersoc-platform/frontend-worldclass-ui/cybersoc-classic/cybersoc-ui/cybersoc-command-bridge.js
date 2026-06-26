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
