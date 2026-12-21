# Design audit — Slow Down Rádijo (iOS, Android, Mac)

Fáze 0 design systému, 10. 12. 2026. Nic se v tomto kroku neměnilo, jen se
zapisovalo. Před auditem byla ve Figmě uložena verze **„Před úklidem a design
systémem“**.

## 1. Co existuje

| | iOS + Mac | Android |
|---|---|---|
| Jazyk / UI | Swift, SwiftUI (Mac = Mac Catalyst, stejný target) | Kotlin, Jetpack Compose, Material 3 |
| Tokeny | `SlowDownRadijo/DesignSystem/Theme.swift`, `Motion.swift` | `android/…/ui/theme/Theme.kt` (ručně kopíruje Theme.swift) |
| Sdílené komponenty | `Views/Shared/*` (ActionButtons, ListRow, Toast, AccentCircle…) | `ui/components/*` (Controls, Icons, Toast, Motion) |
| Font | Manrope 6 řezů (`Resources/Fonts`), na Macu ×1,15 | stejné TTF zkopírované buildem (`buildSrc/SharedResources.kt`) |
| Obrázky, ikony záložek | `Assets.xcassets` | čte se z iOS při buildu |
| Režim | **jen tmavý** (Info.plist + `.preferredColorScheme(.dark)`) | **jen tmavý** (`darkColorScheme`) |

Sdílené už dnes: texty (L10n → strings.xml), obrázky, fonty, program, analytika.
**Tokeny sdílené nejsou** — jsou dvakrát ručně opsané (zatím se shodují hodnota po hodnotě).

## 2. Figma

