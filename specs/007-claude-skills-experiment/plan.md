# 技術設計: 限定 skill 実験(/status・/analyze の Claude skills 展開)

> **段階**: ④ Plan(どう作るか)
> **対応する仕様**: `./spec.md`(ステータス: Clarified・生きた未解決なし)
> **作成日**: 2026-07-18
>
> skills の仕様根拠は `./research.md`(公式文書照合・2026-07-18)。

---

## 1. 技術スタック

| 領域 | 選択 | 理由 |
|------|------|------|
| 入口 | `.claude/skills/<name>/SKILL.md`(Markdown + YAML frontmatter) | Claude Code の公式プロジェクトスコープ skills。新規依存ゼロ |
| 検査 | 変更なし | AC-3.1(検査結論の不変)のとおり。skills はゲート対象外(spec Out of Scope) |

## 2. アーキテクチャ概要

```
prompts/status.md・prompts/analyze.md(真実の源・不変)
  ├─ .claude/commands/{status,analyze}.md   (既存・11コマンド集合の一部として維持)
  └─ .claude/skills/{status,analyze}/SKILL.md (新・同名 skill がコマンドより優先される)
```

- 既存コマンド11本はそのまま(check の集合一致ゲートの前提を崩さない)。
- 同名 skill の追加により、Claude Code では /status・/analyze の実体が skill 側になり、
  モデルの文脈判断による自発起動が加わる。他エージェントは skills を読まないので無風。

## 3. データモデル

エンティティは SKILL.md 2本のみ。

## 4. インターフェース / 契約

- **`.claude/skills/status/SKILL.md`**:

  ```markdown
  ---
  description: specs/ 全体の進捗(各機能が spec/plan/tasks/実装のどの段階か)を一覧化する。ユーザーが進捗・状況・どこまで進んだかを尋ねたときや、文脈上その俯瞰が有用なときに使う。読み取り専用。
  ---
  `prompts/status.md` を読み、その手順に厳密に従って実行せよ。
  対象(任意): $ARGUMENTS(省略時は specs/ 全件)
  ```

- **`.claude/skills/analyze/SKILL.md`**:

  ```markdown
  ---
  description: 仕様・設計・タスク(spec/plan/tasks)の整合性を横断検証する。ユーザーが整合性・矛盾・抜け漏れの確認を求めたときや、文脈上その検証が有用なときに使う。監査対象は読み取り専用。
  ---
  `prompts/analyze.md` を読み、その手順に厳密に従って実行せよ。
  対象(任意): $ARGUMENTS(省略時は最新の specs/NNN-*)

  ただしレポートの保存(specs/NNN-*/analyze-report.md への書き込み)は、
  保存の前に必ずユーザーの承認を求めること。承認が得られるまで書き込まない
  (検証と結果の表示までは承認不要)。この skill を起点に他の SDD 段階
  (specify/plan/tasks/implement 等)を起動しない。
  ```

- **CLAUDE.md**: 「限定 skill 実験(specs/007)」の節を追加——存在・2コマンド限定の理由
  (2026-06-05 の決着)・自発起動の範囲(2コマンドの実行まで・段階遷移の起動禁止)・
  analyze の保存前承認・戻し方(`.claude/skills/` の削除のみで完全復元)。

## 5. 主要な設計判断

- **判断1: skill 名は既存コマンドと同名(status / analyze)** ← 却下した代替案:
  別名(sdd-status 等)——公式仕様で「同名は skill がコマンドより優先」と定義されており、
  同名なら /status の入口が skill に一本化されつつユーザー体験は不変(同じ prompts を
  読む薄いラッパ)。別名だと入口が二重に見え、コマンド側は自発起動なしのまま残る分裂が
  起きる。
- **判断2: frontmatter は description のみ・呼び出し制御フィールドは使わない** ← 却下:
  `disable-model-invocation: true`(自発起動を殺し、実験の核心である使い勝手の観測が
  できない——spec §8 Q2 の確定に反する)。
- **判断3: analyze の保存前承認は SKILL.md 本文に明記** ← 却下: prompts/analyze.md 側への
  記載(真実の源に Claude 固有の実験条件を書くことになり、他エージェントの挙動まで
  変えてしまう。Claude 固有は Claude 固有領域に閉じる)。
- **判断4: 品質ゲートは変更しない** ← 却下: skills 用の集合検査追加(2コマンドのみの
  意図的サブセットで、11コマンド全対応前提の入口整合ゲートと構造が合わない。
  なお check の入口リンク切れ走査は `.claude` を再帰走査するため、SKILL.md 内の
  prompts/ 参照が壊れれば既存ゲートが受動的に検知する——追加実装なしで最低限の網は
  掛かる)。
- **判断5: 実機検証は新規セッションで行う** ← 根拠: `.claude/skills/` ディレクトリが
  セッション開始時に存在しない場合、ライブ検知の対象外で再起動が必要(research.md 5)。
  status の発火確認を PR マージ前の条件とする(005 T-60 と同じ「ユーザー実走の報告」方式)。

## 6. Constitution Check(憲法適合チェック)

> `memory/constitution.md` は雛形のため、AGENTS.md「憲法の扱い」の運用原則5つに照合。

- [x] **両肺主義**: 検査ロジック変更なし・両肺の結論不変(AC-3.1)
- [x] **ゼロ依存**: SKILL.md 2本のみ・依存追加なし
- [x] **真実の源は prompts/**: skill は参照のみ。保存前承認の指示は「手順の複製」でなく
  「Claude 固有の実験条件」であり、Claude 固有領域に置く(判断3)
- [x] **1機能 = 1ブランチ = 1 PR**: ブランチ `007-claude-skills-experiment`
- [x] **自律実行の禁則**: 自発起動は読み取り系2コマンドの実行までに限定し、SKILL.md
  本文でも段階遷移の起動を明示的に禁じる(AC-2.1/2.4)。書き込み(保存)は人間の承認で
  ゲート(AC-2.3)

違反なし(複雑さの正当化表は不要)。

## 7. リスクと未確定事項

- **リスク1: 同名 skill の優先が将来の Claude Code 更新で変わる** — 公式文書に明記された
  挙動(research.md 4)を根拠とし、URL と照合日を記録済み。変われば /amend で追う。
- **リスク2: 自発起動の頻度が過剰/過少で使い勝手を損なう** — description の文言で調整
  可能。実験の観測対象そのものなので、観測記録を tasks の完了条件に含める。
- **リスク3: analyze の自発起動が保存承認を飛ばす** — SKILL.md 本文に禁止を明記(判断3)。
  万一飛ばしても、保存先は specs/ 配下で git 管理下・可逆。
