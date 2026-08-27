[CmdletBinding()]
param(
    [string]$InboxRoot,
    [string]$MatcherType = "hypothesis",
    [string]$MatcherStatus = "inbox",
    [string]$PreviewOutputDir
)

# Research OS L1.1 inbox scanner (DRY-RUN ONLY).
# Reads Obsidian Inbox cards and prints proposed work package previews as JSON.
# This script has no -Apply switch: L1.1 never writes Obsidian or a production queue.
# Optional -PreviewOutputDir is restricted to inside the Research OS control plane.
$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$researchOsRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $scriptDir))
if (-not (Test-Path -LiteralPath (Join-Path $researchOsRoot "project_registry.yaml") -PathType Leaf)) {
    throw "Could not resolve the Research OS control plane from the script location: $researchOsRoot"
}
if ([string]::IsNullOrWhiteSpace($InboxRoot)) {
    $InboxRoot = Join-Path $researchOsRoot "vault-template\01_Inbox"
}
if (-not (Test-Path -LiteralPath $InboxRoot -PathType Container)) {
    throw "Inbox root not found: $InboxRoot"
}

$previewDir = $null
if (-not [string]::IsNullOrWhiteSpace($PreviewOutputDir)) {
    $previewDir = [System.IO.Path]::GetFullPath($PreviewOutputDir)
    $rootPrefix = $researchOsRoot.TrimEnd('\') + "\"
    if (-not $previewDir.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "PreviewOutputDir must be inside the Research OS control plane: $previewDir"
    }
    if (-not (Test-Path -LiteralPath $previewDir -PathType Container)) {
        throw "PreviewOutputDir must already exist (L1.1 does not create directories): $previewDir"
    }
}

function Get-FrontmatterScalar {
    param([string]$Text, [string]$Key)
    $pattern = '(?m)^' + [regex]::Escape($Key) + '\s*:\s*"?([^"\r\n]+)"?\s*$'
    $match = [regex]::Match($Text, $pattern)
    if (-not $match.Success) { return $null }
    return $match.Groups[1].Value.Trim()
}

$previews = @()
$index = 0
$dateTag = (Get-Date).ToString("yyyyMMdd")

Get-ChildItem -LiteralPath $InboxRoot -Filter *.md -File | ForEach-Object {
    $card = $_
    $text = Get-Content -LiteralPath $card.FullName -Raw -Encoding UTF8
    $type = Get-FrontmatterScalar $text "type"
    $status = Get-FrontmatterScalar $text "status"
    if ($null -eq $type -or $null -eq $status) { return }

    $typeMatch = [string]::Equals($type, $MatcherType, [System.StringComparison]::OrdinalIgnoreCase)
    $statusMatch = [string]::Equals($status, $MatcherStatus, [System.StringComparison]::OrdinalIgnoreCase)
    if (-not ($typeMatch -and $statusMatch)) {
        Write-Verbose ("SKIP (type={0}, status={1}): {2}" -f $type, $status, $card.Name)
        return
    }

    $index++
    $objective = $card.Name
    $headingMatch = [regex]::Match($text, '(?m)^#\s+(.+?)\s*$')
    if ($headingMatch.Success) { $objective = $headingMatch.Groups[1].Value.Trim() }

    $historyItem = [ordered]@{
        at = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss.fffzzz", [System.Globalization.CultureInfo]::InvariantCulture)
        from = "proposed"
        to = "proposed"
        by = "inbox_scan_dryrun"
        reason = "Generated from Inbox capture"
    }
    $preview = [ordered]@{
        package_id = ("WP-{0}-{1}" -f $dateTag, (900 + $index))
        project_id = "RESEARCH_OS"
        source = [ordered]@{ kind = "inbox_capture"; ref = $card.FullName }
        objective = $objective
        lane = "scientific"
        tier = "amber"
        scope = @()
        actions = @("read")
        destructive = $false
        allow_git_commit = $false
        allow_network = $false
        allow_external_paths = $false
        gates = @()
        acceptance_criteria = @()
        status = "proposed"
        authorization = @()
        owner = $null
        lease_id = $null
        lease_expires_at = $null
        last_writer = $null
        base_commit = $null
        attempt = 1
        history = @($historyItem)
        changed_files = @()
        verification = [ordered]@{}
        handoff_ref = $null
        notes = @("Preview only. Human triage must set project_id, scope, actions, tier and gates before approval.")
    }
    $previews += $preview
    Write-Verbose ("MATCH (type={0}, status={1}): {2}" -f $type, $status, $card.FullName)
}

$json = $null
if ($previews.Count -eq 0) {
    $json = "[]"
} else {
    $json = ConvertTo-Json -InputObject $previews -Depth 10
}

Write-Output $json

if ($null -ne $previewDir) {
    $stamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
    $outFile = Join-Path $previewDir ("inbox_scan_preview_{0}.json" -f $stamp)
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($outFile, $json + [Environment]::NewLine, $utf8NoBom)
    Write-Verbose ("Preview written to {0}" -f $outFile)
}

Write-Verbose ("INBOX_SCAN matched={0}; matcher=type={1} AND status={2}; mode=dry-run-only" -f $previews.Count, $MatcherType, $MatcherStatus)
exit 0
