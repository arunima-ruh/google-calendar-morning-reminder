---
name: calendar-reminder-formatter
version: 1.0.0
description: "Format matching calendar events into a concise morning reminder and persist the daily summary."
user-invocable: false
metadata:
  openclaw:
    requires:
      bins: [bash, python3]
      env: [PG_CONNECTION_STRING]
---

# Calendar Reminder Formatter

## I/O Contract

- **Input:** /tmp/google-calendar-fetcher_${RUN_ID}.json
- **Output:** /tmp/calendar-reminder-formatter_${RUN_ID}.json
- **DB Write:** result_daily_calendar_reminders via scripts/data_writer.py

## Execute

```bash
bash {baseDir}/scripts/run.sh
```
