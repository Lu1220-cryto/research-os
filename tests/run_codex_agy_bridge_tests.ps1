[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$testsRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $MyInvocation.MyCommand.Path))
$researchOsRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $testsRoot))
$bridge = Join-Path $researchOsRoot "scripts\Invoke-CodexAgy.ps1"
$skill = Join-Path $researchOsRoot "skills\codex-agy-collaboration\SKILL.md"
$schema = Join-Path $researchOsRoot "schemas\codex_agy_result.schema.json"
$tmpRoot = Join-Path $testsRoot "tmp\codex-agy-bridge-tests"
$results = @()

function Assert-Test([string]$Name, [bool]$Condition, [string]$Detail) {
    $status = if ($Condition) { "PASS" } else { "FAIL" }
    $script:results += [pscustomobject]@{ Status = $status; Test = $Name; Detail = $Detail }
    Write-Output ("[{0}] {1}: {2}" -f $status, $Name, $Detail)
}
function Test-Syntax([string]$Path) {
    $tokens = $null; $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$errors) | Out-Null
    return @($errors).Count -eq 0
}
function Invoke-Bridge([string[]]$Arguments) {
    $previousPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        $output = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $bridge @Arguments 2>&1 | ForEach-Object { $_.ToString() })
        $childExit = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousPreference }
    return [pscustomobject]@{ Exit = $childExit; Text = ($output -join [Environment]::NewLine) }
}

if (Test-Path -LiteralPath $tmpRoot) { Remove-Item -LiteralPath $tmpRoot -Recurse -Force }
New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null
$context = Join-Path $tmpRoot "context.md"
[System.IO.File]::WriteAllText($context, "verified context", (New-Object System.Text.UTF8Encoding($false)))

Assert-Test "T01 PowerShell syntax" (Test-Syntax $bridge) "bridge parses"
try { $parsedSchema = Get-Content -LiteralPath $schema -Raw -Encoding UTF8 | ConvertFrom-Json; $schemaOk = $parsedSchema.required.Count -eq 8 } catch { $schemaOk = $false }
Assert-Test "T02 result schema" $schemaOk "JSON parses and has eight required fields"
$skillText = Get-Content -LiteralPath $skill -Raw -Encoding UTF8
Assert-Test "T03 skill has no scaffold TODO" (-not $skillText.Contains("TODO")) "skill is complete"
Assert-Test "T04 dangerous bypass absent" (-not ((Get-Content -LiteralPath $bridge -Raw -Encoding UTF8) -match 'dangerously-skip-permissions')) "bridge never emits bypass flag"

$dry = Invoke-Bridge @("-Mode", "review", "-Task", "independent check", "-ContextFile", $context, "-OutputRoot", (Join-Path $tmpRoot "dry"), "-DryRun")
Assert-Test "T05 review dry-run" ($dry.Exit -eq 0 -and $dry.Text -match 'DRY_RUN') ("exit={0}" -f $dry.Exit)
$dryReceipt = $dry.Text | ConvertFrom-Json
$dryTask = Get-Content -LiteralPath (Join-Path $dryReceipt.run_dir "task.md") -Raw -Encoding UTF8
Assert-Test "T06 read-only isolation contract" ($dryTask -match 'Read only task.md' -and $dryReceipt.agy_arguments -contains 'plan' -and $dryReceipt.agy_arguments -contains '--sandbox') "plan and sandbox are explicit"
Assert-Test "T07 context copied" ((Get-Content -LiteralPath (Join-Path $dryReceipt.run_dir "context.md") -Raw -Encoding UTF8) -eq 'verified context') "curated context only"

$reject = Invoke-Bridge @("-Mode", "bounded-work", "-Task", "edit", "-Workspace", $researchOsRoot, "-AllowImplementation", "-OutputRoot", (Join-Path $tmpRoot "reject"), "-DryRun")
Assert-Test "T08 canonical workspace rejected" ($reject.Exit -ne 0 -and $reject.Text -match 'workspace must be isolated') ("exit={0}" -f $reject.Exit)
$isolated = Join-Path $testsRoot "tmp\codex-agy\sample"
New-Item -ItemType Directory -Path $isolated -Force | Out-Null
$bounded = Invoke-Bridge @("-Mode", "bounded-work", "-Task", "edit", "-Workspace", $isolated, "-AllowImplementation", "-OutputRoot", (Join-Path $tmpRoot "bounded"), "-DryRun")
Assert-Test "T09 isolated bounded-work accepted" ($bounded.Exit -eq 0 -and $bounded.Text -match 'accept-edits') ("exit={0}" -f $bounded.Exit)

