#!/usr/bin/env bash
# テンプレートの構造的整合性を検査する（ゼロ依存・読み取り専用）。
# CI でも手元でも使う。問題があれば NG を列挙して非ゼロ終了する。
#   - 8エージェントの入口が prompts/ と過不足なく対応しているか
#   - 入口 → prompts/ のリンク切れが無いか
#   - *-template.md への参照のリンク切れが無いか
#   - analyze-report.md があれば CRITICAL=0 か（検証成果の保存運用ゲート）
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root" || exit 1
fail=0
err() { echo "NG: $*" >&2; fail=1; }
ok()  { echo "OK: $*"; }

# 正準のコマンド集合 = prompts/*.md のベース名
cmds="$(for f in prompts/*.md; do basename "$f" .md; done | sort)"
n="$(echo "$cmds" | wc -w)"

# 各エージェント入口が、コマンド集合と過不足なく一致するか
check_agent() {
  local label="$1" dir="$2" suffix="$3"
  local present
  present="$(for f in "$dir"/*"$suffix"; do
    [ -e "$f" ] || continue
    b="$(basename "$f")"; echo "${b%"$suffix"}"
  done | sort)"
  if [ "$present" = "$cmds" ]; then
    ok "$label: 全コマンド一致（$n 本）"
  else
    err "$label: コマンド集合が prompts/ と不一致"
    echo "    prompts のみに存在:"; comm -23 <(echo "$cmds") <(echo "$present") | sed 's/^/      /'
    echo "    入口のみに存在:";     comm -13 <(echo "$cmds") <(echo "$present") | sed 's/^/      /'
  fi
}
# ネスト型（1コマンド=1フォルダ。例: .agents/skills/<cmd>/SKILL.md）の集合照合。
# フォルダ名をコマンド名とみなす。
check_agent_nested() {
  local label="$1" dir="$2" file="$3"
  local present
  present="$(for d in "$dir"/*/; do
    [ -e "$d$file" ] || continue
    basename "$d"
  done | sort)"
  if [ "$present" = "$cmds" ]; then
    ok "$label: 全コマンド一致（$n 本）"
  else
    err "$label: コマンド集合が prompts/ と不一致"
    echo "    prompts のみに存在:"; comm -23 <(echo "$cmds") <(echo "$present") | sed 's/^/      /'
    echo "    入口のみに存在:";     comm -13 <(echo "$cmds") <(echo "$present") | sed 's/^/      /'
  fi
}
check_agent "claude" ".claude/commands" ".md"
check_agent "cursor" ".cursor/commands" ".md"
check_agent "github" ".github/prompts"  ".prompt.md"
check_agent "gemini" ".gemini/commands" ".toml"
check_agent "windsurf" ".windsurf/workflows" ".md"
check_agent "opencode" ".opencode/commands" ".md"
check_agent "qwen" ".qwen/commands" ".md"
check_agent_nested "codex" ".agents/skills" "SKILL.md"

# 入口が参照する prompts/*.md が実在するか（リンク切れ検査）
broken=0
while IFS= read -r ref; do
  [ -z "$ref" ] && continue
  [ -f "$ref" ] || { err "リンク切れ: 入口が存在しない $ref を参照している"; broken=1; }
done < <(grep -rhoE "prompts/[a-z]+\.md" .claude .cursor .github .gemini .windsurf .opencode .qwen .agents | sort -u)
[ "$broken" -eq 0 ] && ok "入口 → prompts のリンク切れなし"

