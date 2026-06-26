#!/bin/bash
# SIEMSoar Backend Info Collector
# Run: chmod +x siemsoar-info-collector.sh && sudo ./siemsoar-info-collector.sh

OUTPUT_FILE="siemsoar_backend_info_$(date +%Y%m%d_%H%M%S).json"

echo "{
  \"collection_time\": \"$(date -Iseconds)\",
  \"server_info\": {" > $OUTPUT_FILE

# OS Information
echo "    \"os\": \"$(lsb_release -ds 2>/dev/null || cat /etc/os-release 2>/dev/null | grep PRETTY_NAME | cut -d'=' -f2 | tr -d '"')\"," >> $OUTPUT_FILE
echo "    \"kernel\": \"$(uname -r)\"," >> $OUTPUT_FILE
echo "    \"cpu_cores\": $(nproc)," >> $OUTPUT_FILE
echo "    \"memory_total_gb\": $(free -g | awk '/^Mem:/{print $2}')" >> $OUTPUT_FILE
echo "  }," >> $OUTPUT_FILE

# Docker Information
echo "  \"docker\": {" >> $OUTPUT_FILE
echo "    \"version\": \"$(docker --version 2>/dev/null | awk '{print $3}' | sed 's/,//')\"," >> $OUTPUT_FILE
echo "    \"containers\": [" >> $OUTPUT_FILE
docker ps --format "json" | jq -s '.' >> $OUTPUT_FILE
echo "    ]," >> $OUTPUT_FILE
echo "    \"images\": [" >> $OUTPUT_FILE
docker images --format "json" | jq -s '.' >> $OUTPUT_FILE
echo "    ]," >> $OUTPUT_FILE
echo "    \"networks\": [" >> $OUTPUT_FILE
docker network ls --format "json" | jq -s '.' >> $OUTPUT_FILE
echo "    ]" >> $OUTPUT_FILE
echo "  }," >> $OUTPUT_FILE

# Docker Compose Detection
if [ -f "docker-compose.yml" ] || [ -f "docker-compose.yaml" ]; then
  echo "  \"docker_compose\": {" >> $OUTPUT_FILE
  echo "    \"exists\": true," >> $OUTPUT_FILE
  echo "    \"content\": $(cat docker-compose.yml 2>/dev/null | jq -Rs .)" >> $OUTPUT_FILE
  echo "  }," >> $OUTPUT_FILE
fi

# Ports Listening
echo "  \"ports\": {" >> $OUTPUT_FILE
echo "    \"listening\": [" >> $OUTPUT_FILE
ss -tulnp 2>/dev/null | grep -E '(wazuh|elastic|kibana|5601|55000|9200|9300|5044|1514|1515|1516)' | awk '{print "{\"protocol\":\""$1"\", \"port\":\""$5"\", \"process\":\""$7"\"}"}' | paste -sd ',' >> $OUTPUT_FILE
echo "    ]" >> $OUTPUT_FILE
echo "  }," >> $OUTPUT_FILE

# Environment Variables Detection
echo "  \"environments\": {" >> $OUTPUT_FILE
echo "    \"wazuh_indexer_url\": \"${WAZUH_INDEXER_URL:-not_set}\"," >> $OUTPUT_FILE
echo "    \"elasticsearch_url\": \"${ELASTICSEARCH_URL:-not_set}\"," >> $OUTPUT_FILE
echo "    \"kibana_url\": \"${KIBANA_URL:-not_set}\"" >> $OUTPUT_FILE
echo "  }," >> $OUTPUT_FILE

# API Endpoint Detection
echo "  \"api_endpoints\": {" >> $OUTPUT_FILE

# Check Wazuh API
if curl -s -o /dev/null -w "%{http_code}" http://localhost:55000/ 2>/dev/null | grep -q "200\|401"; then
  echo "    \"wazuh_api\": \"http://localhost:55000\"," >> $OUTPUT_FILE
  # Get Wazuh version if possible
  WAZUH_VER=$(curl -s -u foo:bar http://localhost:55000/ 2>/dev/null | grep -oP '"version":\s*"\K[^"]+' | head -1)
  [ -n "$WAZUH_VER" ] && echo "    \"wazuh_version\": \"$WAZUH_VER\"," >> $OUTPUT_FILE
fi

# Check Elasticsearch
if curl -s http://localhost:9200/ 2>/dev/null | grep -q "elasticsearch"; then
  echo "    \"elasticsearch\": \"http://localhost:9200\"," >> $OUTPUT_FILE
  ES_VER=$(curl -s http://localhost:9200/ 2>/dev/null | grep -oP '"number":\s*"\K[^"]+' | head -1)
  [ -n "$ES_VER" ] && echo "    \"elasticsearch_version\": \"$ES_VER\"," >> $OUTPUT_FILE
fi

# Check Kibana
if curl -s http://localhost:5601/ 2>/dev/null | grep -q "kibana"; then
  echo "    \"kibana\": \"http://localhost:5601\"," >> $OUTPUT_FILE
fi

echo "    \"status\": \"checked\"" >> $OUTPUT_FILE
echo "  }," >> $OUTPUT_FILE

# Elasticsearch Indices
echo "  \"elasticsearch_indices\": [" >> $OUTPUT_FILE
curl -s "http://localhost:9200/_cat/indices?h=index,status,pri,rep,docs.count,store.size&format=json" 2>/dev/null | jq -c '.[]' | paste -sd ',' >> $OUTPUT_FILE
echo "  ]," >> $OUTPUT_FILE

# Wazuh Alerts Sample (last 5 minutes)
echo "  \"sample_alerts\": " >> $OUTPUT_FILE
curl -s -X GET "http://localhost:9200/wazuh-alerts-*/_search" \
  -H 'Content-Type: application/json' \
  -d '{
    "size": 5,
    "sort": [{"timestamp": "desc"}],
    "_source": ["timestamp", "rule.description", "rule.level", "agent.name", "data.srcip"]
  }' 2>/dev/null | jq '.' >> $OUTPUT_FILE

echo "}" >> $OUTPUT_FILE

# Create summary
echo ""
echo "✅ Information collected to: $OUTPUT_FILE"
echo ""
echo "📊 Summary:"
echo "============"
echo "Docker containers: $(docker ps -q | wc -l) running"
echo "Elasticsearch indices: $(curl -s http://localhost:9200/_cat/indices 2>/dev/null | wc -l)"
if curl -s http://localhost:55000/ 2>&1 | grep -q "error"; then
  echo "Wazuh API: Accessible"
else
  echo "Wazuh API: Status unknown (may need auth)"
fi
echo ""
echo "📁 Please share the content of: $OUTPUT_FILE"
echo "🔒 Remove any sensitive data if needed before sharing"
