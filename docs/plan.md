# Plan: automatyka domu

Wersja 1, 9.12.2026. Priorytety ustalone z Tobą: **1. ogrzewanie → 2. porządki (Zigbee, Node-RED) → 3. dane i niezawodność → 4. nowe HA z profesjonalnymi panelami → 5. AI → wiosna: ogród.**

## Zasady (obowiązują w każdym etapie)

1. **MQTT jako wspólny język.** Urządzenia, Node-RED i HA komunikują się przez brokera. Integracje HA tylko tam, gdzie nie ma innej drogi.
2. **Logika tylko w Node-RED.** HA pokazuje dane i przyjmuje ustawienia. Ustawienia, które steruje Node-RED, publikuje on sam jako encje MQTT discovery. Dzięki temu działają w każdej instancji HA, także po migracji.
3. **Fallback na najniższym możliwym poziomie.** Kolejność:
   1. urządzenie samo (fizyczny włącznik, pilot 2,4 GHz, RC310),
   2. zabezpieczenie na urządzeniu (watchdog w EMS-ESP, harmonogramy i skrypty Shelly, bezpośrednie powiązania Zigbee),
   3. Node-RED,
   4. HA.

   Każda automatyzacja ma wpis w rejestrze fallbacków (`fallbacki.md`, etap 2).
4. **Jedna zmiana naraz, najpierw tryb cienia.** Nowa automatyka najpierw tylko liczy i pokazuje wynik, a dopiero potem steruje.
5. **Wszystko w repo, bez sekretów.** Eksporty trafiają do `exports/<data>/`, opisy do `docs/`, flowy i konfiguracje do `nodered/`, `zigbee2mqtt/` itd. Hasła, tokeny i klucze Zigbee są poza repo.
6. **Kopia przed każdą zmianą.**

## Architektura docelowa (propozycja)

| Warstwa | Gdzie | Co |
|---|---|---|
| Rdzeń czasu rzeczywistego | Raspberry Pi 4 (Docker) | Mosquitto, Zigbee2MQTT, Node-RED. Pi-hole: skonfigurować albo usunąć. |
| Urządzenia z własnym „rozumem” | – | RC310 + EMS-ESP (192.168.1.45), UZG-01 (192.168.1.41), Shelly + bramka BLU, Gledopto z pilotem 2,4 GHz |
| Dane i kopie | Synology DS220 (Docker), do potwierdzenia model i RAM | baza szeregów czasowych, Grafana, cel kopii zapasowych |
| Interfejs | nowe HA w Dockerze (sprzęt do ustalenia) | panele, ustawienia, powiadomienia na telefon |
| AI | własny serwer (do ustalenia) | agent: odczyt danych, analizy, alerty, propozycje zmian |

---

## Etap 0: Fundamenty (krótko, przed zmianami w ogrzewaniu)

| # | Zadanie | Kto | Status |
|---|---|---|---|
| 0.1 | Repo: struktura, baza wiedzy, inwentaryzacja, ten plan | Claude | **zrobione** |
| 0.2 | **Ręczna kopia Pi4 teraz:** `docker compose` + wolumeny Z2M (`configuration.yaml`, `database.db`, `coordinator_backup.json`, `state.json`), Node-RED `/data` (`flows.json`, `flows_cred.json`, `settings.js`, `package.json`, `context/`), konfiguracja Mosquitto. Na Synology albo laptop. | Ty | do zrobienia |
| 0.3 | Pełne eksporty (lista w sekcji „Potrzebne eksporty”) | Ty | do zrobienia |
| 0.4 | Node-RED: zakładka `system` z heartbeatem `dom/nodered/heartbeat` i statusem (LWT) `dom/nodered/status`; przegląd LWT `rekuperator/status` (patrz ustalenia, N5) | Claude → import | po eksportach |

## Etap 1: Ogrzewanie (priorytet)

Pełny projekt: **[`ogrzewanie-projekt.md`](ogrzewanie-projekt.md)**. W skrócie:

