# Įkrautas gidų generatorius: iš saltinis\*.txt sukuria HTML puslapius.
# Paleidimas:  powershell -ExecutionPolicy Bypass -File saltinis\build.ps1
$ErrorActionPreference = 'Stop'
$src = $PSScriptRoot
$out = Split-Path $src -Parent
$utf8 = New-Object Text.UTF8Encoding($false)
$script:n = 0
$urls = New-Object Collections.Generic.List[string]
$base = 'https://ikrautas.github.io/Ikrautas/'

function Esc([string]$s) { $s.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;') }
function Inline([string]$s) {
  $s = Esc $s
  $s = [regex]::Replace($s, '(\d) (kW|kWh|A|V|mA|mm²|mm|cm|m|Nm|val\.|min\.|кВт|А|В|мА|мм²|мм|м|Нм)(?![\w])', ('$1' + [char]0xA0 + '$2'))
  $s = [regex]::Replace($s, '\(\((\w+)( blink)?\)\)', '<span class="led $1$2"></span>')
  $s = [regex]::Replace($s, '`([^`]+)`', '<code>$1</code>')
  $s = [regex]::Replace($s, '\*\*(.+?)\*\*', '<b>$1</b>')
  [regex]::Replace($s, '\[([^\]]+)\]\(([^)\s]+)\)', '<a href="$2">$1</a>')
}
function Slug([int]$i) { "d$i" }

# Paprasto žymėjimo vertimas į HTML
function Convert-Body([string[]]$lines, [string]$root) {
  $sb = New-Object Text.StringBuilder
  $toc = New-Object Collections.Generic.List[object]
  $mode = ''; $h = 0; $row = 0
  $close = {
    switch ($mode) { 'ul' { [void]$sb.Append("</ul>`n") } 'ol' { [void]$sb.Append("</ol>`n") } 'tbl' { [void]$sb.Append("</tbody></table></div>`n") } 'shots' { [void]$sb.Append("</div>`n") } }
  }
  foreach ($raw in $lines) {
    $l = $raw.Trim()
    $new = ''
    if ($l -match '^- ') { $new = 'ul' } elseif ($l -match '^\d+\. ') { $new = 'ol' } elseif ($l -match '^\|') { $new = 'tbl' } elseif ($l -match '^!\[') { $new = 'shots' }
    if ($new -ne $mode) {
      . $close
      $mode = $new; $row = 0
      switch ($mode) { 'ul' { [void]$sb.Append("<ul>`n") } 'ol' { $k = [int]($l -replace '\..*$', '') - 1; $st = if ($k) { " style=`"counter-reset:s $k`"" }; [void]$sb.Append("<ol$st>`n") } 'tbl' { [void]$sb.Append('<div class="tbl"><table>') } 'shots' { [void]$sb.Append('<div class="shots">') } }
    }
    if ($l -eq '') { continue }
    switch ($mode) {
      'ul' { [void]$sb.Append("<li>$(Inline $l.Substring(2))</li>`n"); break }
      'ol' { [void]$sb.Append("<li>$(Inline ($l -replace '^\d+\. ', ''))</li>`n"); break }
      'tbl' {
        $c = $l.Trim('|').Split('|') | ForEach-Object { Inline $_.Trim() }
        if ($row -eq 0) { [void]$sb.Append('<thead><tr>' + (($c | ForEach-Object { "<th scope=`"col`">$_</th>" }) -join '') + "</tr></thead><tbody>`n") }
        else { [void]$sb.Append('<tr>' + (($c | ForEach-Object { "<td>$_</td>" }) -join '') + "</tr>`n") }
        $row++; break
      }
      'shots' {
        $m = [regex]::Match($l, '^!\[([^\]]*)\]\(([^)\s]+)( wide)?\)')
        $cls = if ($m.Groups[3].Success) { ' class="wide"' } else { '' }
        $alt = Esc $m.Groups[1].Value
        [void]$sb.Append("<figure$cls><img src=`"$($root)assets/img/$($m.Groups[2].Value)`" alt=`"$alt`" loading=`"lazy`"><figcaption>$alt</figcaption></figure>`n"); break
      }
      default {
        if ($l -match '^### (.+)') { [void]$sb.Append("<h3>$(Inline $Matches[1])</h3>`n") }
        elseif ($l -match '^## (.+)') { $h++; $toc.Add(@("d$h", $Matches[1])); [void]$sb.Append("<h2 id=`"d$h`">$(Inline $Matches[1])</h2>`n") }
        elseif ($l -match '^!! (.+)') { [void]$sb.Append("<div class=`"note warn`">$(Inline $Matches[1])</div>`n") }
        elseif ($l -match '^\?\? (.+)') { [void]$sb.Append("<div class=`"note`">$(Inline $Matches[1])</div>`n") }
        elseif ($l -match '^>> (.+)') {
          $li = $Matches[1].Split('|') | ForEach-Object { $k, $v = $_.Split('=', 2); "<li><b>$(Inline $k.Trim())</b>$(Inline $v.Trim())</li>" }
          [void]$sb.Append('<ul class="chain">' + ($li -join '') + "</ul>`n")
        }
        else { [void]$sb.Append("<p>$(Inline $l)</p>`n") }
      }
    }
  }
  . $close
  @{ html = $sb.ToString(); toc = $toc }
}

function Read-Source([string]$file) {
  $d = @{ specs = @(); docs = @(); guides = New-Object Collections.Generic.List[object] }
  $g = $null
  foreach ($l in [IO.File]::ReadAllLines($file, $utf8)) {
    if ($l -match '^@guide (\w) ([\w-]+) = (.+?) :: (.+)$') {
      $g = @{ role = $Matches[1]; file = $Matches[2]; title = $Matches[3]; desc = $Matches[4]; lines = New-Object Collections.Generic.List[string] }
      $d.guides.Add($g)
    }
    elseif ($l -match '^@') { throw "Netaisyklinga @guide eilutė faile ${file}: $l" }
    elseif ($g) { $g.lines.Add($l) }
    elseif ($l -match '^spec: (.+?) = (.+)$') { $d.specs += , @($Matches[1], $Matches[2]) }
    elseif ($l -match '^doc: (.+?) = (\S+)$') { $d.docs += , @($Matches[1], $Matches[2]) }
    elseif ($l -match '^(\w+): (.+)$') { $d[$Matches[1]] = $Matches[2] }
  }
  $d
}

# Sąsajos tekstai
$UI = @{
  lt = @{ html = 'lt'; m = 'Montuotojui'; n = 'Naudotojui'; contact = 'Kontaktai'; home = 'Gidai'; toc = 'Šiame gide'; print = 'Spausdinti'; docs = 'Gamintojo dokumentai'; specs = 'Pagrindiniai duomenys';
    helpH = 'Reikia pagalbos?'; helpP = 'Skambink <a href="tel:+37061248105">+370 612 48105</a> arba rašyk <a href="mailto:support@ikrautas.lt">support@ikrautas.lt</a>.'; form = 'Pranešti apie gedimą'; call = 'Skambinti'; src = 'Parengta pagal gamintojo dokumentaciją. Jei gidas ir gamintojo instrukcija skiriasi, vadovaukis instrukcija, pridėta prie tavo stotelės.'; next = 'Kitas gidas'; all = 'Visi šios stotelės gidai'; shop = 'Stotelė parduotuvėje'; skip = 'Pereiti prie turinio' }
  ru = @{ html = 'ru'; m = 'Руководства'; n = ''; contact = 'Контакты'; home = 'Руководства'; toc = 'Содержание'; print = 'Печать'; docs = 'Документы производителя'; specs = 'Основные данные';
    helpH = 'Нужна помощь?'; helpP = 'Звоните <a href="tel:+37061248105">+370 612 48105</a> или пишите <a href="mailto:support@ikrautas.lt">support@ikrautas.lt</a>.'; form = 'Сообщить о неисправности'; call = 'Позвонить'; src = 'Подготовлено по документации производителя. При расхождениях руководствуйтесь инструкцией, приложенной к вашей станции.'; next = 'Следующее руководство'; all = 'Все руководства для станции'; shop = 'Станция в магазине'; skip = 'Перейти к содержанию' }
}

function Write-Page([string]$path, [string]$title, [string]$desc, [string]$body, [string]$lang = 'lt', [string]$nav = '') {
  $t = $UI[$lang]
  $depth = ($path.Split('/').Count - 1)
  $r = '../' * $depth
  if ($path -eq '404.html') { $r = '/Ikrautas/' }
  $cur = { param($x) if ($nav -eq $x) { ' aria-current="page"' } }
  $links = if ($lang -eq 'lt') { "<a href=`"$($r)montuotojui/index.html`"$(& $cur 'm')>$($t.m)</a><a href=`"$($r)naudotojui/index.html`"$(& $cur 'n')>$($t.n)</a>" } else { "<a href=`"$($r)ru/index.html`" aria-current=`"page`">$($t.m)</a>" }
  $lt = if ($lang -eq 'lt') { ' aria-current="true"' }; $ru = if ($lang -eq 'ru') { ' aria-current="true"' }
  $robots = if ($path -eq '404.html') { '<meta name="robots" content="noindex">' } else { "<link rel=`"canonical`" href=`"$base$($path -replace '(^|/)index\.html$', '$1')`">" }
  $html = @"
<!DOCTYPE html>
<html lang="$($t.html)">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>$(Esc $title) | Įkrautas</title>
<meta name="description" content="$(Esc $desc)">
$robots
<meta property="og:title" content="$(Esc $title)">
<meta property="og:description" content="$(Esc $desc)">
<meta property="og:image" content="$($base)assets/img/social.png">
<meta name="theme-color" content="#001f49">
<link rel="icon" href="$($r)assets/img/icon.png">
<link rel="stylesheet" href="$($r)assets/style.css">
</head>
<body>
<a class="skip" href="#turinys">$($t.skip)</a>
<header class="top"><div class="top-in">
<a class="logo" href="$($r)$(if ($lang -eq 'ru') { 'ru/' })index.html"><img src="$($r)assets/img/logo.png" alt="Įkrautas" width="300" height="45"></a>
<nav>$links<a href="#pagalba">$($t.contact)</a></nav>
<div class="lang"><a href="$($r)index.html" hreflang="lt"$lt>LT</a><a href="$($r)ru/index.html" hreflang="ru"$ru>RU</a></div>
</div></header>
<main id="turinys">
$body
</main>
<div class="help wrap" id="pagalba"><div class="help-in">
<div><h2>$($t.helpH)</h2><p>$($t.helpP)</p></div>
<div class="acts"><a class="btn" href="https://wkf.ms/3YCggw3">$($t.form)</a><a class="btn btn-w" href="tel:+37061248105">$($t.call)</a></div>
</div></div>
<footer><div class="wrap"><span>© Įkrautas</span><a href="https://ikrautas.lt/">ikrautas.lt</a><a href="https://ikrautas.lt/parduotuve/">Parduotuvė</a><a href="https://ikrautas.lt/duk/">DUK</a><a href="https://ikrautas.lt/kontaktai/">$($t.contact)</a><a href="https://ikrautas.lt/privatumo-politika/">Privatumo politika</a></div></footer>
</body>
</html>
"@
  $f = Join-Path $out $path
  $dir = Split-Path $f -Parent
  if (-not (Test-Path $dir)) { [void](New-Item -ItemType Directory -Force $dir) }
  [IO.File]::WriteAllText($f, $html.Replace("`r`n", "`n"), $utf8)
  $script:n++
  if ($path -ne '404.html') { $urls.Add($base + ($path -replace '(^|/)index\.html$', '$1')) }
}

function Write-Guide($d, $g, [string]$dir, [string]$lang, $list, [string]$crumbs) {
  $t = $UI[$lang]
  $root = '../' * $dir.Split('/').Count
  $b = Convert-Body $g.lines.ToArray() $root
  $toc = ($b.toc | ForEach-Object { "<li><a href=`"#$($_[0])`">$(Esc $_[1])</a></li>" }) -join ''
  $i = $list.IndexOf($g)
  $nx = if ($i -ge 0 -and $i + 1 -lt $list.Count) { "<a class=`"btn`" href=`"$($list[$i+1].file).html`">$($t.next): $(Esc $list[$i+1].title)</a>" }
  $docs = ($d.docs | ForEach-Object { "<a href=`"$(Esc $_[1])`">$(Esc $_[0])</a>" }) -join ' · '
  $body = @"
<div class="wrap">
<div class="head"><div class="crumbs">$crumbs</div>
<h1>$(Esc $g.title)</h1><p class="lead">$(Inline $g.desc)</p></div>
<div class="guide">
<aside class="toc"><b>$($t.toc)</b><ol>$toc</ol><button class="btn btn-l" type="button" onclick="print()">$($t.print)</button></aside>
<article class="body">
$($b.html)<div class="src">$($t.src)$(if ($docs) { "<br>$($t.docs): $docs" })</div>
<div class="next">$nx<a class="btn btn-l" href="index.html">$($t.all)</a></div>
</article></div></div>
"@
  $ttl = if ($g.title -like "*$($d.name)*" -or -not $d.brand) { $g.title } else { "$($d.name): $($g.title)" }
  Write-Page "$dir/$($g.file).html" $ttl $g.desc $body $lang $g.role
}

function Guide-List($gs, $prefix = '') { '<ul class="guides">' + (($gs | ForEach-Object { "<li><a href=`"$prefix$($_.file).html`"><h3>$(Esc $_.title)</h3><span>$(Inline $_.desc)</span></a></li>" }) -join "`n") + '</ul>' }

$roles = @{
  m = @{ dir = 'montuotojui'; h = 'Montuotojo gidai'; lead = 'Pasirink stotelę, kurią montuoji: rasi montavimo, prijungimo, konfigūravimo, galios valdymo ir klaidų gidus.' }
  n = @{ dir = 'naudotojui'; h = 'Naudotojo gidai'; lead = 'Pasirink savo stotelę: kaip pradėti ir baigti įkrovimą, ką rodo lemputės ir ką daryti, jei neįkrauna.' }
}
$devices = Get-ChildItem (Join-Path $src 'stoteles') -Filter *.txt | Sort-Object Name | ForEach-Object { Read-Source $_.FullName }
$general = Read-Source (Join-Path $src 'bendri.txt')

foreach ($r in 'm', 'n') {
  $R0 = $roles[$r]
  $other = if ($r -eq 'm') { 'n' } else { 'm' }
  # stotelių sąrašas
  $cards = ($devices | ForEach-Object { "<li data-q=`"$(Esc ("$($_.name) $($_.brand) $($_.models) $($_.find)").ToLower())`"><a href=`"$($_.slug)/index.html`"><img src=`"../assets/img/$($_.img)`" alt=`"`" loading=`"lazy`"><h3>$(Esc $_.name)</h3><p>$(Esc $_.models)</p></a></li>" }) -join "`n"
  $gen = @($general.guides | Where-Object { $_.role -eq $r })
  $body = @"
<div class="wrap"><div class="head"><div class="crumbs"><a href="../index.html">Gidai</a> / $($UI.lt[$r])</div>
<h1>$($R0.h)</h1><p class="lead">$($R0.lead)</p></div>
<div class="search"><label for="q">Ieškoti pagal gamintoją ar modelį</label><input id="q" type="search" placeholder="Pvz., Easee" autocomplete="off"></div>
<ul class="cards" id="cards">
$cards
</ul>
<p class="none" id="none">Tokios stotelės sąraše nėra. Pavadinimas užrašytas lipduke ant stotelės šono arba apačios. Jei modelio neradai, susisiek – padėsime.</p>
<h2 class="sub">Tinka visoms stotelėms</h2>
$(Guide-List $gen 'bendri/')
</div>
<script>
var q=document.getElementById('q'),li=[].slice.call(document.querySelectorAll('#cards li')),no=document.getElementById('none');
q.addEventListener('input',function(){var w=q.value.toLowerCase().trim().split(/\s+/),k=0;li.forEach(function(e){var ok=w.every(function(x){return e.dataset.q.indexOf(x)>-1});e.hidden=!ok;if(ok)k++});no.style.display=k?'none':'block'});
</script>
"@
  Write-Page "$($R0.dir)/index.html" $R0.h $R0.lead $body 'lt' $r

  $crumb0 = "<a href=`"../../index.html`">Gidai</a> / <a href=`"../index.html`">$($UI.lt[$r])</a>"
  foreach ($g in $gen) { Write-Guide $general $g "$($R0.dir)/bendri" 'lt' $gen "$crumb0 / Visoms stotelėms" }
  $body = "<div class=`"wrap`"><div class=`"head`"><div class=`"crumbs`">$crumb0 / Visoms stotelėms</div><h1>Visoms stotelėms</h1></div><div style=`"padding-top:28px`">$(Guide-List $gen)</div></div>"
  Write-Page "$($R0.dir)/bendri/index.html" "Bendri gidai – $($UI.lt[$r].ToLower())" 'Gidai, tinkantys visoms įkrovimo stotelėms.' $body 'lt' $r

  foreach ($d in $devices) {
    $gs = @($d.guides | Where-Object { $_.role -eq $r })
    $dir = "$($R0.dir)/$($d.slug)"
    foreach ($g in $gs) { Write-Guide $d $g $dir 'lt' $gs "$crumb0 / <a href=`"index.html`">$(Esc $d.name)</a>" }
    $specs = if ($r -eq 'm') { "<h2 class=`"sub`">Pagrindiniai duomenys</h2><div class=`"tbl`"><table><tbody>" + (($d.specs | ForEach-Object { "<tr><td>$(Inline $_[0])</td><td>$(Inline $_[1])</td></tr>" }) -join '') + '</tbody></table></div>' }
    $docs = ($d.docs | ForEach-Object { "<li><a href=`"$(Esc $_[1])`">$(Esc $_[0])</a></li>" }) -join ''
    $shop = if ($d.shop) { "<li><a href=`"https://ikrautas.lt/produktas/$($d.shop)/`">Stotelė ikrautas.lt parduotuvėje</a></li>" }
    $body = @"
<div class="wrap"><div class="head"><div class="crumbs">$crumb0 / $(Esc $d.name)</div></div>
<div class="device"><div class="device-img"><img src="../../assets/img/$($d.img)" alt="$(Esc $d.name)"></div>
<div><h1>$(Esc $d.name)</h1><p class="lead">$(Inline $d.intro)</p>
<div class="tabs"><a href="../../montuotojui/$($d.slug)/index.html"$(if ($r -eq 'm') { ' aria-current="page"' })>Montuotojui</a><a href="../../naudotojui/$($d.slug)/index.html"$(if ($r -eq 'n') { ' aria-current="page"' })>Naudotojui</a></div>
$(Guide-List $gs)
$specs
<h2 class="sub">Dokumentai ir nuorodos</h2><ul class="links">$docs$shop</ul>
</div></div></div>
"@
    Write-Page "$dir/index.html" "$($d.name) – gidai $($UI.lt[$r].ToLower())" "$($d.name): $(($gs | ForEach-Object { $_.title.ToLower() }) -join ', ')." $body 'lt' $r
  }
}

# Pradinis puslapis
$quick = ($devices | ForEach-Object { "<li><img src=`"assets/img/$($_.img)`" alt=`"`" loading=`"lazy`"><b>$(Esc $_.name)</b><a href=`"montuotojui/$($_.slug)/index.html`">Montuotojui</a><a href=`"naudotojui/$($_.slug)/index.html`">Naudotojui</a></li>" }) -join "`n"
$body = @"
<div class="hero"><div class="wrap"><h1>Įkrovimo stotelių gidai</h1><p>Pasirink, kas esi, tada savo stotelę – ir matysi tik tau skirtas instrukcijas.</p></div></div>
<div class="wrap"><div class="roles">
<a class="role role-m" href="montuotojui/index.html"><svg viewBox="0 0 24 24" fill="none" stroke="#34d4d9" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M14.7 6.3a4 4 0 0 1 5-5l-2.4 2.9 2.5 2.5 2.9-2.4a4 4 0 0 1-5.4 5L7.6 19a2.6 2.6 0 0 1-3.7-3.7z" transform="translate(-1 1)"/></svg><h2>Esu montuotojas</h2><p>Montavimas, prijungimas prie tinklo, konfigūravimas, dinaminis galios valdymas, klaidų kodai.</p><span class="btn">Rinktis stotelę</span></a>
<a class="role role-n" href="naudotojui/index.html"><svg viewBox="0 0 24 24" fill="none" stroke="#001f49" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M8 2v5M16 2v5M5 7h14v4a7 7 0 0 1-14 0zM12 18v4"/></svg><h2>Esu naudotojas</h2><p>Kaip įkrauti, naudotis programėle ir RFID, ką reiškia lemputės ir ką daryti, jei neveikia.</p><span class="btn btn-w">Rinktis stotelę</span></a>
</div></div>
<section class="block"><div class="wrap"><h2>Visos stotelės</h2><ul class="quick">
$quick
</ul></div></section>
"@
Write-Page 'index.html' 'Įkrovimo stotelių gidai montuotojams ir naudotojams' 'Elektromobilių įkrovimo stotelių montavimo, konfigūravimo ir naudojimo gidai lietuvių kalba.' $body

Write-Page '404.html' 'Puslapis nerastas' 'Puslapis nerastas.' '<div class="wrap"><div class="head"><h1>Tokio puslapio nėra</h1><p class="lead">Gidas galėjo būti perkeltas. Pasirink savo stotelę iš naujo.</p><p style="margin-top:28px"><a class="btn" href="/Ikrautas/montuotojui/index.html">Esu montuotojas</a> <a class="btn btn-l" href="/Ikrautas/naudotojui/index.html">Esu naudotojas</a></p></div></div>'

# Rusų kalba
$ru = Get-ChildItem (Join-Path $src 'ru') -Filter *.txt | Sort-Object Name | ForEach-Object { Read-Source $_.FullName }
$cards = ($ru | ForEach-Object { "<li><a href=`"$($_.slug)/index.html`"><img src=`"../assets/img/$($_.img)`" alt=`"`"><h3>$(Esc $_.name)</h3><p>$(Esc $_.models)</p></a></li>" }) -join "`n"
Write-Page 'ru/index.html' 'Руководства по монтажу зарядных станций' 'Монтаж и настройка зарядных станций ABB, Morek и VOOL.' "<div class=`"wrap`"><div class=`"head`"><h1>Руководства для монтажников</h1><p class=`"lead`">Выберите станцию. Руководства для остальных станций и для пользователей пока доступны на литовском языке: <a href=`"../index.html`">перейти</a>.</p></div><ul class=`"cards`" style=`"margin-top:32px`">$cards</ul></div>" 'ru'
foreach ($d in $ru) {
  $gs = $d.guides.ToArray()
  foreach ($g in $gs) { Write-Guide $d $g "ru/$($d.slug)" 'ru' $gs "<a href=`"../index.html`">Руководства</a> / <a href=`"index.html`">$(Esc $d.name)</a>" }
  $docs = ($d.docs | ForEach-Object { "<li><a href=`"$(Esc $_[1])`">$(Esc $_[0])</a></li>" }) -join ''
  $body = "<div class=`"wrap`"><div class=`"head`"><div class=`"crumbs`"><a href=`"../index.html`">Руководства</a> / $(Esc $d.name)</div></div><div class=`"device`"><div class=`"device-img`"><img src=`"../../assets/img/$($d.img)`" alt=`"$(Esc $d.name)`"></div><div><h1>$(Esc $d.name)</h1><p class=`"lead`" style=`"margin-bottom:28px`">$(Inline $d.intro)</p>$(Guide-List $gs)<h2 class=`"sub`">Документы производителя</h2><ul class=`"links`">$docs</ul></div></div></div>"
  Write-Page "ru/$($d.slug)/index.html" "$($d.name) – руководства" "$($d.name): монтаж и настройка." $body 'ru'
}

# Senų adresų nukreipimai
foreach ($l in [IO.File]::ReadAllLines((Join-Path $src 'nukreipimai.txt'), $utf8)) {
  if ($l -notmatch '^(\S+) > (\S+)$') { continue }
  $from = $Matches[1]; $to = ('../' * ($from.Split('/').Count - 1)) + $Matches[2]
  $f = Join-Path $out $from
  [void](New-Item -ItemType Directory -Force (Split-Path $f -Parent))
  [IO.File]::WriteAllText($f, "<!DOCTYPE html><html lang=`"lt`"><meta charset=`"utf-8`"><title>Gidas perkeltas</title><link rel=`"canonical`" href=`"$base$($Matches[2])`"><meta http-equiv=`"refresh`" content=`"0;url=$to`"><p>Gidas perkeltas: <a href=`"$to`">atidaryti</a></p></html>`n", $utf8)
}

$sm = '<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">' + (($urls | ForEach-Object { "<url><loc>$_</loc></url>" }) -join "`n") + '</urlset>'
[IO.File]::WriteAllText((Join-Path $out 'sitemap.xml'), $sm, $utf8)
[IO.File]::WriteAllText((Join-Path $out '.nojekyll'), '', $utf8)
"Sukurta puslapių: $script:n"
