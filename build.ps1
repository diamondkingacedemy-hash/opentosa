# Renders data\jobs.json into a static site in .\site (index, job pages with
# Google for Jobs JSON-LD, sitemap, RSS, robots). PowerShell 5.1, no installs.
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$cfg  = Get-Content (Join-Path $root 'site.json') -Raw | ConvertFrom-Json
$jobs = @((Get-Content (Join-Path $root 'data\jobs.json') -Raw | ConvertFrom-Json) | ForEach-Object { $_ })
$out  = Join-Path $root 'site'
$base = $cfg.baseUrl.TrimEnd('/')
if (Test-Path $out) { Remove-Item $out -Recurse -Force }
New-Item -ItemType Directory -Force (Join-Path $out 'jobs') | Out-Null
$utf8 = New-Object System.Text.UTF8Encoding($false)

function E([string]$s) { [System.Net.WebUtility]::HtmlEncode($s) }
function Save($path, $text) { [IO.File]::WriteAllText($path, $text, $utf8) }
function Slug([string]$s) { (($s.ToLower() -replace '[^a-z0-9]+', '-').Trim('-')) -replace '^(.{0,60}).*', '$1' }
$SA_RX = '(?i)south africa|cape town|johannesburg|durban|pretoria|stellenbosch|sandton|centurion'
function Test-SABased([string]$loc) { ($loc -match $SA_RX) -and ($loc -notmatch '(?i)remote|home based') }
function ShortLoc([string]$loc) {
    $parts = @($loc -split '\s*[/;]\s*' | Where-Object { $_ })
    if ($parts.Count -le 2) { return $loc }
    $sa = @($parts | Where-Object { $_ -match $SA_RX })
    $first = if ($sa.Count) { $sa[0] } else { $parts[0] }
    "$first + $($parts.Count - 1) more locations"
}
function Ago($iso) {
    $d = [datetime]::MinValue
    if (-not [datetime]::TryParse([string]$iso, [ref]$d)) { return '' }
    $days = [int]((Get-Date) - $d).TotalDays
    if ($days -le 0) { 'today' } elseif ($days -eq 1) { '1 day ago' } else { "$days days ago" }
}