| # | Zadanie | Zależy od |
|---|---|---|
| 1.1 | Decyzje D1–D4 (Twoje odpowiedzi) | – |
| 1.2 | Flow HC1: zapotrzebowanie z głowic w trybie cienia | zrzut MQTT bramki BLU |
| 1.3 | Flow HC2: temperatura wirtualna w trybie cienia | lista czujników i pokoi |
| 1.4 | Encje w HA (MQTT discovery): automatyka on/off, parametry, wyniki | 1.2, 1.3 |
| 1.5 | Testy na żywo: HC1 28/17, emulacja pilota HC2 | 1.4, Twoja obecność |
| 1.6 | Włączenie sterowania HC1, potem HC2 | 1.5 |
| 1.7 | Watchdog (D4) i test awarii Node-RED | 1.6 |
| 1.8 | Harmonogramy głowic (D3) | 1.6 |
| 1.9 | Alerty ogrzewania | D8 (kanał powiadomień) |
| 1.10 | Później: okna, urlop, obecność, CWU | etap 2 (czujniki, obecność) |

Do tego sprawy serwisowe po Twojej stronie: ciśnienie 0,9 bar, przegląd kotła (H08), pompa HC1 (sprawdzenie hipotezy o ochronie przed zamarzaniem).

## Etap 2: Porządki: Zigbee, Node-RED, rejestr fallbacków

| # | Zadanie |
|---|---|
| 2.1 | Montaż `sterownik-router-zigbee` w korytarzu, po kilku dniach sprawdzenie tras i LQI (kuchnia, sypialnia mała, bawialnia) |
| 2.2 | Duchy: stary moduł obok lodówki (`0xa4c1384fd24d4bbb`) i zmywarka (`0xa4c1389071171869`) według procedury z bazy wiedzy; sprawdzenie, czy stary ściemniacz salon led (`0xa4c138eb6d87dd72`) fizycznie jeszcze istnieje |
| 2.3 | Czujniki jasności Xiaomi (oba poza siecią): parowanie blisko koordynatora albo przez router Sonoff (Xiaomi źle współpracują z routerami Tuya) |
| 2.4 | `configuration.yaml`: usunięcie `permit_join`, śmieci `discovery_*`, starych wpisów, `retain` pilota łazienkowego; sprawa konwertera FUT089Z (ustalenia Z1–Z5) |
| 2.5 | Audyt wszystkich flowów Node-RED według wzorca z bazy wiedzy (bez retry, jawne ON/OFF, stan z raportów urządzenia, debounce, filtr zmian). Poprawki kotłowni (N1–N4). |
| 2.6 | **Dzwonek:** naciśnięcie → po 19:00 (godzina z HA) tylko powiadomienie, w dzień melodia na głośniku albo powiadomienie albo dzwonienie na telefon. Przemyśleć fallback: co, gdy Node-RED nie działa, a głośny dzwonek jest odłączony? |
| 2.7 | Uruchomienie automatyki światła w salonie według czujnika jasności (potrzebny Twój opis założeń) |
| 2.8 | **Rejestr fallbacków** (`docs/fallbacki.md`): dla każdej funkcji, co się dzieje, gdy nie działa Node-RED, Pi, HA albo Wi-Fi. Także fallbacki, o których nie wiem (np. pilot 2,4 GHz Gledopto w sypialni małej). |
| 2.9 | Obecność (telefon w HA, Wi-Fi z UniFi, BLE: monitor albo ESPresense, który działa po MQTT, beacon dla psa) i czujniki okien. To wejścia dla etapu 1.10. |

## Etap 3: Dane, retencja, kopie, niezawodność

