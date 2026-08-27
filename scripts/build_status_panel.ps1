[CmdletBinding()]
param([string]$OutputPath)

$ErrorActionPreference = "Stop"
$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = [System.IO.Path]::GetFullPath((Split-Path -Parent $scriptRoot))
$registryPath = Join-Path $root "project_registry.yaml"
$statePath = Join-Path $root ".project\SYSTEM_STATE.md"
if (-not (Test-Path -LiteralPath $registryPath -PathType Leaf)) { throw "Registry missing: $registryPath" }
if (-not (Test-Path -LiteralPath $statePath -PathType Leaf)) { throw "System state missing: $statePath" }
if ([string]::IsNullOrWhiteSpace($OutputPath)) { $OutputPath = Join-Path $root "status_panel.html" }
$outputFull = [System.IO.Path]::GetFullPath($OutputPath)
if (-not $outputFull.StartsWith($root.TrimEnd('\') + '\', [System.StringComparison]::OrdinalIgnoreCase)) { throw "OutputPath must stay inside repository root" }

function Get-Scalar {
    param([string]$Text, [string]$Key)
    $m = [regex]::Match($Text, '(?m)^\s*' + [regex]::Escape($Key) + '\s*:\s*"?([^"\r\n]+)"?\s*$')
    if ($m.Success) { return $m.Groups[1].Value.Trim() }
    return "UNKNOWN"
}
function ConvertTo-HtmlText([string]$Text) { return [System.Net.WebUtility]::HtmlEncode($Text) }

$registry = Get-Content -LiteralPath $registryPath -Raw -Encoding UTF8
$state = Get-Content -LiteralPath $statePath -Raw -Encoding UTF8
$projectIds = @([regex]::Matches($registry, '(?m)^\s*-\s*project_id:\s*"?([^"\r\n]+)"?\s*$') | ForEach-Object { $_.Groups[1].Value.Trim() })
$head = "NO_GIT"
try { $head = (& git -C $root rev-parse --short HEAD 2>$null).Trim() } catch {}
$generated = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss zzz')
$phase = Get-Scalar $state 'system_phase'
$completion = Get-Scalar $state 'overall_completion_percent'
$next = Get-Scalar $state 'system_next_action'
$projects = ($projectIds | ForEach-Object { '<li><code>' + (ConvertTo-HtmlText $_) + '</code></li>' }) -join [Environment]::NewLine
$html = @"
<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Research OS status</title>
<style>
body{font-family:system-ui,-apple-system,Segoe UI,sans-serif;background:#f5f7fb;color:#172033;margin:0;padding:32px}main{max-width:960px;margin:auto}h1{margin:0 0 8px}.meta{color:#64748b}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:16px;margin:24px 0}.card{background:white;border:1px solid #dbe2ea;border-radius:14px;padding:18px;box-shadow:0 4px 16px #0f172a0d}.label{font-size:12px;text-transform:uppercase;letter-spacing:.08em;color:#64748b}.value{font-size:22px;font-weight:700;margin-top:6px}.wide{grid-column:1/-1}code{background:#eef2ff;padding:2px 6px;border-radius:6px}</style>
</head><body><main><h1>Research OS</h1><div class="meta">Generated $(ConvertTo-HtmlText $generated) · Git $(ConvertTo-HtmlText $head) · static/read-only projection</div>
<section class="grid"><div class="card"><div class="label">Phase</div><div class="value">$(ConvertTo-HtmlText $phase)</div></div><div class="card"><div class="label">Completion</div><div class="value">$(ConvertTo-HtmlText $completion)%</div></div><div class="card"><div class="label">Projects</div><div class="value">$($projectIds.Count)</div></div><div class="card wide"><div class="label">Next action</div><div class="value">$(ConvertTo-HtmlText $next)</div></div><div class="card wide"><div class="label">Registered project IDs</div><ul>$projects</ul></div></section>
<p class="meta">This panel is a projection. Canonical state remains in the source files.</p></main></body></html>
"@
[System.IO.File]::WriteAllText($outputFull, $html, [System.Text.UTF8Encoding]::new($false))
Write-Output "RESULT=PASS"
Write-Output "OUTPUT_PATH=$outputFull"
Write-Output ("BYTES=" + (Get-Item -LiteralPath $outputFull).Length)
