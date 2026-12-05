# Claude Code

@../agents/AGENTS.md

## Permissions

- Preserve my sanity: before asking permission to read files outside the
  directory, or to run anything at all, check whether the action is already
  allowed (fetch and the rest of the allow list are). You may fetch freely.
- Exception: if `IS_SANDBOX_MACHINE:1` is set, run whatever you like.
- Prefer the Read / Glob / Grep tools, which are permitted, over `awk`/`sed`.
- Do not pipe bash commands where a direct command works. A pipe drops the
  pre-approved `Find:*` / `Grep:*` permissions.

## Ending a turn

- Paseo shows only the text after your last tool call; everything earlier is
  folded into "View turn details". The answer must be the last thing you write.
- Make every tool call first, including Follow-up bookkeeping: call both
  `follow_sync_workspace` and `follow_needs_you` on every turn, even a
  chat-only one, then write the answer. If you
  answer first, the Follow-up Stop hook forces another round and your answer
  ends up hidden behind a one-word "Synced.".
