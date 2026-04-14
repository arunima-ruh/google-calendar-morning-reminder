#!/usr/bin/env bash
set -euo pipefail
: "${PG_CONNECTION_STRING:?ERROR: PG_CONNECTION_STRING not set}"
: "${ORG_ID:?ERROR: ORG_ID not set}"
: "${AGENT_ID:?ERROR: AGENT_ID not set}"
python3 scripts/data_writer.py provision >/dev/null
echo OK
