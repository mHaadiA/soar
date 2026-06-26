# Agent Deployment Workflow

Generated: 2026-06-19 01:38 UTC

## Current Status

- Assets endpoint returns PostgreSQL assets enriched with Wazuh enrollment state.
- Existing Wazuh manager agent `000` is included as an enrolled endpoint.
- Persisted discovered assets that do not match Wazuh agents are marked `never_enrolled`; they are not assumed healthy.
- Deployment route implemented: `POST /api/assets/:id/deploy-agent`.
- The route supports `mode=generate_command` for Linux, Windows, and macOS.
- `mode=remote_execute` is deliberately blocked unless secure remote execution credentials are configured.

## Request Contract

```json
{
  "mode": "generate_command",
  "os": "linux",
  "agent_group": "default",
  "manager_host": "cybersoc-wazuh-manager-1"
}
```

## Response Contract

The response includes:

- `generated_command`
- `prerequisites`
- `validation_steps`
- `exact_status`
- `warnings`
- `data_sources`

Observed status for command generation: `command_generated_not_executed`. Validation used an unenrolled discovered asset and returned a Linux install command without executing anything remotely.

## Safety Rules

- The backend does not silently install or deploy agents.
- The generated command is copy/paste first.
- Enrollment status must be verified from Wazuh Manager after execution.
- Remote execution requires securely configured SSH/WinRM credentials and must log attempts.

## Validation Command

```bash
curl -skS -i -X POST http://127.0.0.1/api/assets/wazuh-agent-000/deploy-agent \
  -H 'Content-Type: application/json' \
  --data '{"mode":"generate_command","os":"linux","agent_group":"default","manager_host":"cybersoc-wazuh-manager-1"}'
```
