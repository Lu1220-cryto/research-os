[CmdletBinding()]
param(
    [string]$AssetIndex,
    [string]$LocalPath,
    [string]$SyncCopyPath,
    [string]$NasRemotePath,
    [long]$ExpectedSize = -1,
    [string]$ExpectedSha256,
    [switch]$ComputeHash,
    [string]$BaseUri,
    [string]$Sid,
    [int]$ApiTimeoutSec = 30,
    [switch]$Strict
)

# Read-only NAS propagation verifier.
# Checks each layer that is actually provided: local authoritative copy -> optional local sync mirror
# (C:\ResearchSync\...) -> optional Synology File Station Web API listing.
# Never writes, deletes, uploads, downloads, or stores credentials. -Sid is passed by the caller only.
$ErrorActionPreference = "Stop"
$Results = @()

function Add-Check {
    param(
        [string]$Name,
        [ValidateSet("PASS", "WARN", "FAIL", "INFO")]
        [string]$Status,
        [string]$Detail
    )
    $script:Results += [PSCustomObject]@{
        Status = $Status
        Check = $Name
        Detail = $Detail
    }
}

function Test-LocalEntry {
    param(
        [string]$Name,
        [string]$Path,
        [string]$Kind,
        [long]$ExpectedSize,
        [string]$ExpectedSha256
    )
    if ([string]::IsNullOrWhiteSpace($Path)) {
        return @{ Status = "SKIP"; Detail = "not provided" }
    }
    if (-not (Test-Path -LiteralPath $Path)) {
        return @{ Status = "FAIL"; Detail = "missing: $Path" }
    }
    $item = Get-Item -LiteralPath $Path
    if ($Kind -eq "directory" -and -not $item.PSIsContainer) {
        return @{ Status = "FAIL"; Detail = "expected directory, found file: $Path" }
    }
    if ($Kind -eq "file" -and $item.PSIsContainer) {
        return @{ Status = "FAIL"; Detail = "expected file, found directory: $Path" }
    }
    if (-not $item.PSIsContainer) {
        if ($ExpectedSize -ge 0 -and $item.Length -ne $ExpectedSize) {
            return @{ Status = "FAIL"; Detail = ("size mismatch: expected {0}, actual {1}: {2}" -f $ExpectedSize, $item.Length, $Path) }
        }
        if (-not [string]::IsNullOrWhiteSpace($ExpectedSha256) -and $ComputeHash) {
            $actualHash = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($actualHash -ne $ExpectedSha256.ToLowerInvariant()) {
                return @{ Status = "FAIL"; Detail = ("sha256 mismatch: expected {0}, actual {1}: {2}" -f $ExpectedSha256.ToLowerInvariant(), $actualHash, $Path) }
            }
        }
    }
    $detail = "exists"
    if (-not $item.PSIsContainer) { $detail += ("; size={0}" -f $item.Length) }
    return @{ Status = "PASS"; Detail = "$detail : $Path" }
}

