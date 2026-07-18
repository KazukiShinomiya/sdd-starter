<#
.SYNOPSIS
  Regression-test the detection power of check.ps1 (gate self-verification, zero-dependency).
.DESCRIPTION
  Mirrors scripts/test-gates.sh for Windows. Injects known defects into a sandbox copy of
  the working tree and verifies that check.ps1 exits 1 AND emits the expected NG message
  (so a failure for an unrelated reason is not mistaken for detection). Both lungs verify
  the SAME defect set, one against each check implementation.
  Design (same as the bash lung):
    - defects are ad-hoc mutations of real-artifact copies, not static fixtures,
      so they track the template as it evolves;
    - every case gets a FRESH sandbox (no "restore" step to get wrong, no cross-case bleed);
    - the real working tree is never written to.
  Expected-NG needles are ASCII-only on purpose: the child powershell's stdout crosses a
  console-encoding boundary where Japanese text may be mangled on some runners.
  NOTE: this file is saved as UTF-8 WITH BOM because the injected mutations contain
  Japanese headings and the arrow/section glyphs.
#>
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$fail = $false
function Fail($m) { Write-Host "NG: $m"; $script:fail = $true }
function Pass($m) { Write-Host "OK: $m" }

$base = Join-Path ([System.IO.Path]::GetTempPath()) ("gates-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $base | Out-Null

$script:count = 0
function New-Sandbox {
  $script:count++
  $sb = Join-Path $base ("case-" + $script:count)
  New-Item -ItemType Directory -Force -Path $sb | Out-Null
  Get-ChildItem $root -Force | Where-Object { $_.Name -ne '.git' } |
    Copy-Item -Destination $sb -Recurse -Force
  return $sb
}

# Run the sandbox's check.ps1 as a CHILD process (its `exit` must not kill this runner)
# with a localized ErrorActionPreference, judging by exit code (same idiom as test-parity.ps1).
function Invoke-Check($sb) {
  $old = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    $checkPath = Join-Path $sb 'scripts\check.ps1'
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -Command "& '$checkPath'" 2>$null
    return [pscustomobject]@{ Text = (@($out) -join "`n"); Code = $LASTEXITCODE }
  } finally {
    $ErrorActionPreference = $old
  }
}

# Mutation helpers: read/write UTF-8 explicitly so PowerShell 5.1 never guesses CP932.
function Get-Utf8($p) { return [System.IO.File]::ReadAllText($p, [System.Text.Encoding]::UTF8) }
function Set-Utf8($p, $text) {
  $enc = New-Object System.Text.UTF8Encoding($false)   # no BOM: matches the repo's md default
  [System.IO.File]::WriteAllText($p, $text, $enc)
}
function Remove-MatchingLine($p, $pattern) {
  $kept = @((Get-Utf8 $p) -split "\r?\n") | Where-Object { $_ -notmatch $pattern }
  Set-Utf8 $p ($kept -join "`n")
}
function Edit-Literal($p, $find, $replace) {
  Set-Utf8 $p (Get-Utf8 $p).Replace($find, $replace)
}
function Add-TrailingLine($p, $line) {
  Set-Utf8 $p ((Get-Utf8 $p) + "`n" + $line + "`n")
}

function Expect-Ng($label, $needle, $sb) {
  $r = Invoke-Check $sb
  if ($r.Code -eq 0) {
    Fail "${label}: check passed despite the injected defect (detection regressed)"
    return
  }
  if ($r.Text.Contains($needle)) { Pass $label }
  else {
    Fail "${label}: check failed but the expected NG ('$needle') is missing"
    @($r.Text -split "`n") | ForEach-Object { Write-Host "      $_" }
  }
}

# Positive-side assertion: a copy that SHOULD pass (e.g. the backward-compat skip path)
# must exit 0. Guards the "passes on purpose" routes, not just defect detection.
function Expect-Ok($label, $sb) {
  $r = Invoke-Check $sb
  if ($r.Code -eq 0) { Pass $label }
  else {
    Fail "${label}: expected pass but check failed"
    @($r.Text -split "`n") | ForEach-Object { Write-Host "      $_" }
  }
}

