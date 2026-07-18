# タスク分解: エージェント対応の拡充(Windsurf / Codex CLI / opencode / Qwen Code)

> **段階**: ⑤ Tasks
> **対応する設計**: `./plan.md`  |  **対応する仕様**: `./spec.md`
> **作成日**: 2026-07-18
>
> plan.md を、実装可能で検証可能な最小単位に分解する。
> 各タスクは「完了の定義」を持ち、できれば30分〜半日で終わる粒度にする。

---

## 凡例

- `[ ]` 未着手 / `[~]` 進行中 / `[x]` 完了
- **[P]** = 並列実行可能(他タスクと依存せず同時に進められる)
- 各タスクIDは `T-NN`。依存は「依存:」で示す。

> **順序の設計メモ**: 厳密なテスト先行(テスト→実装)を一部調整している。check の拡張を
> 入口作成より先に行うと、PostToolUse フックの毎回検査が以後の全 Write に NG を返し
> 続けて作業が阻害されるため、「入口作成 → 回帰テスト追加(赤の実証: 現行 check は
> 欠陥を検知しない) → check 拡張(緑)」の順で赤→緑を作る。検知能力の退行を防ぐ目的は
> この順でも満たされる。

---

## フェーズ0: 準備

- [x] **T-01** [P] 照合記録(research.md)の完全性確認(AC-1.4)
  - `./research.md` が4エージェント全てについて一次情報 URL・照合日・配置・形式・
    呼び出し・引数を記録していることを確認し、不足があれば補う。
  - 完了の定義: research.md 単体で AC-1.3(現行形式準拠・非推奨不採用)の根拠を
    追跡できる状態になっている。

## フェーズ1: 入口の実装(plan.md §4 の契約どおり)

> 4タスクは互いに独立・並列可能。description は既存入口(.claude/commands 等)の
> 同名コマンドから流用し、本文は「prompts/<cmd>.md を読み従う」参照のみに保つ(AC-1.2)。

- [x] **T-10** [P] Windsurf 入口 11 本(`.windsurf/workflows/<cmd>.md`)
  - frontmatter は `description` のみ。引数は後続文方式(Cursor 同型)。
  - 完了の定義: 11 コマンド全ての .md が存在し、各々が対応する prompts/<cmd>.md を
    参照する。ロジックの複製なし。
- [x] **T-11** [P] opencode 入口 11 本(`.opencode/commands/<cmd>.md`)
  - frontmatter は `description` のみ。引数は `$ARGUMENTS`。
  - 完了の定義: 同上(11 本・参照のみ)。
- [x] **T-12** [P] Qwen Code 入口 11 本(`.qwen/commands/<cmd>.md`)
  - Markdown 形式(TOML は使わない)。引数は `{{args}}`。
  - 完了の定義: 同上(11 本・参照のみ・.toml ファイルを作らない)。
- [x] **T-13** [P] Codex 入口 11 本(`.agents/skills/<cmd>/SKILL.md`)
  - frontmatter は `name` + `description`(必須)。description に「ユーザーが明示的に
    求めたときだけ使う」の絞りを含める(plan 判断5)。
  - 完了の定義: 11 フォルダ全てに SKILL.md が存在し、name がフォルダ名と一致し、
    各々が対応する prompts/<cmd>.md を参照する。

## フェーズ2: 回帰テストの追加と赤の実証

- [x] **T-20** test-gates.{sh,ps1} 両肺に新エージェントの欠陥注入ケースを追加  依存: T-10, T-13
  - **実施記録(2026-07-18)**: ケース15(windsurf 入口欠落)・16(codex フォルダ欠落)を
    両肺に追加。check 拡張前の bash 実行で新2ケースのみ「欠陥を注入したのに check が
    成功した(検知の退行)」で失敗(既存13ケースは緑)=赤の実証完了。
  - ケース: ①windsurf 入口1本削除(平坦型代表) ②codex スキルフォルダ1個削除
    (ネスト型)。いずれも期待 NG は「コマンド集合が prompts/ と不一致」。
  - 完了の定義: bash 肺で新2ケースが **失敗する**(現行 check は新ディレクトリを
    検査しないため欠陥を検知しない)ことを実行結果で確認する(赤の実証。
    PowerShell 肺の赤は環境が無ければ実行不能でよい——緑側は T-31 で確定する)。

