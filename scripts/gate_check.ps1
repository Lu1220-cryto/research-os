[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$PackagePath
)

# Research OS L1.1 gate checker (DRY-RUN ONLY).
# Reads a work package JSON and its Decision gate contract, then prints PASS/BLOCK.
# Never writes, never calls the network, never infers a pass from natural language.
# Exit codes: 0 = GATE_RESULT=PASS; 1 = GATE_RESULT=BLOCK.
$ErrorActionPreference = "Stop"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$researchOsRoot = [System.IO.Path]::GetFullPath((Split-Path -Parent $scriptDir))

function Get-FrontmatterScalar {
    param([string]$Text, [string]$Key)
    $pattern = '(?m)^' + [regex]::Escape($Key) + '\s*:\s*"?([^"\r\n]+)"?\s*$'
    $match = [regex]::Match($Text, $pattern)
    if (-not $match.Success) { return $null }
    return $match.Groups[1].Value.Trim()
}

function Get-ExecutionGateBlock {
    param([string]$Text)
    $match = [regex]::Match($Text, '(?m)^execution_gate:\s*$')
    if (-not $match.Success) { return $null }
    $lines = $Text.Substring($match.Index) -split "\r?\n"
    $blockLines = @()
    for ($i = 1; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ([string]::IsNullOrWhiteSpace($line)) { $blockLines += $line; continue }
        if ($line -match '^\s') { $blockLines += $line; continue }
        break
    }
    if ($blockLines.Count -eq 0) { return $null }
    return ($blockLines -join [Environment]::NewLine)
}

function Parse-ExecutionGateBlock {
    param([string]$Block)
    $conditions = @()
    $blocked = @()
    $section = $null
    $current = $null
    $currentSection = $null

    foreach ($rawLine in ($Block -split "\r?\n")) {
        $line = $rawLine.Trim()
        if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith('#')) { continue }
        if ($line -match '^conditions\s*:\s*$') { $section = "conditions"; continue }
        if ($line -match '^blocked_by\s*:\s*$') { $section = "blocked_by"; continue }
        if ($line -match '^-\s*id\s*:\s*"?([^"\s]+)"?') {
            if ($null -ne $current) {
                if ($currentSection -eq "conditions") { $conditions += ,$current }
                elseif ($currentSection -eq "blocked_by") { $blocked += ,$current }
            }
            $currentSection = $section
            $current = [ordered]@{ id = $matches[1] }
            if ($currentSection -eq "conditions") { $current["state"] = $null; $current["evidence_ref"] = $null }
            elseif ($currentSection -eq "blocked_by") { $current["state"] = $null; $current["resolution_ref"] = $null }
            continue
        }
        if ($null -ne $current -and $line -match '^state\s*:\s*"?([^"\s]+)"?') {
            $current["state"] = $matches[1]
            continue
        }
        if ($null -ne $current -and $line -match '^evidence_ref\s*:\s*(.+)$') {
            $value = $matches[1].Trim()
            if ($value -eq "null" -or $value -eq '""' -or $value -eq "''") { $current["evidence_ref"] = $null }
            else { $current["evidence_ref"] = $value.Trim('"').Trim("'") }
            continue
        }
        if ($null -ne $current -and $line -match '^resolution_ref\s*:\s*(.+)$') {
            $value = $matches[1].Trim()
            if ($value -eq "null" -or $value -eq '""' -or $value -eq "''") { $current["resolution_ref"] = $null }
            else { $current["resolution_ref"] = $value.Trim('"').Trim("'") }
            continue
        }
    }
    if ($null -ne $current) {
        if ($currentSection -eq "conditions") { $conditions += ,$current }
        elseif ($currentSection -eq "blocked_by") { $blocked += ,$current }
    }
    return [PSCustomObject]@{ conditions = @($conditions); blocked_by = @($blocked) }
}

$failReasons = @()

if (-not (Test-Path -LiteralPath $PackagePath -PathType Leaf)) {
    Write-Output "GATE_RESULT=BLOCK; REASON=PACKAGE_NOT_FOUND"
    exit 1
}

try {
    $package = Get-Content -LiteralPath $PackagePath -Raw -Encoding UTF8 | ConvertFrom-Json
}
catch {
    Write-Output "GATE_RESULT=BLOCK; REASON=PACKAGE_INVALID"
    exit 1
}

$gateItems = @($package.gates)
if ($gateItems.Count -eq 0) {
    Write-Output "GATE_RESULT=BLOCK; REASON=NO_GATES"
    exit 1
}

