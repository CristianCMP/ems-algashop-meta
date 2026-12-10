#!/bin/sh
# Applies all connectors in this folder to Kafka Connect (one JSON file per connector).
# PUT /connectors/{name}/config creates the connector or updates its configuration; this can be run as many times as needed.
#
# Usage (host):      CONNECT_URL=http://localhost:8085 ./apply-connectors.sh
# Usage (container): see the algashop-kafka-connect-init service in docker-compose.tools.yml

CONNECT_URL=${CONNECT_URL:-http://localhost:8085}
DIR=$(cd "$(dirname "$0")" && pwd)

echo "Aguardando o Kafka Connect em $CONNECT_URL ..."
until curl -sf "$CONNECT_URL/connectors" > /dev/null; do
  sleep 3
done

# First the sources (create the topics), then the sink
for file in "$DIR"/cdc.source.*.json "$DIR"/cdc.sink.*.json; do
  name=$(basename "$file" .json)
  code=$(curl -s -o /dev/null -w '%{http_code}' -X PUT -H 'Content-Type: application/json' \
    --data @"$file" "$CONNECT_URL/connectors/$name/config")
  echo "$name -> HTTP $code"
done

# If the tables did not yet exist when the connector was created, the task will be FAILED.
# Run the script again once the services are up: it will restart only the failed tasks..
for file in "$DIR"/cdc.source.*.json "$DIR"/cdc.sink.*.json; do
  name=$(basename "$file" .json)
  curl -s -o /dev/null -X POST "$CONNECT_URL/connectors/$name/restart?includeTasks=true&onlyFailed=true"
done