## フェーズ3: 検査ゲートの拡張(赤→緑)

- [x] **T-30** check.sh の拡張  依存: T-20
  - **実施記録(2026-07-18)**: check.sh EXIT 0(8エージェント全一致)・test-gates.sh
    全通過(ベースライン+欠陥15+後方互換1)=T-20 の赤が緑に転換。shellcheck は
    ローカル未導入のため CI で確定(既存パターンのみ使用)。
  - 平坦型3種の `check_agent` / `check_self_ref` 呼び出し追加、
    `check_agent_nested` / `check_self_ref_nested` の新設と codex 呼び出し、
    リンク切れ走査対象に `.windsurf .opencode .qwen .agents` を追加。
  - 完了の定義: `bash scripts/check.sh` EXIT 0(8エージェント一致)かつ
    `bash scripts/test-gates.sh` 全ケース緑(T-20 の2ケースが赤→緑に転じる)。
- [x] **T-31** check.ps1 の拡張(両肺同期)  依存: T-30
  - **実施記録(2026-07-18)**: WSL から Windows 側 powershell.exe(実 PS 5.1)を呼び
    ローカル実走——check.ps1 全 OK・test-gates.ps1 全通過(15+1)・PSScriptAnalyzer
    指摘 0 件。完了条件(CI 待ち)を超えてローカルで確定済み。CI は T-52 で最終確認。
  - check.sh と同じ検査を PowerShell 5.1 に刻む。
  - 完了の定義: ローカルに PowerShell 環境があれば check.ps1 / test-gates.ps1 緑。
    無ければ静的に差分を突き合わせた上で、CI の windows ジョブ緑を完了条件とする
    (最終確定は T-52 の CI で)。

## フェーズ4: 仕上げ

- [x] **T-50** [P] README の対応エージェント更新(AC-3.1)  依存: T-10〜T-13
  - 8種の入口の場所・呼び出し方を実物と一致させる。
  - 完了の定義: README の記述と実ディレクトリ構成が一致し、check.sh(README も
    検査対象)が緑。
- [x] **T-51** [P] 版数と変更履歴(AC-3.2)  依存: T-10〜T-13
  - TEMPLATE_VERSION 1.0.0 → 1.1.0、CHANGELOG に機能追加として記録。
  - 完了の定義: 両ファイルが更新され、版の意味(後方互換の機能追加=マイナー)と
    整合している。
- [x] **T-52** 最終検証と着地  依存: T-30, T-31, T-50, T-51
  - bash 肺全検査(check / test-gates / test-parity)緑 → push → PR → CI
    (ubuntu + windows)緑を確認。
  - 完了の定義: CI 両ジョブ緑(これをもって AC-2.1 / AC-2.3 の PowerShell 側を確定)。
  - **実施記録(2026-07-18)**: bash 肺3検査すべて EXIT 0 → コミット `d93b48b` →
    PR #12 → CI 両ジョブ緑(linux 16s / windows 43s・shellcheck / PSScriptAnalyzer 込み)。
    AC-2.1 / AC-2.3 の PowerShell 側は T-31 のローカル実走(実 PS 5.1)と CI の両方で確定。

---

## トレーサビリティ

> すべての受け入れ基準が、いずれかのタスクで満たされることを確認する表。

| 受け入れ基準 | 対応タスク |
|--------------|-----------|
| AC-1.1(全11コマンドの入口存在) | T-10, T-11, T-12, T-13(検証は T-30 の check 拡張) |
| AC-1.2(薄いラッパ・ロジックなし) | T-10, T-11, T-12, T-13 |
| AC-1.3(現行公式形式準拠) | T-01(根拠), T-10〜T-13(適用) |
| AC-1.4(照合記録の保存) | T-01 |
| AC-2.1(集合不一致の NG・両肺) | T-30, T-31, T-52 |
| AC-2.2(リンク切れ・取り違え検査対象) | T-30, T-31 |
| AC-2.3(回帰テストの欠陥注入・両肺) | T-20, T-30, T-31, T-52 |
| AC-3.1(README 8種更新) | T-50 |
| AC-3.2(版数・変更履歴) | T-51 |

未カバーの AC: なし。
