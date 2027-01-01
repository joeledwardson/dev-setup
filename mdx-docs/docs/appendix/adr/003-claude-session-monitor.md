---
title: "ADR-003 — Claude Session Monitor"
---

# ADR-003 — Claude Session Monitor: event-driven, multi-host state tracking

**Status**: Not adopted. A simpler version was [prototyped](#prototype) on the same day but never merged.  
**Date**: 2026-06-14  
**Context**: One at-a-glance view of every Claude Code session across all machines — the local desktop **and** remote boxes reached over SSH (Secure Shell). Each session is **running**, **idle**, or **pending** ("Claude stopped or is asking, and you haven't looked yet"). This records the chosen architecture. The full feature spec is [at the end](#original-spec).

**Decision**: One `claude-mon` daemon on the local desktop. **Events decide *when* to refresh; a pull decides *what's true*.** ntfy + Hyprland + tmux hooks are triggers; an SSH-pull of `~/.claude/sessions/*.json` is the source of truth. Remotes run only a tiny `claude-mon collect` script — no daemon, no API.

:::warning Does NOT cover
Render surface (Waybar vs HTTP vs CLI), state-precedence rules, and the stale-timeout value — those are D1–D5 in the [original spec](#original-spec), unchanged.

:::

---

## The state model

Two independent questions per session; combine them for the three reportable states:

```mermaid
flowchart TD
    classDef axis  fill:#85c1e9,color:#1a252f,stroke:#2471a3
    classDef state fill:#52be80,color:#145a32,stroke:#196f3d
    classDef warn  fill:#f0b27a,color:#784212,stroke:#e67e22
    classDef dec   fill:#717d7e,color:#fff,stroke:#5d6d7e

    S["a session"]:::axis --> Q1{"busy?"}:::dec
    Q1 -->|yes| R["RUNNING<br/>(working — leave it)"]:::state
    Q1 -->|"no (stopped / asking)"| Q2{"focused?"}:::dec
    Q2 -->|yes| I["IDLE<br/>(you're already there)"]:::state
    Q2 -->|no| P["⚠ PENDING<br/>(needs you)"]:::warn
```

The **state** axis (busy?) and the **focus** axis (looking at it?) come from different inputs — that's why there are two pipelines below.

:::info The one idea that drives the whole design: edges vs levels
ntfy is a stream of **transitions** (edges) — "a session just stopped". It can *never* tell you what's running *right now* or even what sessions exist (levels). So ntfy is a perfect **trigger**, but the **source of truth** has to be a direct read of the session files. Hence: event triggers a *pull*, the pull is ground truth.

:::

---

## Architecture

```mermaid
flowchart TD
    classDef trig fill:#c39bd3,color:#4a235a,stroke:#7d3c98
    classDef ev   fill:#85c1e9,color:#1a252f,stroke:#2471a3
    classDef mon  fill:#52be80,color:#145a32,stroke:#196f3d
    classDef src  fill:#717d7e,color:#fff,stroke:#5d6d7e
    classDef out  fill:#f0b27a,color:#784212,stroke:#e67e22

    NT["ntfy jollof-claude<br/>(state changed)"]:::trig --> D
    HY["Hyprland socket2<br/>(window focus)"]:::ev --> D
    TM["tmux hooks<br/>(pane/window focus)"]:::ev --> D

    D["claude-mon daemon<br/>(local desktop only)"]:::mon
    D -->|"on any trigger:<br/>reconcile (debounced)"| RD["read local sessions<br/>+ ssh-pull remotes<br/>(host list from tailscale)"]:::src
    RD --> D
    D --> OUT["render: Waybar / CLI / HTTP"]:::out
```

One daemon, three triggers, one authoritative pull, one render. Remotes are passive — they just hold their `~/.claude/sessions/*.json` and answer `ssh <host> claude-mon collect`.

---

## The decisions

| # | Decision | Chosen | Why |
|---|----------|--------|-----|
| **D6** | Remote-host list | **Tailscale** — `tailscale status --json`, filter to online peers | No config to maintain; **read-only, needs no sudo** |
| **D7** | Acquire remote state | **SSH-pull** = source of truth; ntfy = trigger only. No per-host API | Pull gives complete *levels*; reuses SSH + Tailscale already in place; no daemon on remotes |
| **D8** | Focus transport | **Event-driven**: Hyprland `socket2` + tmux hooks | Already proven for `waybar-focus.sh`; no polling |
| **D9** | Remote (SSH) focus | **Pull on local focus event** — piggyback the SSH-pull | No remote-push channel, no ntfy side-topic, no key interception |
| **D10** | The `CLAUDE!` terminal-title flag across hosts | **Open** — title is a 4th render surface; see below | Today it's per-tmux-server and misses remote/other-server pending sessions |

### D7 — how the pull works

Local sessions are a plain file read. Remote sessions: the daemon runs `ssh <host> claude-mon collect`, which returns the host's session JSON. This is the ground-truth *level* snapshot and the fallback whenever ntfy is down (ntfy's `since=` replays missed edges after downtime). Pull only on a trigger, debounced — so it's cheap.

### D8 — focus, two doors

- **Hyprland (window focus):** tail `socket2` with `socat` for `activewindow` — the same pattern as `configs/hypr/scripts/waybar-focus.sh`. Covers groups for free (the active window *is* the visible group tab).
- **tmux (pane/window focus):** no socket, but global hooks — `set-hook -g pane-focus-in 'run-shell …'` (plus `after-select-pane` / `after-select-window`) poke the daemon when you switch panes.
- **Matching:** `hyprctl activewindow -j \| .pid` → the session whose `TERMINAL_WINDOW_PID` (from `/proc/<pid>/environ`, no hook needed) matches; if inside tmux, confirm `pane_active && window_active`. Logic lifted from `notify-if-unfocused.sh`.

### D9 — remote focus without a remote channel

For an SSH session the tmux that matters runs on the *remote* host. Rather than have the remote push its focus back (another channel to keep alive), the daemon pulls: **when local Hyprland focus lands on the terminal that's SSH'd into `<host>`, the same SSH-pull also returns that host's tmux focus bits**, computed where tmux actually lives. Remote focus = *local* window event → pull. No remote push.

### D10 — the `CLAUDE!` terminal-title flag is per-server (open)

There is a pre-existing affordance, separate from `claude-mon`: the outer terminal's title gains a `CLAUDE! ` prefix while a Claude session is pending. It's driven by `set -g set-titles-string '#{?#{@claude_any},CLAUDE! ,}#H:#S'` (`configs/tmux/tmux.conf:14`), where `@claude_any` is a tmux **server-global** option set/cleared by `configs/tmux/scripts/claude-flag.sh` (recomputed from *all* windows), driven by the notify hook on pending and the focus hooks on view.

:::warning The gap
`@claude_any` lives on **one tmux server**. So:

- **Within that server** the title already flips for *any* pending window, focused or not — `refresh-client -S` pushes it to every client. This part works.
- **Across servers / hosts** it can't: a session pending on pi-box (or any remote, or a second local tmux socket) sets `@claude_any` on *that* server only. The terminal you're actually looking at never sees it → no `CLAUDE!`.

This is precisely the multi-host case the daemon exists for. The title is just an **unrecognised fourth render surface** (alongside Waybar / CLI / HTTP in D2) that was never wired to the daemon's fleet-wide truth.

:::

**Honest framing:** this surface partly duplicates the Waybar badge and the ntfy push the daemon already drives. Its only real edge is being glanceable when Waybar is hidden or a window is fullscreen. Record the options; don't assume it's worth building.

| Approach | How | Trade-off |
|---|---|---|
| **A — daemon owns a global title flag** (recommended if built) | Daemon writes a separate `@claude_remote_pending` option into each local tmux server on reconcile; title becomes `#{?#{\|\|:#{@claude_any},#{@claude_remote_pending}},CLAUDE! ,}`. Local hook fast-path (`@claude_any`) stays untouched; remote/fleet truth is OR'd in. | Cleanest separation: local stays instant, remote rides the daemon. Daemon must enumerate local tmux sockets and clear the flag when the fleet goes quiet. |
| **B — daemon writes a status file, zsh `precmd` reads it** | Daemon writes e.g. `/run/user/$UID/claude-mon/any-pending`; a `precmd` hook prefixes the title from it. | Works for plain (non-tmux) zsh too. But `precmd` only fires at prompt redraw → stale until you hit Enter; more moving parts than reusing `set-titles`. |
| **C — leave title local, rely on Waybar/ntfy for cross-host** (do-nothing) | Explicitly decide the title is a *local-server* affordance; the daemon-driven Waybar badge is the cross-host glanceable surface. | Zero new code; accepts that a remote-only pending session shows in Waybar/ntfy but not the local title. Likely the right v1 call given the redundancy above. |

Note that `@claude_pending` (the per-window marker driving `claude-next.sh`'s "jump to next pending window" and the per-tab label) is inherently local — you can't `select-window` onto a remote host's window — so only `@claude_any` (the title flag) is a candidate for going fleet-wide; the per-window marker stays per-server.

---

## Consequences

- ✓ Remotes stay dumb: one `collect` script, no daemon, no API, no open ports.
- ✓ Reuses what's already working: ntfy hook, Tailscale, SSH, the Hyprland-socket pattern.
- ✓ Push latency without trusting push as truth (event-triggered reconciliation).
- ✗ A daemon to supervise (start/restart, debounce, missed-event catch-up) — more than a naive 2s poll, but the cost of low latency.
- ✗ SSH-pull adds per-trigger latency; if it ever hurts, the escape hatch is a per-host API (D7 Option 3), explicitly deferred until proven necessary.

---

## Prototype

`claude_mon.py` is simpler than the design above. It has no daemon and no event triggers: you run `snapshot` every couple of seconds. Remote hosts are passed with `--remote` instead of coming from Tailscale.

It was only ever on the `claude-mon-monitor` branch (last commit `018e27b`, June 2026), so the code is kept here.

:::details claude_mon.py

```python
#!/usr/bin/env -S uv run --quiet python
"""claude-mon — monitor Claude Code session states across hosts. No deps.

States (see docs/appendix/adr/003-claude-session-monitor.md):
  running  — Claude is busy
  pending  — Claude stopped/asking AND you are not focused on it  (needs you)
  idle     — Claude stopped/asking AND you are focused on it

Subcommands:
  collect   read THIS host's sessions + focus bits -> JSON  (run locally or over SSH)
  snapshot  aggregate local + remote (ssh) collects, compute states, print one line each

It's one-shot by design — poll it for a live view: a Waybar custom module with
"interval": 2, or `watch -n2 claude-mon snapshot`. (The event-driven watch/poke daemon
from ADR-003 is deliberately deferred — not worth the threads/ntfy maintenance for v1.)

Layout: PURE LOGIC (no I/O — the docstrings carry runnable `>>>` examples that double as the
test suite), then HOST I/O, AGGREGATION, CLI. Run it and see:
  ./claude_mon.py snapshot          # live: this host's sessions and their state
  ./claude_mon.py collect | jq      # raw per-host data the snapshot is built from
  ./claude_mon.py selftest          # run the doctests + print example rendered output
  python -m doctest claude_mon.py   # same doctests, silent unless something fails

Test seams (env): CLAUDE_MON_SESSIONS_DIR, CLAUDE_MON_ACTIVE_PID (override hyprland
active-window pid), CLAUDE_MON_SSH_HOSTS_FOCUSED (comma list of hosts whose SSH terminal
is the active local window), CLAUDE_MON_SSH / CLAUDE_MON_REMOTE_CMD (ssh + remote command).
"""
import argparse
import json
import os
import shlex
import subprocess
import time
from pathlib import Path

HOST = os.uname().nodename
STALE_BUSY_SECS = 120  # busy but updatedAt older than this -> reported "stale", not running


# ─────────────────────── PURE LOGIC (no I/O — unit-testable in isolation) ───────────────────────

def build_record(data, env, pane_focused, now_ms, host=HOST):
    """Shape one session record from already-read inputs. Pure: no I/O, so callable with plain dicts.

    In: data — parsed session JSON; env — that pid's environ dict; pane_focused — tmux focus
    bool/None (the caller computed it); now_ms — epoch ms for staleness; host — owning host.
    Out: the session dict the rest of the tool passes around.

    >>> r = build_record({"sessionId": "abcd1234", "cwd": "/home/me/api", "status": "idle"},
    ...                  {"TMUX": "1", "TMUX_PANE": "%3", "TERMINAL_WINDOW_PID": "555"},
    ...                  pane_focused=True, now_ms=0, host="jollof-home")
    >>> r["project"], r["tmux_pane"], r["terminal_window_pid"], r["pane_focused"]
    ('api', '%3', 555, True)
    >>> build_record({"status": "idle", "cwd": "/p"}, {}, None, 0)["tmux_pane"] is None
    True
    >>> build_record({"status": "busy", "updatedAt": 0}, {}, None, now_ms=10**12)["stale"]
    True
    """
    cwd = data.get("cwd", "")
    twp = env.get("TERMINAL_WINDOW_PID", "")
    return {
        "host": host,
        "sessionId": data.get("sessionId", ""),
        "pid": data.get("pid"),
        "cwd": cwd,
        "project": Path(cwd).name if cwd else "",
        "status": data.get("status", "unknown"),
        "stale": data.get("status") == "busy"
                 and (now_ms - data.get("updatedAt", now_ms)) > STALE_BUSY_SECS * 1000,
        "terminal_window_pid": int(twp) if twp.isdigit() else None,
        "tmux_pane": env.get("TMUX_PANE") if env.get("TMUX") else None,
        "pane_focused": pane_focused,
    }


def is_focused(rec, local_host, active_pid, ssh_hosts):
    """Are you, right now, looking at this exact session?

    Local: the active window is its terminal AND (no tmux OR its pane is focused).
    Remote: the ssh terminal for that host is the active window AND its remote pane is focused.

    >>> local = {"host": "me", "terminal_window_pid": 42, "pane_focused": None}
    >>> is_focused(local, "me", active_pid=42, ssh_hosts=set())   # my terminal is the active window
    True
    >>> is_focused(local, "me", active_pid=99, ssh_hosts=set())   # some other window is active
    False
    >>> remote = {"host": "pi", "terminal_window_pid": None, "pane_focused": True}
    >>> is_focused(remote, "me", active_pid=1, ssh_hosts={"pi"})  # ssh'd into pi, its pane active
    True
    >>> is_focused(remote, "me", active_pid=1, ssh_hosts=set())   # not looking at pi right now
    False
    """
    pane_ok = rec["pane_focused"] in (None, True)
    if rec["host"] == local_host:
        window_ok = active_pid is not None and active_pid == rec["terminal_window_pid"]
        return window_ok and pane_ok
    return rec["host"] in ssh_hosts and pane_ok


def compute_state(rec, focused):
    """Map a session record + focus to its reported state.

    In: rec — session dict; focused — bool. Out: "running"|"pending"|"idle"|"stale".

    >>> compute_state({"stale": False, "status": "busy"}, focused=False)  # working
    'running'
    >>> compute_state({"stale": False, "status": "idle"}, focused=True)   # you're on it
    'idle'
    >>> compute_state({"stale": False, "status": "idle"}, focused=False)  # needs you
    'pending'
    >>> compute_state({"stale": True, "status": "busy"}, focused=True)    # busy but gone quiet
    'stale'
    """
    if rec["stale"]:
        return "stale"
    if rec["status"] == "busy":
        return "running"
    return "idle" if focused else "pending"


# ───────────────────────────── HOST I/O (reads /proc, tmux, hyprland) ────────────────────────────

def run(cmd, timeout=5):
    # Run a command, return stripped stdout or None on any failure.
    # In: cmd — argv list. Out: str stdout, or None if non-zero/timeout/missing.
    try:
        out = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return out.stdout.strip() if out.returncode == 0 else None
    except (subprocess.TimeoutExpired, FileNotFoundError, OSError):
        return None


def proc_environ(pid):
    # Read a process's environment (same-user readable).
    # In: pid — int. Out: dict of env vars, or {} if unreadable.
    try:
        raw = Path(f"/proc/{pid}/environ").read_bytes()
    except OSError:
        return {}
    env = {}
    for chunk in raw.split(b"\0"):
        if b"=" in chunk:
            key, _, val = chunk.partition(b"=")
            env[key.decode("utf-8", "replace")] = val.decode("utf-8", "replace")
    return env


def proc_alive(pid):
    # In: pid — int. Out: True if /proc/<pid> exists.
    return Path(f"/proc/{pid}").exists()


def tmux_pane_focused(pane):
    # Whether a tmux pane is the active pane of its session's active window.
    # In: pane — tmux pane id (e.g. "%34"). Out: True/False, or None if unknowable.
    out = run(["tmux", "display-message", "-t", pane, "-p", "#{pane_active}|#{window_active}"])
    if out is None:
        return None
    return out.strip() == "1|1"


def active_window_pid():
    # The pid of the currently focused Hyprland window (local desktop).
    # Out: int pid, or None if no window / no hyprland. Overridable via CLAUDE_MON_ACTIVE_PID.
    override = os.environ.get("CLAUDE_MON_ACTIVE_PID")
    if override is not None:
        return int(override) if override.isdigit() else None
    out = run(["hyprctl", "activewindow", "-j"])
    if not out:
        return None
    try:
        return json.loads(out).get("pid") or None
    except json.JSONDecodeError:
        return None


def ssh_focused_hosts():
    # Hosts whose SSH terminal is the active local window. v1: explicit via env
    # (CLAUDE_MON_SSH_HOSTS_FOCUSED); process-tree detection of the active window's ssh
    # child is the planned upgrade (D4 in the spec). Out: set of host strings.
    raw = os.environ.get("CLAUDE_MON_SSH_HOSTS_FOCUSED", "")
    return {h.strip() for h in raw.split(",") if h.strip()}


def sessions_dir():
    return Path(os.environ.get("CLAUDE_MON_SESSIONS_DIR", str(Path.home() / ".claude/sessions")))


def collect():
    # Gather THIS host's live sessions: the I/O around the pure build_record. Reads the session
    # files, /proc, and tmux; no hyprland reasoning (the active window may be on another host —
    # that's the aggregator's job). Out: list of session dicts.
    now_ms = time.time() * 1000
    out = []
    for path in sorted(sessions_dir().glob("*.json")):
        try:
            data = json.loads(path.read_text())
        except (OSError, json.JSONDecodeError):
            continue
        pid = data.get("pid")
        if pid is None or not proc_alive(pid):
            continue  # stale file from a dead session
        env = proc_environ(pid)
        pane = env.get("TMUX_PANE") if env.get("TMUX") else None
        out.append(build_record(data, env, tmux_pane_focused(pane) if pane else None, now_ms))
    return out


# ───────────────────────────────────── AGGREGATION (local + remote) ──────────────────────────────

def ssh_collect(host):
    # Run `collect` on a remote host over SSH.
    # In: host — hostname. Out: list of session dicts (host field overwritten), or [] on failure.
    ssh_cmd = shlex.split(os.environ.get("CLAUDE_MON_SSH", "ssh"))
    remote_cmd = shlex.split(os.environ.get("CLAUDE_MON_REMOTE_CMD", "claude-mon"))
    out = run(ssh_cmd + [host] + remote_cmd + ["collect"], timeout=20)
    if not out:
        return []
    try:
        recs = json.loads(out)
    except json.JSONDecodeError:
        return []
    for rec in recs:
        rec["host"] = host  # trust the host we asked, not the remote's self-report
    return recs


def snapshot(remotes):
    # Aggregate local + remote sessions and compute each state.
    # In: remotes — list of hostnames to ssh-collect. Out: list of (rec, state) tuples.
    recs = collect() + [r for h in remotes for r in ssh_collect(h)]
    active_pid = active_window_pid()
    ssh_hosts = ssh_focused_hosts()
    return [(rec, compute_state(rec, is_focused(rec, HOST, active_pid, ssh_hosts))) for rec in recs]


# ───────────────────────────────────────── RENDER + CLI ──────────────────────────────────────────

def print_rows(rows):
    # Render snapshot rows to stdout, one per session.
    icon = {"running": "●", "pending": "▲", "idle": "○", "stale": "?"}
    if not rows:
        print("(no live claude sessions)")
        return
    for rec, state in sorted(rows, key=lambda rs: (rs[0]["host"], rs[0]["project"])):
        sid = rec["sessionId"][:8] or "????????"
        print(f"{icon.get(state, '?')} {state:<8} {rec['host']:<16} {rec['project']:<20} {sid}  {rec['cwd']}")


def main():
    parser = argparse.ArgumentParser(description="Claude Code session monitor")
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("collect")
    p_snap = sub.add_parser("snapshot")
    p_snap.add_argument("--remote", action="append", default=[])
    sub.add_parser("selftest")
    args = parser.parse_args()

    if args.cmd == "collect":
        print(json.dumps(collect()))
    elif args.cmd == "snapshot":
        print_rows(snapshot(args.remote))
    elif args.cmd == "selftest":
        selftest()


def selftest():
    # Run the doctests in this file, then render a few fabricated sessions so you can eyeball
    # the output format without needing live Claude sessions. Out: prints results; exits 1 on fail.
    import doctest
    res = doctest.testmod()
    print(f"doctests: {res.attempted - res.failed}/{res.attempted} passed\n")
    print("example rendered output (fabricated sessions, one per state):")
    examples = [  # (record, focused?) — drives running / pending / idle
        (build_record({"sessionId": "a1b2c3d4", "cwd": "/home/me/api", "status": "busy"}, {}, None, 0, "jollof-home"), False),
        (build_record({"sessionId": "e5f6a7b8", "cwd": "/home/me/web", "status": "idle"}, {}, None, 0, "jollof-home"), False),
        (build_record({"sessionId": "99887766", "cwd": "/srv/trading-bot", "status": "idle"}, {}, None, 0, "pi-box"), True),
    ]
    print_rows([(rec, compute_state(rec, focused)) for rec, focused in examples])
    raise SystemExit(1 if res.failed else 0)


if __name__ == "__main__":
    main()
```

:::

---

## Original spec

:::info Where this differs from the decisions above
This is the draft the ADR came from. The ADR replaced two parts of it: remote hosts come from Tailscale, not `hosts.toml` (D6), and refreshes are triggered by events, not polling (D8).

:::

**Status:** DRAFT for review — 2026-06-14
**One-liner:** A read-only monitor that shows, at a glance, the state of every Claude Code session across all your machines: **running**, **idle**, or **pending** — where "pending" means Claude has stopped/is asking and *you haven't looked at it yet*.

---

### What I understood

You want a simple monitor that tells you which Claude sessions need your attention. The novel bit is the **focus-aware** state: a stopped session only counts as needing attention ("pending") until you actually look at it, at which point it flips to "idle". "Looking at it" is strict — it must be the focused Hyprland window **and** (if tmux is involved) the active tmux pane in the active tmux window **and** (if grouped) the active group tab. This must also cover sessions running on remote machines over SSH (Secure Shell).

---

### The three states

| State | Meaning | Needs your attention? |
|---|---|---|
| **running** | Claude is actively processing a turn | No — it's working |
| **pending** | Claude has stopped or is asking for input, **and you are not focused on it** | **Yes** — this is the whole point |
| **idle** | Claude has stopped/is asking, **and you are currently focused on it** | No — you're already there |

State is computed from exactly two inputs per session:

1. **Claude's processing status** — `busy` vs `idle`, read from the session file Claude already writes (see below). This is the running-vs-stopped axis.
2. **Focus** — are you, right now, looking at this exact session? This is the focused-vs-unfocused axis.

#### State machine

```
alive?  ── no ──▶  (drop — stale session file)
  │ yes
status == "busy"  ── yes ──▶  RUNNING
  │ no  (stopped / asking)
focused?  ── yes ──▶  IDLE
  │ no
  └────────────────▶  PENDING
```

**Decision point D1 (state precedence):** when Claude is `busy` *and* you're focused on it, I default to **running** (the work signal wins — "idle" is meaningless while it's typing). Flag if you'd rather focus always win.

---

### How each input is obtained (this is the load-bearing part)

#### Input 1 — processing status (free, no hook needed)

Claude Code already writes one file per live session at `~/.claude/sessions/<pid>.json`:

```json
{"pid":709746,"sessionId":"1aadcfe3-…","cwd":"/home/claude/dev-setup",
 "status":"busy","updatedAt":1781429745462,"kind":"interactive", …}
```

- `status` is `"busy"` while processing, `"idle"` when stopped/waiting. **This is the authoritative running/stopped signal — we do not need a Claude hook to derive it.**
- **Staleness guard:** these files linger after a crash (I found one 2 days old). A session is only counted if `/proc/<pid>` exists *and* its start time matches `procStart` (guards against PID reuse). A session that is `busy` but whose `updatedAt` is older than a threshold (D5, default 120 s) is reported as **stale**, not running.

#### Input 2 — focus (free, no hook needed)

For each live session PID we read `/proc/<pid>/environ` (same-user readable) to recover the variables Claude's launching terminal set:

- `TERMINAL_WINDOW_PID` — the Hyprland window the terminal lives in.
- `TMUX`, `TMUX_PANE` — present only if Claude runs inside tmux.
- `SSH_CONNECTION` / `SSH_TTY` — present only if this session is itself remote.

These never change after process start, so a one-time read per PID is enough.

A **local** session is **focused** when **all** of:

1. `hyprctl activewindow -j | .pid` == the session's `TERMINAL_WINDOW_PID`
   — the terminal is the focused window.
   *(This single check also covers Hyprland **groups** for free: the active window is by definition the visible/active group tab. A grouped terminal that isn't the front tab simply isn't `activewindow`, so it reads as unfocused — exactly what we want.)*
2. If `TMUX` is set: `tmux display-message -t <TMUX_PANE> -p '#{pane_active}|#{window_active}'` is `1|1`
   — the active pane of the active tmux window.
3. *(Implicit)* the tmux session is the one displayed in that focused terminal — guaranteed by 1+2 together on a local host.

This logic is lifted almost verbatim from the existing, working `configs/claude/scripts/notify-if-unfocused.sh` (lines 66–81) — we are extracting and reusing it, not inventing it.

#### Input 3 — SSH (remote) sessions

A session running on a remote host can't be seen by the local data sources above: its `sessions/*.json`, its `/proc`, and its tmux all live on the remote machine, while the **window** you look through is local. Focus for a remote session is therefore a logical AND of one local fact and one remote fact:

> **focused(remote)** = *the locally-focused Hyprland window is the terminal SSH'd into that host* **AND** *on the remote host, that session's tmux pane is the active pane of the active window of an attached tmux client*.

**Transport — decision point D3.** Recommended: **SSH-pull**. The local aggregator runs `ssh <host> claude-mon collect`, which prints that host's sessions as JSON (status + per-session tmux focus bits, computed on the remote where tmux actually lives). No daemon to install on remotes; reuses your existing SSH config. Alternative: a tiny push/HTTP daemon per remote (lower latency, more moving parts). Recommend pull for v1; remotes polled on a slower cadence (~5 s) and cached.

**Window↔host matching — decision point D4.** To decide whether the focused local window is "the SSH terminal for host X", recommended: walk the process descendants of the focused window's PID, find an `ssh` child, and parse its destination host. Robust and needs no setup. Fallback: a terminal-title convention (`ssh: <host>`) set on connect. Recommend process-tree detection, title as fallback.

**What `collect` reports per remote session:** `sessionId, host, cwd, status, updatedAt, tmux_pane_active, tmux_window_active, tmux_attached`. It deliberately does **not** try to evaluate window focus — that's local-only and the aggregator's job.

---

### Structure I'll create

One self-contained Python file (zero dependencies, `uv run` shebang — same pattern as `configs/bin/port-dash`), symlinked to `~/.local/bin/claude-mon` via `install.conf.yaml`.

- **`configs/bin/claude-mon`** — the whole tool. Subcommands:
  - `claude-mon collect` — *In:* this host's `~/.claude/sessions/*.json` + `/proc` + local `tmux`. *Out:* JSON list of this host's sessions with status + tmux focus bits. Safe to invoke over SSH; does no Hyprland/window reasoning.
  - `claude-mon status` — *In:* local `collect` + `ssh <host> collect` for each configured remote + live `hyprctl activewindow` + window↔ssh mapping. *Out:* every session with its computed state (running/pending/idle/stale), as a table (default) or `--json`.
  - `claude-mon waybar` — *Out:* one line of Waybar JSON, e.g. `{"text":"▲2 ●1","class":"pending","tooltip":"…per-session list…"}`. `class` reflects the worst state present (pending > running > idle) for colouring.
- **`configs/claude-mon/hosts.toml`** *(optional)* — list of remote hosts to poll. Empty/absent ⇒ local-only.
- **Waybar wiring** — add a `custom/claude` module to `configs/waybar/modules.json` (mirroring the existing `custom/focus`: `return-type:"json"`, `restart-interval`) and place it in `configs/waybar/config.jsonc`. Reuse the PATH-shim header from `waybar-focus.sh` so Waybar's locked PATH finds `jq`/`hyprctl`.

#### Refresh model
Poll-based for simplicity: Waybar re-runs `claude-mon waybar` every ~2 s (local sources are cheap file/IPC reads); remote hosts polled every ~5 s with a short cache to keep SSH cost down. Event-driven (Hyprland `socket2` + filesystem watch on the sessions dir) is noted as a later optimization, not v1.

---

### Rendering surfaces — decision point D2

Which surface(s) do you want first?

- **Waybar badge** (recommended primary) — always-visible count + colour on your bar; tooltip lists each session `host/project → state`.
- **CLI table** (`claude-mon status`) — for a terminal glance / scripting; comes essentially for free.
- **HTTP dashboard** — a `port-dash`-style page aggregating all hosts. Best for the multi-machine view but the most work.

Recommendation: ship **Waybar badge + CLI table** first (they share all the logic), add the HTTP dashboard in a second pass if the badge isn't enough for the SSH/multi-host case.

---

### What I'll reuse (not rebuild)

| Need | Reused from |
|---|---|
| Running/stopped status | `~/.claude/sessions/<pid>.json` `status` field (Claude writes it already) |
| Focus rule (window + tmux + group) | `configs/claude/scripts/notify-if-unfocused.sh` lines 66–81 |
| Zero-dep Python single-file tool | `configs/bin/port-dash` (`uv run` shebang) |
| Waybar custom-module wiring + PATH shim | `configs/waybar/modules.json` `custom/focus` + `configs/hypr/scripts/waybar-focus.sh` |
| Hyprland active-window / clients queries | `hyprctl activewindow -j`, `hyprctl clients -j` (used throughout `configs/hypr/scripts/`) |

---

### Tests I'll write first

Pure state-machine logic is unit-testable by feeding fixture inputs (no live desktop needed):

- `TestState_BusyStatus_IsRunning` — `status:busy` ⇒ running, regardless of focus.
- `TestState_Stopped_Unfocused_IsPending` — `status:idle` + not focused ⇒ pending.
- `TestState_Stopped_Focused_IsIdle` — `status:idle` + focused ⇒ idle.
- `TestFocus_RequiresWindowAndTmuxAndTab` — focused only when window PID matches **and** tmux `pane_active&&window_active`; flipping any one to 0 ⇒ unfocused.
- `TestFocus_GroupedNonActiveTab_IsUnfocused` — terminal grouped but not the front tab ⇒ unfocused.
- `TestStale_DeadPid_IsDropped` — session file with no live `/proc/<pid>` ⇒ excluded.
- `TestStale_BusyButOld_IsStale` — `busy` with `updatedAt` past threshold ⇒ stale, not running.
- `TestRemote_FocusedOnlyWhenSshWindowActiveAndRemotePaneActive` — remote session focused only when local SSH window is active **and** remote tmux pane is active; either alone ⇒ pending.

---

### Does NOT (explicit scope boundary)

- Does **not** replace the existing `notify-if-unfocused.sh` ntfy push hook. The monitor is the *at-a-glance visual*; the hook stays as the *push*. (They can later share the extracted focus helper.)
- Does **not** control sessions — read-only. No focusing/killing/sending input in v1.
- Does **not** add a Claude Code hook — status comes from the files Claude already writes.
- Does **not** persist history, metrics, or a timeline.
- Does **not** add authentication to any HTTP surface — LAN-only, same posture as `port-dash`.
- Does **not** install anything on remote hosts beyond the single `claude-mon` script (needed there only for the `collect` subcommand).

---

### Open decisions for your review

| # | Decision | My recommendation |
|---|---|---|
| **D1** | `busy` + focused → running or idle? | **running** (work signal wins) |
| **D2** | Which rendering surface(s) first? | **Waybar badge + CLI table**; HTTP dashboard later |
| **D3** | SSH transport | **SSH-pull** (`ssh host claude-mon collect`), no remote daemon |
| **D4** | Map focused window → SSH host | **process-tree `ssh` detection**; title convention as fallback |
| **D5** | "busy but stale" timeout | **120 s** |
| **D6** | Remote host list source | small **`hosts.toml`** (recommend) vs parse `~/.ssh/config` |

---

**Ready for your review.** Tell me which way to go on D1–D6 (or "defaults are fine"), and I'll come back with the implementation following the unattended workflow.
