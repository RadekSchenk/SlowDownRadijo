# Jednotný design systém: stav a plán (21. 12. 2026)

Větev `claude/design-system-1.7` = main 1.7 + sloučená větev `design-system`.
Starší podrobnosti: `docs/design-audit.md`, `docs/design-system-report.md`,
`docs/otazky-pro-radka.md`.

## Co už stojí

- **Jeden zdroj:** `design/tokens.json` → `tools/design/generate_tokens.py` →
  `DesignTokens.swift` (iOS a Mac) a `DesignTokens.kt` (Android), stejně jako L10n → strings.xml.
- `Theme.swift` a `Theme.kt` čtou barvy, rozestupy, radiusy a textové styly z tokenů.
- **Figma** má stejné proměnné (38 primitiv, 41 barev, 26 rozměrů), 16 textových stylů
  a 16 komponent. Názvy a tmavé hodnoty porovnané 21. 12., sedí.
- CI hlídá, že vygenerované soubory jsou aktuální a obrazovky nepíšou barvu, která má token.

## Audit po sloučení s 1.7

Počty jsou z automatického hledání ve zdrojovém kódu mimo Theme a tokeny, tedy přibližné.

| Natvrdo zadané | iOS + Mac | Android | Poznámka |
|---|---|---|---|
| Barvy | 80 | 62 | velká část jsou ilustrace (mraky, zima, logo, budík) a Síň slávy |
| Písmo mimo pojmenovaný styl | 347 | 242 | z toho 142 a 83 má přesně velikost a řez existujícího stylu |
| Odsazení (padding) | 391 | 244 | nejčastěji 20, 16, 12, 14, 8 |
| Mezery (spacing) | 427 | 260 | nejčastěji 0, 12, 8, 10, 4, 6 |
| Radius | 55 | 56 | část jsou grafy a čárky (1–4) |
| Animace | 34 | 41 | Android nemá tokeny pohybu zapojené |

**Nové od 1.7:** Síň slávy vznikla mimo tokeny. Test tokenů kvůli ní a jednomu místu
v `NowPlayingCover.swift` hlásí 18 chyb (10 iOS, 8 Android). Opravuje je krok 1.

Písmo, které se používá často a styl nemá (iOS / Android): 13 ExtraBold (28 / 14, bez
prostrkání stylu Overline), 14 ExtraBold (22 / 13), 13 Bold (14 / 13), 16 SemiBold (12 / 13),
16 ExtraBold (12 / 11), 11 ExtraBold (11 / 8), 15 SemiBold (10 / 8), 12 ExtraBold (8 / 9).

## Kde se platformy liší

| Prvek | iOS | Android | Mac | Návrh |
|---|---|---|---|---|
| Toast | rámeček a stín, vyjede z rozmazání za 350 ms | bez rámečku a stínu, výchozí animace | jako iOS | Android dostane rámeček, stín a stejnou délku animace |
| Stín červeného kruhu (přehrát, nahrát) | černá 20 %, y 6 | jen u nahrávání, elevation 6 | jako iOS | jeden token `shadow/button` |
| Záložky dole, okraj | 40 | 24 | nemá, má postranní panel | nechat podle platformy, zapsat jako token pro každou |
| Tlačítka | pevná výška 48 | nejméně 48, roste s textem | jako iOS | iOS také „nejméně 48“ |
| ON AIR | volitelná výplň | bez výplně | jako iOS | jedna komponenta se dvěma variantami |
| Nadpis stránky | 24 | 24 | v kódu 34 (× 1,15 = 39), Figma 32 | jeden token, hodnotu potvrdíš |
| Widget | Manrope | systémové písmo | nemá | nechat, omezení Glance |
| Ikony | SF Symbols | Material | SF Symbols | sdílí se význam, ne kresba |

## Struktura

1. **Tokeny:** primitiva → sémantické (co hodnota znamená) → výjimky pro platformu (`ios`, `android`, `mac`).
2. **Komponenty se stejným jménem** na obou platformách, iOS v `DesignSystem/Components/`,
   Android v `ui/components/`: tlačítka, ikonové tlačítko, řádek seznamu, toast, ON AIR,
   přehrát, chip (den, filtr), segmenty, karta, pole formuláře, hlavička stránky.
   Mac používá iOS komponenty a přidává jen postranní panel, lištu přehrávače a nadpis stránky.
3. **Obrazovky** skládají komponenty a tokeny. Ilustrace zůstávají s vlastními barvami
   na jednom místě v každé appce.

## Kroky (každý iOS + Android ve stejném commitu)

| # | Krok | Změna vzhledu |
|---|---|---|
| 1 | Síň slávy a `NowPlayingCover` na tokeny, nové barvy `hof/*`; test zase zelený | žádná |
| 2 | Písmo, které přesně odpovídá stylu, na styl; doplnit chybějící styly z auditu | žádná |
| 3 | Rozestupy a radiusy, které přesně odpovídají tokenu | žádná |
| 4 | Pohyb: Android na `DesignTokens.Motion` | nepatrná, jen časování |
| 5 | Sjednotit komponenty podle tabulky rozdílů | **ano**, screenshoty před a po |
| 6 | Zbylé mezivelikosti (18, 20, 26 px písma, mezery 3, 9, 13…) přitáhnout ke škále | **ano**, po obrazovkách, se screenshoty |
| 7 | Figma: komponenty Síně slávy a zbylé obrazovky; screenshoty 1.4 do Archivu | jen Figma |
| 8 | Rozšířit test, aby hlídal i písmo a radius | žádná |

Po každém kroku: testy tokenů, build iOS a Mac, Android unit, screenshot a accessibility testy.
Řádek v tabulce shody v `docs/android.md` se upraví v krocích, které mění vzhled nebo tokeny.

## Stav

Všechny kroky 1–8 jsou hotové (21. 12. 2026). V kroku 6 zůstaly schválně mimo škálu velká
počítadla poslechu (20–64 pt, každé má vlastní výšku řádku), medaile Síně slávy, video do
story, kresby a grafy, a velké mezery stránek (28 a víc). Krok 7 je popsaný
v `docs/design-system-report.md`, část „Figma“. Krok 8: `tools/design/test_generate_tokens.py`
hlídá na obrazovkách iOS, Macu a Androidu i písmo a radius; výjimky mají v testu důvod.
Test nehlídá výšku řádku, prokládání, rozestupy a widgety na ploše.

## Rozhodnutí

1. **Světlý režim:** doporučuju nezapínat. Tokeny zůstanou připravené.
2. **Radius tlačítek:** doporučuju 10, tak jak jsou appky dnes.
3. **Nadpis stránky na Macu:** doporučuju nechat vzhled z kódu a upravit Figmu.
4. **Kontrast `liveRed` u drobného textu** (4,1 : 1, doporučené minimum je 4,5 : 1): doporučuju
   přidat světlejší `text/live` jen pro malý text. Tlačítka zůstanou stejná.
