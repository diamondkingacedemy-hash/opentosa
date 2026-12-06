# Hourly orchestrator: runs each step, logs result to data\runs.jsonl, then rebuilds the dashboard.
$root = $PSScriptRoot
$runs = Join-Path $root 'data\runs.jsonl'
New-Item -ItemType Directory -Force (Join-Path $root 'data') | Out-Null

function Invoke-Step($name, $script) {
    $start = Get-Date
    $msg = ''; $ok = $true
    try {
        $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root $script) 2>&1
        if ($LASTEXITCODE -ne 0) { $ok = $false }
        $msg = (@($o) | Select-Object -Last 1 | Out-String).Trim()
    } catch { $ok = $false; $msg = $_.Exception.Message }
    $rec = [ordered]@{ step = $name; start = $start.ToString('o'); secs = [int]((Get-Date) - $start).TotalSeconds; ok = $ok; msg = $msg }
    Add-Content $runs ($rec | ConvertTo-Json -Compress)
}

Invoke-Step 'Fetch jobs' 'fetch.ps1'
Invoke-Step 'Build site' 'build.ps1'
if (Test-Path (Join-Path $root 'deploy.ps1')) { Invoke-Step 'Deploy site' 'deploy.ps1' }
# keep the log small
$lines = @(Get-Content $runs); if ($lines.Count -gt 2000) { $lines[-2000..-1] | Set-Content $runs }
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $root 'dashboard.ps1') | Out-Null
