# TerraPulse – Pametni sistem za spremljanje rasti in zdravja rastlin

> **Predmet:** Razvoj vseprisotnih informacijskih rešitev (RVIR · 2026/2027), FERI, Univerza v Mariboru  
> **Faza:** Delujoč prototip (Flutter mobilna aplikacija, FastAPI + TimescaleDB zaledje, avtomatizirani testi in CI/CD)

## 1. Člani ekipe
* **Luka Grobelnik** *(Vodja projekta)*
* **Jan Mrkonjič**
* **Matija Gusel**

*(Podrobna začetna razdelitev odgovornosti in načrt razvoja sta opredeljena v [dokumentacija/05_nacrt_razvoja_in_odgovornosti.md](dokumentacija/05_nacrt_razvoja_in_odgovornosti.md).)*

## 2. Opis projekta
Mobilna aplikacija **TerraPulse** uporabnikom omogoča celovito in preprosto spremljanje rasti ter stanja sobnih rastlin s pomočjo brezžičnih senzorjev (kot je [SOILSENS-V5W](https://github.com/PricelessToolkit/SOILSENS-V5W) ali poljuben drug senzor, ki pošilja standardizirane podatke), ki merijo vlažnost in temperaturo prsti, temperaturo in vlažnost zraka, osvetljenost okolice ter stanje baterije. Rešuje pogost problem nepravilne nege rastlin (prekomerno ali preredko zalivanje ter neprimerni mikroklimatski pogoji). Namenjena je ljubiteljem rastlin, saj z vodenim čarovnikom v aplikaciji, ki v ozadju samodejno nastavi senzor, zajemom podatkov prek MQTT brokerja **Mosquitto** in agenta **Telegraf** v **TimescaleDB**, podatkovno bazo rastlin **OpenPlantbook**, 3D ambientnim virtualnim vrtom in igrifikacijo poenostavi skrb za rastline ter preprečuje njihovo propadanje.

## 3. Glavne funkcionalnosti
* **3D Ambientni virtualni vrt in seznam rastlin:** interaktiven 3D prikaz vrta s 360° vrtljivim podstavkom, vzmetnim nagibom in ambientom, ki odraža stanje rastlin (ali animiran začetni zaslon s pozivom k dodajanju prve rastline, če je vrt še prazen), ter čist seznam vseh rastlin s sprotnim iskanjem, filtriranjem, urejanjem in brisanjem.
* **Voden čarovnik za dodajanje rastline in samodejna konfiguracija senzorja:** 3-stopenjski vodniček z ilustracijami in sprotnim iskanjem vrst rastlin (s slikicami) vodi uporabnika skozi izbiro Wi-Fi točke senzorja in vnos domačega Wi-Fi gesla, omogoča izbiro ali ustvarjanje lastnih con postavitve (*placement zones*) ter v ozadju samodejno nastavi senzor (MQTT broker, nastavitve in enolični ID).
* **Podrobnosti rastline, optimalne meje, pršenje in zgodovinski grafi (24h / 7d / 30d):** prikaz trenutnih meritev v primerjavi z optimalnimi vrednostmi iz baze OpenPlantbook, interaktivni časovni grafi iz TimescaleDB neprekinjenih agregatov, posamično beleženje pršenja (*Quick Mist*) za vsako rastlino ter urejanje vzdevka, cone, vrste in senzorja.
* **Standardiziran MQTT zajem (Mosquitto + Telegraf → TimescaleDB):** poljuben senzor pošilja standardizirane podatke na Mosquitto MQTT broker, od koder jih Telegraf samodejno zapisuje neposredno v časovno-serijsko bazo TimescaleDB; za razvoj in testiranje sta vključena tudi lokalni MQTT broker simulator in senzorski simulator.
* **Pametna potisna obvestila in sistem nizov (angl. *streaks*):** prilagodljiva lokalna obvestila ob nizki vlažnosti prsti ali prazni bateriji ter beleženje zaporednih dni optimalnega zdravja vrta.
* **Lokalni profil in Google prijava (Hive + Firebase Auth):** takojšnja *offline-first* uporaba z lokalnim profilom na napravi (vključno s spreminjanjem vzdevka) ter opcijska prijava prek **Google Sign-In** (Firebase Auth), odjava in izbris računa.

## 4. Uporabljene tehnologije
* **Mobilno ogrodje, UI/UX in lokalna baza:** Flutter (`3.50`), `GoRouter` s podrsno (*swipe*) navigacijo in *Botanical Dock* spodnjo vrstico, lastne vektorske ikone (`BotanicalIcon`), interaktivni 3D virtualni vrt, grafi (`fl_chart`) ter lokalna shramba **Hive** (`hive_ce`, *offline-first* profil, rastline, predpomnilnik, nastavitve obvestil).
* **IoT komunikacija in zajem podatkov:** protokol MQTT (**Eclipse Mosquitto** broker), **InfluxData Telegraf** (neposreden zapis standardiziranih MQTT sporočil v TimescaleDB) ter Python simulatorji (`infra/mqtt_broker_simulator.py`, `infra/simulate_sensors.py`).
* **Časovno-serijska podatkovna baza:** **TimescaleDB** (PostgreSQL 16 razširitev za shranjevanje zgodovine meritev, neprekinjene agregate in stolpično kompresijo).
* **Zaledni sistem (Backend):** **FastAPI** (Python REST API za branje podatkov iz TimescaleDB in komunikacijo z mobilno aplikacijo).
* **Avtentikacija:** **Firebase Authentication z Google Sign-In** (opcijska prijava, odjava in izbris računa).
* **Zunanje spletne storitve:** **OpenPlantbook API** (pridobivanje podatkov, slik in optimalnih pogojev za posamezne vrste rastlin).
* **Strojna oprema (senzor):** [SOILSENS-V5W](https://github.com/PricelessToolkit/SOILSENS-V5W) (ali poljuben senzor s standardiziranim MQTT JSON izhodom).
* **Verzioniranje in CI/CD:** GitHub (Issues, Pull Requests, Releases) in GitHub Actions (statična analiza, avtomatizirani testi, podpisana Android APK gradnja in Docker GHCR).

---

## 5. Struktura repozitorija in stanje implementacije

```text
TerraPulse/
├── .github/workflows/       # GitHub Actions CI/CD (Backend FastAPI + Flutter podpisani Android APK)
├── app/                     # Mobilna aplikacija Flutter (Android, Hive, GoRouter, 109 testov)
├── backend/                 # Zaledni REST API (FastAPI + TimescaleDB + 33 pytest testov + Dockerfile)
├── docker-compose.yml       # Lokalni zagon baze TimescaleDB (PostgreSQL 16)
├── dokumentacija/           # Projektna dokumentacija, poročilo stanja prototipa (.md/.docx/.pdf), mockupi
├── infra/                   # Railway TimescaleDB Dockerfile, Proxmox LXC skripta, SQL shema (01_init.sql), MQTT/senzorski simulator (4 testi)
├── AGENTS.md                # Tehnični vodič arhitekture in podatkovnega protokola
└── README.md                # Predstavitev projekta, zagon in kazalo dokumentacije
```

### Trenutno stanje implementacije (delujoči prototip — 17. 12. 2026)
* **Mobilna aplikacija (`app/`):** implementiran celoten oblikovni sistem *Botanical Precision*, sistem animacij *BotanicalMotion*, podrsna (*swipe*) navigacija z *Botanical Dock* vrstico (`GoRouter`) ter lastna Android *Adaptive* ikona in ime *TerraPulse*. Vključuje *offline-first* lokalno shrambo **Hive** (`LocalUserProfileBox`, `PlantProfileBox`, `CachedPlantStateBox`, `NotificationPreferencesBox`), HTTP odjemalce za FastAPI, OpenPlantbook in konfiguracijo senzorja, vse zaslone (*Empty Garden*, *3D Ambient Virtual Garden* s 360° vrtenjem in vzmetnim nagibom, *My Plants* z iskanjem in filtri, *Plant Details* z grafi `24h`/`7d`/`30d` in posamičnim *Quick Mist*, dodajanje, urejanje in brisanje rastline z lastnimi conami postavitve ter *Settings* s spreminjanjem vzdevka, obvestili in **Google Sign-In**) ter **109 avtomatiziranih testov** (`flutter analyze` brez napak).
* **Zaledni sistem (`backend/`):** implementirane REST končne točke `GET /health`, `GET /plants/latest`, `GET /plants/{id}/history?range=24h|7d|30d` in `GET /plants/{id}/streaks` nad TimescaleDB hipertabelo ter neprekinjenimi agregati (`plant_metrics_hourly`, `plant_metrics_daily`) in **33 avtomatiziranih testov** (`pytest`).
* **Podatkovna baza in IoT simulacija (`docker-compose.yml`, `infra/`):** lokalni **TimescaleDB** v Docker/Podman vsebniku z avtomatsko inicializacijo sheme (`infra/init-db/01_init.sql`), lokalni MQTT broker simulator (`infra/mqtt_broker_simulator.py`), skripta `infra/simulate_sensors.py` za polnjenje zgodovinskih (`backfill`) in sprotnih (`live`) meritev ter **4 avtomatizirani testi** (`pytest`).
* **Skupaj:** **146 avtomatiziranih testov** (109 Flutter + 33 Backend + 4 Infra) ter samodejno zgrajen in podpisan Android APK (`terrapulse-app.apk`) na zavihku **GitHub Releases (`latest`)**.

---

## 6. Lokalni zagon in CI/CD

### 1. Podatkovna baza TimescaleDB (Docker / Podman)
Iz korenske mape repozitorija zaženi TimescaleDB (vrata `5432`) in po želji napolni vzorčne podatke za zadnjih 14 dni:
```bash
docker compose up -d
python infra/simulate_sensors.py backfill --days 14
```

### 2. Zaledni sistem (`backend/`)
```bash
cd backend
python -m venv .venv
# Windows: .venv\Scripts\activate | Linux/macOS: source .venv/bin/activate
pip install -r requirements.txt
pytest -v
uvicorn app.main:app --reload --port 8000
```

### 3. Mobilna aplikacija (`app/`)
```bash
cd app
flutter pub get
flutter analyze
flutter test
# Privzeto se poveže na produkcijski Railway API (https://backend-production-ff593b05.up.railway.app):
flutter run
# Zagon na Android emulatorju z lokalnim zaledjem:
flutter run --dart-define=TERRAPULSE_API_BASE_URL=http://10.0.2.2:8000
```

### GitHub Actions Workflows
* **[Backend CI/CD (FastAPI)](.github/workflows/backend-ci-cd.yml):** ob vsakem `push`/`pull_request` v `backend/` zažene enotske teste (`pytest`), ob združitvi v `main` zgradi in objavi Docker sliko v GHCR (`ghcr.io/luscsus/terrapulse-api`), po aktivaciji pa izvede tudi namestitev na Proxmox LXC.
* **[Flutter CI (Analyze, Test & Build APK)](.github/workflows/flutter-ci.yml):** ob vsakem `push`/`pull_request` v `app/` izvede `flutter pub get`, statično analizo (`flutter analyze`), teste (`flutter test`) ter na veji `main` zgradi podpisan Android APK (`terrapulse-app.apk`) in ga samodejno objavi v GitHub Releases (`latest`).

---

## 7. Projektna dokumentacija (Mejniki, zasnova, poročilo in načrt dela)
Podrobna dokumentacija zasnove, primerov uporabe, mockupov, podatkovnega modela, načrta razvoja ter poročila o trenutnem stanju prototipa je na voljo v mapi `dokumentacija/`:

* 📝 **[Poročilo o trenutnem stanju projekta – Delujoči prototip (Markdown)](dokumentacija/06_porocilo_stanja_prototipa.md)** *(tudi v oblikah [.docx](dokumentacija/Porocilo_stanja_prototipa_TerraPulse.docx) in [.pdf](dokumentacija/Porocilo_stanja_prototipa_TerraPulse.pdf))*
* 📄 **[Zbirni dokument zasnove (Word .docx)](dokumentacija/Dokumentacija_zasnove_TerraPulse.docx)**
* 📘 **[1. Podrobnejši opis projekta in glavnih funkcionalnosti](dokumentacija/01_opis_projekta_in_funkcionalnosti.md)**
* 📗 **[2. Diagram primerov uporabe in ključni uporabniški scenariji](dokumentacija/02_primeri_uporabe_in_scenariji.md)** *(slika: [use_case_diagram.png](dokumentacija/images/use_case_diagram.png))*
* 📙 **[3. Mockupi najpomembnejših zaslonov in predvidena navigacija](dokumentacija/03_mockupi_in_navigacija.md)**
* 📕 **[4. Začetni podatkovni model, TimescaleDB optimizacija in arhitektura](dokumentacija/04_podatkovni_model_in_arhitektura.md)**
* 🗓️ **[5. Načrt razvoja, mejniki in razdelitev odgovornosti](dokumentacija/05_nacrt_razvoja_in_odgovornosti.md)**
* 🐧 **[Proxmox LXC skripta za namestitev (Mosquitto + Telegraf + TimescaleDB)](infra/proxmox_create_terrapulse_lxc.sh)**
