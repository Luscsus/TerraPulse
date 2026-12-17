# Kratko poročilo o trenutnem stanju projekta – TerraPulse

> **Predmet:** Razvoj vseprisotnih informacijskih rešitev (RVIR · 2026/2027), FERI, Univerza v Mariboru  
> **Mejnik:** Delujoči prototip in pregled razvoja (rok: 18. 12. 2026)  
> **Ekipa:** Luka Grobelnik *(vodja projekta)*, Jan Mrkonjič, Matija Gusel  
> **GitHub repozitorij:** https://github.com/Luscsus/TerraPulse  
> **Najnovejši Android APK (GitHub Releases):** https://github.com/Luscsus/TerraPulse/releases/tag/latest  
> **Datum poročila:** 17. 12. 2026

---

## 1. Povzetek stanja prototipa

Sistem **TerraPulse** (pametni sistem za spremljanje rasti in zdravja sobnih rastlin) je v fazi **delujočega prototipa**, ki presega zgolj statičen uporabniški vmesnik in združuje celoten vertikalni prerez rešitve: mobilno aplikacijo **Flutter** z lokalno *offline-first* shrambo **Hive**, zaledni REST API (**FastAPI**) nad časovno-serijsko bazo **TimescaleDB**, zunanjo integracijo z **OpenPlantbook API**, simulacijo **MQTT** senzorjev ter celovit **GitHub Actions CI/CD** cevovod z avtomatiziranim testiranjem in objavo podpisanega Android APK-ja.

| Kazalnik napredka | Trenutno stanje (17. 12. 2026) |
| :--- | :--- |
| **Avtomatizirani testi** | **146 testov skupaj** (109 Flutter enotskih/widget + 33 FastAPI `pytest` + 4 MQTT simulator `pytest`) |
| **Statična analiza in CI/CD** | `flutter analyze` (0 napak), oba workflowa (`Flutter CI` in `Backend CI/CD`) zelena na veji `main` |
| **Avtomatizirana gradnja** | Samodejno podpisan Android release APK (`terrapulse-app.apk`, 55 MB) v GitHub Releases + Docker slika v GHCR |
| **Sledljivost na GitHubu** | **69 commitov** na `main`, **14 združenih Pull Requestov**, **31 zaprtih / 33 skupnih Issues** |

---

## 2. Kaj smo že naredili

### 2.1 Mobilna aplikacija (`app/` – Flutter 3.50, Android)
* **Arhitektura, navigacija in oblikovni sistem:** celovit dizajn sistem *Botanical Precision* z lastnimi vektorskimi ikonami (`BotanicalIcon`), animacijskim sistemom *BotanicalMotion*, podrsno (*swipe*) navigacijo s spodnjo vrstico *Botanical Dock* (`GoRouter`), *Hero* prehodi ter lastno Android *Adaptive* ikono in imenom aplikacije *TerraPulse*.
* **3D Ambientni virtualni vrt in začetni zaslon:** interaktiven 3D prikaz rastlin s 360° krožnim vrtenjem (Z-sortiranje, vztrajnost), fizikalnim vzmetnim nagibom (*spring tilt*), dnevnimi nizi (*streaks*) ter animiranim praznim vrtom (*Empty Garden*), kadar uporabnik še nima rastlin.
* **Seznam rastlin in podrobnosti (*My Plants* & *Plant Details*):** seznam rastlin s sprotnim iskanjem in filtriranjem, karticami trenutnih meritev (vlažnost/temperatura prsti, zrak, svetloba, baterija) v primerjavi z optimalnimi mejami iz **OpenPlantbook**, interaktivnimi zgodovinskimi grafi (`24h` / `7d` / `30d`), posamičnim beleženjem pršenja (*Quick Mist*) za vsako rastlino ter urejanjem (vzdevek, cona, vrsta, senzor) in brisanjem rastline.
* **Čarovnik za dodajanje rastline in senzorja:** 3-stopenjski voden čarovnik s sprotnim iskanjem vrst rastlin s slikicami, izbiro ali ustvarjanjem lastnih con postavitve (*placement zones*) ter samodejno konfiguracijo Wi-Fi/MQTT nastavitev za senzor `SOILSENS-V5W`.
* **Lokalna baza, obvestila in prijava:** *offline-first* shramba **Hive** (`LocalUserProfileBox`, `PlantProfileBox`, `CachedPlantStateBox`, `NotificationPreferencesBox`), delujoče nastavitve lokalnih obvestil, spreminjanje uporabniškega vzdevka ter opcijska prijava z **Google Sign-In** (Firebase Authentication).

