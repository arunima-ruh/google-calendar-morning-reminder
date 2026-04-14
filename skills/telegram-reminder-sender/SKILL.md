---
name: telegram-reminder-sender
version: 1.0.0
description: "Send the morning reminder to Telegram using the native message tool."
user-invocable: false
metadata:
  openclaw:
    requires:
      env: [TELEGRAM_CHAT_ID]
---

# Telegram Reminder Sender

## I/O Contract

- **Input:** Formatted reminder payload from the formatter step
- **Output:** Delivery confirmation
- **Delivery:** Native message tool

## Execute

Use the native message tool in the generated workflow.
