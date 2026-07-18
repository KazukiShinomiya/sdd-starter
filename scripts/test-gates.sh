#!/usr/bin/env bash
# 品質ゲート check.sh の検知能力を回帰テストする（ゲートの自己検証・ゼロ依存）。
# 「壊れた成果物を確かに NG にできるか」を、既知の欠陥を注入して機械検証する。
# ゲート改修で検知が退行（無風素通り化）しても、正常な成果物しか流れない日常の CI は
# 緑のまま沈黙する——その死角を塞ぐのがこのテストだ。PowerShell 版 (test-gates.ps1) は
# 同じ欠陥集合を check.ps1 に対して検証する（両肺主義）。
#
# 方式: 作業ツリーを一時領域へ複製（.git 除外）し、複製に欠陥を1つ注入して check を実行。
#   - EXIT 1 かつ「期待した NG メッセージ」を含むこと（別の理由で偶然落ちた場合を合格にしない）
#   - 欠陥はフィクスチャ木でなく実物コピーへのその場改変（テンプレ進化に自動追従）
#   - ケースごとに複製を作り直す（復元という操作を設計から消し、ケース間汚染を防ぐ）
# 実物の作業ツリーには一切書き込まない。
set -uo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fail=0
err() { echo "NG: $*" >&2; fail=1; }
ok()  { echo "OK: $*"; }

base="$(mktemp -d)"
trap 'rm -rf "$base"' EXIT

# 作業ツリーの新しい複製を作り、そのパスを返す（.git は除外。stdout はパス専用）。
count=0
make_sandbox() {
  count=$((count + 1))
  local sb="$base/case-$count"
  mkdir -p "$sb"
  (cd "$root" && tar -cf - --exclude=.git .) | (cd "$sb" && tar -xf -)
  printf '%s\n' "$sb"
}

# 複製内で check.sh を実行し、EXIT 1 かつ期待 NG を含むことを検証する。
expect_ng() {
  local label="$1" needle="$2" sb="$3"
  local out code
  out="$(bash "$sb/scripts/check.sh" 2>&1)"; code=$?
  if [ "$code" -eq 0 ]; then
    err "$label: 欠陥を注入したのに check が成功した（検知の退行）"
    return
  fi
  if printf '%s' "$out" | grep -qF -- "$needle"; then
    ok "$label"
  else
    err "$label: check は失敗したが、期待した NG（$needle）が出ていない"
    printf '%s\n' "$out" | sed 's/^/      /' >&2
  fi
}

# 複製内で check.sh を実行し、EXIT 0（通ること）を検証する。無改変以外の「通るべき」経路
# （後方互換で素通りする等）を積極的に守るための陽性側アサーション。
expect_ok() {
  local label="$1" sb="$2"
  local out code
  out="$(bash "$sb/scripts/check.sh" 2>&1)"; code=$?
  if [ "$code" -eq 0 ]; then
    ok "$label"
  else
    err "$label: 通ることを期待したが check が失敗した"
    printf '%s\n' "$out" | sed 's/^/      /' >&2
  fi
}

# --- ベースライン: 無改変の複製は check を通ること（サンドボックス構築自体の検証を兼ねる） ---
sb="$(make_sandbox)"
out="$(bash "$sb/scripts/check.sh" 2>&1)"; code=$?
if [ "$code" -eq 0 ]; then
  ok "ベースライン: 無改変の複製で check が成功する"
else
  err "ベースライン: 無改変の複製で check が失敗した（以降のケースは判定不能）"
  printf '%s\n' "$out" | sed 's/^/      /' >&2
  echo "" ; echo "ゲート回帰テスト失敗。上の NG を確認せよ。" >&2
  exit 1
fi

# --- ケース1: 入口整合 — 入口ファイルの欠落 ---
sb="$(make_sandbox)"
rm "$sb/.claude/commands/status.md"
expect_ng "入口整合: 入口の欠落を検知" "コマンド集合が prompts/ と不一致" "$sb"

# --- ケース2: 入口リンク切れ — 存在しない prompt への参照 ---
sb="$(make_sandbox)"
printf '\n<!-- prompts/zzzz.md -->\n' >> "$sb/.claude/commands/specify.md"
expect_ng "入口リンク切れ: 存在しない prompt への参照を検知" "入口が存在しない prompts/zzzz.md を参照" "$sb"

# --- ケース3: 入口自己参照 — 他人の prompt への取り違え ---
sb="$(make_sandbox)"
sed -i 's|prompts/specify\.md|prompts/plan.md|g' "$sb/.cursor/commands/specify.md"
expect_ng "入口自己参照: 取り違えを検知" "自分の prompt（prompts/specify.md）を参照していない" "$sb"

