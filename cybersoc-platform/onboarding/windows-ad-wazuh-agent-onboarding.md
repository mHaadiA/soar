# Windows / Active Directory Wazuh Agent Onboarding

## Target

CyberSOC / Wazuh Manager IP: `10.50.35.186`

## Required network access

- Agent to manager: TCP/1514
- Enrollment: TCP/1515

## Priority log sources

Collect these from Domain Controllers and Windows servers:

- Security Event Log
- System Event Log
- Application Event Log
- PowerShell Operational Log
- Sysmon Log
- Account logon events
- Account management events
- Kerberos authentication events
- Group membership changes
- Privileged account changes
- GPO changes
- Service installation events
- Process creation events

## Windows installation flow

1. Download the Wazuh agent MSI.
2. Install it using elevated PowerShell or CMD.
3. Set manager IP to `10.50.35.186`.
4. Start the Wazuh agent service.
5. Confirm the agent appears in Wazuh Manager.
6. Generate test events:
   - Failed login
   - Successful login
   - PowerShell command
   - Local group membership change

## Recommended AD audit policy

Enable these via Group Policy:

- Audit Credential Validation
- Audit Kerberos Authentication Service
- Audit Kerberos Service Ticket Operations
- Audit User Account Management
- Audit Security Group Management
- Audit Logon
- Audit Logoff
- Audit Special Logon
- Audit Policy Change
- Audit Directory Service Access
- Audit Directory Service Changes
- Audit Process Creation
- PowerShell Script Block Logging

## CyberSOC server validation

```bash
docker ps | grep wazuh-manager
docker logs --tail=100 cybersoc-wazuh-manager-1
sudo tcpdump -ni any port 1514 or port 1515
```

