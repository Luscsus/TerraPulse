# 5. Načrt razvoja, mejniki in razdelitev odgovornosti

> **Predmet:** Razvoj vseprisotnih informacijskih rešitev (RVIR · 2026/2027), FERI, Univerza v Mariboru  
> **Projekt:** TerraPulse – Pametni sistem za spremljanje rasti in zdravja rastlin  
> **Člani ekipe:**  
> * **Luka Grobelnik (Vodja projekta)**  
> * **Jan Mrkonjič**  
> * **Matija Gusel**  

---

## 5.1 Način sodelovanja in razdelitev odgovornosti

Ekipa deluje agilno v 3-članski zasedbi po načelu **tesnega sodelovanja in pregledov kode (*Pull Request Reviews*)**, pri čemer so primarna področja odgovornosti razdeljena po jasnih arhitekturnih slojih glede na močna področja članov ekipe — tako ima vsak član približno tretjino obsega dela z minimalnim tveganjem za konflikte v Gitu:

| Član ekipe | Vloga | Primarna področja odgovornosti | Sekundarna podpora / sodelovanje |
| :--- | :--- | :--- | :--- |
| **Luka Grobelnik** | Vodja projekta, Backend & IoT / DevOps | Vodenje projekta, celoten zaledni sistem **FastAPI** + poizvedbe in agregati nad **TimescaleDB** (`api.lukadev.de`, `/plants/latest`, `/history`, `/streaks`, preverjanje senzorja), enotski testi (`pytest`), Proxmox LXC infrastruktura (`Mosquitto`, `Telegraf`, `TimescaleDB`, Cloudflare Tunnel), CI/CD (GitHub Actions), strojni protokol senzorja `SOILSENS-V5W` | Pregledi kode na frontendu, pomoč pri Wi-Fi/MQTT komunikaciji v čarovniku, integracijsko testiranje |
| **Jan Mrkonjič** | Frontend (Flutter UI/UX, Grafi & 3D vrt) | Oblikovni sistem *Botanical Precision* in navigacija, začetni zaslon (*Empty Garden*) in **3D Ambientni virtualni vrt**, seznam rastlin (*My Plants*), zaslon **Podrobnosti rastline** z interaktivnimi zgodovinskimi grafi (`24h` / `7d` / `30d`), Flutter Widget testi | Sodelovanje pri povezavi UI s podatkovnim slojem (Hive/API), pregledi kode in tehnična dokumentacija |
| **Matija Gusel** | Firebase, Podatkovni sloj (Hive), Integracije & Čarovnik | **Firebase Authentication** (prijava, oblačna sinhronizacija, odjava, izbris računa), **potisna obvestila** in zaslon *Settings*, lokalna shramba **Hive** (*offline-first* profil, rastline, predpomnilnik), HTTP odjemalec za zaledni FastAPI in **OpenPlantbook API**, 3-stopenjski **čarovnik za dodajanje rastline in senzorja** | Povezava lokalnega/oblačnega sloja s frontend zasloni, pregledi kode in celovito testiranje |

> **Opomba k sodelovanju:** Medtem ko ima vsaka naloga na GitHubu natančno določenega primarnega nosilca (`Assignee`), vsi člani ekipe sodelujejo pri pregledu *Pull Requestov*, integraciji med sloji in zaključnem testiranju celotnega sistema.

---

## 5.2 Časovni načrt razvoja (Faze in mejniki)

Razvoj sistema **TerraPulse** je razdeljen v štiri zaporedne mejnike (*Milestones*), usklajene s študijskim koledarjem predmeta RVIR (zimski semester 2026/2027):

| Mejnik | Okvirno obdobje | Glavni cilji in rezultati (*Deliverables*) | Povezani GitHub Issues | Status |
| :--- | :--- | :--- | :--- | :--- |
| **M1: Zasnova, prototip, infrastruktura & CI** | November 2026 | Projektna zasnova, DPU in scenariji, 6 mockupov (Google Stitch), podatkovni model TimescaleDB + Hive, Proxmox LXC (`Mosquitto` + `Telegraf` + `TimescaleDB`), začetni Flutter in FastAPI skelet, delujoč GitHub Actions CI. | `#1`, `#2`, `#3` | ✅ Zaključeno |
| **M2: Zaledni REST API & temelj aplikacije** | Konec novembra – sredina decembra 2026 | Povezava FastAPI na TimescaleDB (`docker-compose.yml` + `01_init.sql`), končne točke `/plants/latest`, `/history`, `/streaks`, MQTT simulator, tema *Botanical Precision*, navigacija (`GoRouter`), lokalna baza Hive in API odjemalci (FastAPI + OpenPlantbook). | `#4`–`#11` | ✅ Zaključeno |
| **M3: Ključni zasloni, čarovnik & UI/UX dodelave** | Sredina decembra 2026 | Seznam rastlin (*My Plants*), podrobnosti rastline z interaktivnimi grafi (`24h` / `7d` / `30d`), 3-stopenjski čarovnik za senzor (`SOILSENS-V5W`), urejanje in brisanje rastline, cone po meri, *BotanicalMotion*, *Botanical Dock* s podrsno navigacijo, 360° vrtenje vrta in lastna Android ikona. | `#13`–`#15`, `#21`–`#25`, `#28`–`#35`, `#38` | ✅ Zaključeno |
| **M4: Google prijava, poročilo prototipa & finalizacija** | December 2026 – januar 2027 | 3D ambientni virtualni vrt, nastavitve z obvestili in **Google Sign-In** (Firebase Auth), poročilo stanja prototipa (`#37`), lestvica uporabnikov (*leaderboard*, `#39`), produkcijska objava zaledja in povezava fizičnega senzorja, končno E2E testiranje in zagovor. | `#12`, `#16`, `#36`, `#37`, `#39` | 🔄 Prototip deluje; sledijo `#39`, produkcijski API, E2E in zagovor |

