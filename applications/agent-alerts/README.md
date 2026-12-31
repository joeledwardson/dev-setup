# Agent alerts

Schedule agent runs through RunWisp. RunWisp handles timing, run history and
failure notifications to the jollof-alerting Telegram channel, using the Gatus
bot from `gatus-env`. A small script interprets the agent's structured
output and prints markers that RunWisp's output-pattern matching catches.

```toml
# Each task that needs alerting adds these two lines:
notify = ["phone"]
failures = ["+output:NEW_FINDING", "+output:AGENT_REPORTED_ERROR"]
```

- `NEW_FINDING` → sent to Telegram as a failure notification
- `AGENT_REPORTED_ERROR` → also sent to Telegram
- Agent startup errors, timeouts and host failures → RunWisp's own Telegram notifier

Add a new monitor by creating a prompt in `jobs/` and a matching task in
`runwisp.toml`. The `--force` flag sends a real Telegram notification.

The runner uses OpenCode with `ollama-cloud/deepseek-v4.1-flash` and the key at
`/run/agenix/ollama-api-key`; override the model with `AGENT_ALERTS_MODEL`.
OpenCode has no JSON Schema enforcement, so the prompt carries the schema and
the final message is rejected unless it parses as `{"notices": [...]}`.

## Browser checks

On dev-box, LOTR reads the visible Films in Concert listings in the Brave
session managed by `agent-browser.service`. The remote sessions and web client
checks read the Zed blog and Delta in Brave. The web client check also reads
the roadmap. GitHub checks still use `gh`.

Monday jobs start 30 minutes apart with a 20-minute timeout. Browser reads
take a shared lock, use their own tab and close it before OpenCode starts.
If Brave is down or a required page fails to load, the job reports an error.

We Saw That uses the same Brave session without OpenCode. It checks the
Kingsway venue on FIXR and London dates on Ticketmaster's artist page.
Ticketmaster must show a selectable offer for two. FIXR tells us whether a
ticket type allows an order of two, but cannot confirm how many remain.
Each date alerts once until availability disappears and returns.

The Amex check reads the [public UK partner list](https://global.americanexpress.com/rewards/transfer?locale=en-GB),
recent [r/AmexUK posts](https://www.reddit.com/r/AmexUK/new/) and
[Head for Points](https://www.headforpoints.com/) article previews.
It logs blocked sources and continues while at least one is readable.
It cannot see private account offers unless someone reports them publicly.

To test without sending alerts or marking findings as seen, run from this directory:

```sh
export AGENT_ALERTS_BROWSER_PYTHON=$(systemctl show runwisp -p Environment --value | tr ' ' '\n' | grep '^AGENT_ALERTS_BROWSER_PYTHON=' | cut -d= -f2)
AGENT_ALERTS_STATE_DIR=$(mktemp -d) ./run-agent-monitor lotr
AGENT_ALERTS_STATE_DIR=$(mktemp -d) ./check-we-saw-that
```

## Monitors

| Task | When | Question |
|---|---|---|
| `amex-transfers` | daily 10:15 UK | new UK Amex Membership Rewards transfer bonuses to airlines or hotels |
| `lotr` | Sun 09:00 | future Lord of the Rings concerts at the Royal Albert Hall |
| `we-saw-that` | daily 07:00 UK | are "We Saw That" tickets for 2 back on sale in London (FIXR Kingsway and Ticketmaster) |
| `zed-keyboard-prompts` | Mon 07:30 | can dialogs and "install this extension?" prompts be answered by keyboard |
| `zed-extension-install` | Mon 08:00 | can extensions and ACP agents be installed without a mouse |
| `zed-remote-sessions` | Mon 08:30 | do agent threads survive a disconnect and follow the user between machines |
| `zed-web-client` | Mon 09:00 | is there a browser-hosted Zed |
| `paseo-worktree-banner` | Mon 09:30 | can Paseo's "Set up worktree scripts" banner be turned off by a setting |

dev-box runs `runwisp.toml`. worker207 runs `worker207.toml` at
`https://wisp.joels-stuff.co.uk`, with alerts going to the same Telegram channel.
It has no tasks at the moment.

The Zed jobs read GitHub through `gh`, which is authenticated as
`joels-claude-bot` under `/home/claude` on dev-box, so they need no token of
their own. Each job sets `AGENT_ALERTS_STATE_DIR` to its own directory: findings
are deduplicated by `id`, and a shared directory would let one job suppress
another job's report of the same release.