$mockOk = Join-Path $tmpRoot "agy-ok.cmd"
@'
@echo off
echo {"conversation_id":"mock-conversation-123","response":{"status":"completed","summary":"ok","findings":[],"evidence":[],"limitations":[],"recommended_next_action":"verify","changes_claimed":[],"verification_claimed":[]}}
'@ | Set-Content -LiteralPath $mockOk -Encoding ASCII
$ok = Invoke-Bridge @("-Mode", "review", "-Task", "mock", "-AgyPath", $mockOk, "-OutputRoot", (Join-Path $tmpRoot "ok"))
Assert-Test "T10 structured success classified" ($ok.Exit -eq 0 -and $ok.Text -match 'COMPLETED' -and $ok.Text -match 'mock-conversation-123') ("exit={0}" -f $ok.Exit)

$mockAuth = Join-Path $tmpRoot "agy-auth.cmd"
@'
@echo off
echo Please sign in to Antigravity 1>&2
exit /b 1
'@ | Set-Content -LiteralPath $mockAuth -Encoding ASCII
$auth = Invoke-Bridge @("-Mode", "review", "-Task", "mock", "-AgyPath", $mockAuth, "-OutputRoot", (Join-Path $tmpRoot "auth"))
Assert-Test "T11 authentication failure classified" ($auth.Exit -ne 0 -and $auth.Text -match 'AUTH_REQUIRED') ("exit={0}" -f $auth.Exit)

$mockPermission = Join-Path $tmpRoot "agy-permission.cmd"
@'
@echo off
echo Tool was soft-denied because permission requires approval 1>&2
echo {"conversation_id":"mock-conversation-456","response":{"status":"completed","summary":"claimed","findings":[],"evidence":[],"limitations":[],"recommended_next_action":"none","changes_claimed":[],"verification_claimed":[]}}
exit /b 0
'@ | Set-Content -LiteralPath $mockPermission -Encoding ASCII
$permission = Invoke-Bridge @("-Mode", "review", "-Task", "mock", "-AgyPath", $mockPermission, "-OutputRoot", (Join-Path $tmpRoot "permission"))
Assert-Test "T12 soft denial overrides exit zero" ($permission.Exit -ne 0 -and $permission.Text -match 'PERMISSION_BLOCKED') ("exit={0}" -f $permission.Exit)

$mockUnknown = Join-Path $tmpRoot "agy-unknown.cmd"
@'
@echo off
echo {"conversation_id":"mock-conversation-789","response":{"status":"completed","summary":"bad","findings":[],"evidence":[],"limitations":[],"recommended_next_action":"none","changes_claimed":[],"verification_claimed":[],"unexpected":"reject me"}}
'@ | Set-Content -LiteralPath $mockUnknown -Encoding ASCII
$unknown = Invoke-Bridge @("-Mode", "review", "-Task", "mock", "-AgyPath", $mockUnknown, "-OutputRoot", (Join-Path $tmpRoot "unknown"))
Assert-Test "T13 unknown result fields rejected" ($unknown.Exit -ne 0 -and $unknown.Text -match 'INVALID_RESULT') ("exit={0}" -f $unknown.Exit)

$mockAuthContext = Join-Path $tmpRoot "agy-auth-context.cmd"
@'
@echo off
echo opening C:\Users\demo_user\.gemini\antigravity-cli\log\cli.log: Access is denied 1>&2
echo You are not logged into Antigravity 1>&2
exit /b 1
'@ | Set-Content -LiteralPath $mockAuthContext -Encoding ASCII
$authContext = Invoke-Bridge @("-Mode", "review", "-Task", "mock", "-AgyPath", $mockAuthContext, "-OutputRoot", (Join-Path $tmpRoot "auth-context"))
Assert-Test "T14 sandbox credential failure is not device logout" ($authContext.Exit -ne 0 -and $authContext.Text -match 'AUTH_CONTEXT_UNAVAILABLE' -and $authContext.Text -notmatch 'AUTH_REQUIRED') ("exit={0}" -f $authContext.Exit)

$failCount = @($results | Where-Object { $_.Status -eq "FAIL" }).Count
Write-Output ("CODEX_AGY_BRIDGE_TEST_SUMMARY: TESTS={0}; FAIL={1}" -f $results.Count, $failCount)
if ($failCount -gt 0) { exit 2 }
exit 0
