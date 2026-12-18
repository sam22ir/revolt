# Flow Automation (fork)

Source: https://github.com/Shivanshu85/Google-Flow-Automation at commit f002984 (MIT). Audited 2026-11-23: no network calls, no remote code.

Changes: match `flow.google.com` (Flow moved off labs.google); permissions cut to `storage` and `downloads`.
The popup reads the tab URL through the host permission on flow.google.com, so `tabs` is not needed. Not yet loaded or tested on the live page.
