# Pulls public ATS feeds (Greenhouse/Lever/Ashby), keeps jobs open to South Africa,
# dedupes, expires old ones, writes data\jobs.json. PowerShell 5.1, no installs.
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$root = $PSScriptRoot
$dataDir = Join-Path $root 'data'
New-Item -ItemType Directory -Force $dataDir | Out-Null
$jobsFile = Join-Path $dataDir 'jobs.json'
$logFile  = Join-Path $dataDir 'fetch.log'
$EXPIRE_DAYS = 120   # jobs already drop when the company removes them; this only cuts stale evergreen posts
$cfg = Get-Content (Join-Path $root 'companies.json') -Raw | ConvertFrom-Json

$SA_PLACE  = 'south africa|cape town|johannesburg|durban|pretoria|stellenbosch|sandton|centurion'
$REMOTE    = 'remote|home based|home-based|distributed|work from home|wfh'
$GLOBAL    ='worldwide|anywhere(?!\s+in\s+(?!the world))|global|emea|africa|international|work from anywhere'

function Write-Log($m) { $line = "{0:u} {1}" -f (Get-Date), $m; Add-Content $logFile $line; $line }

function Get-PlainText($html) {
    if (-not $html) { return '' }
    $t = [System.Net.WebUtility]::HtmlDecode([string]$html)
    $t = $t -replace '(?i)<br\s*/?>|</p>|</li>|</h\d>', "`n" -replace '<[^>]+>', ' '
    $t = [System.Net.WebUtility]::HtmlDecode($t)
    $t = ($t -replace '[ \t ]+', ' ' -replace '(\s*\n\s*)+', "`n").Trim()
    if ($t.Length -gt 4000) { $t = $t.Substring(0, 4000) + '...' }
    $t
}

# A title that names another region (e.g. "Account Executive, ASEAN", "BDR DACH") means SA applicants won't be hired.
function Test-OtherRegionTitle([string]$title) {
    $t = $title.ToLower()
    if ($t -match 'africa|emea|global|worldwide') { return $false }
    return $t -match '\b(asean|apac|dach|nordics?|benelux|uk ?& ?i(reland)?|uki|latam|north america|americas|usa?|us-based|canada|india|japan|anz|australia|germany|france|spain|italy|poland|turkey|mena|gcc|middle east|brazil|mexico)\b'
}
# A description that limits hiring to named regions ("open to candidates based in the UK or Ireland only") excludes SA.
$OTHER_REGIONS = 'the us|the united states|united states|usa|the uk|uk|united kingdom|ireland|canada|the eu|eu|europe|the european union|germany|france|spain|the netherlands|poland|portugal|india|australia|latin america|latam|north america|the americas'
function Test-RestrictedDescription([string]$desc) {
    if (-not $desc) { return $false }
    $d = $desc.ToLower()
    if ($d -match 'south africa|africa\b') { return $false }
    $r = "(?:$OTHER_REGIONS)"
    return ($d -match "(?:based|located|residing|reside|living|resident)\s+in\s+$r(?:\s*(?:,|or|and|/)\s*$r)*\s+only") -or
           ($d -match "(?:must|need to|required to)\s+(?:be\s+)?(?:based|located|reside|live)\s+in\s+$r\b") -or
           ($d -match "only\s+(?:open|available)\s+to\s+(?:candidates|applicants|people)\s+(?:based|located|residing)\s+in\s+$r\b")
}
function Test-OpenToSA([string]$loc, [bool]$isRemote) {
    $l = $loc.ToLower()
    if ($l -match $SA_PLACE) { return $true }
    if (($isRemote -or $l -match $REMOTE) -and $l -match $GLOBAL) { return $true }
    return $false
}

function Get-Category([string]$title) {
    $t = $title.ToLower()
    switch -Regex ($t) {
        'design|\bux\b|\bui\b'                                    { return 'Design' }
        'product manager|product owner|\bpm\b'                    { return 'Product' }
        'engineer|developer|devops|\bsre\b|data|machine learning|\bml\b|\bai\b|security|\bqa\b|architect|analyst' { return 'Engineering & Data' }
        'marketing|seo|content|growth|brand|copywriter|community' { return 'Marketing' }
        'sales|account executive|business development|\bsdr\b|\bbdr\b|account manager|partnership' { return 'Sales' }
        'support|customer success|customer experience|onboarding' { return 'Customer Support' }
        'finance|account|payroll|\bhr\b|people|recruit|talent|operations|legal|compliance' { return 'Ops, Finance & People' }
        default                                                   { return 'Other' }
    }
}

function Get-Name([string]$token) {
    $s = ($token -replace '\.(com|io)$', '' -replace '[-_.]', ' ')
    (Get-Culture).TextInfo.ToTitleCase($s)
}

function New-Job($src, $token, $id, $title, $company, $loc, $remote, $url, $posted, $desc) {
    [pscustomobject]@{
        id = "$src-$token-$id"; title = $title.Trim(); company = $company; location = $loc
        remote = $remote; url = $url; posted = $posted; category = (Get-Category $title)
        description = $desc; source = $src
    }
}

