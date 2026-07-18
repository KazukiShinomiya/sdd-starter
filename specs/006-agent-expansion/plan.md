# 技術設計: エージェント対応の拡充(Windsurf / Codex CLI / opencode / Qwen Code)

> **段階**: ④ Plan(どう作るか)
> **対応する仕様**: `./spec.md`(ステータス: Clarified・生きた未解決なし)
> **作成日**: 2026-07-18
>
> 入口形式の根拠は `./research.md`(公式文書との照合記録・AC-1.4 の実体)。

---

## 1. 技術スタック

| 領域 | 選択 | 理由 |
|------|------|------|
| 入口ファイル | Markdown + YAML frontmatter(3種)/ SKILL.md(Codex) | 各エージェントの公式現行形式(research.md)。新規依存ゼロ |
| 検査 | bash + Windows PowerShell 5.1(既存 check.{sh,ps1} の拡張) | 両肺主義。新ツールは導入しない |
| 回帰テスト | 既存 test-gates.{sh,ps1} への欠陥注入ケース追加 | 既存方式(実物コピーへのその場改変)に追従 |

## 2. アーキテクチャ概要

既存の「1エージェント = 1入口ディレクトリ、全入口は prompts/*.md への薄い参照」を
そのまま4方向に複製する。ロジックの追加はゼロ。

```
prompts/*.md(真実の源・11本・不変)
  ├─ .claude/commands/<cmd>.md          (既存)
  ├─ .cursor/commands/<cmd>.md          (既存)
  ├─ .github/prompts/<cmd>.prompt.md    (既存)
  ├─ .gemini/commands/<cmd>.toml        (既存)
  ├─ .windsurf/workflows/<cmd>.md       (新・平坦型)
  ├─ .opencode/commands/<cmd>.md        (新・平坦型)
  ├─ .qwen/commands/<cmd>.md            (新・平坦型)
  └─ .agents/skills/<cmd>/SKILL.md      (新・ネスト型/Codex)
```

## 3. データモデル

エンティティは「入口ファイル」のみ。新規 44 ファイル(11 コマンド × 4 エージェント。
Codex はフォルダ 11 個 + SKILL.md 11 本)。

## 4. インターフェース / 契約

### 入口ファイルの内容(コマンド specify の例)

- **Windsurf** `.windsurf/workflows/specify.md` — 引数プレースホルダの公式仕様が無いため
  Cursor と同じ「後続文を要求として扱う」方式:

  ```markdown
  ---
  description: 機能の仕様(何を・なぜ)を作成する。実装には立ち入らない
  ---
  `prompts/specify.md` を読み、その手順に厳密に従って実行せよ。
  このコマンドに続けて書かれた内容(作りたい機能・解決したい課題)を要求として扱う。
  ```

- **opencode** `.opencode/commands/specify.md` — `$ARGUMENTS` を使用(Claude 入口と同型):

  ```markdown
  ---
  description: 機能の仕様(何を・なぜ)を作成する。実装には立ち入らない
  ---
  `prompts/specify.md` を読み、その手順に厳密に従って実行せよ。

  要求: $ARGUMENTS
  ```

- **Qwen Code** `.qwen/commands/specify.md` — `{{args}}` を使用(Gemini の TOML と同じ
  プレースホルダ・形式だけ Markdown):

  ```markdown
  ---
  description: 機能の仕様(何を・なぜ)を作成する。実装には立ち入らない
  ---
  `prompts/specify.md` を読み、その手順に厳密に従って実行せよ。

  要求: {{args}}
  ```

- **Codex** `.agents/skills/specify/SKILL.md` — name/description 必須。description に
  「明示要求時のみ」の絞りを書く(共有規約ディレクトリのため誤トリガー防止・
  自律実行の禁則との整合):

  ```markdown
  ---
  name: specify
  description: ユーザーが機能の仕様(何を・なぜ)の作成を明示的に求めたときだけ使う。実装には立ち入らない。
  ---
  `prompts/specify.md` を読み、その手順に厳密に従って実行せよ。
  ユーザーの要求(作りたい機能・解決したい課題)を入力として扱う。
  ```

description 文言は各 prompts/*.md の冒頭説明(既存入口の description と同一)を流用する。

### 検査の契約(check.{sh,ps1} 両肺)

- 平坦型3種は既存関数をそのまま呼ぶ:
  `check_agent "windsurf" ".windsurf/workflows" ".md"` /
  `check_agent "opencode" ".opencode/commands" ".md"` /
  `check_agent "qwen" ".qwen/commands" ".md"`(check_self_ref も同様)
- ネスト型(Codex)は専用関数を追加:
  `check_agent_nested "codex" ".agents/skills" "SKILL.md"` —
  `dir/*/SKILL.md` を走査し、**フォルダ名**の集合を prompts/ と照合。
  `check_self_ref_nested` はフォルダ名と同名の `prompts/<name>.md` 参照を検査
- 入口→prompts リンク切れ走査の対象ディレクトリに
  `.windsurf .opencode .qwen .agents` を追加

### 回帰テスト(test-gates.{sh,ps1})

- 追加ケース: ①平坦型代表(windsurf)の入口1本を削除 → 「コマンド集合が prompts/ と
  不一致」NG ②ネスト型(codex)のスキルフォルダ1個を削除 → 同 NG
  (既存ケース1〜3が claude 代表で入口検査族を守る方式に追従。新規はネスト型という
  新経路を持つ codex と、平坦型の新ラベル代表1種で足りる)

### ドキュメント・版数

- README「対応エージェント」を8種に更新(各入口の場所・呼び出し方)
- TEMPLATE_VERSION 1.0.0 → 1.1.0(後方互換の機能追加)+ CHANGELOG 追記(AC-3.2)

## 5. 主要な設計判断

- **判断1: Codex は `.agents/skills/<cmd>/SKILL.md`(公式現行の skills)** ←
  却下した代替案: (a) `.codex/skills/`(検索結果由来のパス。公式文書の現行記載は
  `.agents/skills`——一次情報を正とする。research.md「訂正」参照)
  (b) カスタムプロンプト(公式に deprecated かつグローバル専用でリポジトリ内配布不可
  = AC-1.3 違反)
- **判断2: ネスト型は専用関数 `check_agent_nested` を追加** ← 却下:
  (a) `check_agent` の引数を増やして両対応(条件分岐で可読性が落ち、平坦型4種の
  既存呼び出しにリスクが及ぶ) (b) Codex を検査対象外にする(入口の増加が死角になり
  US-2 に反する)
- **判断3: Windsurf の frontmatter は `description` のみ** ← 却下: 非公式プレースホルダや
  未文書化フィールドの使用(公式スキーマ未記載のため、文書に無いものは書かない =
  AC-1.3 の「現行文書準拠」に忠実)。引数は Cursor 方式の後続文で受ける
- **判断4: Qwen は Markdown 形式** ← 却下: Gemini と同じ TOML(公式が非推奨と明示・
  検出時に移行を促される。AC-1.3 違反)
- **判断5: Codex の description に「明示的に求めたときだけ」を明記** ← 却下: 既存入口と
  同一の description 流用のみ(`.agents/skills` は自動選択があり得るため、絞りが無いと
  タスク内容次第で勝手に段階が走り、自律実行の禁則に抵触しうる)
- **判断6: 回帰テストは代表2種(windsurf + codex)の追加に留める** ← 却下: 4種×3検査の
  全組み合わせ(既存も claude 代表1種で族を守る方式。網羅は冗長で、検査ロジックが
  同一関数である以上、増分の検証価値はネスト型の新経路に集中している)

## 6. Constitution Check(憲法適合チェック)

> `memory/constitution.md` は雛形のため、AGENTS.md「憲法の扱い」の運用原則5つに照合。

- [x] **両肺主義**: check / test-gates の拡張は bash と PowerShell に同時に刻む
- [x] **ゼロ依存**: 追加は Markdown ファイルと既存スクリプトの拡張のみ
- [x] **真実の源は prompts/**: 入口44本はすべて参照のみ。ロジックの複製ゼロ
- [x] **1機能 = 1ブランチ = 1 PR**: ブランチ `006-agent-expansion`
- [x] **自律実行の禁則**: 段階遷移の自動化なし。Codex の自動選択リスクは判断5で絞る

違反なし(複雑さの正当化表は不要)。

## 7. リスクと未確定事項

- **リスク1: Windsurf の frontmatter スキーマが公式未記載** — 最小(`description` のみ)で
  作り、未文書化フィールドに依存しない。12,000 字制限は入口数行なので無関係。
- **リスク2: `.agents/skills` は共有規約で、他エージェントも読み得る** — description の
  絞り(判断5)で誤トリガーを抑える。実機挙動は検証しない(spec §8 Q2 の基準どおり
  文書照合まで)。
- **リスク3: 各社 docs の変動** — research.md に照合日と URL を記録済み。乖離が
  発覚したら spec を `/amend` で改訂する(005 の R1 と同じ経路)。
