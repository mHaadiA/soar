#!/usr/bin/env bash
set -euo pipefail

cd /home/sajjad/cybersoc-platform

TS="$(date +%F-%H%M%S)"
OUT_DIR="reports/wazuh-custom-rules"
BACKUP_DIR="backups/wazuh-custom-rules-$TS"
mkdir -p "$OUT_DIR" "$BACKUP_DIR"

LOG="$OUT_DIR/install-cybersoc-vendor-decoders-rules-$TS.log"
LATEST="$OUT_DIR/install-cybersoc-vendor-decoders-rules-latest.log"

exec > >(tee -a "$LOG") 2>&1

MANAGER_CONTAINER="cybersoc-wazuh-manager-1"

DECODER_FILE="/var/ossec/etc/decoders/0999-cybersoc-vendors_decoders.xml"
RULE_FILE="/var/ossec/etc/rules/0999-cybersoc-vendors_rules.xml"

echo "============================================================"
echo "Install CyberSOC vendor decoders/rules for Wazuh"
echo "============================================================"

echo
echo "=== 1. Check Wazuh Manager ==="
docker ps -a --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}' | grep -Ei 'wazuh|manager|indexer|dashboard' || true

if ! docker ps --format '{{.Names}}' | grep -qx "$MANAGER_CONTAINER"; then
  echo "ERROR: Wazuh Manager container is not running: $MANAGER_CONTAINER"
  exit 1
fi

echo
echo "=== 2. Backup existing custom files ==="

docker exec "$MANAGER_CONTAINER" sh -lc "test -f '$DECODER_FILE'" \
  && docker cp "$MANAGER_CONTAINER:$DECODER_FILE" "$BACKUP_DIR/0999-cybersoc-vendors_decoders.xml.before" \
  || true

docker exec "$MANAGER_CONTAINER" sh -lc "test -f '$RULE_FILE'" \
  && docker cp "$MANAGER_CONTAINER:$RULE_FILE" "$BACKUP_DIR/0999-cybersoc-vendors_rules.xml.before" \
  || true

docker cp "$MANAGER_CONTAINER:/var/ossec/etc/decoders" "$BACKUP_DIR/decoders.before" 2>/dev/null || true
docker cp "$MANAGER_CONTAINER:/var/ossec/etc/rules" "$BACKUP_DIR/rules.before" 2>/dev/null || true

echo "Backup directory: $BACKUP_DIR"

echo
echo "=== 3. Write CyberSOC decoders ==="

docker exec -i -u 0 "$MANAGER_CONTAINER" sh -lc "cat > '$DECODER_FILE'" <<'DECODERS'
<!--
  CyberSOC custom vendor decoders
  Scope:
    - Sangfor HCI / Cloud / EDR / NDR
    - Fortinet FortiGate / FortiWeb / Firewall / WAF
    - PAM / privileged access logs
    - Huawei SDN / iMaster / CloudEngine
    - Generic CEF / LEEF / key=value security logs

  Notes:
    - These are baseline catch/parse decoders.
    - Exact vendor field extraction should be tuned using real raw logs.
    - Do not use fake data.
-->

<!-- Generic CEF decoder -->
<decoder name="cybersoc_cef">
  <prematch type="pcre2">CEF:\d+\|</prematch>
  <regex type="pcre2">CEF:\d+\|([^|]+)\|([^|]+)\|([^|]+)\|([^|]+)\|([^|]+)\|([^|]+)\|(.+)</regex>
  <order>vendor,product,version,signature_id,msg,severity,cef_ext</order>
</decoder>

<!-- Generic LEEF decoder -->
<decoder name="cybersoc_leef">
  <prematch type="pcre2">LEEF:\d+\.\d+\|</prematch>
  <regex type="pcre2">LEEF:\d+\.\d+\|([^|]+)\|([^|]+)\|([^|]+)\|([^|]+)\|(.+)</regex>
  <order>vendor,product,version,signature_id,leef_ext</order>
</decoder>

<!-- Generic security key=value decoder -->
<decoder name="cybersoc_security_kv">
  <prematch type="pcre2">(?i)(srcip=|dstip=|src=|dst=|sourceAddress=|destinationAddress=|action=|event=|severity=|level=)</prematch>
</decoder>