### 2.2 Zaledni sistem, baza in IoT infrastruktura (`backend/` & `infra/`)
* **FastAPI REST API nad TimescaleDB:** implementirane in testirane končne točke `GET /health`, `GET /plants/latest`, `GET /plants/{id}/history?range=24h|7d|30d` in `GET /plants/{id}/streaks` nad hipertabelo in neprekinjenimi agregati (`plant_metrics_hourly`, `plant_metrics_daily`).
* **Lokalna baza in IoT simulacija:** pripravljen `docker-compose.yml` s TimescaleDB (PostgreSQL 16) in avtomatsko inicializacijsko shemo (`infra/init-db/01_init.sql`), skripta za Proxmox LXC (`Mosquitto` + `Telegraf` + `TimescaleDB`), lokalni MQTT broker simulator (`infra/mqtt_broker_simulator.py`) ter senzorski simulator (`infra/simulate_sensors.py`) za polnjenje zgodovinskih (`backfill`) in sprotnih (`live`) meritev.

### 2.3 Testiranje, CI/CD in prispevki članov ekipe
* **Avtomatizirano preverjanje:** vsak `push` in `pull_request` v `app/` zažene `flutter analyze` in vseh **109** Flutter testov, ob združitvi v `main` pa zgradi s ključem iz GitHub Secrets podpisan `terrapulse-app.apk` in ga objavi v GitHub Releases. Vsak `push`/`pull_request` v `backend/` zažene **33** `pytest` testov in na `main` zgradi ter objavi Docker sliko v GHCR.
* **Pregled prispevkov na GitHubu:**

| Član ekipe | GitHub uporabniško ime | Commiti (`main`) | Glavni izvedeni prispevki v prototipu |
| :--- | :--- | :-: | :--- |
| **Jan Mrkonjič** | `janmrkonjic` | **36** | Oblikovni sistem *Botanical Precision*, navigacija (`GoRouter` + *Botanical Dock* + swipe), 3D vrt s 360° vrtenjem in vzmetnim nagibom, *My Plants*, *Plant Details* + grafi, *BotanicalMotion*, lastna Android ikona, widget testi, dokumentacija in poročilo (`#9`, `#12`–`#14`, `#21`–`#25`, `#34`, `#35`, `#37`). |
| **Luka Grobelnik** *(vodja)* | `Luscsus` | **19** | Infrastruktura Proxmox LXC / Docker / TimescaleDB shema, celoten FastAPI backend + 33 `pytest` testov, CI/CD workflowi, MQTT/senzorski simulator + čarovnik za senzor, QoL nadgradnje (brisanje rastline, posamični *Quick Mist*, slike in iskanje vrst, obvestila, vzdevek) (`#1`–`#8`, `#30`–`#33`, `#38`, PR `#20`, `#26`, `#47`). |
| **Matija Gusel** | `matijag13` | **14** | *Offline-first* lokalna baza Hive, HTTP odjemalca za FastAPI in OpenPlantbook, 3-stopenjski čarovnik za dodajanje rastline/senzorja, urejanje rastline, lastne cone postavitve, nastavitve, potisna obvestila, **Google Sign-In** (Firebase Auth) in podpisovanje release APK v CI (`#10`, `#11`, `#15`, `#16`, `#28`, `#29`, `#36`, PR `#17`–`#19`, `#44`–`#46`). |

---

## 3. Kaj še manjka do končne oddaje