for ($i = 0; $i -lt $gateItems.Count; $i++) {
    $gate = $gateItems[$i]
    $decisionPath = [string]$gate.decision_pointer
    $requires = [string]$gate.requires
    Write-Output ("[gate {0}] decision={1}" -f ($i + 1), $decisionPath)
    Write-Output ("[gate {0}] requires={1}" -f ($i + 1), $requires)

    if (-not (Test-Path -LiteralPath $decisionPath -PathType Leaf)) {
        $failReasons += "DECISION_NOT_FOUND"
        Write-Output ("[gate {0}] BLOCK; REASON=DECISION_NOT_FOUND" -f ($i + 1))
        continue
    }

    $decisionText = Get-Content -LiteralPath $decisionPath -Raw -Encoding UTF8
    $decisionState = Get-FrontmatterScalar $decisionText "decision_state"
    $chosenOption = Get-FrontmatterScalar $decisionText "chosen_option"

    if ([string]::IsNullOrWhiteSpace($decisionState)) {
        $failReasons += "UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX"
        Write-Output ("[gate {0}] BLOCK; REASON=UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX" -f ($i + 1))
        continue
    }
    if ($decisionState -eq "pending-user-decision") {
        $failReasons += "DECISION_PENDING"
        Write-Output ("[gate {0}] BLOCK; REASON=DECISION_PENDING" -f ($i + 1))
        continue
    }
    if ([string]::IsNullOrWhiteSpace($chosenOption) -or $chosenOption -eq "pending-user-decision") {
        $failReasons += "OPTION_MISMATCH"
        Write-Output ("[gate {0}] BLOCK; REASON=OPTION_MISMATCH" -f ($i + 1))
        continue
    }

    $authMismatch = $false
    foreach ($auth in @($package.authorization)) {
        if ($null -ne $auth.chosen_option -and [string]::IsNullOrWhiteSpace([string]$auth.chosen_option) -eq $false) {
            if (-not [string]::Equals([string]$auth.chosen_option, $chosenOption, [System.StringComparison]::OrdinalIgnoreCase)) {
                $authMismatch = $true
            }
        }
    }
    if ($authMismatch) {
        $failReasons += "OPTION_MISMATCH"
        Write-Output ("[gate {0}] BLOCK; REASON=OPTION_MISMATCH" -f ($i + 1))
        continue
    }

    $gateBlock = Get-ExecutionGateBlock $decisionText
    if ($null -eq $gateBlock) {
        $failReasons += "UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX"
        Write-Output ("[gate {0}] BLOCK; REASON=UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX" -f ($i + 1))
        continue
    }
    $gateContract = Parse-ExecutionGateBlock $gateBlock

    $blocked = $false
    foreach ($condition in @($gateContract.conditions)) {
        if ([string]::IsNullOrWhiteSpace([string]$condition.id) -or [string]::IsNullOrWhiteSpace([string]$condition.state)) {
            $failReasons += "UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX"
            Write-Output ("[gate {0}] BLOCK; REASON=UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX" -f ($i + 1))
            $blocked = $true
            break
        }
        if ([string]$condition.state -eq "open") {
            $failReasons += ("GATE_OPEN:{0}" -f $condition.id)
            Write-Output ("[gate {0}] BLOCK; REASON=GATE_OPEN:{1}" -f ($i + 1), $condition.id)
            $blocked = $true
            break
        }
        if (([string]$condition.state -eq "met" -or [string]$condition.state -eq "waived") -and [string]::IsNullOrWhiteSpace([string]$condition.evidence_ref)) {
            $failReasons += ("GATE_EVIDENCE_MISSING:{0}" -f $condition.id)
            Write-Output ("[gate {0}] BLOCK; REASON=GATE_EVIDENCE_MISSING:{1}" -f ($i + 1), $condition.id)
            $blocked = $true
            break
        }
    }
    if ($blocked) { continue }

    foreach ($blocker in @($gateContract.blocked_by)) {
        if ([string]::IsNullOrWhiteSpace([string]$blocker.id) -or [string]::IsNullOrWhiteSpace([string]$blocker.state)) {
            $failReasons += "UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX"
            Write-Output ("[gate {0}] BLOCK; REASON=UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX" -f ($i + 1))
            $blocked = $true
            break
        }
        if ([string]$blocker.state -eq "open") {
            $failReasons += ("GATE_OPEN:{0}" -f $blocker.id)
            Write-Output ("[gate {0}] BLOCK; REASON=GATE_OPEN:{1}" -f ($i + 1), $blocker.id)
            $blocked = $true
            break
        }
        if ([string]$blocker.state -eq "resolved" -and [string]::IsNullOrWhiteSpace([string]$blocker.resolution_ref)) {
            $failReasons += ("GATE_EVIDENCE_MISSING:{0}" -f $blocker.id)
            Write-Output ("[gate {0}] BLOCK; REASON=GATE_EVIDENCE_MISSING:{1}" -f ($i + 1), $blocker.id)
            $blocked = $true
            break
        }
    }
    if ($blocked) { continue }

    $reqMatch = [regex]::Match($requires, '^execution_gate\.conditions\[([A-Za-z][A-Za-z0-9_]*)\]\.state\s*==\s*(met|waived)\s*$')
    if (-not $reqMatch.Success) {
        $failReasons += "UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX"
        Write-Output ("[gate {0}] BLOCK; REASON=UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX" -f ($i + 1))
        continue
    }
    $reqId = $reqMatch.Groups[1].Value
    $reqState = $reqMatch.Groups[2].Value
    $conditionMatch = @($gateContract.conditions | Where-Object { [string]$_.id -eq $reqId })
    if ($conditionMatch.Count -eq 0) {
        $failReasons += "UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX"
        Write-Output ("[gate {0}] BLOCK; REASON=UNSUPPORTED_OR_UNRESOLVED_GATE_SYNTAX" -f ($i + 1))
        continue
    }
    if ([string]$conditionMatch[0].state -ne $reqState) {
        $failReasons += ("GATE_OPEN:{0}" -f $reqId)
        Write-Output ("[gate {0}] BLOCK; REASON=GATE_OPEN:{1}" -f ($i + 1), $reqId)
        continue
    }

    Write-Output ("[gate {0}] PASS" -f ($i + 1))
}

if ($failReasons.Count -gt 0) {
    Write-Output ("GATE_RESULT=BLOCK; REASON={0}" -f $failReasons[0])
    Write-Verbose ("all reasons: {0}" -f ($failReasons -join "; "))
    exit 1
}

Write-Output "GATE_RESULT=PASS"
exit 0