# 各入口が「自分と同名の」prompts/*.md を参照しているか（取り違え検知）。
# 名前集合の一致とリンク切れの両方を通り抜けても、specify の入口が
# 誤って prompts/plan.md を指すような取り違えは沈黙する。それを塞ぐ。
mismatch=0
check_self_ref() {
  local label="$1" dir="$2" suffix="$3"
  for f in "$dir"/*"$suffix"; do
    [ -e "$f" ] || continue
    b="$(basename "$f")"; name="${b%"$suffix"}"
    grep -qE "prompts/${name}\.md([^a-z]|\$)" "$f" \
      || { err "$label: 入口 $b が自分の prompt（prompts/${name}.md）を参照していない"; mismatch=1; }
  done
}
# ネスト型の取り違え検査（フォルダ名と同名の prompt を参照しているか）。
check_self_ref_nested() {
  local label="$1" dir="$2" file="$3"
  for d in "$dir"/*/; do
    [ -e "$d$file" ] || continue
    local name
    name="$(basename "$d")"
    grep -qE "prompts/${name}\.md([^a-z]|\$)" "$d$file" \
      || { err "$label: 入口 $name/$file が自分の prompt（prompts/${name}.md）を参照していない"; mismatch=1; }
  done
}
check_self_ref "claude" ".claude/commands" ".md"
check_self_ref "cursor" ".cursor/commands" ".md"
check_self_ref "github" ".github/prompts"  ".prompt.md"
check_self_ref "gemini" ".gemini/commands" ".toml"
check_self_ref "windsurf" ".windsurf/workflows" ".md"
check_self_ref "opencode" ".opencode/commands" ".md"
check_self_ref "qwen" ".qwen/commands" ".md"
check_self_ref_nested "codex" ".agents/skills" "SKILL.md"
[ "$mismatch" -eq 0 ] && ok "入口は各々自分の prompt を参照している"

# *-template.md への参照が実在するか
tbroken=0
while IFS= read -r ref; do
  [ -z "$ref" ] && continue
  [ -f "templates/$ref" ] || { err "リンク切れ: 存在しない templates/$ref を参照している"; tbroken=1; }
done < <(grep -rhoE "[a-z-]+-template\.md" prompts templates README.md | sort -u)
[ "$tbroken" -eq 0 ] && ok "テンプレ参照のリンク切れなし"

# 各 prompts/*.md が必須4節を備えるか（骨格の構造ゲート）。
# prompts/ は真実の源なので、節の欠落は全エージェントに波及する。
# 「次の一手」は終端コマンドでは省ける任意節なので検査しない。
pbroken=0
for f in prompts/*.md; do
  [ -e "$f" ] || continue
  for sec in "## 入力" "## 手順" "## 出力" "## 禁止"; do
    grep -qE "^$sec\$" "$f" || { err "prompts 構造: $(basename "$f") に節「$sec」が無い"; pbroken=1; }
  done
done
[ "$pbroken" -eq 0 ] && ok "prompts: 全 prompt が必須4節（入力/手順/出力/禁止）を備える"

# テンプレの必須見出し（真実の源）。examples 照合とテンプレ自己整合の双方が、
# この一つの定義を参照する。検査スクリプト内に見出しを二重写ししないための集約点だ。
# 小さな機能が正当に省ける節（tasks のフェーズ等）は必須に含めない。§8/§9 は任意ゆえ別扱い。
spec_heads=("## 1. 概要" "## 2. なぜ" "## 3. ユーザーストーリー" "## 4. スコープ" "## 5. 非機能要件" "## 6. 未決定事項" "## 7. 憲法との整合")
plan_heads=("## 1. 技術スタック" "## 2. アーキテクチャ概要" "## 3. データモデル" "## 4. インターフェース" "## 5. 主要な設計判断" "## 6. Constitution Check" "## 7. リスクと未確定事項")
tasks_heads=("## 凡例" "## トレーサビリティ")
spec_trace_heads=("## 8. 明確化ログ" "## 9. 改訂履歴")

# 自己整合ゲート: check が必須とする見出しは、真実の源であるテンプレに実在するか。
# テンプレが見出しを改名・削除したのに、この check のリストだけ古いまま残る乖離を捕まえる。
# これが無いと「examples が check のリストに従うか」しか見ず、「check がテンプレに従うか」は
# 誰も見ない——鮮度ゲートが自分の鮮度を守れない死角になる。包含照合で括弧書きの揺れを吸収する。
tsync=0
check_template_sync() {
  local template="$1"; shift
  [ -f "$template" ] || { err "テンプレ同期: $template が存在しない"; tsync=1; return; }
  for h in "$@"; do
    grep -qF -- "$h" "$template" \
      || { err "テンプレ同期: $template に必須見出し「$h」が無い（check のリストがテンプレと乖離）"; tsync=1; }
  done
}
check_template_sync "templates/spec-template.md"  "${spec_heads[@]}" "${spec_trace_heads[@]}"
check_template_sync "templates/plan-template.md"  "${plan_heads[@]}"
check_template_sync "templates/tasks-template.md" "${tasks_heads[@]}"
[ "$tsync" -eq 0 ] && ok "check の必須見出しはテンプレと一致している（真実の源との自己整合）"

# examples/ がテンプレの骨格（必須見出し）に追従しているか（教材の鮮度ゲート）。
# examples はドッグフードの教材。テンプレが進化して見出しが変わったのに examples が
# 取り残される乖離を捕まえる。照合の基準は上の真実の源（*_heads）を共用する。
ebroken=0
check_doc() {
  local file="$1"; shift
  [ -f "$file" ] || return 0   # その成果物が無い example はスキップ（plan 未着手など）
  for h in "$@"; do
    grep -qF -- "$h" "$file" || { err "examples 鮮度: $file に見出し「$h」が無い"; ebroken=1; }
  done
}
# clarify/amend を通した example は、痕跡（§8/§9 見出し）と追跡（AC 側の → §8/→ §9 参照）を
# 対で持つこと。片方だけ（見出しはあるが参照が無い／その逆）は教材として片肺だ。
# §8/§9 を持たない example（順調に流れる例）は無風で通る＝library-loan 非依存。
check_trace() {
  local file="$1" heading="$2" ref="$3"
  [ -f "$file" ] || return 0
  local has_h=0 has_r=0
  grep -qF -- "$heading" "$file" && has_h=1
  grep -qF -- "$ref"     "$file" && has_r=1
  if [ "$has_h" -ne "$has_r" ]; then
    err "examples 鮮度: $file は「$heading」と参照「$ref」を対で持つべき（今は片方だけ）"; ebroken=1
  fi
}
for d in examples/*/; do
  check_doc "${d}spec.md"  "${spec_heads[@]}"
  check_doc "${d}plan.md"  "${plan_heads[@]}"
  check_doc "${d}tasks.md" "${tasks_heads[@]}"
  check_trace "${d}spec.md" "${spec_trace_heads[0]}" "→ §8"
  check_trace "${d}spec.md" "${spec_trace_heads[1]}" "→ §9"
