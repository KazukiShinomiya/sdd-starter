# 技術設計: analyze レポートの鮮度ゲート

> **段階**: ④ Plan（どう作るか）
> **対応する仕様**: `./spec.md`
> **作成日**: 2026-07-15
>
> この文書は **「どう作るか」** を記述する。仕様（何を・なぜ）を技術的解決に翻訳する。

---

## 1. 技術スタック

| 領域 | 選択 | 理由 |
|------|------|------|
| 言語 / ランタイム | bash + Windows PowerShell 5.1（両肺） | 既存 `check.{sh,ps1}` に検査を追加する。両肺主義に従い同一ロジックを双方へ刻む |
| 主要フレームワーク | なし（ゼロ依存） | 新規 CLI を足さない。ハッシュは `git hash-object` に委ねる（git はテンプレの既存前提） |
| データストア | なし | 鮮度記録は `analyze-report.md` 内の1行テキスト。別ファイル・DB を持たない |
| テスト | `test-gates.{sh,ps1}` に鮮度ケースを追加 + CI（ubuntu / windows） | 既存の欠陥注入回帰の枠組みを踏襲し、鮮度ゲートの無風素通り化を機械回帰で捕まえる |

## 2. アーキテクチャ概要

二側面の追加。**記録側**（analyze が鮮度指紋を残す）と**検査側**（check が指紋と現物を照合）。

```
[記録側]  /analyze 実行時（prompts/analyze.md の規約）
   analyze-report.md 末尾付近に一行:
     ANALYZE-INPUTS spec=<h> plan=<h> tasks=<h>
   各 <h> = git hash-object <同ディレクトリの spec.md / plan.md / tasks.md>

[検査側]  check.{sh,ps1} の既存 check_analyze_report を拡張
   report に ANALYZE-INPUTS 行が有る場合のみ鮮度照合（無ければ素通り＝後方互換）:
     for name in spec plan tasks:
       recorded = 行から読んだ <h>
       current  = git hash-object <report と同ディレクトリの name.md>
       recorded != current  →  NG（陳腐化・EXIT 1）
       name.md が存在しない  →  NG（記録された入力が消えた＝陳腐化）
   既存の CRITICAL=0 ゲートは従来どおり別途評価（鮮度と直交）
```

記録側と検査側で**同一の指紋定義**（`git hash-object <path>`）を使うことが要。作業ツリーは
`.gitattributes` の `* text=auto eol=lf` により両 OS とも LF 正規化されるため、`git hash-object`
の値は ubuntu / Windows で一致する（両肺・OS 差なしの根拠。spec §5・AC-2.3）。

## 3. データモデル

鮮度指紋行（`analyze-report.md` 内、機械可読）:

| 要素 | 形式 | 備考 |
|------|------|------|
| 行頭キー | `ANALYZE-INPUTS ` | 既存 `ANALYZE-SUMMARY` と同族の固定接頭辞 |
| 各項目 | `spec=<40hex> plan=<40hex> tasks=<40hex>` | `<40hex>` は git blob の SHA-1（`git hash-object` の出力） |
| 対象パス | report と**同一ディレクトリ**の `spec.md` / `plan.md` / `tasks.md` | specs/NNN/・examples/name/ とも report は入力と同居している |
| 位置 | 末尾ブロック。`ANALYZE-SUMMARY` の直前に置く | サマリ族をレポート末尾に集約し、check が末尾から機械読みしやすくする |

## 4. インターフェース / 契約

- **prompts/analyze.md**: 「レポートの保存先」節の近傍に、鮮度指紋の記録手順を追記する。
  「report 生成時、同ディレクトリの spec/plan/tasks を `git hash-object` でハッシュし、
  末尾 `ANALYZE-SUMMARY` の直前に `ANALYZE-INPUTS spec=… plan=… tasks=…` を置く」。
  エージェント非依存の記述に留める（Claude 固有語を書かない）。
- **check.{sh,ps1}**: 既存 `check_analyze_report`（bash）/ 相当関数（PS）に鮮度照合を追加。
  - NG メッセージ規約（例）: `analyze 鮮度: <report> は <name>.md が生成時から変化（陳腐化）。再 analyze せよ`。
  - 記録あり・全一致 → 既存 OK 行に含める（新たな OK 文言は最小限）。
  - `ANALYZE-INPUTS` 行が無い report → 鮮度照合しない（CRITICAL=0 ゲートのみ）。
