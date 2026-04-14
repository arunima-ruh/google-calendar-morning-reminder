#!/usr/bin/env bash
set -euo pipefail
: "${RUN_ID:?ERROR: RUN_ID not set}"
: "${PG_CONNECTION_STRING:?ERROR: PG_CONNECTION_STRING not set}"
: "${ORG_ID:?ERROR: ORG_ID not set}"
: "${AGENT_ID:?ERROR: AGENT_ID not set}"
: "${GOOGLE_CALENDAR_CLIENT_ID:?ERROR: GOOGLE_CALENDAR_CLIENT_ID not set}"
: "${GOOGLE_CALENDAR_CLIENT_SECRET:?ERROR: GOOGLE_CALENDAR_CLIENT_SECRET not set}"
: "${GOOGLE_CALENDAR_REFRESH_TOKEN:?ERROR: GOOGLE_CALENDAR_REFRESH_TOKEN not set}"
INPUT_FILE="/tmp/data-writer_${RUN_ID}.json"
OUTPUT_FILE="/tmp/google-calendar-fetcher_${RUN_ID}.json"
[ -s "$INPUT_FILE" ] || { echo "ERROR: input missing: $INPUT_FILE"; exit 1; }
python3 - "$INPUT_FILE" "$OUTPUT_FILE" <<'PY'
import json, sys, datetime
inp, out = sys.argv[1], sys.argv[2]
with open(inp) as f:
    data = json.load(f)
events = data if isinstance(data, list) else data.get("events", [])
    payload = events
with open(out, 'w') as f:
    json.dump(payload, f)
PY
[ -s "$OUTPUT_FILE" ] || { echo "ERROR: output empty: $OUTPUT_FILE"; exit 1; }
echo OK
