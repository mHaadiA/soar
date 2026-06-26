#!/bin/bash
# check_and_start_siemsoar.sh

echo "🔍 Checking for SIEMSoar docker-compose files..."

# Look for docker-compose files in current and parent directories
find . -maxdepth 3 -name "docker-compose*.yml" -o -name "docker-compose*.yaml" 2>/dev/null

echo -e "\n📦 Checking Docker images..."
docker images | grep -E "(wazuh|elasticsearch|kibana|opensearch)"

echo -e "\n🔌 Checking if services are just stopped..."
docker ps -a | grep -E "(wazuh|elastic|kibana|opensearch)"

# If you have the docker-compose file, start it
if [ -f "docker-compose.yml" ]; then
    echo -e "\n✅ Found docker-compose.yml. Starting services..."
    docker-compose up -d
elif [ -f "wazuh-docker/docker-compose.yml" ]; then
    echo -e "\n✅ Found Wazuh docker-compose. Starting..."
    cd wazuh-docker && docker-compose up -d && cd ..
else
    echo -e "\n⚠️ No docker-compose file found."
    echo "Please provide the location of your Wazuh/Elasticsearch docker-compose.yml"
fi

# Wait for services to be ready
echo -e "\n⏳ Waiting for services to start (30 seconds)..."
sleep 30

# Check services
echo -e "\n📊 Service Status:"
curl -s http://localhost:9200/ && echo "✅ Elasticsearch is running" || echo "❌ Elasticsearch not running"
curl -s http://localhost:5601/ && echo "✅ Kibana is running" || echo "❌ Kibana not running"
curl -s -k https://localhost:55000/ && echo "✅ Wazuh API is running" || echo "❌ Wazuh API not running"