- **examples/library-loan/analyze-report.md**: 実データとして `ANALYZE-INPUTS` 行を付与し、
  CI が鮮度ゲートを実データで実走（無風素通りでないことの証明）。他2 example は analyze-report 無し
  ＝素通りのまま（変更しない）。
- **check の必須見出し自己整合ゲート**との関係: 鮮度指紋は prompts の**節見出し**ではなく
  レポート本文の1行なので、必須見出しリストには影響しない見込み（tasks で実確認）。

## 5. 主要な設計判断

- **判断1（鮮度の測り方）**: **内容ハッシュ**で測る ← 却下: **mtime**（更新時刻）。
  理由: Git は mtime を保存せず、新規 clone / CI では全ファイルが同時刻になり mtime 鮮度は
  機能しない（spec §4 で明示的に除外）。内容ハッシュは決定的で、変更の有無を正しく捉える。
- **判断2（ハッシュの実装）**: **`git hash-object`** ← 却下: `sha256sum` / `Get-FileHash` の
  自前実装。理由: 両肺で**同一値**を保証するのに、git のブロブハッシュは単一定義で済み、
  bash/PS は同じ git を呼ぶだけ。改行・エンコーディング差の扱いを git のブロブ規則（＋LF 正規化）
  に委ねられ、二言語で別々にバイト処理を書く事故を避けられる。
- **判断3（後方互換）**: `ANALYZE-INPUTS` 行の**無い report は素通り** ← 却下: 全 report に必須化。
  理由: 既存レポートを一斉に赤くしない。鮮度記録の有無で検査対象が決まり、段階/ブランチの
  独立性を保つ（spec AC-2.2）。
- **判断4（陳腐化の扱い）**: 不一致・入力ファイル消失はいずれも **NG（EXIT 1）**（spec §8 Q1）。
  緑のまま通すのは黙殺に当たるため、既存ゲート（CRITICAL>0・黙殺の禁止）と同格で落とす。
- **判断5（照合範囲）**: **spec/plan/tasks の三点のみ**（spec §8 Q2）。constitution は対象外。

## 6. Constitution Check（憲法適合チェック）

> テンプレ本体では `memory/constitution.md` は空の雛形のため、`AGENTS.md`「憲法の扱い」の
> 運用原則5つを憲法相当として照合する。

- [x] **両肺主義** に適合: 鮮度照合を bash / PowerShell に同一ロジックで刻み、CI で両 OS を回す。
  指紋定義 `git hash-object` は OS 差で値が割れない（LF 正規化）。
- [x] **ゼロ依存** に適合: 新規 CLI を足さない。git はテンプレ既存の前提（採番・ブランチで使用済み）。
- [x] **真実の源は prompts/** に適合: 記録規約は `prompts/analyze.md` に一元化。各エージェント入口は薄いまま。
- [x] **1機能=1ブランチ=1PR** に適合: `004-analyze-freshness-gate` 単独で完結。他機能を巻き込まない。
- [x] **自律実行の禁則** に適合: 本ゲートは読み取り専用の検査。陳腐化を告げるだけで再 analyze を
  自動起動しない。段階遷移を奪わない。

### 複雑さの正当化（違反がある場合のみ）

なし（全原則に適合）。

## 7. リスクと未確定事項

- **リスク（git 依存の導入）→ 確定**: 検査側が初めて `git hash-object` を使う（既存ゲートは grep 中心）。
  テンプレは git リポジトリ前提（`new-feature.{sh,ps1}` がブランチを切る）だが、check を git 無し環境で
  回す退路を壊さないため、**git 不在時は鮮度照合を素通りし「git 不在のため鮮度検査を省略」を1行告知
  （degrade gracefully）**とする（T-01(a)）。CRITICAL=0 等の既存検査は無依存のまま。
- **リスク（未コミットの現物）**: `git hash-object <path>` は index でなく**作業ツリーの内容**を
  ハッシュするため、未コミットの spec/plan/tasks でも現在値を正しく捉える（CI は checkout 済みで問題なし）。
  これは意図どおり——「今そこにある成果物」を analyze したかを問う本ゲートの目的に合致する。
- **形式不正の扱い → 確定**: `ANALYZE-INPUTS` 行が**無い**なら鮮度照合しない（後方互換・判断3）。
  行は**あるが**項目が欠ける/40hex でない場合は「保存の不備」として **NG**（既存 `ANALYZE-SUMMARY`
  形式不正と同格）とする（T-01(b)）。
