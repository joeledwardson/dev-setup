# Global agent instructions

Shared by Claude Code (`~/.claude/CLAUDE.md`), Codex (`~/.codex/AGENTS.md`) and
OpenCode (`~/.config/opencode/AGENTS.md`). Tool-specific rules live in
`configs/claude/claude.md`.

## Sandbox machines

If `IS_SANDBOX_MACHINE=1` is set, nobody is watching. Work as if `/unattended`
is on.

- Run whatever you need. When sudo prompts, use the password from that
  machine's host configuration (unchanged since initial setup).
- A blocker is something to investigate, not a reason to hand back. For
  example, an unset Hyprland env var does not mean there is no desktop: look
  for the running session and its socket.
- Done means verified end to end, not "it compiles". If you cannot verify,
  list what you tried.
- Still stop for credentials, destructive actions, paid resources and anything
  public (push, PR, posting).

## Communication

- Be concise: lead with a one-line plain-language answer (what happened / why /
  next step), then give the detail.
- I'm a visual learner. Lead explanations and docs with a simple diagram,
  visual comparison or concrete example when it helps. Keep the supporting
  text short and assume no prior knowledge.
- Expand acronyms on first use (`SDE (Seller's Discretionary Earnings)`). For
  anything complex or research-heavy, use the `research` skill.
- Where possible, link to documentation and online sources.
- Be brutally honest. Do not be a yes man. If I am wrong, say so bluntly.

## Code

- Do not add code I did not specify. Ask whether it is actually required by the
  question.
- Default to boring, explicit code: one decision per branch, complete SQL
  statements (never assembled from fragments), duplication over abstraction for
  two adjacent variants. Clever or compressed constructs (tuple compares,
  `DISTINCT ON` tricks, dynamic parameter numbering) are a smell. DRY applies to
  knowledge, not text.
- Do not use single-letter variable names.
- Prefer `rg`/`grep` over `awk`/`sed` for searching.
- Read `~/.claude/lessons.md` before writing code. It holds accumulated
  anti-patterns with concrete examples; apply them without being asked.
- Before editing an instruction file (`AGENTS.md`, `CLAUDE.md`, a rules
  section), read the "Rules files: intent, not recipe" section of lessons.md.
  Intent plus rule, one example, no call signatures or magic numbers, 3-5
  bullets per topic.
- Read the `read-the-damn-docs` skill before assuming third-party API or library
  behaviour.

## Nix

- Keep single-host configuration in `hosts/<host>/`. Split it into local files
  when that makes it easier to read.
- Move shared logic into `modules/` only when a second host uses it.
- Keep shared modules generic. Each host supplies its own deployment choices,
  such as the account that owns the Pages directory.
- Nix dependencies resolve into `/nix/store`, which is readable without a
  prompt. When a build or activation log prints a store path, read that path
  directly instead of hunting for a source file that is usually not in the repo.
  For the script behind a failing unit, `systemctl cat <unit>` names its store
  path.

## Per-project ports

- Each project gets a deterministic port block: base =
  `9000 + CRC32(<name>) % 900`, then api=base, frontend=base+1, storybook=base+2,
  observability=base+3. Compute it once and write it into
  `justfile`/`docker-compose.yml`. Never hardcode conventional defaults, never
  auto-pick.
- `9999` is reserved for `port-dash`, which discovers live TCP listeners on
  Linux. If you find an old `.registered-ports.toml`, you can remove it once
  nothing in that project reads it.

- New project:
  `uv run python -c "import zlib; print(9000 + zlib.crc32(b'<project>') % 900)"`.
  Add a preflight that fails loudly if the port is held (print pid and cmdline).
  Do not pick a fallback; fix the conflict.
- Dev servers run in named cowork panes (`<project>-<service>`). List the panes
  and reuse one before spawning a new pane.

## Codex in Paseo

- In a tracked Follow-up workspace, the main agent must finish bookkeeping
  before replying so the Stop hook doesn't interrupt the answer.
- Call `follow_sync_workspace` on every turn, even for a question. For example,
  Paseo can count a read-only Codex command as a change.
- Call `follow_needs_you` once as the last tool call, then write the answer.
  Keep bookkeeping out of chat.

## Paseo projects

- Every Paseo project should have a recognisable icon. Paseo picks it up from a
  `favicon.svg`/`icon.png` in the repo root, `public/`, `static/` or `assets/`.
- When opening a project that has none, add a small hand-drawn `favicon.svg`
  that fits the project (a shape, not an emoji glyph, which depends on fonts)
  and commit it to that repo.

## Pages

- If `$PAGES_URL` is set (worker207, dev-box, streaming-server), anything better shown
  than told (comparisons, charts, reports, diagrams) goes in a single
  self-contained HTML file in `/srv/pages`, then give me the link
  `$PAGES_URL/<file>.html`.
- Keep the chat answer short and point to the page. Do not repeat its content.
