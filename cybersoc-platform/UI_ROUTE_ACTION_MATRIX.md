# UI Route Action Matrix

Source artifact: `audit-artifacts/ui-route-action-matrix.md`

Summary:

- Sidebar modules tested: 41
- Main-content buttons inventoried: 196
- All sidebar routes rendered without the forbidden broken strings:
  - `No KPI object`
  - `ENDPOINT RETURNED NON-KPI PAYLOAD`
  - `Digital Twin API failed with HTTP 200`
  - `Backend workflow not enabled`
  - `Geolocation not configured`
  - `vw_day21_steady_state_soc_metrics`
  - old `8099` references

Button execution note:

The browser harness inventories main-content buttons and skips state-changing actions such as Create Incident, Start Investigation, Deploy, Save, Apply, Contain, Delete, and Reset. The corresponding workflow APIs are validated separately in the API matrix to avoid mutating live SOC records during route coverage.

Full matrix is stored in `audit-artifacts/ui-route-action-matrix.md`.
