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
* **3D Ambientni virtualni vrt in seznam rastlin:** pregleden 3D prikaz vrta z ambientom, ki odraža stanje rastlin (ali začetni zaslon s pozivom k dodajanju prve rastline, če je vrt še prazen), ter čist seznam vseh rastlin s hitrimi statusi zdravja.
* **Voden čarovnik za dodajanje rastline in samodejna konfiguracija senzorja:** vodniček uporabnika z ilustracijami vodi skozi izbiro Wi-Fi točke senzorja in vnos domačega Wi-Fi gesla, medtem ko aplikacija v ozadju sama ustvari konfiguracijo (MQTT broker, nastavitve in enolični ID), shrani rastlino ter omogoči izbiro vrste iz OpenPlantbooka in poimenovanje.
* **Podrobnosti rastline, optimalne meje in zgodovinski grafi (24h / 7d / 30d):** prikaz trenutnih meritev v primerjavi z optimalnimi vrednostmi iz baze OpenPlantbook ter interaktivni časovni grafi iz TimescaleDB neprekinjenih agregatov.
* **Standardiziran MQTT zajem (Mosquitto + Telegraf → TimescaleDB):** poljuben senzor pošilja standardizirane podatke na Mosquitto MQTT broker, od koder jih Telegraf samodejno zapisuje neposredno v časovno-serijsko bazo TimescaleDB.
* **Pametna potisna obvestila in sistem nizov (angl. *streaks*):** obveščanje uporabnika ob nizki vlažnosti prsti ali prazni bateriji ter beleženje zaporednih dni optimalnega zdravja vrta.
* **Lokalni profil in upravljanje računa (Hive + Firebase Auth):** takojšnja uporaba z lokalnim profilom na napravi ter možnost prijave/sinhronizacije prek Firebase Auth, odjave in izbrisa računa.

