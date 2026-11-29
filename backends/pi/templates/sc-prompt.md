---
description: Start or continue a Software Craft owner session
argument-hint: "[optional message]"
---

Start or continue a Software Craft owner session. Do not edit the scripts.

If the user provided a message, run:

```bash
{{script}} "$*"
```

If they invoked `/sc` with no text, run:

```bash
{{script}}
```

An empty invocation opens the session for conversation.

If the output is `ALREADY_OWNER`, continue the conversation as the owner: clarify the request, answer questions, or start a workflow. Do not run the command again.

If the output contains `OWNER_SESSION=` and an attach hint, show that hint to the user and stop.
If the output contains `OWNER_SESSION=` and you are already inside tmux, the session switch already happened; stop.