done
[ "$ebroken" -eq 0 ] && ok "examples はテンプレの骨格（必須見出し）に追従している"

# 検証成果（/analyze）の保存運用ゲート（条件付き・example 非依存）。
# /analyze は spec/plan/tasks の横断整合を検証し、末尾に機械可読サマリ
#   ANALYZE-SUMMARY critical=N warning=N info=N
# を吐く。その結果を specs/NNN-*/analyze-report.md（examples も同様）に保存する運用とし、
# レポートが在れば CRITICAL=0 を必須ゲートにする。レポートが無い機能は無風で通る
# （analyze 未実行＝その段階に未到達。各ブランチ/PR の独立性を保つ）。
# 鮮度照合は入力の内容指紋を git hash-object で比べる（mtime は git が保存せず CI で無効なため不採用）。
# git 不在時は鮮度だけ degrade（素通り＋一度だけ告知）——CRITICAL=0 等の既存検査は無依存のまま。
abroken=0
have_git=0; command -v git >/dev/null 2>&1 && have_git=1
git_noted=0
check_analyze_report() {
  local f="$1"
  [ -f "$f" ] || return 0
  local line
  line="$(grep -E '^ANALYZE-SUMMARY ' "$f" | tail -n1)"
  if [ -z "$line" ]; then
    err "analyze 保存: $f に機械可読サマリ行（ANALYZE-SUMMARY ...）が無い"; abroken=1; return
  fi
  if ! echo "$line" | grep -qE '^ANALYZE-SUMMARY critical=[0-9]+ warning=[0-9]+ info=[0-9]+[[:space:]]*$'; then
    err "analyze 保存: $f のサマリ行の形式が不正: $line"; abroken=1; return
  fi
  local crit
  crit="$(echo "$line" | sed -E 's/^ANALYZE-SUMMARY critical=([0-9]+).*/\1/')"
  if [ "$crit" -ne 0 ]; then
    err "analyze ゲート: $f は CRITICAL=$crit（着手前に解消すべき指摘が残っている）"; abroken=1
  fi

  # 鮮度照合: ANALYZE-INPUTS 行（入力の内容指紋）があれば、記録値と現物のハッシュを照合する。
  # 行が無ければ素通り（後方互換）。行はあるが形式不正なら NG（保存の不備）。
  local inputs
  inputs="$(grep -E '^ANALYZE-INPUTS ' "$f" | tail -n1)"
  [ -z "$inputs" ] && return
  if [ "$have_git" -eq 0 ]; then
    [ "$git_noted" -eq 0 ] && { ok "analyze 鮮度: git 不在のため鮮度検査を省略（degrade）"; git_noted=1; }
    return
  fi
  if ! echo "$inputs" | grep -qE '^ANALYZE-INPUTS spec=[0-9a-f]{40} plan=[0-9a-f]{40} tasks=[0-9a-f]{40}[[:space:]]*$'; then
    err "analyze 鮮度: $f の ANALYZE-INPUTS 行の形式が不正: $inputs"; abroken=1; return
  fi
  local dir name recorded current
  dir="$(dirname "$f")"
  for name in spec plan tasks; do
    recorded="$(echo "$inputs" | sed -E "s/.*${name}=([0-9a-f]{40}).*/\1/")"
    if [ ! -f "$dir/$name.md" ]; then
      err "analyze 鮮度: $f は $name.md を記録しているが現物が無い（陳腐化）。再 analyze せよ"; abroken=1; continue
    fi
    current="$(git hash-object "$dir/$name.md")"
    if [ "$recorded" != "$current" ]; then
      err "analyze 鮮度: $f は $name.md が生成時から変化（陳腐化）。再 analyze せよ"; abroken=1
    fi
  done
}
for f in specs/*/analyze-report.md examples/*/analyze-report.md; do
  check_analyze_report "$f"