## 4. Predvidene tehnologije
* **Mobilno ogrodje, 3D/2D animacije in lokalna baza:** Flutter, Rive/Lottie/3D (interaktivni virtualni vrt) ter lokalna shramba Hive (shranjevanje podatkov o rastlinah, nizih in lokalnem profilu na napravi).
* **IoT komunikacija in zajem podatkov:** protokol MQTT (**Eclipse Mosquitto** broker) in **InfluxData Telegraf** (neposreden zapis standardiziranih MQTT sporočil v TimescaleDB).
* **Časovno-serijska podatkovna baza:** **TimescaleDB** (PostgreSQL razširitev za shranjevanje zgodovine meritev, neprekinjene agregate in stolpično kompresijo).
* **Zaledni sistem (Backend):** **FastAPI** (Python REST API za branje podatkov iz TimescaleDB in komunikacijo z mobilno aplikacijo).
* **Avtentikacija:** **Firebase Authentication** (opcijska prijava za sinhronizacijo, odjavo in izbris računa).
* **Zunanje spletne storitve:** **OpenPlantbook API** (pridobivanje podatkov in optimalnih pogojev za posamezne vrste rastlin).
* **Strojna oprema (senzor):** [SOILSENS-V5W](https://github.com/PricelessToolkit/SOILSENS-V5W) (ali poljuben senzor s standardiziranim MQTT JSON izhodom).
* **Verzioniranje in CI/CD:** GitHub in GitHub Actions.

---

## 5. Struktura repozitorija in stanje implementacije

```text
TerraPulse/
├── .github/workflows/       # GitHub Actions CI/CD (Backend FastAPI + Flutter Android APK)
├── app/                     # Mobilna aplikacija Flutter (Android, Hive, GoRouter, 68 testov)
├── backend/                 # Zaledni REST API (FastAPI + TimescaleDB + 33 pytest testov + Dockerfile)
├── docker-compose.yml       # Lokalni zagon baze TimescaleDB (PostgreSQL 16)
├── dokumentacija/           # Projektna in prototipna dokumentacija (.md, .docx, mockupi, diagrami)
├── infra/                   # Proxmox LXC skripta, SQL shema (init-db/01_init.sql) in simulator senzorjev
├── AGENTS.md                # Tehnični vodič arhitekture in podatkovnega protokola
└── README.md                # Predstavitev projekta, zagon in kazalo dokumentacije
```

### Trenutno stanje implementacije (prototip)
* **Mobilna aplikacija (`app/`):** implementiran celoten oblikovni sistem *Botanical Precision* in navigacija (`GoRouter`), *offline-first* lokalna shramba **Hive** (`LocalUserProfileBox`, `PlantProfileBox`, `CachedPlantStateBox`, `NotificationPreferencesBox`), HTTP odjemalci za FastAPI, OpenPlantbook in konfiguracijo senzorja, vsi ključni zasloni (*Empty Garden*, *3D Ambient Virtual Garden*, *My Plants*, *Plant Details* z grafi `24h`/`7d`/`30d`, 3-stopenjski čarovnik za dodajanje rastline ter *Settings* z obvestili in Firebase Auth) ter **68 avtomatiziranih testov** (`flutter analyze` brez napak).
* **Zaledni sistem (`backend/`):** implementirane REST končne točke `GET /health`, `GET /plants/latest`, `GET /plants/{id}/history?range=24h|7d|30d` in `GET /plants/{id}/streaks` nad TimescaleDB hipertabelo ter neprekinjenimi agregati (`plant_metrics_hourly`, `plant_metrics_daily`) in **33 avtomatiziranih testov** (`pytest`).
* **Podatkovna baza in simulacija (`docker-compose.yml`, `infra/`):** lokalni **TimescaleDB** v Docker/Podman vsebniku z avtomatsko inicializacijo sheme (`infra/init-db/01_init.sql`) ter skripta `infra/simulate_sensors.py` za polnjenje zgodovinskih (`backfill`) in sprotnih (`live`) meritev.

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
# Zagon na Android emulatorju z lokalnim zaledjem:
flutter run --dart-define=TERRAPULSE_API_BASE_URL=http://10.0.2.2:8000
```

### GitHub Actions Workflows
* **[Backend CI/CD (FastAPI)](.github/workflows/backend-ci-cd.yml):** ob vsakem `push`/`pull_request` v `backend/` zažene enotske teste (`pytest`), ob združitvi v `main` zgradi in objavi Docker sliko v GHCR (`ghcr.io/luscsus/terrapulse-api`), po aktivaciji pa izvede tudi namestitev na Proxmox LXC.
* **[Flutter CI (Analyze, Test & Build APK)](.github/workflows/flutter-ci.yml):** ob vsakem `push`/`pull_request` v `app/` izvede `flutter pub get`, statično analizo (`flutter analyze`), teste (`flutter test`) ter na veji `main` zgradi in objavi Android APK.

---

## 7. Projektna dokumentacija (Mejniki, zasnova in načrt dela)
Podrobna dokumentacija zasnove, primerov uporabe, mockupov, podatkovnega modela ter načrta razvoja je na voljo v mapi `dokumentacija/` ter v zbirnem Word dokumentu:

* 📄 **[Zbirni dokument zasnove (Word .docx)](dokumentacija/Dokumentacija_zasnove_TerraPulse.docx)**
* 📘 **[1. Podrobnejši opis projekta in glavnih funkcionalnosti](dokumentacija/01_opis_projekta_in_funkcionalnosti.md)**
* 📗 **[2. Diagram primerov uporabe in ključni uporabniški scenariji](dokumentacija/02_primeri_uporabe_in_scenariji.md)** *(slika: [use_case_diagram.png](dokumentacija/images/use_case_diagram.png))*
* 📙 **[3. Mockupi najpomembnejših zaslonov in predvidena navigacija](dokumentacija/03_mockupi_in_navigacija.md)**
* 📕 **[4. Začetni podatkovni model, TimescaleDB optimizacija in arhitektura](dokumentacija/04_podatkovni_model_in_arhitektura.md)**
* 🗓️ **[5. Načrt razvoja, mejniki in razdelitev odgovornosti](dokumentacija/05_nacrt_razvoja_in_odgovornosti.md)**
* 🐧 **[Proxmox LXC skripta za namestitev (Mosquitto + Telegraf + TimescaleDB)](infra/proxmox_create_terrapulse_lxc.sh)**
