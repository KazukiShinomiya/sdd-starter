# 調査記録: 新4エージェントの入口形式(公式文書照合)

> **対応する仕様**: `./spec.md`(AC-1.3 / AC-1.4 の照合記録)
> **照合日**: 2026-07-18
> **方法**: 各エージェントの公式文書(一次情報)を取得して形式・配置・呼び出しを確認。
> 検索エンジンの要約は参考に留め、確定は公式文書本文のみを根拠とする。

---

## 1. Windsurf (Cascade Workflows)

- **一次情報**: https://docs.devin.ai/desktop/cascade/workflows
  (docs.windsurf.com からの公式リダイレクト先)
- **配置**: `.windsurf/workflows/*.md`(ワークスペース配下。git ルートまでの親も検索される)
- **形式**: Markdown。タイトル・説明・手順の並び。frontmatter の公式スキーマは
  文書に明記なし(最小の `description` のみ使う。→ plan 判断3・リスク1)
- **呼び出し**: `/[ワークフロー名]`(ファイル名がコマンド名)
- **引数**: 公式のプレースホルダ仕様なし → Cursor と同じ「続けて書かれた内容を要求として
  扱う」方式で受ける
- **制限**: 1ファイル 12,000 文字まで(入口は数行なので余裕)

## 2. opencode (Commands)

- **一次情報**: https://opencode.ai/docs/commands/
- **配置**: `.opencode/commands/*.md`(プロジェクト)。`~/.config/opencode/commands/` は
  グローバル
- **形式**: Markdown + YAML frontmatter。`description` / `agent` / `model` / `subtask` は
  すべて任意。本文がプロンプトテンプレート
- **呼び出し**: `/ファイル名`(拡張子除く)
- **引数**: `$ARGUMENTS`(全引数)・`$1` 等(位置)。`!`cmd`` と `@path` の埋め込みもあるが
  入口では使わない

## 3. Qwen Code (Custom Commands)

- **一次情報**: https://qwenlm.github.io/qwen-code-docs/en/users/features/commands/
- **配置**: `<project>/.qwen/commands/*.md`(プロジェクト優先)。`~/.qwen/commands/` は
  グローバル
- **形式**: **Markdown が現行標準**(YAML frontmatter に `description`)。
  **TOML は非推奨**(検出時に移行を促される)——Gemini と同型だと思い込んで TOML で
  作ってはならない
- **呼び出し**: `/ファイル名`。サブディレクトリは `:` 区切り(`git/commit.md` → `/git:commit`)
- **引数**: `{{args}}`(自動シェルエスケープ)

## 4. Codex (Skills)

- **一次情報**: https://learn.chatgpt.com/docs/build-skills
  (developers.openai.com/codex/skills からの公式リダイレクト先)
- **配置**: **`$REPO_ROOT/.agents/skills/<スキル名>/SKILL.md`**(リポジトリスコープ)。
  ほかユーザー(`$HOME/.agents/skills`)・管理者・システムの各スコープあり
- **形式**: SKILL.md = YAML frontmatter(`name`・`description` **必須**)+ 命令本文。
  `description` は「いつ使うか/いつ使わないか」を明記する規約
- **呼び出し**: `$` でのスキル言及・`/skills` からの明示選択・タスクが description に
  合致したときの自動選択
- **引数**: 公式のプレースホルダ仕様なし → 明示要求の文脈をそのまま扱う
- **非推奨情報**: カスタムプロンプト(`~/.codex/prompts/*.md`)は
  https://developers.openai.com/codex/custom-prompts で **deprecated と明示**、かつ
  グローバル専用でリポジトリ内配布不可 → 採用しない(spec §8 Q1)

### 事前調査からの訂正

- 検索結果ベースの事前調査(spec §8 Q1 の前提)では Codex のプロジェクトスキルを
  `.codex/skills/` としていたが、**公式文書の現行記載は `.agents/skills/`**。
  一次情報を正とし、plan は `.agents/skills/` を採用する。
- `.agents/skills/` はエージェント横断の共有規約であり Codex 専用ディレクトリではない。
  他エージェントが同じ場所を読む可能性がある → SKILL.md の `description` に
  「ユーザーが明示的に求めたときだけ」と絞りを書く(自律実行の禁則とも整合)。

---

## 対照表(設計入力)

| エージェント | 配置 | 1コマンド | frontmatter | 引数 |
|--------------|------|----------|-------------|------|
| Windsurf | `.windsurf/workflows/` | `<cmd>.md` | (最小: description) | なし(後続文) |
| opencode | `.opencode/commands/` | `<cmd>.md` | description(任意) | `$ARGUMENTS` |
| Qwen Code | `.qwen/commands/` | `<cmd>.md` | description(任意) | `{{args}}` |
| Codex | `.agents/skills/` | `<cmd>/SKILL.md` | name+description(必須) | なし(文脈) |

平坦型(1コマンド=1ファイル)が3種、ネスト型(1コマンド=1フォルダ)が Codex のみ。
