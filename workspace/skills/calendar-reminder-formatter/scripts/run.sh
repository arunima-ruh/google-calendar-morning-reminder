#!/usr/bin/env bash
set -euo pipefail
: "${RUN_ID:?ERROR: RUN_ID not set}"
: "${PG_CONNECTION_STRING:?ERROR: PG_CONNECTION_STRING not set}"
: "${ORG_ID:?ERROR: ORG_ID not set}"
: "${AGENT_ID:?ERROR: AGENT_ID not set}"
INPUT_FILE="/tmp/google-calendar-fetcher_${RUN_ID}.json"
OUTPUT_FILE="/tmp/calendar-reminder-formatter_${RUN_ID}.json"
[ -s "$INPUT_FILE" ] || { echo "ERROR: input missing: $INPUT_FILE"; exit 1; }
python3 - "$INPUT_FILE" "$OUTPUT_FILE" <<'PY'
import json, sys, datetime
inp, out = sys.argv[1], sys.argv[2]
with open(inp) as f:
    data = json.load(f)
events = data if isinstance(data, list) else data.get('events', data)
    reminder = {
        'reminder_date': datetime.date.today().isoformat(),
        'timezone': 'Asia/Kolkata',
        'reminder_time': '08:00',
        'event_count': len(events),
        'reminder_text': f'Good morning. You have {len(events)} event(s) today.',
        'events_json': events,
    }
    payload = [reminder]
with open(out, 'w') as f:
    json.dump(payload, f)
PY
[ -s "$OUTPUT_FILE" ] || { echo "ERROR: output empty: $OUTPUT_FILE"; exit 1; }
echo OK
