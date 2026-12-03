# Vydání 1.5 na iOS – checklist

*Připraveno 3. 12. 2026. Android 1.5 je hotový ve stejné větvi, do Google Play zvlášť.*
*✅ hotovo · ⬜ zbývá · ⚠️ pozor*

Texty k vložení: `docs/app-store.md` („Co je nového“ 1.5 a „Notes for 1.5“).
Snímky: beze změny z 1.4 (`appstore/screenshots/`), hlavní obrazovky vypadají stejně.

## Co v 1.5 je

Reakce a časy v chatu, stránky pořadů a moderátorů, Menu → Jak nás pustit
(s mapou DAB+) a O rádiu, e‑mail u zpětné vazby, zimní splash při každém
spuštění, opravy chatu (prázdný chat u nového pořadu, zdvojená zpráva na
úvodní obrazovce).

⚠️ **Nové Statistiky (odznaky, srovnání týdnů) v 1.5 nejsou**, jsou odložené.
Vrátí je revert app změn z commitu 8a9f731 (původně fcc7be0 … fa562e1).
Migrace 032 a 033 jsou na produkci a appkám nevadí.

## 1. Testy

- ✅ Android CI (unit, screenshot, accessibility) zelené na 8a9f731.
- ✅ iOS UI testy (GitHub Actions) zelené na 8a9f731.
- ✅ iOS build na Macu (simulátor) prošel.

## 2. Supabase – produkce

- ✅ `031_chat_reactions.sql` – reakce v chatu.
- ✅ Edge function `send-feedback` (v5) – e‑mail u zpětné vazby, reply-to.
- ✅ `032_my_stats_first_day.sql`, `033_my_stats_best_streak.sql` – zatím nevyužité.

## 3. Build

- ✅ TestFlight **2612030943** (3. 12. 2026, commit 8a9f731).
- ⬜ Na iPhonu projít:
  - chat: podržet zprávu → reakce, klepnout na reakci → přidat/vzít zpět, podržet reakci → kdo reagoval; časy a data;
    otevřít a zavřít chat, na úvodní obrazovce žádná zpráva dvakrát,
  - program: klepnout na název/fotku pořadu → stránka pořadu → profil moderátora;
    zvonek dál nastavuje připomínku,
  - Menu → Jak nás pustit (mapa, odkazy) a O rádiu (e‑mail, telefon, partneři),
  - zpětná vazba s e‑mailem: odpověď na ni dojde na zadaný e‑mail,
  - zimní splash při spuštění.

## 4. Před odesláním

- ✅ **Zásady ochrany soukromí na web**: `PRIVACY_POLICY.md` má nově reakce
  v chatu a e‑mail u zpětné vazby – nahrát na slowdownradijo.cz.
- ✅ Kód v `main`: [#20](https://github.com/RadekSchenk/SlowDownRadijo/pull/20) sloučený 3. 12. 2026.

## 5. App Store Connect → iOS App → **+** → verze **1.5**

- ✅ Verze 1.5 založená (3. 12. 2026).
- ✅ **Co je nového ve verzi 1.5** (cs, en-GB) – `docs/app-store.md` (bez emoji, ASC je nebere).
- ✅ **Build**: **2612030943**.
- ✅ **App Review Information → Notes**: celý blok „Notes for 1.5“ (~3 500 znaků).
- ⬜ **App Privacy**: beze změny – „Contact Info → Email Address“ už ve štítku je
  (App Functionality, linked). Jen zkontrolovat.
- ✅ Popis, klíčová slova, snímky: převzaté z 1.4.
- ✅ **Version Release**: automaticky po schválení.
- ✅ Odesláno ke kontrole 3. 12. 2026 (Waiting for Review).

⚠️ Apple má 23.–27. 12. omezený provoz – poslat ke kontrole nejpozději kolem 18. 12.

## 6. Potom

- ⬜ PostHog: `chat_reaction`, `show_opened`, `host_opened`, `feedback_sent` (s e‑mailem).
- ⬜ **1.5.1 s normální ikonou** (`docs/winter.md`): 1.5 má pořád zimní ikonu;
  v `project.yml` zpět `AppIcon`, vydat **7. 1. 2027**.
- ⬜ Android 1.5 do Google Play (interní testování → produkce).
- ⬜ Chybějící obsah v `hosts.json`: text The Golden Era, medailonek Don Hobliňon,
  fotky Fatal DNA a DJ Magič.
