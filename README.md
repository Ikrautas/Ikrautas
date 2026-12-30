# Įkrautas – įkrovimo stotelių gidai

Svetainė: https://ikrautas.github.io/Ikrautas/

Lankytojas pasirenka **Esu montuotojas** arba **Esu naudotojas**, tada stotelę, ir mato tik jam skirtus gidus.

## Kas kur yra

| Aplankas | Turinys |
| --- | --- |
| `saltinis/stoteles/` | Kiekvienos stotelės gidai (vienas failas – viena stotelė) |
| `saltinis/bendri.txt` | Gidai, tinkantys visoms stotelėms |
| `saltinis/ru/` | Gidai rusų kalba |
| `saltinis/en/` | Gidai anglų kalba |
| `saltinis/nukreipimai.txt` | Senų adresų nukreipimai |
| `saltinis/build.ps1` | Iš šių failų sukuria HTML puslapius |
| `assets/` | Stilius, šriftai, vaizdai |
| `montuotojui/`, `naudotojui/`, `ru/`, `en/`, `index.html` | **Sugeneruoti puslapiai – ranka netaisyti** |

## Kaip pakeisti gidą

1. Pataisyk failą aplanke `saltinis/`.
2. Windows kompiuteryje paleisk: `powershell -ExecutionPolicy Bypass -File saltinis\build.ps1`
3. Įkelk pakeitimus į GitHub (`main` šaka). Svetainė atsinaujina per kelias minutes.

## Kaip pridėti stotelę

Nukopijuok bet kurį failą iš `saltinis/stoteles/`, pakeisk `slug`, `name`, `img` ir kitus laukus, nuotrauką įdėk į `assets/img/`, tada paleisk `build.ps1`.

## Gido žymėjimas

```
@guide m montavimas = Antraštė :: Trumpas aprašymas     (m – montuotojui, n – naudotojui)
## Skyrius
1. Žingsnis
- Punktas
| Lentelė | Stulpelis |
!! Įspėjimas
?? Pastaba
![Aprašas](abb/k04.png)
((green)) ((red blink))      šviesos indikatorius
```