<decoder name="cybersoc_security_kv_srcdst_action">
  <parent>cybersoc_security_kv</parent>
  <regex type="pcre2">(?i)(?:srcip|src|sourceAddress)="?([^"\s]+)"?.*(?:dstip|dst|destinationAddress)="?([^"\s]+)"?.*action="?([^"\s]+)"?</regex>
  <order>srcip,dstip,action</order>
</decoder>

<!-- Sangfor HCI / Cloud / EDR / NDR -->
<decoder name="cybersoc_sangfor">
  <prematch type="pcre2">(?i)(sangfor|SANGFOR|HCI|EDR|NDR|Cyber Command|aCloud|SCP|Sangfor Cloud)</prematch>
</decoder>

<decoder name="cybersoc_sangfor_kv">
  <parent>cybersoc_sangfor</parent>
  <regex type="pcre2">(?i)(?:srcip|src|source|source_ip)="?([^"\s]+)"?.*(?:dstip|dst|destination|destination_ip)="?([^"\s]+)"?.*(?:action|act|result)="?([^"\s]+)"?</regex>
  <order>srcip,dstip,action</order>
</decoder>

<decoder name="cybersoc_sangfor_user">
  <parent>cybersoc_sangfor</parent>
  <regex type="pcre2">(?i)(?:user|username|account)="?([^"\s]+)"?.*(?:event|event_name|threat|message|msg)="?([^"\n]+)"?</regex>
  <order>user,msg</order>
</decoder>

<!-- Fortinet FortiGate / FortiWeb / Firewall / WAF -->
<decoder name="cybersoc_fortinet">
  <prematch type="pcre2">(?i)(fortinet|fortigate|fortiweb|FortiGate|FortiWeb|devid=|devname=|logid=|type=traffic|type=utm|subtype=waf)</prematch>
</decoder>

<decoder name="cybersoc_fortinet_kv">
  <parent>cybersoc_fortinet</parent>
  <regex type="pcre2">(?i)srcip="?([^"\s]+)"?.*dstip="?([^"\s]+)"?.*action="?([^"\s]+)"?</regex>
  <order>srcip,dstip,action</order>
</decoder>

<decoder name="cybersoc_fortinet_rule">
  <parent>cybersoc_fortinet</parent>
  <regex type="pcre2">(?i)(?:type)="?([^"\s]+)"?.*(?:subtype)="?([^"\s]+)"?.*(?:level)="?([^"\s]+)"?.*(?:msg|logdesc)="?([^"\n]+)"?</regex>
  <order>type,subtype,severity,msg</order>
</decoder>

<!-- PAM / privileged access management -->
<decoder name="cybersoc_pam">
  <prematch type="pcre2">(?i)(PAM|privileged access|privilege|vault|session recording|checkout|checkin|sudo|su:|pam_unix|CyberArk|BeyondTrust|Delinea|Thycotic)</prematch>
</decoder>

<decoder name="cybersoc_pam_user">
  <parent>cybersoc_pam</parent>
  <regex type="pcre2">(?i)(?:user|username|account|srcuser|dstuser)="?([^"\s]+)"?.*(?:action|event|result)="?([^"\s]+)"?</regex>
  <order>user,action</order>
</decoder>

<!-- Huawei SDN / iMaster / CloudEngine -->
<decoder name="cybersoc_huawei_sdn">
  <prematch type="pcre2">(?i)(huawei|HUAWEI|iMaster|eSight|CloudEngine|SDN|controller|fabric|VXLAN|EVPN|NetEngine|CE\d+)</prematch>
</decoder>

<decoder name="cybersoc_huawei_sdn_kv">
  <parent>cybersoc_huawei_sdn</parent>
  <regex type="pcre2">(?i)(?:srcip|src|source)="?([^"\s]+)"?.*(?:dstip|dst|destination)="?([^"\s]+)"?.*(?:event|alarm|action|result)="?([^"\s]+)"?</regex>
  <order>srcip,dstip,action</order>
</decoder>
DECODERS

echo
echo "=== 4. Write CyberSOC rules ==="

docker exec -i -u 0 "$MANAGER_CONTAINER" sh -lc "cat > '$RULE_FILE'" <<'RULES'
<!--
  CyberSOC custom vendor rules
  Rule ID range: 129000-129199
  These rules intentionally use real logs only. They do not create synthetic alerts.
-->

