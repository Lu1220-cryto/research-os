[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$testsRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $testsRoot
$suites = @(
    (Join-Path $root "scripts\health_check.ps1"),
    (Join-Path $testsRoot "run_control_plane_tests.ps1"),
    (Join-Path $testsRoot "run_action_loop_tests.ps1"),
    (Join-Path $testsRoot "run_weekly_closure_tests.ps1"),
    (Join-Path $testsRoot "run_flexible_learning_tests.ps1"),
    (Join-Path $testsRoot "run_codex_agy_bridge_tests.ps1")
)
foreach ($suite in $suites) {
    Write-Output ("RUN=" + $suite)
    & powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File $suite
    if ($LASTEXITCODE -ne 0) { throw "Suite failed with exit code ${LASTEXITCODE}: $suite" }
}
Write-Output "PUBLIC_TEST_SUMMARY: SUITES=6; FAIL=0"
