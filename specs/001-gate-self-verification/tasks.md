# タスク分解: 検証ゲートの自己検証（ゲート回帰テストと静的検査）

> **段階**: ⑤ Tasks
> **対応する設計**: `./plan.md`  |  **対応する仕様**: `./spec.md`
> **作成日**: 2026-07-14
>
> plan.md を、実装可能で検証可能な最小単位に分解する。
> 各タスクは「完了の定義」を持ち、できれば30分〜半日で終わる粒度にする。

---

## 凡例

- `[ ]` 未着手 / `[~]` 進行中 / `[x]` 完了
- **[P]** = 並列実行可能（他タスクと依存せず同時に進められる）
- 各タスクIDは `T-NN`。依存は「依存:」で示す。

---

## フェーズ0: 準備

- [x] **T-01** [P] ローカルの静的検査環境を確認し、可能なら導入する（shellcheck / PSScriptAnalyzer）
  - 完了の定義: 各ツールの有無を確認した記録が残る。導入不可の場合は plan §7 の通り
    CI を確定の場とすることを明記して先へ進む（ブロッカーにしない）。
  - 記録: 両方とも未導入だったため導入した——shellcheck 0.11.0（winget）/
    PSScriptAnalyzer 最新（Install-Module, CurrentUser）。ローカル検証が可能になった。

## フェーズ1: 回帰テスト本体（bash 肺 → PS 肺）

- [x] **T-10** `scripts/test-gates.sh` を実装する（plan §2・§4）
  - サンドボックス複製（.git 除外）/ ベースライン EXIT 0 / 欠陥ケース #1〜#11
    （plan §2 の一覧）を注入し EXIT 1 + 期待 NG 部分文字列を検証 / ケースごとに複製を作り直す。
  - 完了の定義: 実行して全ケース OK・EXIT 0。実行前後で `git status --porcelain` が無差分
    （AC-1.1 / AC-1.2 / AC-1.4 の bash 側）。
- [x] **T-11** `scripts/test-gates.ps1` を実装する（T-10 と同一ケース集合の PS 肺）  依存: T-10
  - 期待 NG 部分文字列は check.ps1 の英語文言から各自持つ（plan §5 判断2）。
  - 完了の定義: Windows PowerShell 5.1 で実行して全ケース OK・EXIT 0。実行前後で作業ツリー
    無差分（AC-1.3 / AC-1.4 の PS 側）。
  - 記録: **初回実行がケース6で check.ps1 の実バグを検出**——`Set-Location` は PS の
    ロケーションしか移さず、.NET `ReadAllText` に渡る相対パスは呼び出し元 cwd で解決される
    ため、テンプレ自己整合ゲートがリポジトリ外から起動されると別の木を読んで盲目化していた。
    `[System.Environment]::CurrentDirectory = $root` を check.ps1 に追加して修正（bash 肺の
    `cd "$root"` と等価）。修正後、全ケース通過。この機能の存在意義がそのまま実証された。

## フェーズ2: 静的検査

- [x] **T-20** 現行スクリプト一式（`scripts/*.sh` / `scripts/*.ps1`）に静的検査を適用し、
  指摘を修正または理由付き除外に落とす  依存: T-01, T-10, T-11
  - 実害のある指摘はスクリプト修正、スタイル指摘は `PSScriptAnalyzerSettings.psd1`
    （新設・理由コメント付き）へ除外を集約（plan §5 判断4）。
  - 完了の定義: `shellcheck scripts/*.sh` と `Invoke-ScriptAnalyzer -Path scripts -Settings
    PSScriptAnalyzerSettings.psd1` が指摘ゼロで終了する（ローカルで不可能な分は CI で確定。
    AC-2.2）。
  - 記録: shellcheck 指摘3件（check.sh の SC2164・SC2295×2）は全て実修正。PSSA 指摘は
    4ルール・全てスタイル系で、理由付き除外を `PSScriptAnalyzerSettings.psd1` に集約。
    両ツールともローカルで指摘ゼロを確認済み。

## フェーズ3: CI 組み込みと文書

- [x] **T-30** `.github/workflows/check.yml` に4ステップを追加する  依存: T-10, T-11, T-20
  - linux: ゲート回帰テスト (bash) / 静的検査 (shellcheck)。
    windows: ゲート回帰テスト (PowerShell 5.1) / 静的検査 (PSScriptAnalyzer)。
  - 完了の定義: YAML が既存2ジョブ構成のまま4ステップ増え、手元で（可能な範囲で）同じ
    コマンドが通る。CI 実走での green は push 後に確認（AC-1.5 / AC-2.1）。
- [x] **T-31** [P] README の「整合性の検査」節に自己検証（ゲート回帰テスト・静的検査）を追記する
  - 完了の定義: 検査の全体像（check / test-parity / test-gates / lint）が README で一望できる。

## フェーズ4: 仕上げ

- [x] **T-40** 総合検証  依存: T-30, T-31
  - 完了の定義: `check.{sh,ps1}`・`test-parity.{sh,ps1}`・`test-gates.{sh,ps1}` の6本すべてが
    手元で EXIT 0。実行後に作業ツリーへ意図しない差分が無い（AC-1.4 の最終確認）。
  - 記録: 6本すべて EXIT 0 を確認（2026-07-14）。AC-1.5 / AC-2.1 の「CI での実走」だけは
    push 後の CI green で最終確定する。

---

## トレーサビリティ

> すべての受け入れ基準が、いずれかのタスクで満たされることを確認する表。

| 受け入れ基準 | 対応タスク |
|--------------|-----------|
| AC-1.1（各ゲート族の欠陥を検知） | T-10, T-11 |
| AC-1.2（基準状態はゼロ終了） | T-10, T-11 |
| AC-1.3（両肺で同一欠陥集合） | T-11 |
| AC-1.4（作業ツリーを汚さない） | T-10, T-11, T-40 |
| AC-1.5（CI で自動実行） | T-30 |
| AC-2.1（静的検査が CI で実行） | T-30 |
| AC-2.2（現行スクリプトが静的検査を通過） | T-01, T-20 |