try {
  # --- baseline: an unmodified copy must pass (also validates sandbox construction) ---
  $sb = New-Sandbox
  $r = Invoke-Check $sb
  if ($r.Code -eq 0) { Pass "baseline: unmodified copy passes check" }
  else {
    Fail "baseline: unmodified copy FAILS check (all further cases would be meaningless)"
    @($r.Text -split "`n") | ForEach-Object { Write-Host "      $_" }
    Write-Host ""
    Write-Host "Gate regression test FAILED. See the NG items above."
    exit 1
  }

  # --- case 1: entry set — an entry file goes missing ---
  $sb = New-Sandbox
  Remove-Item (Join-Path $sb '.claude\commands\status.md')
  Expect-Ng "entry set: detects a missing entry" "command set differs from prompts/" $sb

  # --- case 2: entry broken link — reference to a nonexistent prompt ---
  $sb = New-Sandbox
  Add-TrailingLine (Join-Path $sb '.claude\commands\specify.md') '<!-- prompts/zzzz.md -->'
  Expect-Ng "entry broken link: detects a reference to a missing prompt" "entry references missing prompts/zzzz.md" $sb

  # --- case 3: entry self-reference — entry wired to someone else's prompt ---
  $sb = New-Sandbox
  Edit-Literal (Join-Path $sb '.cursor\commands\specify.md') 'prompts/specify.md' 'prompts/plan.md'
  Expect-Ng "entry self-ref: detects mis-wiring" "does not reference its own prompt (prompts/specify.md)" $sb

  # --- case 4: template broken link — mention of a nonexistent template ---
  $sb = New-Sandbox
  Add-TrailingLine (Join-Path $sb 'README.md') '(injected by gate regression test: nonexistent-template.md)'
  Expect-Ng "template broken link: detects a missing template" "broken link: missing templates/nonexistent-template.md" $sb

  # --- case 5: prompts structure — a required section disappears ---
  $sb = New-Sandbox
  Remove-MatchingLine (Join-Path $sb 'prompts\status.md') '^## 禁止$'
  Expect-Ng "prompts structure: detects a missing required section" "prompts structure: status.md is missing section" $sb

  # --- case 6: template self-consistency — a required heading leaves the template ---
  $sb = New-Sandbox
  Remove-MatchingLine (Join-Path $sb 'templates\spec-template.md') '^## 5\. 非機能要件'
  Expect-Ng "template sync: detects drift from check's heading list" "template sync: templates/spec-template.md is missing required heading" $sb

  # --- case 7: examples freshness — an example loses a required heading ---
  $sb = New-Sandbox
  Remove-MatchingLine (Join-Path $sb 'examples\url-shortener\spec.md') '^## 4\. スコープ'
  Expect-Ng "examples freshness: detects a missing heading" "url-shortener\spec.md is missing heading" $sb

  # --- case 8: trace pair — sec.8 heading stays but its back-references vanish ---
  $sb = New-Sandbox
  Edit-Literal (Join-Path $sb 'examples\library-loan\spec.md') '→ §8' ''
  Expect-Ng "trace pair: detects a half-wired trace" "must carry heading" $sb

  # --- case 9: analyze persistence — malformed summary line ---
  $sb = New-Sandbox
  Edit-Literal (Join-Path $sb 'examples\library-loan\analyze-report.md') `
    'ANALYZE-SUMMARY critical=0 warning=1 info=1' 'ANALYZE-SUMMARY critical=0 warning=1'
  Expect-Ng "analyze persistence: detects a malformed summary line" "summary line is malformed" $sb

  # --- case 10: analyze gate — CRITICAL>0 ---
  $sb = New-Sandbox
  Edit-Literal (Join-Path $sb 'examples\library-loan\analyze-report.md') `
    'ANALYZE-SUMMARY critical=0' 'ANALYZE-SUMMARY critical=2'
  Expect-Ng "analyze gate: detects CRITICAL>0" "has CRITICAL=2" $sb

  # --- case 11: precondition — a live unresolved marker the plan never mentions ---
  $sb = New-Sandbox
  Add-TrailingLine (Join-Path $sb 'examples\url-shortener\spec.md') '- [NEEDS CLARIFICATION: injected by gate regression test]'
  Expect-Ng "precondition: detects a plan silently ignoring the marker" "(no silent ignoring)" $sb

  # --- case 12: analyze freshness — inputs changed after the report was generated (stale) ---
  $sb = New-Sandbox
  Add-TrailingLine (Join-Path $sb 'examples\library-loan\spec.md') '<!-- injected by gate regression test -->'
  Expect-Ng "analyze freshness: detects a stale report" "(stale)" $sb

  # --- case 13: analyze freshness — malformed ANALYZE-INPUTS line (a field is missing) ---
  $sb = New-Sandbox
  $rp = Join-Path $sb 'examples\library-loan\analyze-report.md'
  Set-Utf8 $rp ((Get-Utf8 $rp) -replace ' tasks=[0-9a-f]+', '')
  Expect-Ng "analyze freshness: detects a malformed fingerprint line" "ANALYZE-INPUTS line is malformed" $sb

  # --- case 14: analyze freshness — a report without the fingerprint line passes (backward compat) ---
  $sb = New-Sandbox
  Remove-MatchingLine (Join-Path $sb 'examples\library-loan\analyze-report.md') '^ANALYZE-INPUTS '
  Expect-Ok "analyze freshness: no fingerprint = skip (backward compat)" $sb

  # --- case 15: entry set (new agent, flat layout: windsurf) — an entry file goes missing ---
  $sb = New-Sandbox
  Remove-Item (Join-Path $sb '.windsurf\workflows\status.md')
  Expect-Ng "entry set (windsurf): detects a missing entry" "windsurf: command set differs from prompts/" $sb

  # --- case 16: entry set (new agent, nested layout: codex) — a skill folder goes missing ---
  $sb = New-Sandbox
  Remove-Item -Recurse (Join-Path $sb '.agents\skills\status')
  Expect-Ng "entry set (codex): detects a missing skill folder" "codex: command set differs from prompts/" $sb
}
finally {
  Remove-Item -Recurse -Force $base -ErrorAction SilentlyContinue
}

Write-Host ""
if ($fail) { Write-Host "Gate regression test FAILED. See the NG items above."; exit 1 }
Write-Host "All gate regression tests passed (baseline + 15 defect cases + 1 backward-compat)."
exit 0
