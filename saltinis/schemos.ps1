# Saulės elektrinės ir kaupiklio jungimo schemos (SVG) trimis kalbomis: assets\img\schemos\<kalba>-<nr>.svg
$ErrorActionPreference = 'Stop'
$dir = Join-Path (Split-Path $PSScriptRoot -Parent) 'assets\img\schemos'
[void](New-Item -ItemType Directory -Force $dir)
$T = @{
  lt = @{ grid = 'Elektros tinklas'; meter = 'Elektros skaitiklis'; meterS = 'ESO apskaita'; main = 'Įvadinis automatas'; ct1 = '1. Galios valdiklio jutikliai'; ct2 = '2. Inverterio jutikliai'; panel = 'Namo skydelis'; ev = 'Įkrovimo stotelė'; evS = 'atskira linija ir apsaugos'; house = 'Namo prietaisai'; inv = 'Inverteris'; hyb = 'Hibridinis inverteris'; pv = 'Saulės'; pv2 = 'moduliai'; bat = 'Kaupiklis'; only = 'tik namui'; both = 'namui ir auto'; lg = 'Energija iš tinklo'; ls = 'Energija iš saulės ar kaupiklio'; ld = 'Matavimo ir ryšio kabelis'; ok = 'Teisinga vieta'; bad = 'Netinka: A, B, C' }
  ru = @{ grid = 'Электросеть'; meter = 'Электросчётчик'; meterS = 'учёт ESO'; main = 'Вводной автомат'; ct1 = '1. Датчики контроллера'; ct2 = '2. Датчики инвертора'; panel = 'Щит дома'; ev = 'Зарядная станция'; evS = 'своя линия и защита'; house = 'Приборы дома'; inv = 'Инвертор'; hyb = 'Гибридный инвертор'; pv = 'Солнечные'; pv2 = 'модули'; bat = 'Накопитель'; only = 'только дому'; both = 'дому и авто'; lg = 'Энергия из сети'; ls = 'Энергия солнца или накопителя'; ld = 'Кабель измерения и связи'; ok = 'Правильное место'; bad = 'Не подходит: A, B, C' }
  en = @{ grid = 'Power grid'; meter = 'Electricity meter'; meterS = 'utility metering'; main = 'Main breaker'; ct1 = '1. Load controller sensors'; ct2 = '2. Inverter sensors'; panel = 'House panel'; ev = 'EV charger'; evS = 'own circuit and protection'; house = 'House appliances'; inv = 'Inverter'; hyb = 'Hybrid inverter'; pv = 'Solar'; pv2 = 'modules'; bat = 'Battery'; only = 'house only'; both = 'house and car'; lg = 'Energy from the grid'; ls = 'Energy from solar or battery'; ld = 'Measuring and data cable'; ok = 'Correct place'; bad = 'Not suitable: A, B, C' }
}
$navy = '#001f49'; $grey = '#8fa3b7'; $green = '#1f9d57'; $blue = '#1769c2'; $or = '#e07b00'; $pur = '#7b3fb5'; $red = '#d42a2a'

