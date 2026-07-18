---
description: 仕様・設計・タスク（spec/plan/tasks）の整合性を横断検証する。ユーザーが整合性・矛盾・抜け漏れの確認を求めたときや、文脈上その検証が有用なときに使う。監査対象は読み取り専用。
---

`prompts/analyze.md` を読み、その手順に厳密に従って実行せよ。

対象（任意）: $ARGUMENTS（省略時は最新の specs/NNN-*）

ただしレポートの保存（specs/NNN-*/analyze-report.md への書き込み）は、保存の前に
必ずユーザーの承認を求めること。承認が得られるまで書き込まない（検証と結果の表示
までは承認不要）。この skill を起点に他の SDD 段階（specify/plan/tasks/implement 等）を
起動しない。