| # | Zadanie | Propozycja |
|---|---|---|
| 3.1 | Baza szeregów czasowych (D5) | Zapis **z MQTT, nie z HA** (Telegraf albo Node-RED). Dane zbierają się wtedy niezależnie od HA. Kandydaci: VictoriaMetrics (lekka), InfluxDB 2, PostgreSQL+TimescaleDB (SQL wygodny dla AI). Wybór zależy od modelu i RAM Synology. |
| 3.2 | Retencja | Surowe dane z 10 s: 90 dni. Agregaty 5-minutowe: 5 lat. Liczniki energii i gazu: zawsze. Recorder HA: 10 dni (tylko do bieżących wykresów). |
| 3.3 | Kopie 3-2-1 | Co noc Pi4 → Synology (rotacja: 14 dziennych, 8 tygodniowych, 12 miesięcznych). Synology → szyfrowana kopia poza domem (Google Drive / B2). HA, EMS-ESP i UZG-01 tak samo. Raz na kwartał **test odtworzenia**. |
| 3.4 | Konfiguracja w repo | oczyszczone kopie konfiguracji do repo (skrypt z kontrolą sekretów) |
| 3.5 | Pi4 | Karta SD czy SSD? Przy Z2M, Node-RED i Mosquitto zalecam SSD po USB 3. Monitorowanie dysku, temperatury i kontenerów. |
| 3.6 | Monitorowanie infrastruktury | kontenery, broker, EMS-ESP, UZG-01, Synology: alerty jak w etapie 1 |

## Etap 4: Nowe HA i profesjonalne panele

| # | Zadanie |
|---|---|
| 4.1 | **Nowa instancja HA w Dockerze obok starej** (bez aktualizacji 2025.1 → 2026.12; skok jest duży, a i tak „zaorujemy”). Encje Z2M, EMS-ESP i Node-RED przyjdą same przez MQTT discovery. |
| 4.2 | System wizualny: jedna stylistyka dla wszystkich kart. Punkt odniesienia to karta rekuperatora (potrzebuję jej YAML i zrzutu). |
| 4.3 | Widoki (propozycja): Dom (przegląd), Pomieszczenia, Ogrzewanie (obiegi, głowice, harmonogramy, kocioł, CWU), Energia i gaz, Bezpieczeństwo (drzwi, okna, kamery Reolink), Zigbee i sieć, System (Pi, kontenery, kopie, alerty). Wykresy historyczne z Grafany albo bazy z etapu 3. |
| 4.4 | Własna karta edycji harmonogramów głowic (zamiast pola tekstowego) |
| 4.5 | Przełączenie (aplikacja na telefonie, obecność), wyłączenie starego HAOS |
| 4.6 | Sprzęt dla HA (D6): Pi4 (obciążony), Synology, osobny mini PC |

## Etap 5: AI w automatyce (na własnych serwerach)

Model bezpieczeństwa: AI nigdy nie steruje urządzeniami bezpośrednio.

| Poziom | AI może | Jak |
|---|---|---|
| T0: odczyt | czytać MQTT i bazę danych, analizować, pisać raporty | konto MQTT tylko do odczytu, zapytania do bazy |
| T1: propozycje | proponować zmiany flowów i konfiguracji | zmiana jako commit/PR w repo; wdrożenie po Twojej akceptacji (API Node-RED `/flows`) |
| T2: parametry | zmieniać wybrane parametry w zadanych granicach (np. wagi HC2 ±0,1) | tylko przez tematy `dom/ai/cmd/...`; Node-RED sprawdza granice i zapisuje dziennik |
| T3: nigdy | firmware, usuwanie urządzeń, klucze, sieć | – |

Do ustalenia (D7): sprzęt (Synology, mini PC czy osobny serwer z GPU) i model (API Claude: najlepsza jakość, na zewnątrz wychodzą tylko dane telemetryczne; lokalny LLM: wymaga GPU i daje słabsze wyniki przy zmianach kodu; albo hybryda). Nowe HA (2025.2+) ma serwer MCP, czyli standardowe gniazdo dla agentów AI. Agent może też działać jako Claude Code na maszynie w sieci domowej, z dostępem przez Twoje UniFi lub Tailscale.

## Wiosna: ogród

Sterownik 230 V, elektrozawory, czujniki wilgotności na ESPHome, wybór źródła wody. Bez zmian w stosunku do bazy wiedzy.

---

## Decyzje do podjęcia

