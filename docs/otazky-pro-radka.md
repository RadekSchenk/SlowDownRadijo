# Otázky pro Radka (design systém)

Rozhodnutí, která z kódu ani z Figmy nevyplývala. Udělal jsem je sám, ať se
noc nezastaví — u každého je, co jsem zvolil a jak to vrátit.

## Proces

1. **Zadání bylo useknuté.** Text končil u „FÁZE 2 – 2. Aktuální obrazovky všech platforem“.
   Fáze 3 a 4 jsem si domyslel podle úvodu („na konci mít Figma soubor kompletně uklizený“,
   skill /figma-code-connect): **3 = Code Connect**, **4 = úklid Figmy + report**. Pokud
   jsi tam měl něco jiného, napiš.
2. **Uložení verze Figmy.** Nástroj `save_file_version` v tomhle připojení Figmy nebyl
   (plugin Figma potřebuje znovu přihlásit přes /mcp). Verzi „Před úklidem a design
   systémem“ jsem uložil přes desktopovou Figmu (Soubor → Save to Version History) —
   na chvíli jsem k tomu převzal obrazovku. Ověř prosím v historii verzí.
3. **Větev.** Pracuju ve větvi `design-system` (z worktree `slow-down-design-system-a251ba`),
   nic nepushuju.

## Tokeny

4. **Světlý mód.** Appky jsou jen tmavé. Zadání chce světlý a tmavý mód, tak jsem
   světlý *navrhl*: světle levandulové pozadí `#F7F5FC`, bílé plochy, text `#120E25`,
   akce zůstává `#DB304E`, zlatá ztmavená na `#9A6F1F` (kontrast na bílé).
   V kódu je připravený (`DesignTokens.light` / `.Light`), **nic ho nezapíná**.
   Chceš světlý režim v appce vůbec? Pokud ne, mód ve Figmě klidně smažu.
5. **Radius tlačítek: 16 vs 10.** Figma (`radius/button` = 16, komponenta Tlačítko) a kód
   se rozcházely — appky mají tlačítka s radiusem **10** (token 16 je v kódu jen 2×).
   Token `radius/button` = 16 jsem nechal (ať kód nezmění vzhled), přidal `radius/control`
   = 10 a **komponentu Tlačítko ve Figmě přepojil na 10 a výšku 48**, protože tak to
   vypadá v produkci. Pokud chceš 16, stačí přepojit zpět.
6. **Nové tokeny místo natvrdo zadaných barev** (stejné hodnoty, jen pojmenované):
   `status/on-air` `#D91F1F`, `status/success` `#28C840`, `bg/selected` `#3A2F5C`,
   `bg/selected-subtle` `#29213F`, `chart/equalizer` `#8C839C`, `chart/day-unselected` `#807894`,
   `chart/timeline-dot` `#6F6694`, `chat/thread` `#5A507C`, `accent/glow` `#FF3B4E`,
   `accent/glow-label` `#FFD0D5`, `hairline/05`.
7. **Primitivum `gold` jsem přejmenoval na `gold/500`** (kvůli škále s `gold/700`). Vazby
   zůstaly, mění se jen jméno.
8. **Glow karta ve Statistikách**: iOS má záři 0,35/0,40, Android 0,38/0,42. Token je jeden
   (`accent/glow`), opacitu sjednotím při refaktoru na iOS hodnoty — Android se o chlup ztlumí.
9. **Stíny**: iOS radius ve SwiftUI ≈ polovina Figma „blur“. Shadow/Button = blur 8,
   Toast = 32, Window = 48. Android stíny nekreslí, používá elevation (2/6/8 dp).
10. **Neužívané tokeny** (`surfaceElevated`, `textTertiary`, `statusLive`,
    `accentGradientVertical`) jsem nesmazal, jen označil jako deprecated.
11. **Nové textové styly** podle nejčastějších ad hoc velikostí v kódu: Copy/Caption 12,
    Copy/Overline 13 verzálky, Copy/Micro 11, Numeral/Day 22 Light, Numeral/Display 48.
