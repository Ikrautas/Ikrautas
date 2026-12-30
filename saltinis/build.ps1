# Įkrautas gidų generatorius: iš saltinis\*.txt sukuria HTML puslapius lietuvių, rusų ir anglų kalbomis.
# Paleidimas:  powershell -ExecutionPolicy Bypass -File saltinis\build.ps1
# Lietuviški šaltiniai: stoteles\*.txt, bendri.txt, daei.txt. Rusiški ir angliški – tie patys failai aplankuose ru\ ir en\.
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
  $s = [regex]::Replace($s, '(\d) (kW|kWh|A|V|mA|mm²|mm|cm|m|Nm|val\.|min\.|кВт·ч|кВт|А|В|мА|мм²|мм|см|м|Нм|ч|мин|h|min)(?![\w])', ('$1' + [char]0xA0 + '$2'))
  $s = [regex]::Replace($s, '\(\((\w+)( blink)?\)\)', '<span class="led $1$2"></span>')
  $s = [regex]::Replace($s, '`([^`]+)`', '<code>$1</code>')
  $s = [regex]::Replace($s, '\*\*(.+?)\*\*', '<b>$1</b>')
  [regex]::Replace($s, '\[([^\]]+)\]\(([^)\s]+)\)', '<a href="$2">$1</a>')
}

