[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$testsRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $MyInvocation.MyCommand.Path))
$root = [System.IO.Path]::GetFullPath((Split-Path -Parent $testsRoot))
$scripts = Join-Path $root "scripts"
$fixtures = Join-Path $testsRoot "fixtures"
$tmp = Join-Path $testsRoot "tmp\control-plane"
$results = @()

function Add-Test([string]$Name, [bool]$Passed, [string]$Detail) {
    $script:results += [PSCustomObject]@{ Status = $(if ($Passed) { "PASS" } else { "FAIL" }); Test = $Name; Detail = $Detail }
}
function Invoke-Child([string]$Path, [string[]]$Arguments) {
    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    $output = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Path @Arguments 2>&1 | ForEach-Object { $_.ToString() })
    $exitCode = $LASTEXITCODE
    $ErrorActionPreference = $oldPreference
    return [PSCustomObject]@{ ExitCode = $exitCode; Text = $output -join [Environment]::NewLine }
}

try {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    New-Item -ItemType Directory -Path $tmp -Force | Out-Null

    $scan = Invoke-Child (Join-Path $scripts "inbox_scan.ps1") @("-InboxRoot", (Join-Path $fixtures "inbox"))
    $items = @($scan.Text | ConvertFrom-Json)
    Add-Test "Inbox matcher selects hypothesis+inbox only" ($scan.ExitCode -eq 0 -and @($items | Where-Object { $_.source.ref -match 'pending_hypothesis' }).Count -eq 1 -and @($items | Where-Object { $_.source.ref -match 'archived' }).Count -eq 0) $scan.Text

    $decision = Join-Path $tmp "approved_decision.md"
    [System.IO.File]::WriteAllText($decision, "---`r`ntype: decision`r`nstatus: approved`r`ndecision_state: approved`r`nchosen_option: synthetic-demo`r`nexecution_gate:`r`n  conditions:`r`n    - id: qualify`r`n      state: met`r`n      evidence_ref: synthetic`r`n  blocked_by: []`r`n---`r`n", [System.Text.UTF8Encoding]::new($true))
    $package = Join-Path $tmp "approved_package.json"
    $packageObject = [ordered]@{
        package_id = "WP-PUBLIC-TEST-001"; project_id = "DEMO_PROJECT"; objective = "Synthetic gate test"; lane = "review"; tier = "green"
        scope = @($tmp); actions = @("read"); destructive = $false; allow_git_commit = $false; allow_network = $false; allow_external_paths = $false
        gates = @([ordered]@{ decision_pointer = $decision; requires = "execution_gate.conditions[qualify].state == met" })
        status = "proposed"
    }
    [System.IO.File]::WriteAllText($package, ($packageObject | ConvertTo-Json -Depth 8), [System.Text.UTF8Encoding]::new($false))
    $gate = Invoke-Child (Join-Path $scripts "gate_check.ps1") @("-PackagePath", $package)
    Add-Test "Machine-readable approved gate passes" ($gate.ExitCode -eq 0 -and $gate.Text -match 'GATE_RESULT=PASS') $gate.Text

    $naturalDecision = Join-Path $tmp "natural_language_decision.md"
    [System.IO.File]::WriteAllText($naturalDecision, "---`r`ntype: decision`r`nstatus: approved`r`n---`r`nApproved in prose only.`r`n", [System.Text.UTF8Encoding]::new($true))
    $packageObject.gates = @([ordered]@{ decision_pointer = $naturalDecision; requires = "approved in prose" })
    [System.IO.File]::WriteAllText($package, ($packageObject | ConvertTo-Json -Depth 8), [System.Text.UTF8Encoding]::new($false))
    $natural = Invoke-Child (Join-Path $scripts "gate_check.ps1") @("-PackagePath", $package)
    Add-Test "Natural-language gate fails closed" ($natural.ExitCode -ne 0 -and $natural.Text -match 'UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX') $natural.Text

    $demoTarget = Join-Path $root "projects\PUBLIC_TEST_PROJECT"
    $scaffold = Invoke-Child (Join-Path $scripts "new_project.ps1") @("-ProjectId", "PUBLIC_TEST_PROJECT", "-ProjectName", "Public test project")
    Add-Test "Project scaffold defaults to dry-run" ($scaffold.ExitCode -eq 0 -and $scaffold.Text -match 'DRY-RUN' -and -not (Test-Path -LiteralPath $demoTarget)) $scaffold.Text

    $panel = Invoke-Child (Join-Path $scripts "build_status_panel.ps1") @()
    $panelPath = Join-Path $root "status_panel.html"
    $panelText = if (Test-Path -LiteralPath $panelPath) { Get-Content -LiteralPath $panelPath -Raw -Encoding UTF8 } else { "" }
    Add-Test "Static panel builds from synthetic state" ($panel.ExitCode -eq 0 -and $panelText -match 'DEMO_PROJECT' -and $panelText -match 'static/read-only projection') $panel.Text

    $fail = @($results | Where-Object Status -eq "FAIL").Count
    $results | Format-Table -AutoSize | Out-String -Width 220 | Write-Output
    if ($fail -gt 0) {
        $results | Where-Object Status -eq "FAIL" | ForEach-Object { Write-Output ("FAIL_DETAIL[{0}]={1}" -f $_.Test, $_.Detail) }
    }
    Write-Output ("CONTROL_PLANE_TEST_SUMMARY: TESTS={0}; FAIL={1}" -f $results.Count, $fail)
    if ($fail -gt 0) { exit 2 }
    exit 0
} finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
}
