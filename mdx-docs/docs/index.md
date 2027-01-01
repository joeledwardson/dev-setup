---
pageType: doc
title: "Joel's Dev Setup"
---

# Joel's Dev Setup

Notes, configs and references from building out a NixOS workstation.

This is a living document — equal parts technical reference and developer journal.

## Current agent tools

- **[Paseo](https://worker-paseo.joels-netflix.com)** opens coding-agent sessions on worker207.
- **[OpenCode Dashboard](https://worker-usage.joels-netflix.com)** shows sessions, tool calls and token usage from OpenCode, Claude Code and Codex on worker207.

The older [orchestration research](/appendix/adr/001-claude-code-orchestration) records tools we considered and trialled. Its Agent of Empires recommendation is historical; that service has been removed from the current Nix configuration.

## What's here

- **[Dev Log](/dev-log/)** — Notes by month, with bookmarks to the useful bits.
- **[ADR-015 — observability landscape](/appendix/adr/015-observability-landscape)** — What each monitoring tool does and how they compare.
- **[ADR-001 — orchestration](/appendix/adr/001-claude-code-orchestration)** — Architecture decision record with Mermaid diagrams.

## Repo

Config files, dotfiles and scripts live at [github.com/joeledwardson/dev-setup](https://github.com/joeledwardson/dev-setup).
