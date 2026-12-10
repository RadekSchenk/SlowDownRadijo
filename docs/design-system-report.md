# Design systém — report (10. 12. 2026)

Větev `design-system` (nic není pushnuté ani mergnuté). Funkce appek se nezměnily
a UI kód se nerefaktoroval: zastavil jsem se před refaktorem, jak bylo zadané.
Otevřená rozhodnutí jsou v `docs/otazky-pro-radka.md`, audit v `docs/design-audit.md`.

## Co je hotové

| Fáze | Výsledek | Commit |
|---|---|---|
| 0 Audit | `docs/design-audit.md`: 23 nesouladů Figma × iOS × Android a návrh sjednocení | 0240cfe |
| 1 Tokeny | `design/tokens.json` (primitivy + sémantika, tmavý a světlý mód), generátor `tools/design/generate_tokens.py` → `DesignTokens.swift` (iOS + Mac) a `DesignTokens.kt` (Android), testy, kontrola v CI | af8ec70 |
| 1 Figma | Proměnné a styly sladěné s `tokens.json` (Primitivy 38, Barvy 41 s módy Tmavý/Světlý, Rozměry 26, 16 textových stylů, 3 stíny) | 7925fd1 |
| 2 Komponenty | 13 komponent v sekci „Komponenty — přehrávač a navigace“ na stránce Design systém, s variantami stavů (pauza/přehrává/načítá/offline) a ukázkou tmavý × světlý | tento commit |
| 2 Obrazovky | Rádio 1.6 pro iOS a Android poskládané z komponent (stránka Rádio (domů)) | tento commit |
| 3 Code Connect | Nejde: vyžaduje plán Organization/Enterprise. Mapování je níže a v popisech komponent | tento commit |
| 4 Úklid | Zrcadlo 1.4 z Rádia přesunuté do Archivu (sekce I s poznámkou), úvodní text stránky Design systém aktualizovaný. Nic se nesmazalo | tento commit |

Před prací jsem ve Figmě uložil verzi **„Před úklidem a design systémem“**.

## Testy

- `python3 -m unittest tools/design/test_generate_tokens.py`: 13 testů OK
  (tokeny = Theme.swift = Theme.kt pro barvy, spacing, radiusy a text).
- `./gradlew :app:testDebugUnitTest --tests '…DesignTokensTest'`: 5 testů OK.
- `DesignTokens.swift` se typově zkontroloval pro iOS simulátor i Mac Catalyst.
- Celé UI testy iOS (GitHub Actions) jsem nespouštěl. UI kód se ale nezměnil.

## Komponenty ve Figmě → kód

| Figma komponenta | iOS / Mac | Android |
|---|---|---|
| Přehrát | `Views/Home/PlayButton.swift` | `ui/home/PlayerControls.kt` `PlayButton` |
| Ovládání přehrávače | `Views/Home/` (PlayButton + OutputPickerButton) | `ui/home/PlayerControls.kt` |
| Výstup zvuku | `Views/Home/OutputPickerButton.swift` (AirPlay) | `PlayerControls.kt` `OutputPickerButton` (systémový přepínač výstupu) |
| Živě | `Views/Home/OnAirBadge.swift` | `ui/home/HomeScreen.kt` `OnAirBadge` |
| Průběh pořadu | `Views/Home/ShowProgressBar.swift` | `PlayerControls.kt` `ShowProgressBar` |
| Den | Program (výběr dne) | `ui/home/HomeProgramSection.kt` `DayChip` |
| Ikonové tlačítko | `Views/Shared/ActionButtons.swift` `HeaderIconButton` | `ui/components/Controls.kt` `HeaderIconButton` |
| Tlačítko | `ActionButtons.swift` `PrimaryActionButton` | `Controls.kt` `PrimaryActionButton` / `SecondaryActionButton` |
| Řádek seznamu | `Views/Shared/ListRow.swift` | `Controls.kt` `ListRow` |
| Toast | `Views/Shared/Toast.swift` `ToastView` | `ui/components/Toast.kt` `ToastHost` |
| Záložka, Tab bar | systémový `TabView` | `ui/RootScreen.kt` `BottomBar` |
| Značka/Logo | asset `Logo` v `Assets.xcassets` | stejný asset (čte se z iOS) |

## Co zbývá (další krok, až to schválíš)

1. **Refaktor UI kódu na `DesignTokens`** v obou appkách v jedné větvi: nahradit
   natvrdo zadané barvy novými tokeny (seznam v otázkách, bod 6), sjednotit glow
   a stíny, Android motion tokeny. Vzhled se nemá změnit, kromě drobností v otázkách.
2. Světlý mód: tokeny jsou připravené, zapnout až po rozhodnutí.
3. Ostatní obrazovky 1.6 ve Figmě z komponent (Program, Statistiky, Vzkaz, Menu, Profil)
   a pak přesunout jejich zrcadla 1.4 do Archivu.

## Git — stav, na který jsem nesahal

Nic jsem nemergoval ani nemazal. Stash je prázdný.

**Větve nemergnuté do main:** backup/chat-replies-on-main, claude/android-pause-closes-stream,
claude/chat-edit-message (rozpracovaná úprava zpráv 1.7, může mít konflikty s refaktorem),
claude/firebase-analytics, claude/focused-bouman-aac822, claude/google-play-1.3-submitted,
claude/listening-devices, claude/mac-app, claude/play-screenshots-1.4,
claude/release-1.6-assets, claude/slow-down-design-system-a251ba,
claude/winter-splash-every-launch, claude/wip-backup-2026-11-24, design-system, zaloha-main.

**Worktree s necommitnutými změnami** (počet souborů):

| Worktree | Větev | Změny |
|---|---|---|
| hlavní checkout `SlowDownRadijo` | claude/winter-splash-every-launch | 7 |
| SlowDownRadijo-firebase | | 22 |
| SlowDownRadijo-car | | 2 |
| SlowDownRadijo-chat | claude/admin-find-hosts | 2 |
| SlowDownRadijo-contests | claude/google-play-1.3-submitted | 2 |
| SlowDownRadijo-edit | claude/chat-edit-message | 2 |
| SlowDownRadijo-pause | | 2 |
| SlowDownRadijo-tablets | | 2 |
| SlowDownRadijo-winter | | 2 |
| .claude/worktrees/focused-bouman-aac822 | | 2 |
| .claude/worktrees/mac-app | claude/release-1.6-assets | 2 |
| SlowDownRadijo-analytics | | 1 |
| SlowDownRadijo-quality | | 1 |

Prunable worktree: `/private/tmp/…/main15` (detached HEAD).