1. **Objava produkcijskega zaledja in integracija fizičnega senzorja:** vzpostavitev trajno dosegljivega javnega naslova zaledja (`api.lukadev.de` prek Proxmox LXC + Cloudflare Tunnel) z aktivnim `ENABLE_SELF_HOSTED_DEPLOY` ter testiranje prenosa podatkov s pravim fizičnim senzorjem `SOILSENS-V5W` v živo (trenutno se za razvoj in demonstracijo uporablja lokalni Docker + MQTT/senzorski simulator).
2. **Oblačna sinhronizacija uporabniških podatkov:** Google Sign-In avtentikacija že deluje, vendar so profili rastlin in zgodovina pršenja trenutno shranjeni lokalno v Hive; v zaključni fazi želimo dodati sinhronizacijo nastavitev in rastlin ob prijavi na drugi napravi.
3. **Lestvica (*leaderboard*) med uporabniki (odprt GitHub Issue `#39`):** nadgradnja igrifikacije poleg obstoječih dnevnih nizov (*streaks*), kjer bi uporabniki lahko primerjali skrb za svoj vrt.
4. **Celovito zaključeno testiranje (E2E) in končna dokumentacija:** integracijski preizkus celotne verige (senzor → Mosquitto → Telegraf → TimescaleDB → FastAPI → Flutter APK) na fizični napravi ter priprava končnega poročila in zagovora.

---

## 4. Težave in izzivi med razvojem

| Področje | Opis težave | Status / Rešitev |
| :--- | :--- | :--- |
| **Združljivost paketov (Flutter 3.50)** | Paket `phosphor_flutter` je povzročal napake pri gradnji z novejšo različico Flutterja (`3.50`), kar je rušilo statično analizo in CI. | **Rešeno:** zamenjali smo ga z lastnim, lahkim kompletom vektorskih ikon `BotanicalIcon` brez zunanjih odvisnosti (PR `#40`). |
| **Konflikti potez (*Gesture Arena*)** | Na zaslonu 3D vrta sta se vodoravno 360° vrtenje rastlin in podrsna (*swipe*) navigacija med zavihki (`PageView`) medsebojno preglasila. | **Rešeno:** vpeljali smo ekspliciten `onHorizontalDrag` na vrtljivem podstavku, `pan-cancel` ponastavitev in vpenjalno fiziko na vrsticah s filtri (PR `#41` in `#35`). |
| **Podpisovanje APK za Google Sign-In** | Google Sign-In na Androidu ne deluje brez ujemajočega se podpisnega ključa (SHA-1) v Firebase konzoli; privzeti debug podpis na GitHub Actions ni zadoščal. | **Rešeno:** v `flutter-ci.yml` smo dodali dekodiranje release ključavnice prek GitHub Secrets (`ANDROID_KEYSTORE_BASE64`) in samodejno podpisovanje release APK-ja. |
| **Dostopnost zaledja za CGNAT** | Domači Proxmox strežnik za gostovanje zaledja se nahaja za CGNAT, zaradi česar neposredno posredovanje vrat ni mogoče in domena `api.lukadev.de` še ni trajno aktivna. | **V reševanju:** pripravljena sta Proxmox LXC skripta in Cloudflare Tunnel konfiguracija; medtem celoten sistem deluje deterministično lokalno prek `docker-compose.yml` in MQTT simulatorja. |
| **Lokalno testiranje na Windows (`hive_ce_flutter`)** | Paket `hive_ce_flutter` pri poganjanju `flutter test` na Windows zahteva Visual Studio C++ gradbena orodja za *native assets* hook. | **Omejeno / obideno:** statična analiza teče lokalno, celotna zbirka 109 testov pa se ob vsakem PR-ju in pushu zanesljivo izvaja na Linux okolju v GitHub Actions. |
| **Odvisnost od OpenPlantbook API ključev** | Pridobivanje vrst rastlin in optimalnih mej zahteva OAuth2 ključe OpenPlantbook, ki ne smejo biti zapisani v javnem repozitoriju. | **Rešeno:** ključi se posredujejo prek `--dart-define`, hkrati pa ima aplikacija vgrajen lokalni katalog poznanih vrst (`known_plant_species.dart`) za zanesljivo delovanje brez ključev ali interneta. |

---

> **Zaključek – pripravljenost za pregled razvoja (18. 12. 2026):**  
> * **Delujoč prototip:** vsi ključni zasloni, 3D vrt, lokalna baza Hive, FastAPI/TimescaleDB in MQTT simulator delujejo.  
> * **Kakovost in sledljivost:** 146 uspešnih avtomatiziranih testov, 0 napak statične analize in samodejno podpisan APK v GitHub Releases.  
> * **Naslednji koraki:** objava produkcijskega API-ja na `api.lukadev.de`, fizični senzor `SOILSENS-V5W`, oblačna sinhronizacija in lestvica (`#39`).
