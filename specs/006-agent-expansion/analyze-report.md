# 整合性検証レポート: 006-agent-expansion

> **段階**: ⑥ Analyze(整合性検証)
> **実施日**: 2026-07-18
> **対象**: `./spec.md`(Clarified) / `./plan.md` / `./tasks.md` / 運用原則(AGENTS.md
> 「憲法の扱い」——`memory/constitution.md` は雛形のため)

---

## 照合結果

### 1. 網羅性(spec → plan → tasks)

spec の全 AC(AC-1.1〜1.4 / AC-2.1〜2.3 / AC-3.1〜3.2)は plan §4 で設計され、
tasks のトレーサビリティ表で全てタスクに対応している。未カバーの AC なし。

### 2. 過剰(スコープ外の混入)

plan / tasks に spec に無い作業は見当たらない。版数更新(T-51)は AC-3.2、
research.md(T-01)は AC-1.4 に根拠を持つ。AGENTS.md 更新は plan 段階自身の
出力であり作業タスクではない。

### 3. 整合(用語・前提・数量)

- コマンド数 11・新規入口 44 本(11×4)・エージェント計 8 種は三者で一致。
- 配置パス(`.windsurf/workflows` / `.opencode/commands` / `.qwen/commands` /
  `.agents/skills/<cmd>/SKILL.md`)は plan §2/§4・research.md 対照表・tasks の
  各タスクで一致。
- `check_agent_nested` 等の関数名は plan §4 と tasks T-30 で一致。

### 4. 憲法適合

plan §6 は運用原則5つ全てに適合(違反なし・正当化表不要)。Codex の自動選択と
自律実行の禁則の緊張は plan 判断5(description の絞り)で扱われており、黙殺はない。

### 5. 未解決・依存

spec に生きた `[NEEDS CLARIFICATION]` なし(2件とも §8 で確定・AC に参照つき)。
tasks の依存に循環なし・宙に浮いたタスクなし。

## 指摘

INFO spec:§8 Q1 — Q1 確定時の事前調査は Codex の配置を `.codex/skills` と想定していたが、plan 段階の一次情報照合で `.agents/skills` に訂正された
- なぜ問題か: 確定内容と実装位置が食い違って見える余地がある。ただし Q1 の確定は
  「skills 形式で対応する」であり配置パスに依存しないため、仕様の改訂(/amend)は
  不要。訂正の経緯は research.md「事前調査からの訂正」に記録済み。
- 推奨対応: 対応不要(本レポートでの明示をもって追跡とする)。

INFO tasks:T-20 — リンク切れ・取り違え検査(AC-2.2)の新ディレクトリ分には専用の回帰ケースを追加しない
- なぜ問題か: 回帰の網が張られるのは集合不一致(AC-2.1/2.3)のみで、AC-2.2 の
  新ディレクトリ分は既存ケース(claude 代表)による族カバーに依る。これは plan 判断6
  (族代表方式)の意図的な選択であり、検査ロジック自体は全エージェント同一関数を通る。
- 推奨対応: 対応不要(意図的省略の記録)。実装後に手動で1度、新ディレクトリの
  参照破壊が NG になることを確認できればなお良い(任意)。

## 再検証(2026-07-18・implement 完了後)

implement 段階の進捗更新で tasks.md が変化し、鮮度ゲートが陳腐化を検知したため再照合。
差分は進捗マーク(`[ ]`→`[x]`)と T-20/T-30/T-31 の実施記録のみで、タスクの定義・依存・
完了の定義・トレーサビリティ表に変更なし。spec / plan は内容ハッシュ不変。
初回の照合結果と指摘(INFO 2件)はそのまま有効。

## 再検証2(2026-07-18・着地時)

T-52 完了記録(CI 緑の事実)と spec ステータスの Implemented 化で tasks.md / spec.md が
再度変化。いずれも進捗・状態の記録のみで、要求・AC・設計・タスク定義に変更なし。
照合結果と指摘は引き続き有効。

## サマリ

CRITICAL なし。着手を妨げる問題は無い。

ANALYZE-INPUTS spec=3d6d24ebb88be4e6bdf7aa14ab8de0dbb9f6b72b plan=f5767032e5211ded401e9faf8588c9bbdce02856 tasks=08fe475a6e3f74d89b317a1244ca37cf28f68e60
ANALYZE-SUMMARY critical=0 warning=0 info=2
