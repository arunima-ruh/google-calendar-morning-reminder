---
name: google-calendar-fetcher
version: 1.0.0
description: "Fetch today's matching Google Calendar events and prepare them for formatting."
user-invocable: false
metadata:
  openclaw:
    requires:
      bins: [bash, python3]
      env: [GOOGLE_CALENDAR_CLIENT_ID, GOOGLE_CALENDAR_CLIENT_SECRET, GOOGLE_CALENDAR_REFRESH_TOKEN, PG_CONNECTION_STRING]
---

# Google Calendar Fetcher

## I/O Contract

- **Input:** /tmp/data-writer_${RUN_ID}.json
- **Output:** /tmp/google-calendar-fetcher_${RUN_ID}.json
- **DB Write:** result_daily_calendar_reminders via scripts/data_writer.py

## Execute

```bash
bash {baseDir}/scripts/run.sh
```