| Stránka | Obsah | Stav |
|---|---|---|
| 📘 Design systém | proměnné (3 kolekce), 11 textových stylů, 2 gradienty, komponenty Tlačítko, Formulář/Pole, Formulář/Volba, Zvonek | základ je dobrý, jen tmavý mód, žádné efekty |
| Rádio, Program, Vzkaz, Menu, Widgety | jen „✅ Produkce 1.4 — zrcadlo main“ (screenshoty z testů) | screenshoty 1.4, app je 1.6 |
| Statistiky, Chat, Profil, Soutěže, Budík, Advent, Tablety | návrhy funkcí + zrcadlo produkce | návrhy, hodně natvrdo zadaných barev |
| Mac app | návrh 3 + komponenty Mac/* a 20 ikon | nejčistší stránka (631 vázaných vs 28 natvrdo) |
| 🗄 Archiv | sekce A–H se staršími iteracemi, `show-card` ×4 (duplicity) | už existuje, je poslední stránkou |

Proměnné: **Primitivy** (20 barev), **Barvy** (28 sémantických, mód „Tmavý“), **Rozměry** (spacing, radius, layout). Code syntax `Theme.xxx` je u proměnných vyplněná.

### Čísla z Figmy (natvrdo vs proměnná)

| Stránka | Výplně natvrdo | Výplně z proměnných | Texty bez stylu | Texty se stylem | Instance |
|---|---|---|---|---|---|
| Statistiky | 820 | 11 | 550 | 10 | 0 |
| Chat | 1 378 | 1 268 | 1 406 | 26 | 319 |
| Profil | 911 | 22 | 548 | 20 | 1 |
| Soutěže | 1 315 | 323 | 830 | 72 | 110 |
| Budík | 733 | 29 | 476 | 8 | 40 |
| Advent | 690 | 20 | 250 | 7 | 22 |
| Tablety | 565 | 29 | 356 | 8 | 40 |
| Mac app | 28 | 631 | 19 | 401 | 150 |

Nepojmenované vrstvy (`Frame 12` apod.) ani skupiny se nenašly — vrstvy jsou pojmenované.
Odpojené instance (bez hlavní komponenty) 0. Komponenty z externí knihovny 0.

Nejčastější natvrdo zadané barvy ve Figmě: `#ffffff`, `#b8afdc` (= text/muted), `#db304e` (= accent/live),
`#8c839c` (pruhy ekvalizéru), `#d91f1f` (ON AIR), `#1a1530` (téměř `#1a1535`), `#080610`, `#6f6694`,
`#ffd0d5`, `#cfc6ff`, `#221a38`, `#3a304b`, `#807894`, `#f2c25b`.

## 3. Tabulka nekonzistencí

| # | Oblast | Figma | iOS / Mac | Android | Návrh sjednocení |
|---|---|---|---|---|---|
| 1 | Tokeny | proměnné ručně | `Theme.swift` ručně | `Theme.kt` ručně (opis) | jeden zdroj `design/tokens.json` → generátor Swift + Kotlin + Figma |
| 2 | Světlý režim | jen mód „Tmavý“ | jen tmavý | jen tmavý | přidat mód „Světlý“ do kolekce, v kódu připravit `light` schéma, nezapojovat (viz otázky) |
| 3 | Radius tlačítka | `radius/button` 16 | tlačítka 10, token 16 použit 2× | tlačítka 10, token 16 použit 2× | token `radius/button` = **10** (realita appky), přidat `radius/sm` 8, `md` 12, `lg` 14, `sheet` 24 |
| 4 | Radius obecně | 20/16/100 | 10×39, 14×21, 12×16, 8×14 natvrdo | 10×25, 12×14, 14×14 | škála 8 / 10 / 12 / 14 / 16 / 20 / 24 / pill |
| 5 | ON AIR červená `#d91f1f` | natvrdo | natvrdo (badge, karta, widget) | natvrdo | token `status/on-air` |
| 6 | Zelená úspěchu `#28c840` | — | natvrdo 3× | natvrdo 2× | token `status/success` |
| 7 | Výběr segmentu `#3a2f5c`, `#29213f` | natvrdo | natvrdo | natvrdo | `bg/selected`, `bg/selected-subtle` |
| 8 | Ekvalizér `#8c839c`, čísla dne `#807894`, osa `#6f6694`, `#5a507c` | natvrdo | natvrdo | natvrdo | primitivy `purple/450`, `purple/550`… + sémantické `chart/*`, `chat/thread` |
| 9 | Glow karty `#ff3b4e`, `#ffd0d5` | natvrdo | 0.35 / 0.4 | **0.38 / 0.42** | token `accent/glow` + jedna opacita |
| 10 | Tab bar padding | — | vodorovně **40** | vodorovně **24** | podle platformy (iOS HIG / M3 navigation bar) — zapsat do komponenty jako odlišnost |
| 11 | Play tlačítko | stín ve Figmě není | stín černá 0.2 r4 y6, iconSwap | bez stínu, bez animace | stín jako efektový token `shadow/button`; Android elevation 2dp |
| 12 | Toast | — | rámeček hairline 0.08 + stín | bez rámečku a stínu | rámeček sjednotit (token), stín podle platformy |
| 13 | ON AIR badge | — | volitelná výplň 0.15 | výplň nikdy | jedna varianta komponenty „s výplní/bez“ |
| 14 | Widget font | — | Manrope | **systémový font** (Glance) | omezení Glance — ponechat, zapsat jako rozdíl |
| 15 | Ikony | Mac/Ikona/* vlastní | SF Symbols (~80 `.system(size:)`) | Material Rounded | sdílet jen *význam* ikony (tabulka mapování v tokens.json), glyf podle platformy |
| 16 | Animace | — | `Motion.swift` tokeny | žádné tokeny, `tween(ms)` | `motion/*` v tokens.json, Kotlin dostane stejné durace a křivky |
| 17 | Nepoužité tokeny | jsou v proměnných | `surfaceElevated`, `textTertiary`, `statusLive`, `accentGradientVertical`, `Spacing.xs` | totéž + `equalizerUnplayed` | ponechat, označit `deprecated` v tokens.json |
| 18 | AccentColor iOS | — | `#ED8235` (starý oranžový) | — | v tokens.json zapsat `#E8652B`; samotný colorset nezměněn (refaktor) |
| 19 | Text styly | 9 + Mac/Display, Mac/Page | 9 stylů + ~280 ad hoc `Manrope.x(size:)` | stejně, ~180 ad hoc | doplnit styly `Caption/12`, `Micro/11`, `Overline/13 caps`, `Numeral/22 Light`, `Display/48` |
| 20 | Velikost na Macu | Mac/Display 44, Mac/Page 32 | ×1,15 všech velikostí | — | `typography.macScale` v tokens.json |
| 21 | Hairline opacity | 8 %, 12 % | 5, 6, 8, 10, 12, 14 % | 8, 10, 12 % | škála 5/8/12 (+14 jen GlowCard) |
| 22 | Obrazovky ve Figmě | screenshoty 1.4 | 1.6 | 1.6 | nové obrazovky z komponent (Fáze 2), staré zrcadla do Archivu |
| 23 | `#1a1530` vs `#1a1535` | obojí | `#1a1535` | `#1a1535` | sjednotit na `#1a1535` |

## 4. Návrh sjednocení (krátce)

1. **`design/tokens.json` je zdroj pravdy.** Dvě vrstvy: `primitive` (paleta, škály) a `semantic`
   (bg/surface/text/accent/status/chart…) s módy `dark` a `light`.
2. **Generátor** `tools/design/generate_tokens.py` z něj píše `DesignTokens.swift` (iOS + Mac)
   a `DesignTokens.kt` (Android) a umí `--check` jako l10n. Test ověří, že tmavé hodnoty
   sedí s dnešním `Theme.swift`/`Theme.kt` — refaktor UI pak nic vizuálně nezmění.
3. **Figma** dostane stejné názvy proměnných, mód „Světlý“, chybějící tokeny a textové styly.
4. **Komponenty** ve Figmě nad proměnnými; rozdíly platforem jako varianty (`platforma=iOS/Android/Mac`)
   jen tam, kde konvence opravdu liší (tab bar, ovládání oken, widget).
5. **Refaktor kódu** (není součástí této noci): nahradit literály tokeny, sjednotit radius tlačítek a body 9–13.