<group name="cybersoc,custom_vendor,syslog,">

  <!-- Generic CEF / LEEF / key-value security logs -->
  <rule id="129000" level="3">
    <decoded_as>cybersoc_cef</decoded_as>
    <description>CyberSOC generic CEF security event</description>
    <group>cybersoc,cef,security_event,</group>
  </rule>

  <rule id="129001" level="3">
    <decoded_as>cybersoc_leef</decoded_as>
    <description>CyberSOC generic LEEF security event</description>
    <group>cybersoc,leef,security_event,</group>
  </rule>

  <rule id="129002" level="3">
    <decoded_as>cybersoc_security_kv</decoded_as>
    <description>CyberSOC generic key-value security syslog event</description>
    <group>cybersoc,key_value,security_event,</group>
  </rule>

  <!-- Sangfor baseline rules -->
  <rule id="129010" level="4">
    <regex type="pcre2">(?i)(sangfor|HCI|EDR|NDR|aCloud|Sangfor Cloud|Cyber Command)</regex>
    <description>Sangfor security/platform event detected</description>
    <group>cybersoc,sangfor,hci,cloud,edr,ndr,</group>
  </rule>

  <rule id="129011" level="8">
    <if_sid>129010</if_sid>
    <regex type="pcre2">(?i)(malware|virus|trojan|ransom|ransomware|exploit|intrusion|attack|webshell|backdoor|botnet|c2|command and control)</regex>
    <description>Sangfor high-risk threat event</description>
    <group>cybersoc,sangfor,threat,high,</group>
  </rule>

  <rule id="129012" level="10">
    <if_sid>129010</if_sid>
    <regex type="pcre2">(?i)(critical|emergency|severe|blocked|quarantined|isolate|contain|compromised|data leak|exfiltration)</regex>
    <description>Sangfor critical or blocked threat event</description>
    <group>cybersoc,sangfor,critical,incident_candidate,</group>
  </rule>

  <rule id="129013" level="6">
    <if_sid>129010</if_sid>
    <regex type="pcre2">(?i)(login failed|failed login|authentication failed|invalid password|unauthorized|bruteforce|brute force)</regex>
    <description>Sangfor authentication/security failure</description>
    <group>cybersoc,sangfor,authentication_failed,</group>
  </rule>

  <!-- Fortinet / FortiGate / FortiWeb baseline rules -->
  <rule id="129020" level="4">
    <regex type="pcre2">(?i)(fortinet|fortigate|fortiweb|devname=|devid=|logid=)</regex>
    <description>Fortinet firewall/WAF event detected</description>
    <group>cybersoc,fortinet,firewall,waf,</group>
  </rule>

  <rule id="129021" level="7">
    <if_sid>129020</if_sid>
    <regex type="pcre2">(?i)(action="?deny|action="?blocked|action="?block|action="?drop|action="?reset|policy violation|violation)</regex>
    <description>Fortinet denied/blocked security event</description>
    <group>cybersoc,fortinet,blocked,firewall,</group>
  </rule>

  <rule id="129022" level="9">
    <if_sid>129020</if_sid>
    <regex type="pcre2">(?i)(subtype="?waf|type="?utm|web attack|sql injection|xss|cross site|path traversal|rfi|lfi|command injection|waf attack)</regex>
    <description>Fortinet WAF/web attack event</description>
    <group>cybersoc,fortinet,waf,web_attack,</group>
  </rule>

  <rule id="129023" level="8">
    <if_sid>129020</if_sid>
    <regex type="pcre2">(?i)(ips|intrusion|attack|exploit|botnet|malware|virus|trojan|ransomware|c2|command-control)</regex>
    <description>Fortinet IPS/malware/threat event</description>
    <group>cybersoc,fortinet,ips,malware,threat,</group>
  </rule>

  <rule id="129024" level="6">
    <if_sid>129020</if_sid>
    <regex type="pcre2">(?i)(admin login failed|login failed|authentication failed|invalid password|ssl vpn.*fail|vpn.*failed)</regex>
    <description>Fortinet authentication/VPN failure</description>
    <group>cybersoc,fortinet,authentication_failed,vpn,</group>
  </rule>

  <!-- PAM baseline rules -->
  <rule id="129030" level="4">
    <regex type="pcre2">(?i)(PAM|privileged access|privilege|vault|session recording|checkout|checkin|CyberArk|BeyondTrust|Delinea|Thycotic|pam_unix|sudo|su:)</regex>
    <description>PAM / privileged access event detected</description>
    <group>cybersoc,pam,privileged_access,</group>
  </rule>

  <rule id="129031" level="7">
    <if_sid>129030</if_sid>
    <regex type="pcre2">(?i)(failed|failure|denied|unauthorized|invalid|locked|expired|wrong password|authentication failure)</regex>
    <description>PAM privileged access failure</description>
    <group>cybersoc,pam,authentication_failed,</group>
  </rule>

  <rule id="129032" level="8">
    <if_sid>129030</if_sid>
    <regex type="pcre2">(?i)(admin|root|domain admin|privileged|elevated|sudo|su|checkout|password revealed|credential checked out|session started)</regex>
    <description>PAM privileged account activity</description>
    <group>cybersoc,pam,privileged_activity,</group>
  </rule>

  <rule id="129033" level="10">
    <if_sid>129030</if_sid>
    <regex type="pcre2">(?i)(policy violation|unauthorized elevation|break glass|emergency access|suspicious session|session terminated by policy)</regex>
    <description>PAM high-risk privileged access event</description>
    <group>cybersoc,pam,high_risk,incident_candidate,</group>
  </rule>

  <!-- Huawei SDN baseline rules -->
  <rule id="129040" level="4">
    <regex type="pcre2">(?i)(huawei|HUAWEI|iMaster|eSight|CloudEngine|SDN|controller|fabric|VXLAN|EVPN|NetEngine|CE[0-9]+)</regex>
    <description>Huawei SDN/network event detected</description>
    <group>cybersoc,huawei,sdn,network,</group>
  </rule>

  <rule id="129041" level="7">
    <if_sid>129040</if_sid>
    <regex type="pcre2">(?i)(link down|interface down|tunnel down|bgp down|ospf down|controller disconnected|fabric fault|vxlan fault|evpn fault|alarm)</regex>
    <description>Huawei SDN/network availability alarm</description>
    <group>cybersoc,huawei,sdn,availability,</group>
  </rule>

  <rule id="129042" level="8">
    <if_sid>129040</if_sid>
    <regex type="pcre2">(?i)(unauthorized|login failed|authentication failed|invalid password|configuration changed|config changed|privilege|admin login)</regex>
    <description>Huawei SDN administrative/security event</description>
    <group>cybersoc,huawei,sdn,admin_security,</group>
  </rule>

  <rule id="129043" level="10">
    <if_sid>129040</if_sid>
    <regex type="pcre2">(?i)(critical|major|emergency|attack|ddos|loop detected|storm|broadcast storm|controller failure|fabric failure)</regex>
    <description>Huawei SDN critical network/security event</description>
    <group>cybersoc,huawei,sdn,critical,incident_candidate,</group>
  </rule>

</group>
RULES

echo
echo "=== 5. Set ownership/permissions ==="

docker exec -u 0 "$MANAGER_CONTAINER" sh -lc "
chown root:wazuh '$DECODER_FILE' '$RULE_FILE' 2>/dev/null || true
chmod 640 '$DECODER_FILE' '$RULE_FILE' 2>/dev/null || true
ls -lah '$DECODER_FILE' '$RULE_FILE'
"

echo
echo "=== 6. Validate Wazuh configuration ==="

set +e
VALIDATION_OUTPUT="$(
docker exec "$MANAGER_CONTAINER" sh -lc '
if [ -x /var/ossec/bin/wazuh-analysisd ]; then
  /var/ossec/bin/wazuh-analysisd -t 2>&1
else
  echo "wazuh-analysisd not found"
  exit 1
fi
' 2>&1
)"
VALIDATION_RC=$?
set -e