# Paprasto žymėjimo vertimas į HTML
function Convert-Body([string[]]$lines, [string]$root, [string]$lang = 'lt') {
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
        $im = "<img src=`"$($root)assets/img/$($m.Groups[2].Value)`" alt=`"$alt`" loading=`"lazy`">"
        if ($m.Groups[2].Value -like '*.svg') { $im = "<a href=`"$($root)assets/img/$($m.Groups[2].Value)`">$($im.Replace(' loading="lazy"',''))</a>" }
        [void]$sb.Append("<figure$cls>$im<figcaption>$alt</figcaption></figure>`n"); break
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
  lt = @{ m = 'Montuotojui'; n = 'Naudotojui'; contact = 'Kontaktai'; home = 'Gidai'; toc = 'Šiame gide'; print = 'Spausdinti'; docs = 'Gamintojo dokumentai'; specs = 'Pagrindiniai duomenys'; docsH = 'Dokumentai ir nuorodos'
    helpH = 'Reikia pagalbos?'; helpP = 'Skambink <a href="tel:+37061248105">+370 612 48105</a> arba rašyk <a href="mailto:support@ikrautas.lt">support@ikrautas.lt</a>.'; form = 'Pranešti apie gedimą'; call = 'Skambinti'
    src = 'Parengta pagal gamintojo dokumentaciją. Jei gidas ir gamintojo instrukcija skiriasi, vadovaukis instrukcija, pridėta prie tavo stotelės.'; next = 'Kitas gidas'; all = 'Visi šios stotelės gidai'; allg = 'Visi šios skilties gidai'; shop = 'Stotelė ikrautas.lt parduotuvėje'; skip = 'Pereiti prie turinio'
    fshop = 'Parduotuvė'; fduk = 'DUK'; fpriv = 'Privatumo politika'
    mH = 'Montuotojo gidai'; mL = 'Pasirink stotelę, kurią montuoji: rasi montavimo, prijungimo, konfigūravimo, galios valdymo ir klaidų gidus.'
    nH = 'Naudotojo gidai'; nL = 'Pasirink savo stotelę: kaip pradėti ir baigti įkrovimą, ką rodo lemputės ir ką daryti, jei neįkrauna.'
    q = 'Ieškoti pagal gamintoją ar modelį'; qp = 'Pvz., Easee'; none = 'Tokios stotelės sąraše nėra. Pavadinimas užrašytas lipduke ant stotelės šono arba apačios. Jei modelio neradai, susisiek – padėsime.'
    gen = 'Tinka visoms stotelėms'; genC = 'Visoms stotelėms'; genT = 'Bendri gidai'; genD = 'Gidai, tinkantys visoms įkrovimo stotelėms.'; gd = 'gidai'
    dH = 'Pasirašėte DAEI sutartį su mumis?'; dP = 'Pasirink stotelę ir sužinok, kaip ją prijungti prie „Įkrautas“ paskyros, kad būtų skaičiuojama tavo įkrauta energija.'; dC = 'DAEI prijungimas'; dA = 'Jungiama prie Ampra'; dI = 'Pakviesk mus kaip instaliuotoją'; dDev = 'Kaip prijungti stotelę prie mūsų paskyros'; dAll = 'Visi DAEI prijungimo gidai'
    hH = 'Įkrovimo stotelių gidai'; hP = 'Pasirink, kas esi, tada savo stotelę – ir matysi tik tau skirtas instrukcijas.'; iam = 'Esu montuotojas'; ian = 'Esu naudotojas'
    imP = 'Montavimas, prijungimas prie tinklo, konfigūravimas, dinaminis galios valdymas, klaidų kodai.'; inP = 'Kaip įkrauti, naudotis programėle ir RFID, ką reiškia lemputės ir ką daryti, jei neveikia.'; pick = 'Rinktis stotelę'; every = 'Visos stotelės'
    hT = 'Įkrovimo stotelių gidai montuotojams ir naudotojams'; hD = 'Elektromobilių įkrovimo stotelių montavimo, konfigūravimo ir naudojimo gidai lietuvių kalba.' }
  ru = @{ m = 'Монтажнику'; n = 'Пользователю'; contact = 'Контакты'; home = 'Руководства'; toc = 'Содержание'; print = 'Печать'; docs = 'Документы производителя'; specs = 'Основные данные'; docsH = 'Документы и ссылки'
    helpH = 'Нужна помощь?'; helpP = 'Звоните <a href="tel:+37061248105">+370 612 48105</a> или пишите <a href="mailto:support@ikrautas.lt">support@ikrautas.lt</a>.'; form = 'Сообщить о неисправности'; call = 'Позвонить'
    src = 'Подготовлено по документации производителя. При расхождениях руководствуйтесь инструкцией, приложенной к вашей станции.'; next = 'Следующее руководство'; all = 'Все руководства для станции'; allg = 'Все руководства раздела'; shop = 'Станция в магазине ikrautas.lt'; skip = 'Перейти к содержанию'
    fshop = 'Магазин'; fduk = 'Вопросы (LT)'; fpriv = 'Политика конфиденциальности (LT)'
    mH = 'Руководства для монтажника'; mL = 'Выберите станцию, которую монтируете: монтаж, подключение, настройка, управление мощностью и коды ошибок.'
    nH = 'Руководства для пользователя'; nL = 'Выберите свою станцию: как начать и закончить зарядку, что означают индикаторы и что делать, если зарядка не идёт.'
    q = 'Поиск по производителю или модели'; qp = 'Например, Easee'; none = 'Такой станции в списке нет. Название указано на наклейке сбоку или снизу станции. Если модель не нашлась, свяжитесь с нами – поможем.'
    gen = 'Подходит для всех станций'; genC = 'Для всех станций'; genT = 'Общие руководства'; genD = 'Руководства, подходящие для всех зарядных станций.'; gd = 'руководства'
    dH = 'Подписали с нами договор DAEI?'; dP = 'Выберите станцию и узнайте, как подключить её к учётной записи «Įkrautas», чтобы учитывалась заряженная энергия.'; dC = 'Подключение DAEI'; dA = 'Подключается к Ampra'; dI = 'Пригласите нас как установщика'; dDev = 'Как подключить станцию к нашей учётной записи'; dAll = 'Все руководства по подключению DAEI'
    hH = 'Руководства по зарядным станциям'; hP = 'Выберите, кто вы, затем свою станцию – и увидите только нужные вам инструкции.'; iam = 'Я монтажник'; ian = 'Я пользователь'
    imP = 'Монтаж, подключение к сети, настройка, динамическое управление мощностью, коды ошибок.'; inP = 'Как заряжать, пользоваться приложением и RFID, что означают индикаторы и что делать при сбое.'; pick = 'Выбрать станцию'; every = 'Все станции'
    hT = 'Руководства по зарядным станциям для монтажников и пользователей'; hD = 'Монтаж, настройка и использование зарядных станций для электромобилей на русском языке.' }
  en = @{ m = 'Installer'; n = 'User'; contact = 'Contact'; home = 'Guides'; toc = 'In this guide'; print = 'Print'; docs = 'Manufacturer documents'; specs = 'Key data'; docsH = 'Documents and links'
    helpH = 'Need help?'; helpP = 'Call <a href="tel:+37061248105">+370 612 48105</a> or write to <a href="mailto:support@ikrautas.lt">support@ikrautas.lt</a>.'; form = 'Report a fault'; call = 'Call'
    src = 'Based on the manufacturer documentation. If this guide and the manual differ, follow the manual supplied with your charger.'; next = 'Next guide'; all = 'All guides for this charger'; allg = 'All guides in this section'; shop = 'This charger in the ikrautas.lt shop'; skip = 'Skip to content'
    fshop = 'Shop'; fduk = 'FAQ (LT)'; fpriv = 'Privacy policy (LT)'
    mH = 'Installer guides'; mL = 'Choose the charger you are installing: mounting, wiring, configuration, load management and error codes.'
    nH = 'User guides'; nL = 'Choose your charger: how to start and stop charging, what the lights mean and what to do if it does not charge.'
    q = 'Search by brand or model'; qp = 'For example, Easee'; none = 'This charger is not in the list. The name is on the label on the side or bottom of the charger. If you cannot find your model, contact us and we will help.'
    gen = 'For all chargers'; genC = 'For all chargers'; genT = 'General guides'; genD = 'Guides that apply to every EV charger.'; gd = 'guides'
    dH = 'Signed a DAEI contract with us?'; dP = 'Choose your charger and see how to connect it to the Įkrautas account, so that the energy you charge is counted.'; dC = 'DAEI connection'; dA = 'Connects to Ampra'; dI = 'Invite us as your installer'; dDev = 'How to connect the charger to our account'; dAll = 'All DAEI connection guides'
    hH = 'EV charger guides'; hP = 'Choose who you are, then your charger, and see only the instructions meant for you.'; iam = 'I am an installer'; ian = 'I am a user'
    imP = 'Mounting, wiring, configuration, dynamic load management and error codes.'; inP = 'How to charge, use the app and RFID, what the lights mean and what to do if something fails.'; pick = 'Choose a charger'; every = 'All chargers'
    hT = 'EV charger guides for installers and users'; hD = 'Installation, configuration and user guides for electric vehicle chargers in English.' }
}

# $path – kelias be kalbos priešdėlio
function Write-Page([string]$path, [string]$title, [string]$desc, [string]$body, [string]$lang, [string]$nav = '') {
  $t = $UI[$lang]; $pre = if ($lang -ne 'lt') { "$lang/" } else { '' }
  $full = "$pre$path"
  $r = '../' * ($full.Split('/').Count - 1)
  $is404 = $path -eq '404.html'
  if ($is404) { $r = '/Ikrautas/' }
  $clean = { param($x) $x -replace '(^|/)index\.html$', '$1' }
  $cur = { param($x) if ($nav -eq $x) { ' aria-current="page"' } }
  $alt = if ($is404) { 'index.html' } else { $path }
  $lt = if ($lang -eq 'lt') { ' aria-current="true"' }; $ru = if ($lang -eq 'ru') { ' aria-current="true"' }; $en = if ($lang -eq 'en') { ' aria-current="true"' }
  $robots = if ($is404) { '<meta name="robots" content="noindex">' } else { "<link rel=`"canonical`" href=`"$base$(& $clean $full)`">`n<link rel=`"alternate`" hreflang=`"lt`" href=`"$base$(& $clean $path)`">`n<link rel=`"alternate`" hreflang=`"ru`" href=`"$($base)ru/$(& $clean $path)`">`n<link rel=`"alternate`" hreflang=`"en`" href=`"$($base)en/$(& $clean $path)`">" }
  $html = @"
<!DOCTYPE html>
<html lang="$lang">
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
<a class="logo" href="$r$($pre)index.html"><img src="$($r)assets/img/logo.png" alt="Įkrautas" width="300" height="45"></a>
<nav><a href="$r$($pre)montuotojui/index.html"$(& $cur 'm')>$($t.m)</a><a href="$r$($pre)naudotojui/index.html"$(& $cur 'n')>$($t.n)</a><a href="$r$($pre)daei/index.html"$(& $cur 'd')>DAEI</a><a href="#pagalba">$($t.contact)</a></nav>
<div class="lang"><a href="$r$alt" hreflang="lt"$lt>LT</a><a href="$($r)ru/$alt" hreflang="ru"$ru>RU</a><a href="$($r)en/$alt" hreflang="en"$en>EN</a></div>
</div></header>
<main id="turinys">
$body
</main>
<div class="help wrap" id="pagalba"><div class="help-in">
<div><h2>$($t.helpH)</h2><p>$($t.helpP)</p></div>
<div class="acts"><a class="btn" href="https://wkf.ms/3YCggw3">$($t.form)</a><a class="btn btn-w" href="tel:+37061248105">$($t.call)</a></div>
</div></div>
<footer><div class="wrap"><span>© Įkrautas</span><a href="https://ikrautas.lt/">ikrautas.lt</a><a href="https://ikrautas.lt/parduotuve/">$($t.fshop)</a><a href="https://ikrautas.lt/duk/">$($t.fduk)</a><a href="https://ikrautas.lt/kontaktai/">$($t.contact)</a><a href="https://ikrautas.lt/privatumo-politika/">$($t.fpriv)</a></div></footer>
</body>
</html>
"@
  $f = Join-Path $out $full
  $dir = Split-Path $f -Parent
  if (-not (Test-Path $dir)) { [void](New-Item -ItemType Directory -Force $dir) }
  [IO.File]::WriteAllText($f, $html.Replace("`r`n", "`n"), $utf8)
  $script:n++
  if (-not $is404) { $urls.Add($base + (& $clean $full)) }
}

function Write-Guide($d, $g, [string]$dir, [string]$lang, $list, [string]$crumbs, [string]$all) {
  $t = $UI[$lang]
  $root = '../' * ($dir.Split('/').Count + $(if ($lang -ne 'lt') { 1 } else { 0 }))
  $b = Convert-Body $g.lines.ToArray() $root $lang
  $toc = ($b.toc | ForEach-Object { "<li><a href=`"#$($_[0])`">$(Esc $_[1])</a></li>" }) -join ''
  $list = @($list); $i = [Array]::IndexOf($list, $g)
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
<div class="next">$nx<a class="btn btn-l" href="index.html">$all</a></div>
</article></div></div>
"@
  $ttl = if (-not $d.brand -or $g.title -like "*$($d.name)*") { $g.title } else { "$($d.name): $($g.title)" }
  Write-Page "$dir/$($g.file).html" $ttl $g.desc $body $lang $g.role
}

function Guide-List($gs, $prefix = '') { '<ul class="guides">' + (($gs | ForEach-Object { "<li><a href=`"$prefix$($_.file).html`"><h3>$(Esc $_.title)</h3><span>$(Inline $_.desc)</span></a></li>" }) -join "`n") + '</ul>' }

$svgM = '<svg viewBox="0 0 24 24" fill="none" stroke="#34d4d9" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M14.7 6.3a4 4 0 0 1 5-5l-2.4 2.9 2.5 2.5 2.9-2.4a4 4 0 0 1-5.4 5L7.6 19a2.6 2.6 0 0 1-3.7-3.7z" transform="translate(-1 1)"/></svg>'
$svgN = '<svg viewBox="0 0 24 24" fill="none" stroke="#001f49" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M8 2v5M16 2v5M5 7h14v4a7 7 0 0 1-14 0zM12 18v4"/></svg>'
$shape = @{}

foreach ($lang in 'lt', 'ru', 'en') {
  $t = $UI[$lang]
  $S0 = if ($lang -ne 'lt') { Join-Path $src $lang } else { $src }
  $img = if ($lang -ne 'lt') { '../' } else { '' }
  $devices = @(Get-ChildItem (Join-Path $S0 'stoteles') -Filter *.txt | Sort-Object Name | ForEach-Object { Read-Source $_.FullName })
  $general = Read-Source (Join-Path $S0 'bendri.txt')
  $daei = Read-Source (Join-Path $S0 'daei.txt')

  # abiejose kalbose turi būti tie patys gidai ir tiek pat skyrių
  $now = @{}
  foreach ($x in $devices + $general + $daei) { foreach ($g in $x.guides) { $now["$($x.slug)/$($g.role)/$($g.file)"] = "{0}s{1}v" -f @($g.lines -match '^## ').Count, @($g.lines -match '^!\[').Count } }
  if ($lang -eq 'lt') { $shape = $now }
  else { foreach ($k in @($shape.Keys) + @($now.Keys) | Sort-Object -Unique) { if ($shape[$k] -ne $now[$k]) { "SKIRIASI LT/$($lang.ToUpper()): $k lt=$($shape[$k]) $lang=$($now[$k])" } } }

  # DAEI kortelės
  $dCards = { param($pfx, $root)
    $o = foreach ($d in $devices) {
      $how = if ($daei.ampra.Split(' ') -contains $d.slug) { $t.dA } elseif ($daei.kviesti.Split(' ') -contains $d.slug) { $t.dI } else { continue }
      "<li><a href=`"$pfx$($d.slug).html`"><img src=`"$($root)assets/img/$($d.img)`" alt=`"`" loading=`"lazy`"><h3>$(Esc $d.name)</h3><p>$(Esc $how)</p></a></li>"
    }
    "<ul class=`"cards mini`">$($o -join "`n")</ul>"
  }

  foreach ($r in 'm', 'n') {
    $dirR = @{ m = 'montuotojui'; n = 'naudotojui' }[$r]
    $h1 = $t["${r}H"]; $lead = $t["${r}L"]
    $cards = ($devices | ForEach-Object { "<li data-q=`"$(Esc ("$($_.name) $($_.brand) $($_.models) $($_.find)").ToLower())`"><a href=`"$($_.slug)/index.html`"><img src=`"../$($img)assets/img/$($_.img)`" alt=`"`" loading=`"lazy`"><h3>$(Esc $_.name)</h3><p>$(Esc $_.models)</p></a></li>" }) -join "`n"
    $gen = @($general.guides | Where-Object { $_.role -eq $r })
    $body = @"
<div class="wrap"><div class="head"><div class="crumbs"><a href="../index.html">$($t.home)</a> / $($t[$r])</div>
<h1>$h1</h1><p class="lead">$lead</p></div>
<div class="search"><label for="q">$($t.q)</label><input id="q" type="search" placeholder="$($t.qp)" autocomplete="off"></div>
<ul class="cards" id="cards">
$cards
</ul>
<p class="none" id="none">$($t.none)</p>
<h2 class="sub">$($t.gen)</h2>
$(Guide-List $gen 'bendri/')
<section class="daei"><h2>$($t.dH)</h2><p>$($t.dP)</p>
$(& $dCards '../daei/' "../$img")
<a class="btn" href="../daei/index.html">$($t.dAll)</a></section>
</div>
<script>
var q=document.getElementById('q'),li=[].slice.call(document.querySelectorAll('#cards li')),no=document.getElementById('none');
q.addEventListener('input',function(){var w=q.value.toLowerCase().trim().split(/\s+/),k=0;li.forEach(function(e){var ok=w.every(function(x){return e.dataset.q.indexOf(x)>-1});e.hidden=!ok;if(ok)k++});no.style.display=k?'none':'block'});
</script>
"@
    Write-Page "$dirR/index.html" $h1 $lead $body $lang $r

    $crumb0 = "<a href=`"../../index.html`">$($t.home)</a> / <a href=`"../index.html`">$($t[$r])</a>"
    foreach ($g in $gen) { Write-Guide $general $g "$dirR/bendri" $lang $gen "$crumb0 / $($t.genC)" $t.allg }
    $body = "<div class=`"wrap`"><div class=`"head`"><div class=`"crumbs`">$crumb0 / $($t.genC)</div><h1>$($t.genC)</h1></div><div style=`"padding-top:28px`">$(Guide-List $gen)</div></div>"
    Write-Page "$dirR/bendri/index.html" "$($t.genT) – $($t[$r].ToLower())" $t.genD $body $lang $r

    foreach ($d in $devices) {
      $gs = @($d.guides | Where-Object { $_.role -eq $r })
      $dir = "$dirR/$($d.slug)"
      foreach ($g in $gs) { Write-Guide $d $g $dir $lang $gs "$crumb0 / <a href=`"index.html`">$(Esc $d.name)</a>" $t.all }
      $specs = if ($r -eq 'm') { "<h2 class=`"sub`">$($t.specs)</h2><div class=`"tbl`"><table><tbody>" + (($d.specs | ForEach-Object { "<tr><td>$(Inline $_[0])</td><td>$(Inline $_[1])</td></tr>" }) -join '') + '</tbody></table></div>' }
      $docs = ($d.docs | ForEach-Object { "<li><a href=`"$(Esc $_[1])`">$(Esc $_[0])</a></li>" }) -join ''
      $shop = if ($d.shop) { "<li><a href=`"https://ikrautas.lt/produktas/$($d.shop)/`">$($t.shop)</a></li>" }
      $dg = if (@($daei.guides | Where-Object { $_.file -eq $d.slug }).Count) { "<h2 class=`"sub`">$($t.dH)</h2><ul class=`"guides`"><li><a class=`"hl`" href=`"../../daei/$($d.slug).html`"><h3>$($t.dDev)</h3><span>$(Inline (@($daei.guides | Where-Object { $_.file -eq $d.slug })[0].desc))</span></a></li></ul>" }
      $body = @"
<div class="wrap"><div class="head"><div class="crumbs">$crumb0 / $(Esc $d.name)</div></div>
<div class="device"><div class="device-img"><img src="../../$($img)assets/img/$($d.img)" alt="$(Esc $d.name)"></div>
<div><h1>$(Esc $d.name)</h1><p class="lead">$(Inline $d.intro)</p>
<div class="tabs"><a href="../../montuotojui/$($d.slug)/index.html"$(if ($r -eq 'm') { ' aria-current="page"' })>$($t.m)</a><a href="../../naudotojui/$($d.slug)/index.html"$(if ($r -eq 'n') { ' aria-current="page"' })>$($t.n)</a></div>
$(Guide-List $gs)
$dg
$specs
<h2 class="sub">$($t.docsH)</h2><ul class="links">$docs$shop</ul>
</div></div></div>
"@
      Write-Page "$dir/index.html" "$($d.name) – $($t.gd) $($t[$r].ToLower())" "$($d.name): $(($gs | ForEach-Object { $_.title.ToLower() }) -join ', ')." $body $lang $r
    }
  }

  # DAEI skiltis
  $crumb0 = "<a href=`"../index.html`">$($t.home)</a> / "
  $gg = @($daei.guides | Where-Object { $_.role -eq 'g' }); $dd = @($daei.guides | Where-Object { $_.role -eq 'd' })
  foreach ($g in $gg) { Write-Guide $daei $g 'daei' $lang $gg "$crumb0<a href=`"index.html`">$($t.dC)</a>" $t.dAll }
  foreach ($g in $dd) {
    $d = @($devices | Where-Object { $_.slug -eq $g.file })[0]
    if (-not $d) { throw "DAEI gidas be stotelės: $($g.file)" }
    Write-Guide @{ name = $d.name; brand = $d.brand; docs = $d.docs } $g 'daei' $lang @($g) "$crumb0<a href=`"index.html`">$($t.dC)</a> / $(Esc $d.name)" $t.dAll
  }
  $body = "<div class=`"wrap`"><div class=`"head`"><div class=`"crumbs`">$crumb0$($t.dC)</div><h1>$($t.dH)</h1><p class=`"lead`">$(Inline $daei.intro)</p></div><div style=`"padding-top:32px`">$(& $dCards '' "../$img")</div><p class=`"note`" style=`"margin-top:24px`">$(Inline $daei.kitos)</p><h2 class=`"sub`">$($daei.bendraH)</h2>$(Guide-List $gg)</div>"
  Write-Page 'daei/index.html' $t.dH $daei.intro $body $lang 'd'

  # Pradinis puslapis
  $quick = ($devices | ForEach-Object { "<li><img src=`"$($img)assets/img/$($_.img)`" alt=`"`" loading=`"lazy`"><b>$(Esc $_.name)</b><a href=`"montuotojui/$($_.slug)/index.html`">$($t.m)</a><a href=`"naudotojui/$($_.slug)/index.html`">$($t.n)</a></li>" }) -join "`n"
  $body = @"
<div class="hero"><div class="wrap"><h1>$($t.hH)</h1><p>$($t.hP)</p></div></div>
<div class="wrap"><div class="roles">
<a class="role role-m" href="montuotojui/index.html">$svgM<h2>$($t.iam)</h2><p>$($t.imP)</p><span class="btn">$($t.pick)</span></a>
<a class="role role-n" href="naudotojui/index.html">$svgN<h2>$($t.ian)</h2><p>$($t.inP)</p><span class="btn btn-w">$($t.pick)</span></a>
</div>
<section class="daei"><h2>$($t.dH)</h2><p>$($t.dP)</p>
$(& $dCards 'daei/' $img)
<a class="btn" href="daei/index.html">$($t.dAll)</a></section>
</div>
<section class="block"><div class="wrap"><h2>$($t.every)</h2><ul class="quick">
$quick
</ul></div></section>
"@
  Write-Page 'index.html' $t.hT $t.hD $body $lang
}

Write-Page '404.html' 'Puslapis nerastas' 'Puslapis nerastas.' '<div class="wrap"><div class="head"><h1>Tokio puslapio nėra</h1><p class="lead">Gidas galėjo būti perkeltas. Pasirink savo stotelę iš naujo.</p><p style="margin-top:28px"><a class="btn" href="/Ikrautas/montuotojui/index.html">Esu montuotojas</a> <a class="btn btn-l" href="/Ikrautas/naudotojui/index.html">Esu naudotojas</a></p><p class="lead" lang="ru">Такой страницы нет. <a href="/Ikrautas/ru/index.html">Открыть руководства на русском</a></p><p class="lead" lang="en">This page does not exist. <a href="/Ikrautas/en/index.html">Open the guides in English</a></p></div></div>' 'lt'

# Senų adresų nukreipimai
foreach ($l in [IO.File]::ReadAllLines((Join-Path $src 'nukreipimai.txt'), $utf8)) {
  if ($l -notmatch '^(\S+) > (\S+)$') { continue }
  $from = $Matches[1]; $dest = $Matches[2]; $to = ('../' * ($from.Split('/').Count - 1)) + $dest
  $w = if ($from -like 'ru/*') { @('ru', 'Руководство перемещено', 'открыть') } else { @('lt', 'Gidas perkeltas', 'atidaryti') }
  $f = Join-Path $out $from
  [void](New-Item -ItemType Directory -Force (Split-Path $f -Parent))
  [IO.File]::WriteAllText($f, "<!DOCTYPE html><html lang=`"$($w[0])`"><meta charset=`"utf-8`"><title>$($w[1])</title><link rel=`"canonical`" href=`"$base$dest`"><meta http-equiv=`"refresh`" content=`"0;url=$to`"><p>$($w[1]): <a href=`"$to`">$($w[2])</a></p></html>`n", $utf8)
}

$sm = '<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">' + (($urls | ForEach-Object { "<url><loc>$_</loc></url>" }) -join "`n") + '</urlset>'
[IO.File]::WriteAllText((Join-Path $out 'sitemap.xml'), $sm, $utf8)
[IO.File]::WriteAllText((Join-Path $out '.nojekyll'), '', $utf8)
"Sukurta puslapių: $script:n"