function Test-RemoteEntry {
    param(
        [string]$BaseUri,
        [string]$Sid,
        [string]$RemotePath,
        [long]$ExpectedSize,
        [int]$TimeoutSec
    )
    if ([string]::IsNullOrWhiteSpace($BaseUri) -or [string]::IsNullOrWhiteSpace($Sid)) {
        return @{ Status = "SKIP"; Detail = "remote check skipped: -BaseUri and -Sid not provided" }
    }
    $remotePath = $RemotePath.Replace('\', '/')
    $leaf = ($remotePath -split '/')[-1]
    $folder = ($remotePath.Substring(0, [Math]::Max(0, $remotePath.Length - $leaf.Length))).TrimEnd('/')
    if ([string]::IsNullOrWhiteSpace($folder)) { $folder = "/" }

    $uri = "{0}/webapi/entry.cgi?api=SYNO.FileStation.List&version=2&method=list&folder_path={1}&additional=%5B%22size%22%5D&_sid={2}" -f $BaseUri.TrimEnd('/'), [uri]::EscapeDataString($folder), $Sid
    try {
        $response = Invoke-RestMethod -Uri $uri -TimeoutSec $TimeoutSec
    }
    catch {
        return @{ Status = "FAIL"; Detail = ("File Station API call failed: {0}" -f $_.Exception.Message) }
    }
    if (-not $response.success) {
        $code = $null
        if ($response.error) { $code = $response.error.code }
        return @{ Status = "FAIL"; Detail = ("File Station API success=false (error code={0})" -f $code) }
    }
    $files = @($response.data.files)
    $match = $files | Where-Object { $_.name -eq $leaf } | Select-Object -First 1
    if ($null -eq $match) {
        return @{ Status = "FAIL"; Detail = ("remote name not listed in {0}: {1}" -f $folder, $leaf) }
    }
    $detail = "remote listed; path={0}" -f ($folder.TrimEnd('/') + "/" + $leaf)
    if ($null -ne $match.additional -and $null -ne $match.additional.size) {
        $detail += ("; remote_size={0}" -f $match.additional.size)
        if ($ExpectedSize -ge 0 -and [int64]$match.additional.size -ne $ExpectedSize) {
            return @{ Status = "FAIL"; Detail = ("remote size mismatch: expected {0}, remote {1}" -f $ExpectedSize, $match.additional.size) }
        }
    }
    return @{ Status = "PASS"; Detail = $detail }
}

function Invoke-EntryCheck {
    param(
        [string]$Label,
        [string]$Kind,
        [string]$LocalPath,
        [string]$SyncCopyPath,
        [string]$NasRemotePath,
        [long]$ExpectedSize,
        [string]$ExpectedSha256
    )
    $local = Test-LocalEntry -Name "$Label local authority" -Path $LocalPath -Kind $Kind -ExpectedSize $ExpectedSize -ExpectedSha256 $ExpectedSha256
    if ($local.Status -eq "FAIL") {
        Add-Check "$Label local authority" "FAIL" $local.Detail
    } elseif ($local.Status -eq "PASS") {
        Add-Check "$Label local authority" "PASS" $local.Detail
    } elseif ($local.Status -eq "SKIP") {
        Add-Check "$Label local authority" "FAIL" "local_path is required"
    }

    if (-not [string]::IsNullOrWhiteSpace($SyncCopyPath)) {
        $sync = Test-LocalEntry -Name "$Label sync copy" -Path $SyncCopyPath -Kind $Kind -ExpectedSize $ExpectedSize -ExpectedSha256 $ExpectedSha256
        if ($sync.Status -eq "PASS") { Add-Check "$Label sync copy" "PASS" $sync.Detail }
        elseif ($sync.Status -eq "FAIL") { Add-Check "$Label sync copy" "FAIL" $sync.Detail }
    }

    if (-not [string]::IsNullOrWhiteSpace($NasRemotePath)) {
        $remote = Test-RemoteEntry -BaseUri $BaseUri -Sid $Sid -RemotePath $NasRemotePath -ExpectedSize $ExpectedSize -TimeoutSec $ApiTimeoutSec
        if ($remote.Status -eq "PASS") { Add-Check "$Label remote" "PASS" $remote.Detail }
        elseif ($remote.Status -eq "FAIL") { Add-Check "$Label remote" "FAIL" $remote.Detail }
        else { Add-Check "$Label remote" "WARN" "remote propagation not verified: $($remote.Detail)" }
    }
}

try {
    if (-not [string]::IsNullOrWhiteSpace($AssetIndex)) {
        if (-not (Test-Path -LiteralPath $AssetIndex -PathType Leaf)) {
            throw "AssetIndex CSV not found: $AssetIndex"
        }
        $indexDir = Split-Path -Parent (Resolve-Path -LiteralPath $AssetIndex)
        $rows = @(Import-Csv -LiteralPath $AssetIndex -Encoding UTF8)
        if ($rows.Count -eq 0) {
            throw "AssetIndex has no data rows: $AssetIndex"
        }
        foreach ($row in $rows) {
            if ([string]::IsNullOrWhiteSpace($row.local_path)) {
                Add-Check $row.asset "FAIL" "asset row has empty local_path"
                continue
            }
            $localPath = [string]$row.local_path
            if (-not [IO.Path]::IsPathRooted($localPath)) {
                $localPath = Join-Path $indexDir $localPath
            }
            $syncPath = [string]$row.sync_copy_path
            if (-not [string]::IsNullOrWhiteSpace($syncPath) -and -not [IO.Path]::IsPathRooted($syncPath)) {
                $syncPath = Join-Path $indexDir $syncPath
            }
            $size = -1
            if (-not [string]::IsNullOrWhiteSpace($row.size_bytes)) {
                try { $size = [int64]$row.size_bytes } catch { $size = -1 }
            }
            $label = [string]$row.asset
            if ([string]::IsNullOrWhiteSpace($label)) { $label = [string]$row.local_path }
            Invoke-EntryCheck -Label $label -Kind ([string]$row.kind) -LocalPath $localPath -SyncCopyPath $syncPath -NasRemotePath ([string]$row.nas_remote_path) -ExpectedSize $size -ExpectedSha256 ([string]$row.sha256)
        }
    }
    else {
        if ([string]::IsNullOrWhiteSpace($LocalPath)) {
            throw "Provide -AssetIndex or -LocalPath."
        }
        $kind = "file"
        Invoke-EntryCheck -Label "asset" -Kind $kind -LocalPath $LocalPath -SyncCopyPath $SyncCopyPath -NasRemotePath $NasRemotePath -ExpectedSize $ExpectedSize -ExpectedSha256 $ExpectedSha256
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
