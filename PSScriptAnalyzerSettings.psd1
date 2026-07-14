@{
    # PSScriptAnalyzer settings for scripts/*.ps1 (used by CI and available locally):
    #   Invoke-ScriptAnalyzer -Path scripts -Settings PSScriptAnalyzerSettings.psd1
    #
    # Exclusions are STYLE rules only, each with its reason recorded here (per the
    # gate-self-verification spec, AC-2.2: suppressions must carry an explicit rationale).
    # Anything that signals a real defect must be fixed in the script, not excluded.
    Severity     = @('Error', 'Warning')
    ExcludeRules = @(
        # These scripts are CLI checkers/test runners; the console text ("OK:"/"NG:" lines)
        # IS the product, intentionally host-bound and never meant to be piped as objects.
        'PSAvoidUsingWriteHost',

        # Helper names deliberately mirror their bash-lung twins (check_agent -> Check-Agent,
        # ok/fail -> Pass/Fail) so the two implementations can be reviewed side by side.
        # They are internal to each script, never exported as cmdlets.
        'PSUseApprovedVerbs',
        'PSUseSingularNouns',

        # State-changing helpers (New-Sandbox, Set-Utf8, ...) operate only on throwaway
        # temp sandboxes inside test runners; -WhatIf/ShouldProcess support would add
        # ceremony with nothing real to protect.
        'PSUseShouldProcessForStateChangingFunctions'
    )
}
