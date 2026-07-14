# AGENTS.md - Project context (shared memory for AI agents)

<!-- All agents (Claude / Cursor / Copilot / Gemini, etc.) read this persistent
     context. The AUTO block below is maintained by scripts/update-agent-context
     on every /plan. Anything OUTSIDE the AUTO markers is yours to edit by hand
     and is preserved across updates. -->

<!-- AUTO:BEGIN (managed by scripts/update-agent-context; manual edits here are overwritten) -->
## Active tech stack

- bash
- Windows PowerShell 5.1
- GitHub Actions (ubuntu + windows)
- shellcheck / PSScriptAnalyzer (CI lint)
- Claude Code hooks (PostToolUse)

## Recent changes

- 002-claude-hooks-automation: 構造対象パスへの書き込み直後に check.sh を自動実行するフックを .claude/settings.json に追加
- 001-gate-self-verification: 検証ゲートの自己検証: NG注入の回帰テスト + 静的検査を CI に追加
<!-- AUTO:END -->
