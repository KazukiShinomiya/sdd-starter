# タスク分解: analyze レポートの鮮度ゲート

> **段階**: ⑤ Tasks
> **対応する設計**: `./plan.md`  |  **対応する仕様**: `./spec.md`
> **作成日**: 2026-07-15
>
> plan.md を、実装可能で検証可能な最小単位に分解する。

---

## 凡例

- `[ ]` 未着手 / `[~]` 進行中 / `[x]` 完了
- **[P]** = 並列実行可能（他タスクと依存せず同時に進められる）
- 各タスクIDは `T-NN`。依存は「依存:」で示す。

---

## フェーズ0: 準備（残る設計判断の確定）

- [x] **T-01** plan §7 の未確定2点を確定し plan.md に追記する
  - (a) **git 不在時**: `command -v git`（PS は `Get-Command git`）が無ければ鮮度照合を素通りし
    「git 不在のため鮮度検査を省略」を1行告知（degrade gracefully）。CRITICAL=0 等の既存検査は無依存のまま。
  - (b) **形式不正**（`ANALYZE-INPUTS` 行はあるが項目が欠ける/40hex でない）: 「保存の不備」として
    NG。既存 `ANALYZE-SUMMARY` 形式不正と同格に扱う。
  - 完了の定義: plan.md §7 に (a)(b) の確定が反映され、check EXIT 0。

## フェーズ1: 基盤（記録側の契約）

- [x] **T-10** `prompts/analyze.md` に鮮度指紋の記録規約を追記する（plan §4）  依存: T-01
  - 「レポートの保存先」節の近傍に、report 生成時に同ディレクトリの spec/plan/tasks を
    `git hash-object` でハッシュし、末尾 `ANALYZE-SUMMARY` の**直前**に
    `ANALYZE-INPUTS spec=<h> plan=<h> tasks=<h>` を置く手順を記す。エージェント非依存の記述に留める。
  - 完了の定義: 追記後 check EXIT 0（prompts 必須4節・自己整合ゲートに抵触しないことを含む）。
- [x] **T-11** [P] `examples/library-loan/analyze-report.md` に実データの `ANALYZE-INPUTS` 行を付与  依存: T-01
  - 同ディレクトリの現行 spec.md/plan.md/tasks.md を `git hash-object` でハッシュし、末尾サマリの
    直前に記入。他2 example（url-shortener/toc-generator）は analyze-report を持たず素通りのまま——変更しない。
  - 完了の定義: 行が正しい形式で入り、後続 T-30/T-31 の鮮度照合が**一致で緑**になる材料が揃う。

## フェーズ2: テスト先行（鮮度ゲートの回帰）

- [x] **T-20** `test-gates.{sh,ps1}` 両肺に鮮度回帰ケースを追加する  依存: T-11
  - 実物の作業ツリー複製に対し、以下を各ケース独立の複製で検証（specs/001（E）に倣い「復元」を設計から消す）:
    1. **baseline**: 無改変の library-loan が鮮度一致で緑（EXIT 0）
    2. **陳腐化**: 複製の `spec.md` を1バイト改変 → 鮮度不一致 → check EXIT 1 ＋ 期待 NG メッセージ
    3. **後方互換**: `ANALYZE-INPUTS` 行を削った report は鮮度照合されず素通り（既存 CRITICAL=0 のみ）
    4. **形式不正**: 行はあるが項目を欠く → NG（T-01(b)）
  - 完了の定義: 実装前は 2〜4 が**未実装ゆえ期待どおり検知されず失敗**することを確認（テストが仕事をする証明）。
    実装後（T-30/31）に全ケース緑。

## フェーズ3: 実装（検査側・両肺）

- [x] **T-30** `scripts/check.sh`（bash）に鮮度照合を実装する  依存: T-10, T-20
  - 既存 `check_analyze_report` を拡張。report に `ANALYZE-INPUTS` 行があれば同ディレクトリの
    spec/plan/tasks を `git hash-object` で再計算し照合。不一致・入力消失は NG（EXIT 1）。
    行無しは素通り（後方互換）。git 不在は素通り＋告知（T-01(a)）。形式不正は NG（T-01(b)）。
  - 対応AC: AC-1.1 / AC-1.2 / AC-1.3 / AC-2.1 / AC-2.2
  - 完了の定義: T-20 の bash ケースが全て緑。
- [x] **T-31** `scripts/check.ps1`（PowerShell）に同一ロジックを実装する（両肺）  依存: T-30
  - bash と**同一判定**を返す。`git hash-object` を同じく用い、LF 正規化ゆえ値が一致することを確認。
    native git 呼び出しはヘルパ隔離＋`$LASTEXITCODE`（既存流儀）。UTF-8 BOM 保存を保つ。
  - 対応AC: AC-2.3（両肺一致）
  - 完了の定義: T-20 の PowerShell ケースが全て緑。bash と結論が割れない。

## フェーズ4: 仕上げ

- [x] **T-40** 両肺一致と境界条件の通し確認、CI 実走  依存: T-30, T-31
  - `check.sh`/`check.ps1`/`test-gates` を両肺実走で緑。境界（入力ファイル欠落・項目一部欠け・
    行末空白）を通し確認。GitHub Actions（ubuntu + windows）で緑。
  - 完了の定義: ローカル両肺緑 ＋ CI 両ジョブ緑。
- [x] **T-41** [P] `README` の「整合性の検査」節に鮮度ゲートを追記  依存: T-30, T-31
  - 検査層の表に「analyze-report の鮮度（内容ハッシュ照合）」を1行足す。
  - 完了の定義: README がゲートの現行構成を反映し check EXIT 0。

---

## トレーサビリティ

> すべての受け入れ基準が、いずれかのタスクで満たされることを確認する表。

| 受け入れ基準 | 対応タスク |
|--------------|-----------|
| AC-1.1（一致で通る） | T-11, T-20, T-30, T-31 |
| AC-1.2（陳腐化→NG） | T-20, T-30, T-31 |
| AC-1.3（三点のみ照合） | T-10, T-30, T-31 |
| AC-2.1（report 無し素通り） | T-20, T-30, T-31 |
| AC-2.2（旧 report 素通り） | T-20, T-30, T-31 |
| AC-2.3（両肺一致） | T-31, T-40 |

> 全 AC が少なくとも1タスクで被覆されている。抜け落ちなし。