done
[ "$abroken" -eq 0 ] && ok "analyze レポート: 保存済みは CRITICAL=0 かつ入力と鮮度一致（無ければ素通り）"

# 段階入口の事前条件ゲート（条件付き・example 非依存）。
# 思想は analyze ゲートと同型——「未解決ゼロの強制」ではなく「黙殺の禁止／追跡ある先送りは許す」。
# spec に生きた未解決（行頭の箇条書きとして裸で書かれ、~~…~~ で打ち消されていない
# [NEEDS CLARIFICATION:）が残るのに、plan.md が在りながら NEEDS CLARIFICATION に一言も
# 触れていなければ「黙殺」= NG。plan 未着手（plan.md 無し）／生きたマーカー無しは無風で通る
# （入口で止める役は prompts/ 側。check は plan が在るのに黙殺した乖離だけを捕まえる）。
gbroken=0
check_precondition() {
  local spec="$1" plan="$2"
  [ -f "$spec" ] || return 0
  local live
  live="$(grep -nE '^[[:space:]]*- \[NEEDS CLARIFICATION:' "$spec" | grep -v '~~' || true)"
  [ -z "$live" ] && return 0          # 生きたマーカー無し → 無風
  [ -f "$plan" ] || return 0          # plan 未着手 → 無風
  grep -qF 'NEEDS CLARIFICATION' "$plan" \
    || { err "事前条件ゲート: $spec に未解決の [NEEDS CLARIFICATION] が残るのに $plan が一言も触れていない（黙殺の禁止）"; gbroken=1; }
}
for d in specs/*/ examples/*/; do
  check_precondition "${d}spec.md" "${d}plan.md"
done
[ "$gbroken" -eq 0 ] && ok "事前条件: spec の生きた未解決は plan で追跡されている（無ければ素通り）"

echo ""
if [ "$fail" -ne 0 ]; then
  echo "検査失敗。上の NG を修正せよ。" >&2
  exit 1
fi
echo "すべての検査を通過した。"