$css = @'
:root{--ink:#14161a;--mute:#5d6470;--line:#e4e6eb;--bg:#fbfaf7;--acc:#0e6b57;--acc2:#e6f2ee}
*{box-sizing:border-box}body{margin:0;font:16px/1.55 "Segoe UI",system-ui,sans-serif;color:var(--ink);background:var(--bg)}
a{color:inherit}.wrap{max-width:880px;margin:0 auto;padding:0 20px}
header{padding:40px 0 24px}header .brand{font:700 15px/1 system-ui;letter-spacing:.08em;text-transform:uppercase;color:var(--acc);text-decoration:none}
h1{font:600 clamp(28px,5vw,42px)/1.12 Georgia,serif;margin:14px 0 8px;letter-spacing:-.01em}
.sub{color:var(--mute);margin:0 0 22px;max-width:60ch}
.bar{display:flex;gap:10px;flex-wrap:wrap;margin:0 0 8px}
.bar input,.bar select{font:inherit;padding:11px 13px;border:1px solid var(--line);border-radius:8px;background:#fff;min-width:0}
.bar input{flex:1 1 260px}.count{color:var(--mute);font-size:14px;margin:10px 0}
ul.jobs{list-style:none;margin:0;padding:0;border-top:1px solid var(--line)}
ul.jobs li{border-bottom:1px solid var(--line)}
ul.jobs a{display:grid;grid-template-columns:1fr auto;gap:2px 16px;padding:16px 4px;text-decoration:none}
ul.jobs a:hover{background:#fff}.t{font-weight:600}.c{color:var(--mute);font-size:14px;grid-column:1}
.when{color:var(--mute);font-size:13px;grid-row:1/span 2;grid-column:2;align-self:center;white-space:nowrap}
.tag{display:inline-block;font-size:12px;padding:2px 8px;border-radius:99px;background:var(--acc2);color:var(--acc);margin-left:6px;vertical-align:2px}
.cta{background:var(--ink);color:#fff;border-radius:12px;padding:22px;margin:30px 0}
.cta h2{font:600 22px/1.2 Georgia,serif;margin:0 0 6px}.cta p{margin:0 0 12px;color:#cfd3da}
.cta form{display:flex;gap:8px;flex-wrap:wrap}.cta input{flex:1 1 220px;font:inherit;padding:11px 13px;border-radius:8px;border:0}
.btn{display:inline-block;font:600 15px system-ui;background:var(--acc);color:#fff;border:0;border-radius:8px;padding:12px 18px;text-decoration:none;cursor:pointer}
article{background:#fff;border:1px solid var(--line);border-radius:12px;padding:24px;margin:10px 0 30px}
article .meta{color:var(--mute);margin:0 0 16px}.desc{white-space:pre-line}
footer{color:var(--mute);font-size:13px;padding:30px 0 50px;border-top:1px solid var(--line);margin-top:30px}
@media (max-width:560px){ul.jobs a{grid-template-columns:1fr}.when{grid-row:auto;grid-column:1}}
'@

function Cta() {
    $html = "<section class=""cta""><h2>Are you remote-ready?</h2><p>Free 2-minute check: get your score and the 3 next steps to land a remote job from South Africa.</p><a class=""btn"" href=""$base/remote-ready-score/"">Get my score</a></section><section class=""cta""><h2>3 remote jobs every morning</h2><p>We post 3 live jobs that accept South Africans to our WhatsApp channel every day. Free, no sign-up.</p><a class=""btn"" href=""https://whatsapp.com/channel/0029Vb9MG3H5kg7DclH9EH2Z"" rel=""noopener"">Follow on WhatsApp</a></section>"
    if ($cfg.newsletterAction) {
        $html += "<section class=""cta""><h2>New jobs open to SA, every Monday</h2><p>One email a week. Only roles you can actually get from South Africa.</p><form method=""post"" action=""$(E $cfg.newsletterAction)""><input type=""email"" name=""email"" required placeholder=""you@email.com"" aria-label=""Email address""><button class=""btn"">Get the list</button></form></section>"
    }
    if ($cfg.courseUrl) {
        $html += "<section class=""cta""><h2>$(E $cfg.courseName)</h2><p>The step-by-step way to land a remote role and get paid in dollars from South Africa.</p><a class=""btn"" href=""$(E $cfg.courseUrl)"">See the course</a></section>"
    }
    $html
}

function Page($title, $desc, $canonical, $body, $head = '') {
@"
<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>$(E $title)</title><meta name="description" content="$(E $desc)"><link rel="canonical" href="$canonical">
<link rel="icon" href="https://jobs.quantumautomationlab.co.za/assets/brand/opentosa/favicon.svg" type="image/svg+xml"><link rel="icon" href="https://jobs.quantumautomationlab.co.za/assets/brand/opentosa/favicon-32.png" sizes="32x32" type="image/png"><link rel="apple-touch-icon" href="https://jobs.quantumautomationlab.co.za/assets/brand/opentosa/apple-touch-icon-180.png"><meta property="og:image" content="https://jobs.quantumautomationlab.co.za/assets/brand/opentosa/og-1200x630.png"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="630"><meta property="og:type" content="website"><meta name="twitter:card" content="summary_large_image"><meta name="twitter:image" content="https://jobs.quantumautomationlab.co.za/assets/brand/opentosa/og-1200x630.png"><link rel="alternate" type="application/rss+xml" title="$(E $cfg.name)" href="$base/feed.xml"><style>$css</style>$head</head>
<body><div class="wrap"><header><a class="brand" href="$base/" aria-label="$(E $cfg.name) home"><img src="$base/assets/brand/opentosa/logo.svg" alt="$(E $cfg.name)" width="180" height="48"></a></header>$body
<footer>$(E $cfg.name) lists public job posts from company career pages. Apply directly with the employer. Updated hourly.</footer></div><script src="$base/assets/track.js" defer></script></body></html>
"@
}

# --- job pages ---
$items = @()
foreach ($j in $jobs) {
    $slug = "$(Slug "$($j.title) $($j.company)")-$(($j.id -split '-')[-1])"
    $url  = "$base/jobs/$slug.html"
    $j | Add-Member -NotePropertyName slug -NotePropertyValue $slug -Force
    $isSA = Test-SABased $j.location
    $ld = [ordered]@{
        '@context' = 'https://schema.org'; '@type' = 'JobPosting'; title = $j.title
        description = ($j.description -replace "`n", '<br>'); datePosted = $j.posted
        validThrough = ([datetime]$j.firstSeen).AddDays(60).ToString('yyyy-MM-dd')
        hiringOrganization = @{ '@type' = 'Organization'; name = $j.company }
        directApply = $false
    }
    if ($isSA) { $ld.jobLocation = @{ '@type' = 'Place'; address = @{ '@type' = 'PostalAddress'; addressCountry = 'ZA'; addressLocality = $j.location } } }
    else {
        $ld.jobLocationType = 'TELECOMMUTE'
        # only claim SA eligibility to Google when the employer's own location text names SA/Africa
        if ($j.location -match '(?i)south africa|africa') { $ld.applicantLocationRequirements = @{ '@type' = 'Country'; name = 'South Africa' } }
        else { $ld = $null }
    }
    $ldJson = if ($ld) { ($ld | ConvertTo-Json -Depth 6 -Compress) -replace '</', '<\/' } else { '' }
    $body = @"
<p><a href="$base/">&larr; All jobs</a></p>
<article><h1>$(E $j.title)</h1><p class="meta"><b>$(E $j.company)</b> &middot; $(E (ShortLoc $j.location)) &middot; $(E $j.category) &middot; posted $(Ago $j.posted)</p>
<p><a class="btn" href="$(E $j.url)" rel="nofollow noopener" target="_blank">Apply on $(E $j.company)'s site</a></p>
<div class="desc">$(E $j.description)</div>
<p><a class="btn" href="$(E $j.url)" rel="nofollow noopener" target="_blank">Apply now</a></p></article>$(Cta)
"@
    Save (Join-Path $out "jobs\$slug.html") (Page "$($j.title) at $($j.company) | $($cfg.name)" "$($j.title) at $($j.company), open to applicants in South Africa. $($j.location)." $url $body $(if ($ldJson) { "<script type=""application/ld+json"">$ldJson</script>" } else { '' }))
    $items += $j
}

# --- index ---
$cats = $items.category | Sort-Object -Unique
$opts = ($cats | ForEach-Object { "<option>$(E $_)</option>" }) -join ''
$rows = ($items | ForEach-Object {
    $sa = if (Test-SABased $_.location) { '<span class="tag">SA-based</span>' } else { '<span class="tag">Remote</span>' }
    "<li data-c=""$(E $_.category)"" data-s=""$(E ("$($_.title) $($_.company) $($_.location)".ToLower()))""><a href=""jobs/$($_.slug).html""><span class=""t"">$(E $_.title)$sa</span><span class=""c"">$(E $_.company) &middot; $(E (ShortLoc $_.location))</span><span class=""when"">$(Ago $_.posted)</span></a></li>"
}) -join "`n"
$js = @'
<script>
const q=document.getElementById('q'),c=document.getElementById('cat'),n=document.getElementById('n'),li=[...document.querySelectorAll('ul.jobs li')];
function f(){const s=q.value.toLowerCase().trim(),k=c.value;let v=0;for(const e of li){const ok=(!k||e.dataset.c===k)&&(!s||e.dataset.s.includes(s));e.hidden=!ok;if(ok)v++}n.textContent=v+' jobs'}
q.oninput=f;c.onchange=f;f();
</script>
'@
$body = @"
<h1>Jobs you can get from South Africa</h1><p class="sub">$(E $cfg.tagline) $($items.Count) live roles from $(($items.company | Sort-Object -Unique).Count) companies, refreshed every hour.</p>
<div class="bar"><input id="q" type="search" placeholder="Search title, company, location" aria-label="Search jobs"><select id="cat" aria-label="Category"><option value="">All categories</option>$opts</select></div>
<p class="count" id="n" aria-live="polite"></p><ul class="jobs">$rows</ul><p class="sub"><a href="remote-jobs/">Browse remote jobs by type and company</a></p>$(Cta)$js
"@
Save (Join-Path $out 'index.html') (Page "$($cfg.name): remote and SA jobs open to South Africans" $cfg.tagline "$base/" $body)

# --- static pages (pages\<name>\index.html -> site\<name>\) ---
$pagesDir = Join-Path $root 'pages'
if (Test-Path $pagesDir) { Copy-Item (Join-Path $pagesDir '*') $out -Recurse -Force }

# --- slim jobs feed for the homepage timetable (no descriptions, keeps it light on mobile data) ---
$feedDir = Join-Path $out 'data'
New-Item -ItemType Directory -Force $feedDir | Out-Null
$slim = @($jobs | Select-Object id, title, company, location, remote, url, posted, category, source, firstSeen)
[IO.File]::WriteAllText((Join-Path $feedDir 'jobs.json'), (ConvertTo-Json $slim -Depth 3 -Compress), (New-Object Text.UTF8Encoding $false))

# --- hub pages: one page per job type and per company (3+ live jobs), rebuilt from live data every run ---
$hubDir = Join-Path $out 'remote-jobs'
$hubs = @()
function HubRows($list) { ($list | ForEach-Object {
    "<li><a href=""$base/jobs/$($_.slug).html""><span class=""t"">$(E $_.title)</span><span class=""c"">$(E $_.company) &middot; $(E (ShortLoc $_.location))</span><span class=""when"">$(Ago $_.posted)</span></a></li>" }) -join "`n" }
$groups = @()
$groups += $items | Where-Object { $_.category -and $_.category -ne 'Other' } | Group-Object category | Where-Object { $_.Count -ge 3 } | ForEach-Object { @{ kind = 'type'; name = $_.Name; list = $_.Group } }
$groups += $items | Group-Object company | Where-Object { $_.Count -ge 3 } | ForEach-Object { @{ kind = 'company'; name = $_.Name; list = $_.Group } }
foreach ($g in $groups) {
    $hs = Slug $g.name
    $n = $g.list.Count
    $cos = @($g.list.company | Sort-Object -Unique)
    $newest = ($g.list | Sort-Object posted -Descending | Select-Object -First 1)
    if ($g.kind -eq 'type') {
        $h1 = "Remote $($g.name) jobs open to South Africans"
        $sub = "$n live $($g.name) roles from $($cos.Count) companies that accept applicants in South Africa: $((($cos | Select-Object -First 6) -join ', ')). Newest: $($newest.title) at $($newest.company), posted $(Ago $newest.posted)."
    } else {
        $types = @($g.list.category | Sort-Object -Unique) -join ', '
        $h1 = "$($g.name) remote jobs open to South Africans"
        $sub = "$($g.name) has $n live roles that accept applicants in South Africa ($types). Newest: $($newest.title), posted $(Ago $newest.posted). Every link goes to $($g.name)'s own careers page."
    }
    $hubs += @{ slug = $hs; h1 = $h1; n = $n; kind = $g.kind; name = $g.name }
    $g.h1 = $h1; $g.sub = $sub; $g.slug = $hs
}
foreach ($g in $groups) {
    $others = ($hubs | Where-Object { $_.slug -ne $g.slug } | ForEach-Object { "<a href=""$base/remote-jobs/$($_.slug)/"">$(E $_.name) ($($_.n))</a>" }) -join ' &middot; '
    $body = @"
<p><a href="$base/">&larr; All jobs</a></p>
<h1>$(E $g.h1)</h1><p class="sub">$(E $g.sub) Checked every hour; closed roles drop off.</p>
<p><a class="btn" href="$base/remote-ready-score/?utm_source=site&utm_medium=hub&utm_campaign=$($g.slug)">Free 2-minute Remote-Ready Score</a></p>
<ul class="jobs">$(HubRows ($g.list | Sort-Object posted -Descending))</ul>
<p class="sub"><b>More remote jobs open to South Africans:</b> $others</p>$(Cta)
"@
    $d = Join-Path $hubDir $g.slug
    New-Item -ItemType Directory -Force $d | Out-Null
    Save (Join-Path $d 'index.html') (Page "$($g.h1) ($($g.list.Count) live) | $($cfg.name)" $g.sub "$base/remote-jobs/$($g.slug)/" $body)
}
if ($hubs.Count) {
    $li = ($hubs | Sort-Object { $_.kind }, { -$_.n } | ForEach-Object { "<li><a href=""$base/remote-jobs/$($_.slug)/""><span class=""t"">$(E $_.h1)</span><span class=""c"">$($_.n) live roles</span></a></li>" }) -join "`n"
    $body = "<p><a href=""$base/"">&larr; All jobs</a></p><h1>Remote jobs open to South Africans, by type and company</h1><p class=""sub"">$($items.Count) live roles from $(($items.company | Sort-Object -Unique).Count) companies, grouped so you can go straight to your field. Refreshed every hour.</p><ul class=""jobs"">$li</ul>$(Cta)"
    Save (Join-Path $hubDir 'index.html') (Page "Remote jobs open to South Africans by type and company | $($cfg.name)" "Browse $($items.Count) live remote jobs open to South Africans by job type and by company." "$base/remote-jobs/" $body)
}

# --- sitemap, rss, robots ---
$now = (Get-Date).ToUniversalTime().ToString('yyyy-MM-dd')
# Every static page (course, guides, score...) except checkout steps, so Google and AI crawlers find them.
$static = if (Test-Path $pagesDir) { Get-ChildItem $pagesDir -Recurse -Filter index.html | ForEach-Object {
  ($_.DirectoryName.Substring($pagesDir.Length) -replace '\\', '/').Trim('/') } | Where-Object { $_ -and $_ -notmatch '(^|/)(order|offer|start)$' -and -not (Select-String -Quiet -SimpleMatch 'http-equiv="refresh"' (Join-Path $pagesDir "$_\index.html")) } } else { @() }
if (Test-Path (Join-Path $pagesDir 'guides')) { $static = @($static) + 'guides' }  # index generated below
$sm = "<?xml version=""1.0"" encoding=""UTF-8""?><urlset xmlns=""http://www.sitemaps.org/schemas/sitemap/0.9""><url><loc>$base/</loc><lastmod>$now</lastmod></url>" +
      (($static | Sort-Object | ForEach-Object { "<url><loc>$base/$_/</loc></url>" }) -join '') +
      (($hubs | ForEach-Object { "<url><loc>$base/remote-jobs/$($_.slug)/</loc><lastmod>$now</lastmod></url>" }) -join '') + $(if ($hubs.Count) { "<url><loc>$base/remote-jobs/</loc><lastmod>$now</lastmod></url>" } else { '' }) +
      (($items | ForEach-Object { "<url><loc>$base/jobs/$($_.slug).html</loc></url>" }) -join '') + '</urlset>'
Save (Join-Path $out 'sitemap.xml') $sm
$rss = "<?xml version=""1.0"" encoding=""UTF-8""?><rss version=""2.0""><channel><title>$(E $cfg.name)</title><link>$base/</link><description>$(E $cfg.tagline)</description>" +
       (($items | Sort-Object firstSeen -Descending | Select-Object -First 50 | ForEach-Object {
           "<item><title>$(E "$($_.title) at $($_.company)")</title><link>$base/jobs/$($_.slug).html</link><guid>$(E $_.id)</guid><category>$(E $_.category)</category><pubDate>$(([datetime]$_.firstSeen).ToUniversalTime().ToString('r'))</pubDate><description>$(E $_.location)</description></item>"
       }) -join '') + '</channel></rss>'
Save (Join-Path $out 'feed.xml') $rss
# --- guides: index page + RSS feed (Writer's articles land in pages\guides\<slug>\) ---
$gdir = Join-Path $pagesDir 'guides'
$guides = if (Test-Path $gdir) { Get-ChildItem $gdir -Directory | Where-Object { (Test-Path (Join-Path $_.FullName 'index.html')) -and -not (Select-String -Quiet -SimpleMatch 'http-equiv="refresh"' (Join-Path $_.FullName 'index.html')) } | ForEach-Object {
  $h = [IO.File]::ReadAllText((Join-Path $_.FullName 'index.html'))
  $d = [regex]::Match($h, '"datePublished":"(\d{4}-\d{2}-\d{2})"').Groups[1].Value; if (-not $d) { $d = $_.LastWriteTime.ToString('yyyy-MM-dd') }
  [pscustomobject]@{ slug = $_.Name; date = $d
    title = [Net.WebUtility]::HtmlDecode([regex]::Match($h, '<title>(.*?)</title>').Groups[1].Value)
    desc = [Net.WebUtility]::HtmlDecode([regex]::Match($h, '<meta name="description" content="([^"]*)"').Groups[1].Value) } } | Sort-Object date -Descending } else { @() }
if ($guides) {
  $gOut = Join-Path $out 'guides'; New-Item -ItemType Directory -Force $gOut | Out-Null
  $list = ($guides | ForEach-Object { "<li><a href=""$($_.slug)/""><strong>$(E $_.title)</strong></a><br><span class=""small"">$(E $_.desc)</span></li>" }) -join "`n"
  Save (Join-Path $gOut 'index.html') "<!doctype html><html lang=""en-ZA""><head><meta charset=""utf-8""><meta name=""viewport"" content=""width=device-width,initial-scale=1""><title>Guides: remote work from South Africa | OpenToSA</title><meta name=""description"" content=""Free, sourced guides for South Africans looking for remote work: where the jobs are, CVs, getting paid in dollars, tax and scams.""><link rel=""canonical"" href=""$base/guides/""><link rel=""alternate"" type=""application/rss+xml"" title=""OpenToSA guides"" href=""$base/guides/feed.xml""><link rel=""stylesheet"" href=""../assets/route.css""><style>.glist{list-style:none;padding:0}.glist li{padding:var(--s4) 0;border-bottom:1px solid rgba(20,33,61,.18)}</style></head><body><header class=""bar""><div class=""wrap""><a class=""brand"" href=""../"">OpenToSA</a><nav class=""nav""><a href=""../"">Job board</a><a class=""btn sm"" href=""../course/?utm_source=guides&amp;utm_medium=seo#vsl"">Watch the course video</a></nav></div></header><main><section class=""station""><div class=""wrap measure""><h1>Guides</h1><p>Free, sourced guides for South Africans looking for remote work. <a href=""feed.xml"">RSS feed</a>.</p><ul class=""glist"">$list</ul></div></section></main><script src=""../assets/track.js"" defer></script></body></html>"
  $items2 = ($guides | ForEach-Object { "<item><title>$(E $_.title)</title><link>$base/guides/$($_.slug)/</link><guid>$base/guides/$($_.slug)/</guid><pubDate>$(([datetime]$_.date).ToString('r'))</pubDate><description>$(E $_.desc)</description></item>" }) -join ''
  Save (Join-Path $gOut 'feed.xml') "<?xml version=""1.0"" encoding=""UTF-8""?><rss version=""2.0""><channel><title>OpenToSA guides</title><link>$base/guides/</link><description>Free guides for South Africans looking for remote work.</description><language>en-za</language>$items2</channel></rss>"
}
Save (Join-Path $out 'robots.txt') "User-agent: *`nAllow: /`nDisallow: /ops/`nSitemap: $base/sitemap.xml`n"
$fresh = @($items | Where-Object { ([datetime]$_.firstSeen) -gt (Get-Date).AddHours(-2) } | ForEach-Object { "$base/jobs/$($_.slug).html" })
[IO.File]::WriteAllText((Join-Path $root 'data/new-urls.txt'), ((@("$base/") + $fresh) -join "`n"), $utf8)
if (Test-Path (Join-Path $root 'indexnow.key')) { $k = (Get-Content (Join-Path $root 'indexnow.key') -Raw).Trim(); Save (Join-Path $out "$k.txt") $k }
"built $($items.Count) job pages -> $out"