echo "$VALIDATION_OUTPUT" | tee "$BACKUP_DIR/validation-output.txt"

if [ "$VALIDATION_RC" -ne 0 ]; then
  echo
  echo "ERROR: Wazuh validation failed. Restoring previous custom files if available."

  if [ -f "$BACKUP_DIR/0999-cybersoc-vendors_decoders.xml.before" ]; then
    docker cp "$BACKUP_DIR/0999-cybersoc-vendors_decoders.xml.before" "$MANAGER_CONTAINER:$DECODER_FILE"
  else
    docker exec -u 0 "$MANAGER_CONTAINER" sh -lc "rm -f '$DECODER_FILE'"
  fi

  if [ -f "$BACKUP_DIR/0999-cybersoc-vendors_rules.xml.before" ]; then
    docker cp "$BACKUP_DIR/0999-cybersoc-vendors_rules.xml.before" "$MANAGER_CONTAINER:$RULE_FILE"
  else
    docker exec -u 0 "$MANAGER_CONTAINER" sh -lc "rm -f '$RULE_FILE'"
  fi

  echo "Restored. Check: $BACKUP_DIR/validation-output.txt"
  exit 1
fi

echo "PASS: Wazuh configuration validation succeeded."

echo
echo "=== 7. Restart Wazuh Manager services ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
/var/ossec/bin/wazuh-control restart
sleep 45