---

## 5.3 Organizacija dela na GitHubu

### 1. Sistem oznak (*Labels*) in prioritet
Vsaka naloga (*GitHub Issue*) nosi vsaj eno **področno oznako** in eno **oznako prioritete**:
* **Področne oznake:** `iot-infra`, `backend`, `frontend`, `documentation`.
* **Oznake prioritet:**
  * `priority: high` — kritične naloge za delovanje jedrnega podatkovnega toka (MVP) ali popravki CI/CD.
  * `priority: medium` — pomembne uporabniške funkcionalnosti (grafi, čarovnik, 3D vrt, igrifikacija).
  * `priority: low` — nadgradnje, opcijska sinhronizacija (Firebase Auth) in vizualne dodelave.

### 2. Potek dela z vejami (*Git Workflow*) in CI/CD
1. Glavna veja `main` je namenjena preverjeni, delujoči kodi; nove funkcionalnosti se razvijajo na kratkoživih vejah (`feature/<issue-id>-kratek-opis` ali `fix/...`).
2. Pred združitvijo v `main` se odpre **Pull Request**, ki se poveže z ustreznim Issue-jem (`Closes #<id>`).
3. Združitev se izvede šele, ko uspešno zaključita samodejna preverjanja **GitHub Actions** (`Backend CI/CD` – `pytest`; `Flutter CI` – `flutter analyze`, `flutter test`, Android APK build) in kodo pregleda vsaj en drug član ekipe.

### 3. Pregled GitHub Issues, prioritet in dodelitve odgovornosti *(stanje na dan 17. 12. 2026)*

#### Osnovni paket nalog (`#1`–`#16`)

| Issue | Naslov naloge | Področje | Prioriteta | Mejnik | Odgovorni član | Status |
| :-: | :--- | :--- | :--- | :-: | :--- | :-: |
| `#1` | IoT & Infrastruktura – Proxmox LXC, Mosquitto, Telegraf & TimescaleDB | `iot-infra` | `priority: high` | M1 | Luka Grobelnik | ✅ Zaprto |
| `#2` | IoT & Zajem podatkov – Node-RED / MQTT tok | `iot-infra` | `priority: high` | M1 | Luka Grobelnik | ✅ Zaprto |
| `#3` | Začetna zasnova projektov in CI/CD (GitHub Actions) | `iot-infra` | `priority: high` | M1 | Luka Grobelnik | ✅ Zaprto |
| `#4` | Zaledna povezava na TimescaleDB in objava API-ja (`api.lukadev.de`) | `backend` | `priority: high` | M2 | Luka Grobelnik | ✅ Zaprto |
| `#5` | Zadnje meritve in status rastlin (`GET /plants/latest`) | `backend` | `priority: high` | M2 | Luka Grobelnik | ✅ Zaprto |
| `#6` | Zgodovinski grafi in agregati (`GET /plants/{id}/history`) | `backend` | `priority: high` | M2 | Luka Grobelnik | ✅ Zaprto |
| `#7` | Sistem nizov (*Streaks*) in ocena zdravja (`GET /plants/{id}/streaks`) | `backend` | `priority: medium` | M2 | Luka Grobelnik | ✅ Zaprto |
| `#8` | Preverjanje aktivnosti senzorja in dodajanje rastlin | `backend` | `priority: medium` | M2 | Luka Grobelnik | ✅ Zaprto (PR `#26`) |
| `#9` | Dizajn sistem (*Botanical Precision*) in navigacija | `frontend` | `priority: high` | M2 | Jan Mrkonjič | ✅ Zaprto |
| `#10` | Lokalna shramba (*offline-first* Hive) | `frontend` | `priority: high` | M2 | Matija Gusel | ✅ Zaprto (PR `#17`) |
| `#11` | Povezava z zalednim API-jem in OpenPlantbook API | `frontend` | `priority: high` | M2 | Matija Gusel | ✅ Zaprto |
| `#12` | Začetni zaslon (*Empty Garden*) in 3D Ambientni virtualni vrt | `frontend` | `priority: medium` | M4 | Jan Mrkonjič | ✅ Zaprto |
| `#13` | Seznam rastlin (*My Plants*) | `frontend` | `priority: high` | M3 | Jan Mrkonjič | ✅ Zaprto |
| `#14` | Podrobnosti rastline in zgodovinski grafi (`24h` / `7d` / `30d`) | `frontend` | `priority: high` | M3 | Jan Mrkonjič | ✅ Zaprto |
| `#15` | Čarovnik za dodajanje novih rastlin in senzorja (`SOILSENS-V5W`) | `frontend` | `priority: medium` | M3 | Matija Gusel | ✅ Zaprto (PR `#18`) |
| `#16` | Nastavitve, potisna obvestila in Firebase Auth | `frontend` | `priority: low` | M4 | Matija Gusel | ✅ Zaprto (PR `#19`) |