function Get-Greenhouse($t) {
    $r = Invoke-RestMethod "https://boards-api.greenhouse.io/v1/boards/$t/jobs?content=true" -TimeoutSec 60
    foreach ($j in $r.jobs) {
        $loc = [string]$j.location.name
        $co = if ($j.company_name) { $j.company_name } else { Get-Name $t }
        $posted = if ($j.first_published) { $j.first_published } else { $j.updated_at }
        New-Job 'gh' $t $j.id $j.title $co $loc ($loc -match '(?i)remote') $j.absolute_url $posted (Get-PlainText $j.content)
    }
}

function Get-Lever($t) {
    $r = Invoke-RestMethod "https://api.lever.co/v0/postings/${t}?mode=json" -TimeoutSec 60
    foreach ($j in $r) {
        $loc = [string]$j.categories.location
        if ($j.categories.allLocations) { $loc = ($j.categories.allLocations -join ' / ') }
        $posted = ([DateTimeOffset]::FromUnixTimeMilliseconds([long]$j.createdAt)).UtcDateTime.ToString('o')
        New-Job 'lv' $t $j.id $j.text (Get-Name $t) $loc ($j.workplaceType -eq 'remote') $j.hostedUrl $posted (Get-PlainText $j.descriptionPlain)
    }
}

function Get-Ashby($t) {
    $r = Invoke-RestMethod "https://api.ashbyhq.com/posting-api/job-board/${t}?includeCompensation=false" -TimeoutSec 60
    foreach ($j in $r.jobs) {
        $locs = @([string]$j.location) + @($j.secondaryLocations | ForEach-Object { $_.location })
        $loc = ($locs | Where-Object { $_ }) -join ' / '
        New-Job 'ab' $t $j.id $j.title (Get-Name $t) $loc ([bool]$j.isRemote) $j.jobUrl $j.publishedAt (Get-PlainText $j.descriptionPlain)
    }
}

# --- load previous state ---
$old = @{}
if (Test-Path $jobsFile) { foreach ($j in (Get-Content $jobsFile -Raw | ConvertFrom-Json)) { $old[$j.id] = $j } }

$fresh = @{}; $failedSources = @{}; $stats = @()
$fetchers = @{ greenhouse = ${function:Get-Greenhouse}; lever = ${function:Get-Lever}; ashby = ${function:Get-Ashby} }
$prefix   = @{ greenhouse = 'gh'; lever = 'lv'; ashby = 'ab' }
foreach ($kind in 'greenhouse','lever','ashby') {
    foreach ($t in $cfg.$kind) {
        try {
            $all = @(& $fetchers[$kind] $t)
            $keep = @($all | Where-Object { (Test-OpenToSA $_.location $_.remote) -and -not (Test-OtherRegionTitle $_.title) -and -not (Test-RestrictedDescription $_.description) })
            foreach ($j in $keep) { $fresh[$j.id] = $j }
            $stats += "{0}/{1}: {2} total, {3} open to SA" -f $kind, $t, $all.Count, $keep.Count
        } catch {
            $failedSources["$($prefix[$kind])-$t-"] = $true
            $stats += "{0}/{1}: FAILED {2}" -f $kind, $t, $_.Exception.Message.Split("`n")[0]
        }
    }
}

$carried = @{}
# keep old jobs from sources that failed this run (max 48h, see lastSeen below) (don't wipe on a network blip)
foreach ($id in $old.Keys) {
    foreach ($p in $failedSources.Keys) { if ($id.StartsWith($p) -and -not $fresh.ContainsKey($id)) { $fresh[$id] = $old[$id]; $carried[$id] = $true } }
}

# firstSeen, expiry, dedupe (company + title + location)
$now = (Get-Date).ToUniversalTime()
$cut = $now.AddDays(-$EXPIRE_DAYS)
$seen = @{}; $out = @()
foreach ($j in ($fresh.Values | Sort-Object posted -Descending)) {
    $first = if ($old.ContainsKey($j.id) -and $old[$j.id].firstSeen) { $old[$j.id].firstSeen } else { $now.ToString('o') }
    $j | Add-Member -NotePropertyName firstSeen -NotePropertyValue $first -Force
    $last = if ($carried.ContainsKey($j.id)) { if ($j.lastSeen) { $j.lastSeen } else { $first } } else { $now.ToString('o') }
    $j | Add-Member -NotePropertyName lastSeen -NotePropertyValue $last -Force
    if (([datetime]$last).ToUniversalTime() -lt $now.AddHours(-48)) { continue }   # source down >48h: drop, never show stale jobs
    $postedDate = [datetime]::MinValue
    if (-not [datetime]::TryParse([string]$j.posted, [ref]$postedDate)) { $postedDate = [datetime]$first }
    if ($postedDate.ToUniversalTime() -lt $cut) { continue }
    $key = ("{0}|{1}|{2}" -f $j.company, $j.title, $j.location).ToLower()
    if ($seen.ContainsKey($key)) { continue }
    $seen[$key] = $true; $out += $j
}

$tmp = "$jobsFile.tmp"
ConvertTo-Json @($out) -Depth 5 | Set-Content $tmp -Encoding UTF8
Move-Item $tmp $jobsFile -Force
$newCount = @($out | Where-Object { -not $old.ContainsKey($_.id) }).Count
$stats | ForEach-Object { Add-Content $logFile "  $_" }
Write-Log ("fetch done: {0} live jobs, {1} new, {2} sources failed" -f $out.Count, $newCount, $failedSources.Count)
