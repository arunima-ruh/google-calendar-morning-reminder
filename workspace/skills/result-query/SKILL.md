---
name: result-query
version: 1.0.0
description: "Read stored reminder records from the agent result table for inspection and follow-up questions."
user-invocable: true
metadata:
  openclaw:
    requires:
      bins: [bash, python3]
      env: [PG_CONNECTION_STRING, ORG_ID, AGENT_ID]
---

# Result Query

## I/O Contract

- **Input:** Query intent from the user
- **Output:** JSON rows from result_daily_calendar_reminders
- **DB Read:** scripts/data_writer.py query

## Execute

```bash
bash {baseDir}/scripts/run.sh
```