#### Nadgradnje prototipa, UI/UX izboljšave in zaključne naloge (`#21`–`#39`)

| Issue | Naslov naloge | Področje | Prioriteta | Odgovorni član | Status |
| :-: | :--- | :--- | :--- | :--- | :-: |
| `#21` | Sistem gibanja (*BotanicalMotion*), taktilne mikro-interakcije in prehodi med zasloni | `frontend` | `priority: high` | Jan Mrkonjič | ✅ Zaprto (PR `#27`) |
| `#22` | Prenova spodnje navigacijske vrstice (*Botanical Dock*) in lastne vektorske ikone | `frontend` | `priority: high` | Jan Mrkonjič | ✅ Zaprto (PR `#40`) |
| `#23` | Podrsna (*swipe*) navigacija med zasloni s sinhronizacijo spodnje vrstice | `frontend` | `priority: high` | Jan Mrkonjič | ✅ Zaprto (PR `#41`) |
| `#24` | Fizikalni 3D vrt (*spring tilt*), animiran *Empty Garden* in *Hero* prehodi | `frontend` | `priority: medium` | Jan Mrkonjič | ✅ Zaprto (PR `#42`) |
| `#25` | Animirane metrike, tekoči prehodi grafov (`24h`/`7d`/`30d`) in gladek 3-stopenjski čarovnik | `frontend` | `priority: medium` | Jan Mrkonjič | ✅ Zaprto (PR `#43`) |
| `#28` | Urejanje rastline (vzdevek, cona, vrsta, senzor) | `frontend` | – | Matija Gusel | ✅ Zaprto (PR `#46`) |
| `#29` | Ustvarjanje lastnih con postavitve (*placement zones*) pri dodajanju rastline | `frontend` | – | Matija Gusel | ✅ Zaprto (PR `#44`) |
| `#30` | Delujoče nastavitve obvestil na zaslonu profila | `frontend` | – | Luka Grobelnik | ✅ Zaprto (PR `#47`) |
| `#31` | Možnost brisanja rastline | `frontend` | – | Luka Grobelnik | ✅ Zaprto (PR `#47`) |
| `#32` | Posamični *Quick Mist* in sledenje pršenja za vsako rastlino | `frontend` | – | Luka Grobelnik | ✅ Zaprto (PR `#47`) |
| `#33` | Možnost spreminjanja vzdevka (*nickname*) v nastavitvah | `frontend` | – | Luka Grobelnik | ✅ Zaprto (PR `#47`) |
| `#34` | Lastna ikona aplikacije (*Adaptive Icon*) in ime *TerraPulse* za Android APK | `frontend` | `priority: medium` | Jan Mrkonjič | ✅ Zaprto |
| `#35` | Interaktivno 360° krožno vrtenje rastlin na zaslonu *Garden* | `frontend` | `priority: medium` | Jan Mrkonjič | ✅ Zaprto |
| `#36` | Google Sign-In namesto prijave z e-pošto | `frontend` | – | Matija Gusel | ✅ Zaprto (PR `#45`) |
| `#38` | Slikice vrst rastlin in sprotno interaktivno iskanje pri izbiri vrste | `frontend` | – | Luka Grobelnik | ✅ Zaprto (PR `#47`) |
| `#37` | Priprava kratkega poročila o trenutnem stanju projekta (do 18. 12.) | `documentation` | `priority: high` | Jan Mrkonjič | ✅ Zaprto (`06_porocilo_stanja_prototipa.md`) |
| `#39` | Lestvica (*leaderboard*) med uporabniki | `backend` / `frontend` | – | Ekipa (M4) | ⏳ Odprto |