| # | Decyzja | Rekomendacja | Gdzie opisana |
|---|---|---|---|
| D1 | Sposób włączania HC1 (28/17 w trybie room albo krzywa pogodowa + lato/zima) | 28/17 z obniżonym `maxflowtemp`, potem test krzywej | ogrzewanie-projekt §2 |
| D2 | Temperatura wirtualna HC2: emulacja pilota albo przesunięcie `manualtemp` | test emulacji; gdy wypadnie źle, przesunięcie | ogrzewanie-projekt §4 |
| D3 | Harmonogramy głowic | Node-RED jako źródło + zapis w bramce BLU | ogrzewanie-projekt §3 |
| D4 | Watchdog | w EMS-ESP (do sprawdzenia w 3.8.6) | ogrzewanie-projekt §5 |
| D5 | Baza szeregów czasowych | zależnie od Synology | etap 3 |
| D6 | Sprzęt dla nowego HA | zależnie od odpowiedzi | etap 4 |
| D7 | Sprzęt i model dla AI | zależnie od budżetu i prywatności | etap 5 |
| D8 | Kanał powiadomień (aplikacja HA, ntfy na własnym serwerze, Telegram) | ntfy lub Telegram dla alertów systemowych, bo działają bez HA; aplikacja HA dla domowników | etap 1/2 |

## Pytania otwarte

**Ogrzewanie (najpilniejsze):**

1. Głowice: ile ich jest, w których pokojach, jaka bramka BLU (model, firmware, prefiks MQTT)?
2. HC2: które 3 pokoje i jakie czujniki temperatury (model, jak trafiają do MQTT)?
3. Pompa HC1: model, czy jest bypass albo zawór różnicy ciśnień?

**Infrastruktura:**

4. Pi4: karta SD czy SSD? Ile RAM?
5. Na jakim sprzęcie działa obecny HAOS?
6. Synology DS220: wersja **+** (Intel, Docker) czy **j** (ARM, bez oficjalnego Dockera)? Ile RAM?
7. Rekuperator: model i sposób podłączenia (Node-RED? ESPHome? Modbus?). Wyjaśni to LWT `rekuperator/status` w Node-RED.

**Urządzenia:**

8. Sypialnia mała: czy stare `biurko` i `niebo` w konfiguracji zostały zastąpione przez `biurko2` i `niebo2`? Które urządzenie to „lampa góra”?
9. Co to jest `0x003c84fffeabbbfb` (wpis bez nazwy)? Czy masz pilot MiBoxer FUT089Z (konwerter w Z2M)?
10. `00124b002933b2b9` (chip TI) jest w tablicach koordynatora: stary koordynator, router?
11. Kotłownia: zamknięcie drzwi gasi światło, także gdy ktoś jest w środku. Tak ma być? Czy lampa ma też zwykły włącznik?
12. Dzwonek: jaki głośnik (Sonos, Google, inny) i jakie powiadomienia na telefon?
13. Czujniki okien, które kupiłeś: model i protokół?

**AI:**

14. Jaki sprzęt możesz przeznaczyć na „własne serwery”? Wolisz API (dane telemetryczne wychodzą na zewnątrz), czy wszystko lokalnie?

## Potrzebne eksporty

| # | Co | Jak |
|---|---|---|
| E1 | **Wszystkie flowy Node-RED** (przesłana była tylko kotłownia) | Menu → Export → zakładka „All flows” → Download. Credentials nie są eksportowane. |
| E2 | Lista palet Node-RED | `/data/package.json` albo zrzut z Manage palette |
| E3 | Zrzut MQTT (wszystko, łącznie z retained i discovery) | `tools/zrzut-mqtt.sh` (instrukcja w pliku) |
| E4 | Shelly: konfiguracja, stan, harmonogramy, skrypty wszystkich urządzeń | `tools/zbierz-shelly.sh` z listą IP |
| E5 | HA: lista encji | szablon `tools/ha-lista-encji.jinja` → Narzędzia deweloperskie → Szablon |
| E6 | HA: `configuration.yaml`, `automations.yaml`, `scripts.yaml` (**bez** `secrets.yaml`), YAML paneli (Edytuj → ⋮ → Edytor surowej konfiguracji), lista integracji i HACS (zrzut ekranu), **karta rekuperatora** (YAML + zrzut) | ręcznie |
| E7 | Aktualny `configuration.yaml` Z2M (przesłany nie ma wentylacji i routera) | jak poprzednio, bez hasła |
