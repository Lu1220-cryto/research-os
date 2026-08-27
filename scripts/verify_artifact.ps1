[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$ManifestPath,
    [string]$BasePath,
    [switch]$ComputeHash,
    [switch]$Strict
)

# Read-only artifact verification. No files are created, changed, or deleted.
$ErrorActionPreference = "Stop"
$Results = @()

function Add-Check {
    param(
        [string]$Path,
        [ValidateSet("PASS", "WARN", "FAIL", "INFO")]
        [string]$Status,
        [string]$Detail
    )
    $script:Results += [PSCustomObject]@{
        Status = $Status
        Path = $Path
        Detail = $Detail
    }
}

try {
    if (-not (Test-Path -LiteralPath $ManifestPath -PathType Leaf)) {
        throw "Manifest not found: $ManifestPath"
    }
    $manifest = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $manifestDir = Split-Path -Parent (Resolve-Path -LiteralPath $ManifestPath)
    if ([string]::IsNullOrWhiteSpace($BasePath)) {
        $BasePath = [string]$manifest.base_path
    }
    if ([string]::IsNullOrWhiteSpace($BasePath)) {
        $BasePath = $manifestDir
    }
    Add-Check "(manifest)" "INFO" ("base_path={0}; hash_mode={1}" -f $BasePath, $ComputeHash.IsPresent)

    if ($null -eq $manifest.artifacts) {
        throw "Manifest has no artifacts array"
    }

    foreach ($artifact in @($manifest.artifacts)) {
        $relative = [string]$artifact.path
        if ([string]::IsNullOrWhiteSpace($relative)) {
            Add-Check "(blank)" "FAIL" "artifact path is empty"
            continue
        }
        if ([IO.Path]::IsPathRooted($relative)) {
            $resolved = $relative
        } else {
            $resolved = Join-Path $BasePath $relative
        }
        $required = $true
        if ($null -ne $artifact.required) { $required = [bool]$artifact.required }
        if (-not (Test-Path -LiteralPath $resolved)) {
            if ($required) { Add-Check $resolved "FAIL" "required artifact is missing" }
            else { Add-Check $resolved "WARN" "optional artifact is missing" }
            continue
        }

        $item = Get-Item -LiteralPath $resolved
        $kind = [string]$artifact.kind
        if ($kind -eq "directory" -and -not $item.PSIsContainer) {
            Add-Check $resolved "FAIL" "expected directory, found file"
            continue
        }
        if ($kind -eq "file" -and $item.PSIsContainer) {
            Add-Check $resolved "FAIL" "expected file, found directory"
            continue
        }

        $details = @("exists")
        if ($null -ne $artifact.size_bytes -and -not $item.PSIsContainer) {
            $expectedSize = [int64]$artifact.size_bytes
            if ($item.Length -ne $expectedSize) {
                Add-Check $resolved "FAIL" ("size mismatch: expected {0}, actual {1}" -f $expectedSize, $item.Length)
                continue
            }
            $details += ("size={0}" -f $item.Length)
        }

        $expectedHash = [string]$artifact.sha256
        if (-not [string]::IsNullOrWhiteSpace($expectedHash)) {
            if ($ComputeHash -and -not $item.PSIsContainer) {
                $actualHash = (Get-FileHash -LiteralPath $resolved -Algorithm SHA256).Hash.ToLowerInvariant()
                if ($actualHash -ne $expectedHash.ToLowerInvariant()) {
                    Add-Check $resolved "FAIL" ("sha256 mismatch: expected {0}, actual {1}" -f $expectedHash, $actualHash)
                    continue
                }
                $details += "sha256=match"
            } else {
                $details += "sha256=skipped"
            }
        }
        Add-Check $resolved "PASS" ($details -join "; ")
    }
}
catch {
    Add-Check "(execution)" "FAIL" $_.Exception.Message
}

$Results | Format-Table -AutoSize | Out-String | Write-Output
$failCount = @($Results | Where-Object { $_.Status -eq "FAIL" }).Count
$warnCount = @($Results | Where-Object { $_.Status -eq "WARN" }).Count
Write-Output ("SUMMARY: FAIL={0}; WARN={1}; strict={2}; hash_computed={3}; mode=read-only" -f $failCount, $warnCount, $Strict.IsPresent, $ComputeHash.IsPresent)

if ($failCount -gt 0) { exit 2 }
if ($Strict -and $warnCount -gt 0) { exit 1 }
exit 0