12. **Code Connect nejde zapnout.** Figma ho povoluje jen v plánu Organization nebo
    Enterprise (`add_code_connect_map` vrátil přesně tohle). Místo toho je mapování
    komponenta → soubor v kódu v popisu každé komponenty ve Figmě a v tabulce
    v `docs/design-system-report.md`. Kdyby se plán změnil, mapování se dá dopsat rovnou.
13. **Obrazovky 1.6 z komponent jsem postavil jen pro Rádio (iOS + Android).** Program,
    Statistiky, Vzkaz, Menu a Profil ve Figmě zatím zůstávají jako screenshoty 1.4.
    Ostatní obrazovky bych skládal až po refaktoru kódu na tokeny, ať se kreslí jednou.
    **Hotovo 21. 12. 2026** (krok 7), včetně nové stránky Síň slávy.
14. **Zrcadlo produkce 1.4 na stránce Rádio (domů)** jsem přesunul do Archivu (sekce I),
    protože ho nahrazuje sekce „1.6 — obrazovky z komponent“. Ostatní stránky mají
    zrcadla 1.4 dál na místě, dokud nebudou mít náhradu.
    **21. 12. 2026:** Program, Statistiky, Vzkaz, Profil a Menu jsou v Archivu (J–N);
    na místě zůstaly Chat, Soutěže a Budík.
15. **Drobnost na Figma obrazovce Rádio 1.6:** tlačítko menu v hlavičce ukazuje ikonu
    křížku, protože v knihovně ikon chybí hamburger; mraky v hlavičce jsou zjednodušené.
    **Ikona opravená 21. 12. 2026**, mraky zůstaly zjednodušené.

## Refaktor kódu na tokeny (11. 12. 2026)

16. **Theme teď čte `DesignTokens`** (iOS i Android). Názvy v Theme zůstaly, takže
    obrazovky se skoro nezměnily; nové tokeny jsou v Theme pod jmény `onAirRed`,
    `successGreen`, `selectedFill`, `selectedFillSubtle`, `dayUnselected`, `equalizerBar`,
    `timelineDot`, `chatThread`, `glowRed`, `glowLabel`, `contestGlow`, `contestIcon`.
17. **Radiusy jsem nahradil podle hodnoty**: 8 → `tile`, 10 → `control`, 12 → `toast`,
    14 → `option`, 16 → `button`, 20 → `card`, 22 → `glowCard`, 24 → `sheet`. Jména tedy
    neříkají vždy, co přesně daný prvek je (např. karta s radiusem 12 používá `toast`).
    Vzhled je stejný. Ostatní radiusy (2, 6, 9, 18 …) jsou jednorázové a zůstaly čísly.
18. **Barvy ilustrací jsem nechal v kódu**: mraky v hlavičce, měsíc u časovače, budík,
    zimní zlato, lesk loga, přechody karet Statistik, splash, tlačítko Google (jeho
    barvy předepisuje Google) a slabá barva mapy poslechu. Jsou to obrázky, ne UI.
    Test teď hlídá, že žádná obrazovka nepíše natvrdo barvu, která už má token.
19. **Jediná viditelná změna**: záře na kartách Statistik na Androidu má iOS opacitu
    (0,35/0,40 místo 0,38/0,42). Přenahrál jsem 2 testovací screenshoty Statistik.
    Snímky do Google Play (`android/store/screenshots/*/4_stats.png`) jsem nechal:
    můj počítač je vykresluje 1078×1918 místo 1080×1920. Záře se na nich liší
    neznatelně, přegeneruj je při příštím vydání. Ostatní screenshoty v repu se na mém počítači liší i bez změny
    (47 rozdílů už před refaktorem), proto jsem je nepřenahrával.
20. **Android animace** (`tween(…)` s čísly) jsem na `DesignTokens.Motion` nepřepojoval:
    hodnoty jsou rozeseté po obrazovkách a nesouvisí 1:1 s iOS Motion. Tokeny jsou
    připravené, přepojení bych dělal zvlášť.
