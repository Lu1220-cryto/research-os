[CmdletBinding()]
param(
    [string]$RegistryPath,
    [switch]$Strict
)

$ErrorActionPreference = "Stop"
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = [System.IO.Path]::GetFullPath((Split-Path -Parent $scriptRoot))
if ([string]::IsNullOrWhiteSpace($RegistryPath)) {
    $RegistryPath = Join-Path $root "project_registry.yaml"
}
$results = @()

function Add-Check {
    param([string]$Status, [string]$Check, [string]$Detail)
    $script:results += [PSCustomObject]@{ Status = $Status; Check = $Check; Detail = $Detail }
}

function Test-RequiredPath {
    param([string]$RelativePath, [switch]$Directory)
    $path = Join-Path $root $RelativePath
    $ok = if ($Directory) { Test-Path -LiteralPath $path -PathType Container } else { Test-Path -LiteralPath $path -PathType Leaf }
    Add-Check $(if ($ok) { "PASS" } else { "FAIL" }) $RelativePath $(if ($ok) { "present" } else { "missing" })
}

foreach ($path in @(
    "README.md", "LICENSE", "SECURITY.md", "AGENTS.md", "ARCHITECTURE.md",
    "project_registry.yaml", ".project\SYSTEM_STATE.md",
    "schemas\project.schema.json", "schemas\work_package.schema.json",
    "schemas\execution_gate.schema.json", "schemas\run_manifest.schema.json",
    "scripts\new_project.ps1", "scripts\new_run_manifest.ps1",
    "scripts\gate_check.ps1", "scripts\inbox_scan.ps1",
    "scripts\verify_artifact.ps1", "scripts\verify_nas_propagation.ps1",
    "scripts\build_status_panel.ps1",
    "vault-template\00_Learning\Automation\New-LearningDay.ps1",
    "vault-template\00_Learning\Automation\Process-LearningFeedback.ps1",
    "vault-template\00_Learning\Automation\Close-LearningWeek.ps1",
    "vault-template\00_Learning\Automation\New-LearningWeek.ps1"
)) { Test-RequiredPath $path }

foreach ($path in @("docs", "schemas", "scripts", "templates", "tests", "vault-template", "examples\DEMO_PROJECT")) {
    Test-RequiredPath $path -Directory
}

if (-not (Test-Path -LiteralPath $RegistryPath -PathType Leaf)) {
    Add-Check "FAIL" "Registry" "missing: $RegistryPath"
} else {
    $registry = Get-Content -LiteralPath $RegistryPath -Raw -Encoding UTF8
    $projectIds = @([regex]::Matches($registry, '(?m)^\s*-\s*project_id:\s*"?([^"\r\n]+)"?\s*$') | ForEach-Object { $_.Groups[1].Value.Trim() })
    Add-Check $(if ($projectIds.Count -ge 1) { "PASS" } else { "FAIL" }) "Registry projects" ("count=" + $projectIds.Count + "; ids=" + ($projectIds -join ','))
    foreach ($projectId in $projectIds) {
        $block = [regex]::Match($registry, '(?ms)^\s*-\s*project_id:\s*"?' + [regex]::Escape($projectId) + '"?\s*$.*?(?=^\s*-\s*project_id:|\z)').Value
        $configMatch = [regex]::Match($block, '(?m)^\s*config:\s*"?([^"\r\n]+)"?\s*$')
        if (-not $configMatch.Success) {
            Add-Check "FAIL" "Project config $projectId" "config field missing"
            continue
        }
        $configPath = $configMatch.Groups[1].Value.Trim()
        if (-not [System.IO.Path]::IsPathRooted($configPath)) { $configPath = Join-Path $root $configPath }
        Add-Check $(if (Test-Path -LiteralPath $configPath -PathType Leaf) { "PASS" } else { "FAIL" }) "Project config $projectId" $configPath
    }
}

$parseFailures = 0
$powerShellFiles = @(Get-ChildItem -LiteralPath $root -Recurse -File -Filter *.ps1 | Where-Object { $_.FullName -notmatch '[\\/]tests[\\/]tmp[\\/]' })
foreach ($file in $powerShellFiles) {
    $tokens = $null
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
    if ($errors.Count -gt 0) {
        $parseFailures += $errors.Count
        Add-Check "FAIL" "PowerShell parser" ($file.FullName + ": " + (($errors | ForEach-Object Message) -join '; '))
    }
}
if ($parseFailures -eq 0) { Add-Check "PASS" "PowerShell parser" ("files=" + $powerShellFiles.Count) }

$jsonFailures = 0
$jsonFiles = @(Get-ChildItem -LiteralPath $root -Recurse -File -Filter *.json | Where-Object { $_.FullName -notmatch '[\\/]tests[\\/]tmp[\\/]' })
foreach ($file in $jsonFiles) {
    try { $null = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json }
    catch { $jsonFailures++; Add-Check "FAIL" "JSON parse" ($file.FullName + ": " + $_.Exception.Message) }
}
if ($jsonFailures -eq 0) { Add-Check "PASS" "JSON parse" ("files=" + $jsonFiles.Count) }

$forbiddenPatterns = [ordered]@{
    "private Windows user path" = '(?i)C:\\Users\\hw'
    "private vault path" = '(?i)D:\\obsidian_base|D:/obsidian_base'
    "private sync path" = '(?i)D:\\SynologyDrive|D:/SynologyDrive'
    "private server identifier" = '(?i)sonic111|cn6\.quickconnect\.cn|luzhengyi'
    "private project identifier" = '(?i)TREM2|BIOLIPIDNET'
    "private accession" = '(?i)\b(?:GSE|SRR|PRJNA)\d+\b'
    "assigned credential" = '(?im)^\s*(?:password|passwd|token|api[_-]?key|secret|_sid)\s*[:=]\s*[^\s#<][^\r\n]*$'
}
$textExtensions = @('.md','.txt','.yaml','.yml','.json','.csv','.ps1','.cmd','.html')
$textFiles = @(Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {
    $textExtensions -contains $_.Extension.ToLowerInvariant() -and $_.FullName -notmatch '[\\/]\.git[\\/]|[\\/]tests[\\/]tmp[\\/]|status_panel\.html$|[\\/]scripts[\\/]health_check\.ps1$'
})
foreach ($entry in $forbiddenPatterns.GetEnumerator()) {
    $hits = @()
    foreach ($file in $textFiles) {
        $content = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
        if ($content -match $entry.Value) { $hits += $file.FullName.Substring($root.Length).TrimStart('\') }
    }
    Add-Check $(if ($hits.Count -eq 0) { "PASS" } else { "FAIL" }) ("Public hygiene: " + $entry.Key) $(if ($hits.Count -eq 0) { "no findings" } else { $hits -join ',' })
}

$failCount = @($results | Where-Object Status -eq "FAIL").Count
$warnCount = @($results | Where-Object Status -eq "WARN").Count
$results | Format-Table -AutoSize | Out-String -Width 240 | Write-Output
Write-Output ("SUMMARY: FAIL={0}; WARN={1}; scripts={2}; json={3}; mode=read-only" -f $failCount, $warnCount, $powerShellFiles.Count, $jsonFiles.Count)
if ($failCount -gt 0 -or ($Strict -and $warnCount -gt 0)) { exit 2 }
exit 0
