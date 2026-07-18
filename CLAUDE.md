# CLAUDE.md

Claude Code がこのリポジトリで作業するときの文脈。これは仕様駆動開発（SDD）テンプレートだ。
このファイルは **Claude 固有の運用指針** に絞る。エージェント非依存の文脈は `AGENTS.md`、
ロジックの本体は `prompts/*.md` にある（下記）。

> このテンプレートを使って自分のプロダクトを作る場合は、このファイルを差し替えてよい。
> ここに書くのは「SDD テンプレートとして作業する」ための指針であって、下流プロダクトの
> ルールではない。移行の全体手順は [`docs/adopting.md`](./docs/adopting.md) を参照。

## 共有文脈（全エージェント共通）

@AGENTS.md

`AGENTS.md` が技術スタックと最近の変更を蓄積する永続文脈だ（`AUTO:BEGIN`〜`AUTO:END` は
`/plan` が機械更新する）。Cursor / Copilot / Gemini も同じ `AGENTS.md` を読む。

## このプロジェクトの核（変更時に守る）

- **真実の源は `prompts/*.md`**。各エージェントの入口（`.claude/commands/` 等）は、対応する
  prompt を読むだけの薄いラッパだ。ロジックを二重に書かない。
- **ワークフロー**: `constitution` → `specify` →〔`clarify`〕→ `plan` → `tasks` →〔`analyze`〕→
  `implement`。各段階は検証可能な Markdown 成果物を残し、次段階の入力になる。人間に断りなく
  段階を飛ばして先へ進めない。
- **1機能 = 1ブランチ = 1 PR**。`scripts/new-feature.{sh,ps1}` が次の連番で `specs/NNN-*/` を作り、
  機能ブランチを切る。
- **品質ゲートは両肺主義**。検査ロジックは bash と PowerShell に同じものを刻み、CI で両 OS を回す。
  構造に触れる変更の前後で `bash scripts/check.sh`（Windows は `.\scripts\check.ps1`）を通す。

## Claude 固有の運用指針

- **サブエージェント委譲**: 重い `/analyze`・`/implement` で対象が大きいときは、コンテキスト保全と
  独立検証のためサブエージェントに委譲してよい。ただし **`spec.md` / `plan.md` / `tasks.md`
  （真実の源）への書き込みは親が一元管理する**。サブエージェントには読み取り・分析・限定的な実装を
  任せ、成果物への最終統合は親が担う。これにより複数の書き手が真実の源を奪い合う事態を防ぐ。
- **prompts/ はエージェント非依存に保つ**。サブエージェント等の Claude 固有概念を `prompts/*.md` に
  書かない。それらはこの `CLAUDE.md` に留め、`prompts/` はどのエージェントでも同じ結果を出す
  真実の源であり続ける。
- **構造変更の自動検査（フック）**: `.claude/settings.json` の PostToolUse フックが、あらゆる
  Write / Edit の直後に `check.sh` を自動実行する（`${CLAUDE_PROJECT_DIR}` 起動・セッションの
  CWD に依らず発火する。発火条件でのパス絞り込みは、その照合が CWD 相対で静かな不発火を生む
  ため廃止——specs/005）。検査は読み取り専用・実測 ~1秒。検査が NG なら
  その内容がエージェントに即時フィードバックされるので、その場で直してから先へ進むこと。
  - **品質ゲートの本体はあくまで `check.{sh,ps1}` と CI 側**。フックは気づきを前倒しする便利装置で、
    Cursor 等フックの無い環境でも手動実行で同じ結論に至る（この退路を壊さない）。
  - 検査は読み取り専用。**段階遷移（specify → plan 等）の自動起動はしない**——それは唯一の禁則だ。
  - 前提は bash（Windows は Claude Code 標準の Git Bash）。個人環境でこの自動化だけ切りたければ、
    `.claude/settings.local.json`（gitignore 済み）に `"disableAllHooks": true` を書く。
- **限定 skill 実験（specs/007）**: `.claude/skills/` に **status / analyze の2つだけ**を
  同名 skill として展開している。同名 skill はコマンドより優先されるため、Claude Code では
  `/status`・`/analyze` の実体が skill 側になり（同じ `prompts/*.md` を読む薄いラッパゆえ
  結論は不変）、文脈上有用ならモデル判断の**自発起動**が加わる。境界は三層:
  ①自発起動が許されるのはこの2コマンドの実行まで（結果を根拠に他の SDD 段階を起動しない）
  ②analyze のレポート保存は**保存前にユーザーの承認**を得る（読み取りは skill の自由・
  書き込みは人間の承認）③他9コマンドは skill 化しない——全面 skill 化は自律起動が
  SDD の教育的価値と衝突するため見送り済み（2026-06-05 の決着）。戻し方: `.claude/skills/`
  を削除するだけで完全復元。skills は品質ゲートの入口整合検査（11コマンド全対応前提）の
  対象外の意図的サブセット。
