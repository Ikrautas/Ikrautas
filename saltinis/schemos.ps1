# Schemų braižymas (SVG). Šaltinyje: {{tipas | parametrai}} Paaiškinimas po schema
$wireCol = @{ L1 = '#8a5a2b'; L2 = '#1d1d1f'; L3 = '#8b95a0'; N = '#1f6fe5'; CP = '#ffffff'; PE = 'pe' }

function S-Text($x, $y, [string]$t, [string]$cls = '', [string]$anchor = 'start') { "<text x=`"$x`" y=`"$y`" text-anchor=`"$anchor`" class=`"$cls`">$(Esc $t)</text>" }
# tekstas per kelias eilutes
function S-Wrap($x, $y, [string]$t, [int]$max, [string]$cls = '', [string]$anchor = 'start') {
  $rows = @(); $cur = ''
  foreach ($w in $t.Split(' ')) { if ($cur -and ($cur.Length + $w.Length + 1) -gt $max) { $rows += $cur; $cur = $w } else { $cur = "$cur $w".Trim() } }
  $rows += $cur
  $i = 0; ($rows | ForEach-Object { S-Text $x ($y + 18 * $i) $_ $cls $anchor; $i++ }) -join ''
}
function S-Wire([string]$name, [string]$path, [int]$w = 6) {
  $c = $wireCol[$name]
  if ($c -eq 'pe') { "<path d=`"$path`" class=`"w`" stroke=`"#1fae54`" stroke-width=`"$w`"/><path d=`"$path`" class=`"w`" stroke=`"#f5d90f`" stroke-width=`"$w`" stroke-dasharray=`"8 8`"/>" }
  elseif ($name -eq 'CP') { "<path d=`"$path`" class=`"w`" stroke=`"#56708a`" stroke-width=`"$w`"/><path d=`"$path`" class=`"w`" stroke=`"#fff`" stroke-width=`"$($w-2)`"/>" }
  else { if (-not $c) { $c = '#56708a' }; "<path d=`"$path`" class=`"w`" stroke=`"$c`" stroke-width=`"$w`"/>" }
}
function S-Charger($x, $y, $w = 62, $h = 84) { "<rect x=`"$x`" y=`"$y`" width=`"$w`" height=`"$h`" rx=`"12`" class=`"dev`"/><circle cx=`"$($x+$w/2)`" cy=`"$($y+$h/2+8)`" r=`"15`" class=`"soc`"/><rect x=`"$($x+$w/2-12)`" y=`"$($y+12)`" width=`"24`" height=`"5`" rx=`"2`" fill=`"#34d4d9`"/>" }

function Convert-Schema([string]$type, [string[]]$p, [string]$lang) {
  $ru = $lang -eq 'ru'
  $h = 300; $s = ''
  switch ($type) {
    # gnybtai: PE N L1 L2 L3 | 12 mm | 5 Nm
    'term' {
      $names = $p[0].Split(' '); $n = $names.Count; $h = 270
      $st = [int]((340) / $n); if ($st -gt 68) { $st = 68 }; $x0 = [int]((380 - $st * $n) / 2)
      $s += "<rect x=`"$($x0-8)`" y=`"58`" width=`"$($st*$n+16)`" height=`"76`" rx=`"8`" class=`"dev`"/>"
      for ($i = 0; $i -lt $n; $i++) {
        $cx = $x0 + $st * $i + [int]($st / 2); $nm = $names[$i]
        $s += "<rect x=`"$($cx-[int]($st/2)+4)`" y=`"66`" width=`"$($st-8)`" height=`"60`" rx=`"5`" class=`"tb`"/><circle cx=`"$cx`" cy=`"86`" r=`"10`" class=`"scr`"/>"
        if ($nm -ne '-') { $s += "<path d=`"M$cx 150V112`" stroke=`"#c77b3b`" stroke-width=`"6`"/>" + (S-Wire $nm "M$cx 215V150" 13) + (S-Text $cx 46 $nm 't b' 'middle') }
      }
      $lx = $x0 + [int]($st / 2) + 14
      if ($p[1]) { $s += "<path d=`"M$($lx) 134V150M$($lx-5) 134H$($lx+5)M$($lx-5) 150H$($lx+5)`" class=`"dim`"/>" }
      $txt = @(); if ($p[1]) { $txt += $(if ($ru) { "Снять изоляцию: $($p[1])" } else { "Nuimti izoliacijos: $($p[1])" }) }; if ($p[2]) { $txt += $p[2] }
      $s += S-Wrap 190 242 ($txt -join '. ') 46 't' 'middle'
    }
    # aukštis: 1,2–1,6 m | 200 mm | b (iki apačios) arba c
    'height' {
      $h = 300
      $s += '<rect x="0" y="0" width="380" height="262" fill="#eef3f8"/><rect x="0" y="262" width="380" height="38" fill="#cfd9e3"/>'
      $s += (S-Charger 178 70 76 104)
      $yy = if ($p[2] -eq 'b') { 174 } else { 126 }
      if ($p[2] -ne 'b') { $s += '<rect x="96" y="96" width="60" height="60" fill="#34d4d9" opacity=".35"/>' }
      $s += "<path d=`"M126 262V$yy`M118 $yy`H134M118 262H134`" class=`"dim`"/><path d=`"M134 $yy`H178`" class=`"dim`" stroke-dasharray=`"4 4`"/>"
      $s += S-Wrap 112 212 $p[0] 13 't b' 'end'
      if ($p[1]) { $s += '<path d="M254 100H330M254 92V108M330 92V108M330 40V200" class="dim"/>' + (S-Text 292 86 $p[1] 't b' 'middle') }
      $s += '<path d="M216 174V262" class="w" stroke="#1d1d1f" stroke-width="7"/>'
    }
    # skydelis: 3|1 | relė | automatas | kabelis | stotelė ('-' – relės nėra)
    'panel' {
      $wires = if ($p[0] -eq '1') { 'L1', 'N', 'PE' } else { 'L1', 'L2', 'L3', 'N', 'PE' }
      $st = 30; $x0 = 34; $k = $wires.Count; $rcd = $p[1] -ne '-'; $h = if ($rcd) { 420 } else { 320 }
      $yr = 60; $ym = if ($rcd) { 160 } else { 60 }; $yc = $ym + 160
      $i = 0
      foreach ($wn in $wires) { $x = $x0 + $st * $i; $s += (S-Wire $wn "M$x 30V$yc") + (S-Text $x 20 $wn 't s b' 'middle'); $i++ }
      if ($rcd) { $s += "<rect x=`"$($x0-16)`" y=`"$yr`" width=`"$($st*($k-1)+2)`" height=`"66`" rx=`"6`" class=`"mod`"/><rect x=`"$($x0-4)`" y=`"$($yr+22)`" width=`"22`" height=`"22`" rx=`"3`" fill=`"#34d4d9`"/>" + $(if ($k -gt 3) { S-Text ($x0 + 30) ($yr + 40) 'RCD' 't s' }) + (S-Text 186 ($yr + 20) $(if ($ru) { 'УЗО' } else { 'Nuotėkio relė' }) 't c') + (S-Wrap 186 ($yr + 40) $p[1] 24 't b') }
      $mw = $st * ($k - 2) - 0
      $s += "<rect x=`"$($x0-16)`" y=`"$ym`" width=`"$($mw+2)`" height=`"66`" rx=`"6`" class=`"mod`"/><rect x=`"$($x0-4)`" y=`"$($ym+20)`" width=`"$([Math]::Max(22,$mw-24))`" height=`"16`" rx=`"3`" fill=`"#001f49`"/>" + (S-Text 186 ($ym + 20) $(if ($ru) { 'Автомат' } else { 'Automatinis jungiklis' }) 't c') + (S-Wrap 186 ($ym + 40) $p[2] 24 't b')
      $s += "<rect x=`"$($x0-20)`" y=`"$($ym+92)`" width=`"$($st*($k-1)+40)`" height=`"36`" rx=`"10`" fill=`"#24242f`"/>" + (S-Text 186 ($ym + 106) $(if ($ru) { 'Кабель' } else { 'Kabelis' }) 't c') + (S-Wrap 186 ($ym + 126) $p[3] 24 't b')
      $s += "<rect x=`"$($x0-20)`" y=`"$yc`" width=`"$($st*($k-1)+40)`" height=`"76`" rx=`"12`" class=`"dev`"/><circle cx=`"$($x0+$st*($k-1)/2)`" cy=`"$($yc+42)`" r=`"17`" class=`"soc`"/>" + (S-Text 186 ($yc + 26) $(if ($ru) { 'Станция' } else { 'Stotelė' }) 't c') + (S-Wrap 186 ($yc + 46) $p[4] 24 't b')
      $h = $yc + 90
    }
    # galios valdymas: ct|meter | įrenginys | stotelė | A=A;B=B | kabelis
    'dlm' {
      $h = 400
      $s += (S-Text 90 20 $(if ($ru) { 'Из сети' } else { 'Iš tinklo' }) 't s' 'middle')
      foreach ($q in @(@('L1', 60), @('L2', 80), @('L3', 100), @('N', 120))) { $s += S-Wire $q[0] "M$($q[1]) 28V330" 5 }
      $s += '<rect x="44" y="50" width="70" height="46" rx="6" class="mod"/><rect x="54" y="64" width="50" height="14" rx="3" fill="#001f49"/>' + (S-Wrap 190 66 $(if ($ru) { 'Вводной автомат' } else { 'Įvadinis automatas' }) 22 't')
      if ($p[0] -eq 'ct') {
        foreach ($x in 60, 80, 100) { $s += "<ellipse cx=`"$x`" cy=`"140`" rx=`"9`" ry=`"14`" fill=`"none`" stroke=`"#f07b1a`" stroke-width=`"5`"/><path d=`"M$x 160v14m-4 -6l4 6l4 -6`" stroke=`"#f07b1a`" stroke-width=`"2.5`" fill=`"none`"/>" }
        $s += '<path d="M110 140H190" class="sig"/>'
      }
      else { $s += '<path d="M130 140H190" class="sig"/><rect x="44" y="118" width="92" height="46" rx="6" class="mod"/><rect x="56" y="128" width="46" height="18" rx="2" fill="#bfe9c8"/>' }
      $s += '<rect x="190" y="108" width="176" height="60" rx="8" class="dev"/>' + (S-Wrap 278 134 $p[1] 20 't b' 'middle')
      $s += '<path d="M300 168V262" class="sig"/>' + (S-Wrap 290 196 $p[4] 21 't s' 'end')
      $s += '<path d="M126 245H262" class="w" stroke="#56708a" stroke-width="5"/>' + (S-Text 152 236 '' 't s')
      $s += '<path d="M60 330v14m-5 -6l5 6l5 -6" stroke="#56708a" stroke-width="2.5" fill="none"/>' + (S-Text 90 366 $(if ($ru) { 'Нагрузки дома' } else { 'Namo prietaisai' }) 't s' 'middle')
      $s += '<path d="M262 245V262" class="w" stroke="#56708a" stroke-width="5"/>' + (S-Charger 242 262 78 88) + (S-Wrap 281 370 $p[2] 24 't b' 'middle')
      if ($p[3]) { $y = 222; }
    }
    # nuosekli linija: valdiklis | S1;S2;S3 | ryšys | pabaiga
    'bus' {
      $h = 250; $st = $p[1].Split(';')
      $s += '<rect x="8" y="50" width="78" height="70" rx="8" class="mod"/>' + (S-Wrap 47 82 $p[0] 9 't b' 'middle')
      $x = 112; $prev = 86
      foreach ($c in $st) { $s += "<path d=`"M$prev 100C$($prev+10) 160 $($x+20) 160 $($x+20) 128`" class=`"sig`"/>" + (S-Charger $x 44 60 84) + (S-Text ($x + 30) 34 $c 't b' 'middle'); $prev = $x + 40; $x += 88; $s += '' }
      $lx = $x - 88 + 48
      $s += "<path d=`"M$lx 128V176`" class=`"sig`"/><rect x=`"$($lx-22)`" y=`"176`" width=`"44`" height=`"16`" class=`"mod`"/>" + (S-Text 372 212 $p[3] 't b' 'end') + (S-Wrap 100 190 $p[2] 26 't' 'middle')
    }
    # DIP jungikliai: ON ON OFF ON | antraštė
    'dip' {
      $h = 170; $v = $p[0].Split(' '); $x = 100
      $s += '<rect x="78" y="44" width="224" height="96" rx="8" fill="#b3261e"/>' + (S-Text 190 28 $p[1] 't b' 'middle')
      $i = 1
      foreach ($k in $v) { $on = $k -eq 'ON'; $s += "<rect x=`"$x`" y=`"58`" width=`"30`" height=`"54`" rx=`"4`" fill=`"#5c0f0a`"/><rect x=`"$($x+3)`" y=`"$(if ($on) { 61 } else { 85 })`" width=`"24`" height=`"24`" rx=`"3`" fill=`"#fff`"/>" + "<text x=`"$($x+15)`" y=`"132`" text-anchor=`"middle`" class=`"t s`" style=`"fill:#fff`">$i $k</text>"; $x += 50; $i++ }
    }
    # Wallbox srovės jungiklis: 1=6 A;2=10 A... | pastaba
    'dial' {
      $h = 300; $s += '<circle cx="190" cy="150" r="66" class="mod"/><circle cx="190" cy="150" r="30" fill="#001f49"/><path d="M190 150L190 96" stroke="#34d4d9" stroke-width="7" stroke-linecap="round"/>'
      $pts = @(@(190, 74), @(236, 88), @(264, 126), @(264, 178), @(236, 216), @(190, 232), @(144, 216), @(116, 178), @(116, 126), @(144, 88))
      $am = @('–', '6 A', '10 A', '13 A', '16 A', '20 A', '25 A', '32 A', '–', '–'); if ($ru) { $am = $am | ForEach-Object { $_ -replace 'A', 'А' } }
      $out = @(@(190, 46), @(262, 66), @(312, 122), @(312, 188), @(262, 248), @(190, 272), @(118, 248), @(68, 188), @(68, 122), @(118, 66))
      for ($i = 0; $i -lt 10; $i++) { $s += (S-Text $pts[$i][0] ($pts[$i][1] + 5 + $(if ($i -eq 0) { 24 } elseif ($i -eq 5) { -24 } else { 0 }) * 0) "$i" 't s' 'middle') + (S-Text $out[$i][0] ($out[$i][1] + 5) $am[$i] 't b' 'middle') }
      $s = $s.Replace('<path d="M190 150L190 96"', '<path d="M190 150L238 166"')
    }
    # transformatoriaus kryptis: iš kur | į kur
    'ct' {
      $h = 190; $y = 50
      foreach ($q in 'L1', 'L2', 'L3') { $s += (S-Wire $q "M20 $y`H360" 9) + (S-Text 8 ($y - 10) $q 't b') + "<rect x=`"160`" y=`"$($y-15)`" width=`"60`" height=`"30`" rx=`"6`" fill=`"#24242f`"/><path d=`"M172 $y`H206m-8 -6l8 6l-8 6`" stroke=`"#fff`" stroke-width=`"3`" fill=`"none`"/>"; $y += 44 }
      $s += (S-Text 20 178 "← $($p[0])" 't') + (S-Text 360 178 "$($p[1]) →" 't' 'end')
    }
    # programėlės lango schema: Antraštė | Laukas = reikšmė | (on) Jungiklis | [Mygtukas]
    'phone' {
      $rows = $p[1..($p.Count - 1)]; $y = 74
      $s += S-Text 190 48 $p[0] 't b' 'middle'
      foreach ($r in $rows) {
        if ($r -match '^\[(.+)\]$') { $s += "<rect x=`"96`" y=`"$y`" width=`"188`" height=`"36`" rx=`"18`" fill=`"#34d4d9`"/>" + (S-Text 190 ($y + 24) $Matches[1] 't b' 'middle'); $y += 48 }
        elseif ($r -match '^\((on|off)\) (.+)$') { $o = $Matches[1] -eq 'on'; $s += (S-Text 84 ($y + 20) $Matches[2] 't') + "<rect x=`"254`" y=`"$($y+4)`" width=`"42`" height=`"22`" rx=`"11`" fill=`"$(if ($o) { '#1fae54' } else { '#9aa9b8' })`"/><circle cx=`"$(if ($o) { 285 } else { 265 })`" cy=`"$($y+15)`" r=`"9`" fill=`"#fff`"/>"; $y += 40 }
        else { $a, $b = $r.Split('=', 2); $s += (S-Text 84 ($y + 12) $a.Trim() 't s c') + "<rect x=`"80`" y=`"$($y+18)`" width=`"220`" height=`"32`" rx=`"6`" class=`"fld`"/>" + (S-Text 90 ($y + 39) $b.Trim() 't s'); $y += 60 }
      }
      $h = $y + 22; $s = "<rect x=`"64`" y=`"8`" width=`"252`" height=`"$($h-16)`" rx=`"26`" class=`"dev`"/><rect x=`"166`" y=`"17`" width=`"48`" height=`"5`" rx=`"2`" fill=`"#cfd9e3`"/>" + $s
    }
    default { throw "Nežinoma schema: $type" }
  }
  $s2 = $s.Replace(' class=""', '')
  "<svg viewBox=`"0 0 380 $h`" xmlns=`"http://www.w3.org/2000/svg`" role=`"img`" aria-label=`"@@ALT@@`">$s2</svg>"
}
