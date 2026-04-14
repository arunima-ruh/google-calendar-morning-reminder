---
name: data-writer
version: 1.0.0
description: "Provision, write, and query the agent database schema via scripts/data_writer.py. Use for all PostgreSQL operations and any result-table persistence."
user-invocable: false
metadata:
  openclaw:
    requires:
      bins: [bash, python3]
      env: [RUN_ID, PG_CONNECTION_STRING, ORG_ID, AGENT_ID]
---

# Data Writer

## I/O Contract

- **Input:** JSON records provided by upstream steps
- **Output:** JSON result from scripts/data_writer.py
- **DB Write:** result_daily_calendar_reminders via upsert on reminder_date

## Execute

```bash
bash {baseDir}/scripts/run.sh
```