# --- ケース4: テンプレ参照切れ — 存在しないテンプレへの言及 ---
sb="$(make_sandbox)"
printf '\n（この参照は回帰テストの注入: nonexistent-template.md）\n' >> "$sb/README.md"
expect_ng "テンプレ参照切れ: 存在しないテンプレを検知" "存在しない templates/nonexistent-template.md を参照" "$sb"

# --- ケース5: prompts 構造 — 必須節の欠落 ---
sb="$(make_sandbox)"
sed -i '/^## 禁止$/d' "$sb/prompts/status.md"
expect_ng "prompts 構造: 必須節の欠落を検知" "status.md に節「## 禁止」が無い" "$sb"

# --- ケース6: テンプレ自己整合 — テンプレから必須見出しが消える ---
sb="$(make_sandbox)"
sed -i '/^## 5\. 非機能要件/d' "$sb/templates/spec-template.md"
expect_ng "テンプレ自己整合: check リストとの乖離を検知" "templates/spec-template.md に必須見出し「## 5. 非機能要件」が無い" "$sb"

# --- ケース7: examples 鮮度 — example が必須見出しを失う ---
sb="$(make_sandbox)"
sed -i '/^## 4\. スコープ/d' "$sb/examples/url-shortener/spec.md"
expect_ng "examples 鮮度: 見出しの欠落を検知" "examples/url-shortener/spec.md に見出し「## 4. スコープ」が無い" "$sb"

# --- ケース8: 痕跡の対 — §8 見出しだけ残り参照が消える ---
sb="$(make_sandbox)"
sed -i 's/→ §8//g' "$sb/examples/library-loan/spec.md"
expect_ng "痕跡の対: 参照の片肺を検知" "「## 8. 明確化ログ」と参照「→ §8」を対で持つべき" "$sb"

# --- ケース9: analyze 保存 — サマリ行の形式不正 ---
sb="$(make_sandbox)"
sed -i 's/^ANALYZE-SUMMARY critical=0 warning=1 info=1$/ANALYZE-SUMMARY critical=0 warning=1/' \
  "$sb/examples/library-loan/analyze-report.md"
expect_ng "analyze 保存: サマリ行の形式不正を検知" "サマリ行の形式が不正" "$sb"

# --- ケース10: analyze ゲート — CRITICAL>0 ---
sb="$(make_sandbox)"
sed -i 's/^ANALYZE-SUMMARY critical=0/ANALYZE-SUMMARY critical=2/' \
  "$sb/examples/library-loan/analyze-report.md"
expect_ng "analyze ゲート: CRITICAL>0 を検知" "CRITICAL=2" "$sb"

# --- ケース11: 事前条件 — 生きた未解決を plan が黙殺 ---
sb="$(make_sandbox)"
printf -- '- [NEEDS CLARIFICATION: 回帰テストが注入した未解決事項]\n' >> "$sb/examples/url-shortener/spec.md"
expect_ng "事前条件: plan の黙殺を検知" "黙殺の禁止" "$sb"

# --- ケース12: analyze 鮮度 — 検証後に入力が変わった（陳腐化） ---
sb="$(make_sandbox)"
printf '\n<!-- 回帰テストが注入した変更 -->\n' >> "$sb/examples/library-loan/spec.md"
expect_ng "analyze 鮮度: 陳腐化を検知" "陳腐化" "$sb"

# --- ケース13: analyze 鮮度 — ANALYZE-INPUTS 行の形式不正（項目欠け） ---
sb="$(make_sandbox)"
sed -i 's/ tasks=[0-9a-f]*//' "$sb/examples/library-loan/analyze-report.md"
expect_ng "analyze 鮮度: 指紋行の形式不正を検知" "ANALYZE-INPUTS 行の形式が不正" "$sb"

# --- ケース14: analyze 鮮度 — 指紋行の無い report は素通り（後方互換） ---
sb="$(make_sandbox)"
sed -i '/^ANALYZE-INPUTS /d' "$sb/examples/library-loan/analyze-report.md"
expect_ok "analyze 鮮度: 指紋無しは素通り（後方互換）" "$sb"

# --- ケース15: 入口整合（新エージェント・平坦型代表 windsurf）— 入口の欠落 ---
sb="$(make_sandbox)"
rm "$sb/.windsurf/workflows/status.md"
expect_ng "入口整合(windsurf): 入口の欠落を検知" "windsurf: コマンド集合が prompts/ と不一致" "$sb"

# --- ケース16: 入口整合（新エージェント・ネスト型 codex）— スキルフォルダの欠落 ---
sb="$(make_sandbox)"
rm -r "$sb/.agents/skills/status"
expect_ng "入口整合(codex): スキルフォルダの欠落を検知" "codex: コマンド集合が prompts/ と不一致" "$sb"

echo ""
if [ "$fail" -ne 0 ]; then echo "ゲート回帰テスト失敗。上の NG を確認せよ。" >&2; exit 1; fi
echo "ゲート回帰テスト全通過（ベースライン + 欠陥15ケース + 後方互換1）。"
