# CHANGELOG — テンプレの版数記録

下流（このテンプレを土台にしたプロダクト）が、テンプレ側の進化——特に品質ゲートの追加・変更——を
**気づき・選び・取り込む**ための記録だ。版はルートの `TEMPLATE_VERSION` と常に一致させる。
取り込みの手順は [docs/adopting.md の §6](./docs/adopting.md) を見よ。

**版の上げ方**（semver）:

- **メジャー**: 成果物の骨格（テンプレの必須見出し等）やゲートの互換を壊す変更。下流は取り込みに際して自分の成果物の追従が要る。
- **マイナー**: ゲート・コマンド・スクリプトの追加。取り込めばそのまま恩恵になる。
- **パッチ**: 修正・文言。無条件に取り込んでよい。

各版に **「下流への影響」を必ず1行** 書く。

---

## 1.1.0 — 2026-07-18

対応エージェントを8種に拡充（specs/006）:

- 新規入口 44 本: Windsurf（`.windsurf/workflows/*.md`）/ opencode（`.opencode/commands/*.md`）/
  Qwen Code（`.qwen/commands/*.md`・TOML でなく現行標準の Markdown）/
  Codex（`.agents/skills/<cmd>/SKILL.md`・skills 形式。カスタムプロンプトは公式非推奨のため不採用）。
  いずれも `prompts/*.md` を参照する薄いラッパのみ（ロジック複製ゼロ）。
- 品質ゲート両肺を8エージェント対応に拡張: 平坦型は既存 `check_agent`/`check_self_ref` の
  呼び出し追加、ネスト型（Codex）は `check_agent_nested`/`check_self_ref_nested` を新設。
  リンク切れ走査の対象に新4ディレクトリを追加。
- ゲート回帰テストに欠陥注入2ケース追加（windsurf 入口欠落・codex スキルフォルダ欠落）＝
  欠陥15ケース + 後方互換1。
- 入口形式の根拠（公式文書との照合記録）は `specs/006-agent-expansion/research.md`。

下流への影響: マイナー（機能追加・後方互換）。取り込めば新4エージェントからも同じ
ワークフローが使える。既存4エージェントの入口・prompts/ に変更なし。

## 1.0.0 — 2026-07-14

初の版数付け。この時点のテンプレの到達点:

- コマンド11種 × 4エージェント入口（Claude / Cursor / Copilot / Gemini）。真実の源は `prompts/`。
- ヘルパ（採番・文脈更新）と品質ゲートは bash / PowerShell 両肺。CI は ubuntu + Windows PS 5.1。
- ゲート: 入口整合・入口自己参照・リンク切れ・prompts 構造・テンプレ自己整合・examples 鮮度・
  痕跡の対（§8/§9）・analyze 保存（CRITICAL=0）・段階入口の事前条件（黙殺の禁止）。
- ゲート回帰テスト `test-gates.{sh,ps1}`（欠陥11種の注入で検知能力自体を検証）＋
  静的検査（shellcheck / PSScriptAnalyzer）。
- Claude Code フックによる check 自動実行（`.claude/settings.json`。他エージェントは手動実行で同結論）。

下流への影響: 起点となる版。ここより古い clone は git log で差分を確認のこと。
