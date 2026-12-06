# Builds dash\index.html: one page with every business, every scheduled step, box health, and what needs KD.
$ErrorActionPreference = 'SilentlyContinue'
$root = $PSScriptRoot
$out = Join-Path $root 'dash'; New-Item -ItemType Directory -Force $out | Out-Null
function E([string]$s) { [System.Net.WebUtility]::HtmlEncode($s) }
$now = Get-Date
$ops = Get-Content (Join-Path $root 'ops.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$jobs = @((Get-Content (Join-Path $root 'data\jobs.json') -Raw | ConvertFrom-Json) | ForEach-Object { $_ })
$runs = @(Get-Content (Join-Path $root 'data\runs.jsonl') | ForEach-Object { $_ | ConvertFrom-Json })

# --- box health ---
$os = Get-CimInstance Win32_OperatingSystem
$up = $now - $os.LastBootUpTime
$disk = Get-Volume -DriveLetter C
$bat = Get-CimInstance Win32_Battery
$cpu = (Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average
$power = if ($bat) { if ($bat.BatteryStatus -eq 2) { "On mains (battery $($bat.EstimatedChargeRemaining)%)" } else { "ON BATTERY ($($bat.EstimatedChargeRemaining)%)" } } else { 'Mains' }
$health = @(
    @('Computer', $env:COMPUTERNAME), @('Up for', ('{0}d {1}h {2}m' -f $up.Days, $up.Hours, $up.Minutes)),
    @('Power', $power), @('CPU load', "$cpu%"),
    @('Free RAM', ('{0:N1} GB of {1:N1} GB' -f ($os.FreePhysicalMemory/1MB), ($os.TotalVisibleMemorySize/1MB))),
    @('Free disk (C:)', ('{0:N0} GB' -f ($disk.SizeRemaining/1GB)))
)

# --- step status (last run of each step) ---
$steps = $runs | Group-Object step | ForEach-Object {
    $last = $_.Group | Select-Object -Last 1
    $fails24 = @($_.Group | Where-Object { -not $_.ok -and ([datetime]$_.start) -gt $now.AddHours(-24) }).Count
    [pscustomobject]@{ step = $_.Name; last = [datetime]$last.start; ok = $last.ok; secs = $last.secs; msg = $last.msg; fails = $fails24 }
}
$lastRun = ($runs | Select-Object -Last 1)
$stale = (-not $lastRun) -or (([datetime]$lastRun.start) -lt $now.AddMinutes(-90))
$anyFail = @($steps | Where-Object { -not $_.ok }).Count -gt 0
if ($stale) { $state = 'STOPPED'; $cls = 'bad'; $why = 'No run in the last 90 minutes. Check power / Wi-Fi / the scheduled task.' }
elseif ($anyFail) { $state = 'NEEDS ATTENTION'; $cls = 'warn'; $why = 'A step failed on its last run. See the table below.' }
else { $state = 'ALL RUNNING'; $cls = 'ok'; $why = 'Every step succeeded on its last run.' }

# --- job board numbers ---
$newToday = @($jobs | Where-Object { ([datetime]$_.firstSeen) -gt $now.AddHours(-24) }).Count
$companies = @($jobs.company | Sort-Object -Unique).Count
$byCat = ($jobs | Group-Object category | Sort-Object Count -Descending | ForEach-Object { "<tr><td>$(E $_.Name)</td><td class=""n"">$($_.Count)</td></tr>" }) -join ''

function Ago($d) { $m = [int]($now - $d).TotalMinutes; if ($m -lt 60) { "$m min ago" } elseif ($m -lt 1440) { "$([int]($m/60)) h ago" } else { "$([int]($m/1440)) d ago" } }
$stepRows = ($steps | ForEach-Object {
    $b = if ($_.ok) { '<span class="pill ok">OK</span>' } else { '<span class="pill bad">FAILED</span>' }
    "<tr><td>$(E $_.step)</td><td>$b</td><td>$(Ago $_.last)</td><td class=""n"">$($_.secs)s</td><td class=""n"">$($_.fails)</td><td class=""m"">$(E $_.msg)</td></tr>"
}) -join ''
$bizRows = ($ops.businesses | ForEach-Object {
    $p = switch -Regex ($_.stage) { '^Live' { 'ok' } 'Built' { 'warn' } default { 'idle' } }
    "<tr><td><b>$(E $_.name)</b></td><td><span class=""pill $p"">$(E $_.stage)</span></td><td>$(E $_.money)</td><td>$(E $_.next)</td></tr>"
}) -join ''
$needs = ($ops.needsYou | ForEach-Object { "<li>$(E $_)</li>" }) -join ''
$healthRows = ($health | ForEach-Object { "<tr><td>$(E $_[0])</td><td>$(E $_[1])</td></tr>" }) -join ''

$html = @"
<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="refresh" content="300"><meta name="robots" content="noindex,nofollow"><title>Box operations</title><style>
:root{--ink:#14161a;--mute:#5d6470;--line:#e4e6eb;--ok:#0e6b57;--okb:#e3f2ec;--warn:#8a5a00;--warnb:#fdf3dc;--bad:#a3261b;--badb:#fbe7e4}
*{box-sizing:border-box}body{margin:0;font:15px/1.5 "Segoe UI",system-ui,sans-serif;color:var(--ink);background:#f6f6f3}
.wrap{max-width:1000px;margin:0 auto;padding:22px 18px 40px}h1{font:600 24px Georgia,serif;margin:0}
.top{display:flex;justify-content:space-between;align-items:end;gap:10px;flex-wrap:wrap;margin-bottom:14px}.mute{color:var(--mute);font-size:13px}
.state{border-radius:12px;padding:16px 18px;margin:0 0 16px;font-weight:600}.state small{display:block;font-weight:400;margin-top:2px}
.state.ok{background:var(--okb);color:var(--ok)}.state.warn{background:var(--warnb);color:var(--warn)}.state.bad{background:var(--badb);color:var(--bad)}
.kpis{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px;margin-bottom:16px}
.kpi{background:#fff;border:1px solid var(--line);border-radius:10px;padding:12px 14px}.kpi b{display:block;font:600 26px Georgia,serif}.kpi span{color:var(--mute);font-size:13px}
section{background:#fff;border:1px solid var(--line);border-radius:12px;padding:14px 16px;margin-bottom:14px;overflow-x:auto}
h2{font-size:15px;margin:0 0 8px;text-transform:uppercase;letter-spacing:.05em;color:var(--mute)}
table{width:100%;border-collapse:collapse}td,th{text-align:left;padding:7px 8px;border-bottom:1px solid var(--line);vertical-align:top;font-size:14px}th{font-size:12px;color:var(--mute);font-weight:600}
td.n{text-align:right;font-variant-numeric:tabular-nums}td.m{color:var(--mute);font-size:12.5px;max-width:320px}
.pill{display:inline-block;font-size:12px;font-weight:600;padding:2px 9px;border-radius:99px;white-space:nowrap}
.pill.ok{background:var(--okb);color:var(--ok)}.pill.warn{background:var(--warnb);color:var(--warn)}.pill.bad{background:var(--badb);color:var(--bad)}.pill.idle{background:#eef0f3;color:var(--mute)}
.needs{background:var(--warnb);border-color:#f0dca8}.needs li{margin:4px 0}.grid{display:grid;grid-template-columns:1fr 1fr;gap:14px}@media(max-width:700px){.grid{grid-template-columns:1fr}}
</style></head><body><div class="wrap">
<div class="top"><h1>Box operations</h1><span class="mute">Updated $($now.ToString('ddd d MMM yyyy, HH:mm')) &middot; page refreshes every 5 min</span></div>
<div class="state $cls">$state<small>$why</small></div>
<div class="kpis">
<div class="kpi"><b>$($jobs.Count)</b><span>live jobs on the board</span></div>
<div class="kpi"><b>$newToday</b><span>new jobs in last 24 h</span></div>
<div class="kpi"><b>$companies</b><span>companies hiring</span></div>
<div class="kpi"><b>R0</b><span>revenue this month</span></div>
</div>
<section class="needs"><h2>Waiting on you</h2><ul>$needs</ul></section>
<section><h2>Businesses</h2><table><tr><th>Business</th><th>Stage</th><th>How it earns</th><th>Next step</th></tr>$bizRows</table></section>
<section><h2>Scheduled jobs (runs every hour)</h2><table><tr><th>Step</th><th>Last result</th><th>When</th><th>Took</th><th>Fails 24 h</th><th>Detail</th></tr>$stepRows</table></section>
<div class="grid">
<section><h2>Laptop health</h2><table>$healthRows</table></section>
<section><h2>Jobs by category</h2><table>$byCat</table></section>
</div>
</div></body></html>
"@
[IO.File]::WriteAllText((Join-Path $out 'index.html'), $html, (New-Object System.Text.UTF8Encoding($false)))
"dashboard -> $out\index.html"