echo "--- Wazuh status ---"
/var/ossec/bin/wazuh-control status 2>/dev/null || true

echo
echo "--- recent custom rule/decoder errors ---"
grep -Ei "0999-cybersoc|cybersoc|decoder|rule|error|invalid|fatal|critical" /var/ossec/logs/ossec.log 2>/dev/null | tail -120 || true
'

echo
echo "=== 8. Run sample logtest checks ==="

docker exec "$MANAGER_CONTAINER" sh -lc '
if [ ! -x /var/ossec/bin/wazuh-logtest ]; then
  echo "wazuh-logtest not found; skipping sample test."
  exit 0
fi

cat > /tmp/cybersoc-sample-logs.txt <<SAMPLES
Jun 03 12:00:01 sangfor-hci Sangfor HCI alarm severity=critical srcip=10.1.1.10 dstip=10.1.1.20 action=blocked event=malware detected
Jun 03 12:00:02 sangfor-edr SANGFOR EDR threat malware ransomware srcip=10.1.2.10 dstip=10.1.2.20 action=quarantined
date=2026-06-03 time=12:00:03 devname=FGT-FW devid=FGVM logid=0000000013 type=traffic subtype=forward level=warning srcip=10.10.10.10 dstip=8.8.8.8 action=deny service=HTTPS msg="Denied by policy"
date=2026-06-03 time=12:00:04 devname=FortiWeb devid=FVVM type=utm subtype=waf level=alert srcip=1.2.3.4 dstip=10.50.35.10 action=blocked msg="SQL injection detected"
Jun 03 12:00:05 pam01 PAM privileged access user=admin action=checkout result=success session started
Jun 03 12:00:06 pam01 pam_unix(sshd:auth): authentication failure user=root rhost=10.1.5.5
Jun 03 12:00:07 huawei-sdn HUAWEI iMaster SDN controller alarm=critical event="controller disconnected" srcip=10.2.1.1 dstip=10.2.1.2
CEF:0|Sangfor|NDR|1.0|1001|Intrusion detected|8|src=10.1.1.1 dst=10.1.1.2 act=blocked
LEEF:2.0|Huawei|SDN|1.0|2001|src=10.2.2.2 dst=10.2.2.3 sev=7 msg=interface down
SAMPLES

echo "Sample logs written to /tmp/cybersoc-sample-logs.txt"
echo "Manual test command:"
echo "/var/ossec/bin/wazuh-logtest"
echo
echo "Paste individual sample lines into wazuh-logtest if needed."
' || true

echo
echo "=== 9. Final verification commands ==="

cat <<VERIFY
Run these after sending real syslog logs:

1. Check Wazuh services:
   docker exec $MANAGER_CONTAINER sh -lc '/var/ossec/bin/wazuh-control status'

2. Check custom rules installed:
   docker exec $MANAGER_CONTAINER sh -lc 'ls -lah $DECODER_FILE $RULE_FILE'

3. Check archives and alerts:
   docker exec $MANAGER_CONTAINER sh -lc '
     tail -n 50 /var/ossec/logs/archives/archives.log 2>/dev/null || true
     tail -n 50 /var/ossec/logs/alerts/alerts.log 2>/dev/null || true
   '

4. Test decoder/rule manually:
   docker exec -it $MANAGER_CONTAINER /var/ossec/bin/wazuh-logtest

5. Refresh dashboards:
   Wazuh:   http://10.50.35.186:5601/
   CyberSOC: http://10.50.35.186:8088/
VERIFY

cp "$LOG" "$LATEST"

echo
echo "============================================================"
echo "Completed."
echo
echo "Installed:"
echo "  $DECODER_FILE"
echo "  $RULE_FILE"
echo
echo "Rule ID range:"
echo "  129000-129199"
echo
echo "Important:"
echo "  These are baseline vendor rules."
echo "  For production accuracy, collect 5-10 raw syslog samples per product"
echo "  and tune field extraction and severity mapping."
echo
echo "Log: $LATEST"
echo "Backup: $BACKUP_DIR"
echo "============================================================"