function Add-Svg([string]$s) { [void]$script:b.Append($s + "`n") }
function Add-Text($x, $y, $s, $size = 22, $fill = $navy, $anchor = 'start', $weight = 500) { Add-Svg "<text x=`"$x`" y=`"$y`" font-size=`"$size`" fill=`"$fill`" text-anchor=`"$anchor`" font-weight=`"$weight`">$s</text>" }
function Add-Box($x, $y, $w, $h, $t, $sub = '', $fill = '#ffffff', $stroke = $navy) {
  Add-Svg "<rect x=`"$x`" y=`"$y`" width=`"$w`" height=`"$h`" rx=`"12`" fill=`"$fill`" stroke=`"$stroke`" stroke-width=`"2.5`"/>"
  $cx = $x + $w / 2; $cy = $y + $h / 2
  if ($sub) { Add-Text $cx ($cy - 3) $t 23 $navy 'middle' 700; Add-Text $cx ($cy + 21) $sub 18 '#56708a' 'middle' 400 } else { Add-Text $cx ($cy + 8) $t 23 $navy 'middle' 700 }
}
function Add-Line($x1, $y1, $x2, $y2, $c) { $w = if ($c -eq $grey) { 4 } else { 8 }; Add-Svg "<path d=`"M$x1 ${y1}L$x2 $y2`" stroke=`"$c`" stroke-width=`"$w`" stroke-linecap=`"round`"/>" }
function Add-Arrow($x, $y, $dirn, $c) { $a = @{ r = 0; d = 90; l = 180; u = 270 }[$dirn]; Add-Svg "<path d=`"M-12 -13L14 0L-12 13Z`" transform=`"translate($x $y) rotate($a)`" fill=`"$c`"/>" }
function Add-Fuse($x, $y) { Add-Svg "<rect x=`"$x`" y=`"$($y-11)`" width=`"34`" height=`"22`" rx=`"4`" fill=`"#fff`" stroke=`"$navy`" stroke-width=`"2.5`"/><path d=`"M$($x+9) $($y+4)L$($x+25) $($y-5)`" stroke=`"$navy`" stroke-width=`"2.5`"/>" }
function Add-Ring($x, $y, $c, [switch]$v) { $rx, $ry = if ($v) { 10, 27 } else { 30, 11 }; Add-Svg "<ellipse cx=`"$x`" cy=`"$y`" rx=`"$rx`" ry=`"$ry`" fill=`"none`" stroke=`"$c`" stroke-width=`"7`"/>" }
function Add-Data([string]$d, $c) { Add-Svg "<path d=`"$d`" stroke=`"$c`" stroke-width=`"3.5`" stroke-dasharray=`"9 7`" fill=`"none`"/>" }

function New-Scheme($n, $lang) {
  $t = $T[$lang]; $script:b = New-Object Text.StringBuilder
  $pv = $n -ne 0; $bat = $n -in 2, 3, 4, 5; $up = $n -in 2, 4      # up – stotelė prijungta prieš inverterio jutiklius
  if ($up) { $evY = 382; $r2 = 462; $pT = 500; $hY = 540; $iY = 634 } else { $evY = 392; $r2 = 318; $pT = 350; $hY = 490; $iY = 588 }
  $pB = if ($pv) { $iY + 44 } else { $hY + 44 }
  $sy = $iY + 72
  $end = if ($pv) { $sy + 76 } else { $pB }
  $H = $end + 112
  Add-Svg "<rect width=`"760`" height=`"$H`" fill=`"#ffffff`"/>"
  Add-Svg "<rect x=`"10`" y=`"$pT`" width=`"250`" height=`"$($pB-$pT)`" rx=`"12`" fill=`"#eef4fa`" stroke=`"$navy`" stroke-width=`"2.5`"/>"
  Add-Svg "<text transform=`"translate(48 $(($pT+$pB)/2)) rotate(-90)`" font-size=`"21`" fill=`"$navy`" text-anchor=`"middle`" font-weight=`"700`">$($t.panel)</text>"

  # energijos keliai: spalva pagal schemą
  $cTop = if ($n -in 0, 2) { $blue } else { $grey }
  $cEv = switch ($n) { 0 { $blue } 2 { $blue } 5 { $grey } default { $green } }
  $cSun = if ($n -eq 5) { $grey } else { $green }
  Add-Line 140 66 140 $(if ($up) { $evY } else { $pT }) $cTop
  if ($up) {
    Add-Line 140 $evY 140 $hY $(if ($n -eq 4) { $green } else { $grey })
    Add-Line 140 $hY 140 $iY $cSun
  } elseif ($pv) {
    Add-Line 140 $pT 140 $evY $grey; Add-Line 140 $evY 140 $iY $cSun
  } else { Add-Line 140 $pT 140 $evY $blue; Add-Line 140 $evY 140 $hY $blue }
  Add-Line 140 $evY 430 $evY $cEv
  Add-Line 140 $hY 430 $hY $(if ($n -eq 0) { $blue } else { $cSun })
  if ($pv) { Add-Line 140 $iY 430 $iY $cSun }
  Add-Svg "<circle cx=`"140`" cy=`"$evY`" r=`"8`" fill=`"$navy`"/><circle cx=`"140`" cy=`"$hY`" r=`"8`" fill=`"$navy`"/>"
  if ($cEv -ne $grey) { Add-Arrow 408 $evY 'r' $cEv; Add-Arrow 408 $hY 'r' $(if ($n -eq 0) { $blue } else { $green }) }
  if ($pv -and $n -ne 5) { Add-Arrow 300 $iY 'l' $green }
  if ($n -in 0, 2) { Add-Arrow 140 158 'd' $blue; Add-Arrow 140 $(if ($up) { 325 } else { 328 }) 'd' $blue }
  if ($n -in 1, 3) { Add-Arrow 140 442 'u' $green }
  if ($n -eq 4) { Add-Arrow 140 425 'u' $green; Add-Arrow 140 588 'u' $green }
  Add-Fuse 200 $evY; Add-Fuse 200 $hY; if ($pv) { Add-Fuse 200 $iY }

  Add-Box 10 10 260 56 $t.grid '' '#e8f1fb'
  Add-Box 10 90 260 56 $t.meter $t.meterS
  Add-Box 10 170 260 56 $t.main
  Add-Box 430 ($evY - 42) 320 84 $t.ev $t.evS '#dff8f9'
  Add-Box 430 ($hY - 32) 320 64 $t.house
  if ($pv) {
    foreach ($q in @(505), @(675)) { if ($q[0] -eq 675 -and -not $bat) { continue }; Add-Line $q[0] ($iY + 32) $q[0] $sy $cSun }
    Add-Box 430 ($iY - 32) 320 64 $(if ($bat) { $t.hyb } else { $t.inv }) '' '#eafaf0'
    Add-Box 430 $sy 152 76 $t.pv $t.pv2 '#fff7dc'
    if ($bat) { Add-Box 598 $sy 152 76 $t.bat $(switch ($n) { 3 { $t.both } 5 { '' } default { $t.only } }) '#f3ecfb' }
  }
  Add-Ring 140 262 $(if ($n -eq 5) { $green } else { $or })
  if ($n -eq 5) {
    Add-Text 184 270 $t.ok 22 $green 'start' 700
    $i = 0; foreach ($y in $evY, $hY, $iY) { Add-Ring 340 $y $red -v; Add-Svg "<path d=`"M328 $($y-12)l24 24m0 -24l-24 24`" stroke=`"$red`" stroke-width=`"6`" stroke-linecap=`"round`"/>"; Add-Text 372 ($y - 12) 'ABC'[$i] 24 $red 'start' 700; $i++ }
    Add-Text 20 ($end + 50) $t.bad 22 $red 'start' 700
  } else {
    Add-Text 184 250 $t.ct1 22 $or 'start' 700
    Add-Data "M172 262H640V$($evY-42)" $or; Add-Arrow 640 ($evY - 54) 'd' $or
    if ($bat) {
      Add-Ring 140 $r2 $pur; Add-Text 184 ($r2 - 12) $t.ct2 22 $pur 'start' 700
      Add-Data "M172 ${r2}H350V$($iY-20)H430" $pur
    }
    $y = $end + 36
    if ($n -in 0, 2) { Add-Line 20 $y 62 $y $blue; Add-Text 76 ($y + 7) $t.lg 20 $navy 'start' 400 }
    if ($pv) { $x = if ($n -eq 2) { 390 } else { 20 }; Add-Line $x $y ($x + 42) $y $green; Add-Text ($x + 56) ($y + 7) $t.ls 20 $navy 'start' 400 }
    $y += 40; Add-Data "M20 ${y}H62" $or; if ($bat) { Add-Data "M20 $($y+8)H62" $pur }; Add-Text 76 ($y + 9) $t.ld 20 $navy 'start' 400
  }
  $svg = "<svg xmlns=`"http://www.w3.org/2000/svg`" viewBox=`"0 0 760 $H`" width=`"760`" height=`"$H`" fill=`"none`" font-family=`"Roboto, Arial, sans-serif`">`n$($script:b)</svg>`n"
  [IO.File]::WriteAllText((Join-Path $dir "$lang-$n.svg"), $svg, (New-Object Text.UTF8Encoding $false))
}
foreach ($l in 'lt', 'ru', 'en') { foreach ($n in 0..5) { New-Scheme $n $l } }
"Schemos: $(@(Get-ChildItem $dir -Filter *.svg).Count)"
