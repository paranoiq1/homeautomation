# Plan: automatyka domu

Wersja 4, 10.12.2026 (decyzje D1–D4, eksport Shelly, wiedza z Twoich wcześniejszych rozmów o salonie i AirPack4: [`wiedza-salon-airpack4.md`](wiedza-salon-airpack4.md); szczegóły: [`ustalenia-2026-12-10.md`](ustalenia-2026-12-10.md), [`siec-i-bluetooth.md`](siec-i-bluetooth.md)). Priorytety ustalone z Tobą: **1. ogrzewanie → 2. porządki (Zigbee, Node-RED) → 3. dane i niezawodność → 4. nowe HA z profesjonalnymi panelami → 5. AI → wiosna: ogród.**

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
7. **Konwencje Node-RED** (Twoje, z AirPack4 i salonu; obowiązują też ogrzewanie):
   - tematy modułu: `<moduł>/state/<nazwa>` (retain), `<moduł>/set/<nazwa>` (polecenia), `<moduł>/status` (dostępność modułu); wspólny will `nodered/status`; encje w HA z `availability_mode: all` (oba tematy muszą mówić `online`);
   - MQTT discovery z jednej tabeli w kodzie, publikowane ponownie po `online` na `homeassistant/status`;
   - nie definiować na nowo węzłów konfiguracyjnych `mqtt_broker` ani `Elfin EW11`, tylko się do nich odwoływać; każdy węzeł ma pozycję x/y; łatanie istniejących flowów zamiast generowania od nowa;
   - stan trwały w nazwanym magazynie kontekstu `persist` (localfilesystem), magazyn domyślny bez zmian;
   - każde polecenie jest od razu potwierdzane w stanie.

## Architektura docelowa (propozycja)

| Warstwa | Gdzie | Co |
|---|---|---|
| Rdzeń czasu rzeczywistego | Raspberry Pi 4 (Docker, `~/home-stack`); planowana migracja na Synology | Mosquitto, Zigbee2MQTT, Node-RED. Pi-hole: skonfigurować albo usunąć. |
| Urządzenia z własnym „rozumem” | – | RC310 + EMS-ESP (192.168.1.45), UZG-01 (192.168.1.41), Shelly + bramka BLU, Gledopto z pilotem 2,4 GHz |
| Dane i kopie | Synology DS220 (Docker), do potwierdzenia model i RAM | baza szeregów czasowych, Grafana, cel kopii zapasowych |
| Interfejs | dziś HAOS na osobnym mini PC (.43); docelowo HA w Dockerze (sprzęt do ustalenia) | panele, ustawienia, powiadomienia na telefon |
| AI | własny serwer (do ustalenia) | agent („centralny copilot”): odczyt danych, analizy, alerty, propozycje zmian; logi w tabeli `logs` (Supabase), proste komendy głosowe lokalnie (Ollama), złożone zadania przez API Claude |

---

## Etap 0: Fundamenty (krótko, przed zmianami w ogrzewaniu)

| # | Zadanie | Kto | Status |
|---|---|---|---|
| 0.1 | Repo: struktura, baza wiedzy, inwentaryzacja, ten plan | Claude | **zrobione** |
| 0.2 | **Ręczna kopia Pi4 teraz:** `docker compose` + wolumeny Z2M (`configuration.yaml`, `database.db`, `coordinator_backup.json`, `state.json`), Node-RED `/data` (`flows.json`, `flows_cred.json`, `settings.js`, `package.json`, `context/`), konfiguracja Mosquitto. Na Synology albo laptop. | Ty | do zrobienia |
| 0.3 | Pełne eksporty (lista w sekcji „Potrzebne eksporty”) | Ty | prawie (brakuje: ponowny eksport bramek BLU, grafika karty rekuperatora, palety Node-RED, aktualny `configuration.yaml` Z2M) |
| 0.4 | Node-RED: wspólny will `nodered/status` (birth `online`, will `offline`, retain, QoS 1) **w Twojej kolejności**: najpierw discovery AirPack4 z dwoma tematami dostępności, dopiero potem zmiana willa brokera z `rekuperator/status` (`wiedza-salon-airpack4.md` §1). Do tego zakładka `system` z heartbeatem `nodered/heartbeat` dla watchdoga (D4). | Claude → import | pliki są w `nodered/` |
| 0.5 | **PILNE: `gniazdko-rack-gora` (.84) zasila DS220, HA i RPi4, a po zaniku prądu startuje WYŁĄCZONE.** Ustawić w Shelly: Settings → Power on default → **ON**. | Ty | **do zrobienia od razu** |
| 0.6 | Ochrona gniazdka szafy przed przypadkowym wyłączeniem: w HA bez przełącznika na panelach (tylko odczyt mocy), w Node-RED i dla AI na liście „nigdy nie wyłączać” (poziom T3). Do rozważenia: mały UPS dla szafy (Pi, NAS, HA, przełącznik), żeby krótkie zaniki nie restartowały wszystkiego. | Claude + Ty | etap 2/3 |

## Etap 1: Ogrzewanie (priorytet)

Pełny projekt: **[`ogrzewanie-projekt.md`](ogrzewanie-projekt.md)**. W skrócie:

| # | Zadanie | Zależy od |
|---|---|---|
| 1.1 | Decyzje D1–D4 | podjęte 10.12 (D4: watchdog w EMS-ESP, do sprawdzenia, czy 3.8.6 to umożliwia) |
| 1.2 | Flow HC1: zapotrzebowanie z głowic w trybie cienia. Położenie zaworów jest już w MQTT: `shelly/<bramka>/status/blutrv:<id>` (`pos`, `target_C`, `current_C`), co 40–60 s | nic, można zaczynać |
| 1.3 | Czujniki do średniej HC2 (sypialnia, sypialnia mała, bawialnia): **dodane jako BTHome 10.12** (sypialnia i sypialnia mała → .61, bawialnia → .77). Zostało: zapasowe podpięcie (sypialnia i sypialnia mała → .77 albo .60, jeśli skan na .60 pokaże lepszy sygnał; bawialnia → .81; `siec-i-bluetooth.md` §3.4). Potem flow HC2: temperatura wirtualna w trybie cienia. | można zaczynać |
| 1.3a | Czujnik ATC w salonie (`a4:c1:38:ca:c9:0f`, dodać jako BTHome do .77): rzeczywista temperatura salonu do porównania z RC310 na ścianie kotłowni, razem z mocą suszarki (`gniazdko-kotlownia-suszarka`). Pokaże, ile ściana zawyża odczyt. Na start bez wpływu na sterowanie. | 1.3 |
| 1.4 | Encje w HA (MQTT discovery): automatyka on/off, parametry, wyniki | 1.2, 1.3 |
| 1.5 | Testy na żywo: HC1 28/17, emulacja pilota HC2 | 1.4, Twoja obecność |
| 1.6 | Włączenie sterowania HC1, potem HC2 | 1.5 |
| 1.7 | Watchdog (D4) i test awarii Node-RED | 1.6 |
| 1.8 | Harmonogramy głowic (D3): odczyt z Shelly do HA, edycja z HA przez Node-RED. Format znany z dokumentacji: do 10 reguł w głowicy (cron + temperatura), metody `Trv.ListScheduleRules` / `AddScheduleRule` / `UpdateScheduleRule` / `RemoveScheduleRule` przez `BluTrv.Call` | 1.6 i ponowny eksport bramek (E4b) |
| 1.9 | Alerty ogrzewania | D8 (kanał powiadomień) |
| 1.10 | Później: okna, urlop, obecność, CWU | etap 2 (czujniki, obecność) |

Do tego sprawy po Twojej stronie: ciśnienie 0,9 bar, przegląd kotła (H08), pompa HC1 (sprawdzenie hipotezy o ochronie przed zamarzaniem), **baterie: głowica biuro prawy (25%), czujnik bawialnia (32%)**.

## Etap 2: Porządki: Zigbee, Node-RED, rejestr fallbacków

| # | Zadanie |
|---|---|
| 2.1 | Montaż `sterownik-router-zigbee` w korytarzu, po kilku dniach sprawdzenie tras i LQI (kuchnia, sypialnia mała, bawialnia) |
| 2.2 | Duchy: stary moduł obok lodówki (`0xa4c1384fd24d4bbb`) i zmywarka (`0xa4c1389071171869`) według procedury z bazy wiedzy; sprawdzenie, czy stary ściemniacz salon led (`0xa4c138eb6d87dd72`) fizycznie jeszcze istnieje |
| 2.3 | Czujniki jasności Xiaomi (oba poza siecią): parowanie blisko koordynatora albo przez router Sonoff (Xiaomi źle współpracują z routerami Tuya) |
| 2.4 | `configuration.yaml`: usunięcie `permit_join`, śmieci `discovery_*`, starych wpisów, `retain` pilota łazienkowego; sprawa konwertera FUT089Z (ustalenia Z1–Z5) |
| 2.5 | Audyt wszystkich flowów Node-RED według wzorca z bazy wiedzy (bez retry, jawne ON/OFF, stan z raportów urządzenia, debounce, filtr zmian). Poprawki kotłowni (N1–N4). |
| 2.6 | **Dzwonek:** naciśnięcie → po 19:00 (godzina z HA) tylko powiadomienie, w dzień melodia na głośniku albo powiadomienie albo dzwonienie na telefon. Przemyśleć fallback: co, gdy Node-RED nie działa, a głośny dzwonek jest odłączony? |
| 2.7 | **Oświetlenie salonu v1**: gotowe i przetestowane w symulacji (40/40), opis w `wiedza-salon-airpack4.md` §2. **Nie jest wdrożone**: w eksporcie flowów z 10.12 nie ma zakładki „Salon – oświetlenie”, jest tylko stary „Flow 3”. Wdrożenie według §2.13 tamtego dokumentu: magazyn `persist`, import, wyłączenie Flow 3, will `nodered/status` (0.4), usunięcie helperów w HA. Plik jest w repo: `nodered/salon-oswietlenie-v1.json`. Czujnik `czujnik-salon-lux_indoor` musi być w sieci (2.3). |
| 2.8 | **Rejestr fallbacków** (`docs/fallbacki.md`): dla każdej funkcji, co się dzieje, gdy nie działa Node-RED, Pi, HA albo Wi-Fi. Także fallbacki, o których nie wiem (np. pilot 2,4 GHz Gledopto w sypialni małej). |
| 2.10 | **Shelly:** MQTT jest wszędzie. Stałe adresy prawie wszędzie: wg DHCP z 10.12 nadal dynamiczne .37, .84, .103, .165, .173 (oraz DS220 .22). Zostało też: S2–S7 z `siec-i-bluetooth.md` §2.2 (najpilniejsze S4: bez „Generic status” na .75 zakładka `SM - wlacznik lampa` nie widzi zmian stanu lampy), ujednolicenie nazw (§2.3), stały adres EMS-ESP (.45) |
| 2.11 | **Zalew skanów BT**: plan krok po kroku niżej |
| 2.12 | Usunięcie zatrzymanych konfiguracji discovery `homeassistant/+/EMS/#` (232 tematy) |
| 2.13 | **Przebudowa Node-RED**: plan zakładka po zakładce niżej |
| 2.14 | Przeniesienie automatyzacji z HA do Node-RED: domofon, rekuperator a PM2.5; usunięcie starych prób temperatury zdalnej |
| 2.15 | **AirGradient (CO₂ i pyły):** gabinet, sypialnia, salon, balkon (na zewnątrz). Włączyć MQTT w AirGradientach (firmware ma klienta MQTT) albo czytać lokalne API. Na tym oprzeć: rekuperator według CO₂ w pokojach i pyłów na zewnątrz (zastępuje automatyzacje PM2.5 z HA), alerty CO₂ (np. sypialnia > 1200 ppm w nocy), panel jakości powietrza. Temperatury z AirGradientów: tylko podgląd, nie do sterowania ogrzewaniem (urządzenie samo się grzeje). |
| 2.9 | Obecność (telefon w HA, Wi-Fi z UniFi, BLE: monitor albo ESPresense, który działa po MQTT, beacon dla psa) i czujniki okien. To wejścia dla etapu 1.10. |

### 2.11. Zalew skanów Bluetooth: plan

Stan (zrzut 300 s, 10.12): ruch na żywo to około **17,8 wiadomości/s**, z czego **12,8/s (72% wiadomości, 68% danych) to `ble.scan_result`**. Źródło: skrypt `aioshelly_ble_integration`, który **HA sam instaluje** na 5 urządzeniach Shelly, gdy w integracji Shelly jest włączony skaner Bluetooth. Skrypt wysyła każdy usłyszany pakiet BLE do HA. Te same zdarzenia idą wszystkimi kanałami powiadomień urządzenia, w tym do MQTT (`<prefiks>/events/rpc`).

| Urządzenie | IP | wiadomości/s |
|---|---|---|
| `oswietlenie-antresola` | .73 | 3,2 |
| `oswietlenie-salon-szyna` | .77 | 2,9 |
| `oswietlenie-sypialniamala-awaryjne` | .37 | 2,8 |
| `sterownik-antresola-bluetooth` (bramka) | .81 | 2,0 |
| `zaluzje-salon-prawa` | .56 | 1,9 |

Kroki (w tej kolejności, bo HA dziś z tego korzysta):

1. **Odciąć Node-RED od zalewu od razu:** subskrypcję `shelly/#` w `Global state` dodano dla `deviceStates` starej wersji lampy w sypialni małej. Sprawdzone 10.12: część Shelly w `deviceStates` czyta już tylko tabela w starym dashboardzie (zakładki z „Toggle + Retry” czytają wyłącznie lampy Zigbee, a `SM - wlacznik lampa` czyta `status/switch:0` bezpośrednio). Subskrypcję można więc usunąć albo zawęzić do `shelly/oswietlenie-+/status/+`. W urządzeniach nic się nie zmienia.
2. **Czujniki do bramek** (zadanie 1.3): 5 termometrów ATC sparowanych z bramkami jako BTHome. Wtedy gotowe temperatury idą do MQTT (`status/bthomesensor:<id>`), a Node-RED publikuje je do HA przez discovery.
3. **Skanery w HA:** w integracji Shelly (opcje każdego urządzenia) ustawić skaner Bluetooth na **wyłączony** na wszystkich 5 urządzeniach. HA sam usunie skrypt. Jeśli coś w HA nadal potrzebuje BT (np. przyszły beacon psa), zostawić **jeden** skaner, w trybie pasywnym, na urządzeniu bez przycisków (np. .56, żaluzje).
4. Sprawdzenie zrzutem `tools/zrzut-mqtt.sh`: `ble.scan_result` = 0, a temperatury z czujników dalej przychodzą.
5. **Po migracji HA (etap 4):** wyłączyć skrypt `shellies_discovery_gen2` na 28 urządzeniach. Co 30 s publikuje pełny stan urządzenia na `status/rpc` (0,8 wiadomości/s, 11% danych), co dubluje generyczne tematy `status/<komponent>`. Encje Shelly w nowym HA publikuje Node-RED, tylko te potrzebne.

Cel: około **5 wiadomości/s**, same użyteczne dane (EMS-ESP, liczniki Pro EM, rekuperator, Zigbee, głowice). Obecność BLE (2.9, beacon psa) zrobimy osobnym mechanizmem, który publikuje wynik (np. „pies: salon”), a nie surowe pakiety.

### 2.13. Przebudowa Node-RED: plan zakładka po zakładce

Wzorzec docelowy (jak w zakładkach Łazienka, SM biurko, SM lampa): wejście z MQTT → filtr zmian → decyzja na podstawie **stanu raportowanego przez urządzenie** → jawne ON/OFF → bez pętli retry i bez kontekstu globalnego jako magistrali. Jeden broker (`mqtt_broker`), wspólny will `nodered/status`, konwencje z zasady 7.

| Kolejność | Zakładka | Co zrobić |
|---|---|---|
| 1 | Global state | subskrypcje bez `shelly/#` (2.11, krok 1; Shelly w `deviceStates` czyta tylko tabela); tabelę z wycofanego `node-red-dashboard` zastąpić panelem HA albo Dashboard 2; usunąć drugi broker `mqtt_monitor` (zakładka używa go zamiast `mqtt_broker`) |
| 2 | Oswietlenie-kotlownia + Oswietlenie-Spizarnia | jeden podprzepływ dla obu (czujnik drzwi/ruchu → lampa) z poprawkami N1–N4; parametry: czas, zachowanie przy zamknięciu drzwi (pytanie 11) |
| 3 | Kuchnia-Led-prawy | TOGGLE → jawne ON/OFF ze stanu urządzenia; wyłączyć debugi |
| 4 | Bawialnia - wlacznik dzieciecy, SM - wlacznik dzieciecy lampka dol | przepisać na wzorzec (dziś TOGGLE + retry + global) |
| 5 | Zaluzje | zostawić RPC po MQTT (to dobry pomysł), callbacki z kontekstu globalnego zamienić na dopasowanie odpowiedzi po `id` wewnątrz flow |
| 6 | **Flow 3** (stara wersja oświetlenia salonu) | zastępuje go gotowa wersja v1 (2.7); po jej imporcie Flow 3 wyłączyć i usunąć, bo reaguje na te same przyciski |
| 7 | Airpack4 (v8, wdrożona i działa; aktualny stan w `nodered/airpack4.json`) | ruszamy na końcu, łatając istniejący flow: discovery z dwoma tematami dostępności (0.4), natychmiastowe potwierdzanie funkcji specjalnych (opóźnienie 5 s), trzy kontrole na centrali z `wiedza-salon-airpack4.md` §3.10, potem automatyka z AirGradientów (2.15) zamiast automatyzacji PM2.5 w HA |
| 8 | Flow 4 | usunąć (pusta) |
| – | Łazienka, SM biurko, SM lampa | zostają; tylko wyłączyć aktywne debugi |
| nowe | system, ogrzewanie | heartbeat i status (0.4), HC1 i HC2 (etap 1) |

Każda zakładka po zmianie trafia do repo (`nodered/`) jako osobny plik, z wpisem w rejestrze fallbacków (2.8). Zmiany przygotowuję jako łatki do istniejących flowów (zasada 7).

## Etap 3: Dane, retencja, kopie, niezawodność

| # | Zadanie | Propozycja |
|---|---|---|
| 3.1 | Baza szeregów czasowych (D5) | Zapis **z MQTT, nie z HA** (Telegraf albo Node-RED). Dane zbierają się wtedy niezależnie od HA. **Propozycja: PostgreSQL + TimescaleDB**: jedna baza na pomiary, tabelę `logs` i zdarzenia, SQL wygodny dla AI. Lżejsza alternatywa tylko na pomiary: VictoriaMetrics. Sprzęt zależy od modelu i RAM Synology. |
| 3.2 | Retencja | Surowe dane z 10 s: 90 dni. Agregaty 5-minutowe: 5 lat. Liczniki energii i gazu: zawsze. Recorder HA: 10 dni (tylko do bieżących wykresów). |
| 3.3 | Kopie 3-2-1 | Co noc Pi4 → Synology (rotacja: 14 dziennych, 8 tygodniowych, 12 miesięcznych). Synology → szyfrowana kopia poza domem (Google Drive / B2). HA, EMS-ESP i UZG-01 tak samo. Raz na kwartał **test odtworzenia**. |
| 3.4 | Konfiguracja w repo | oczyszczone kopie konfiguracji do repo (skrypt z kontrolą sekretów) |
| 3.5 | Pi4 | Karta SD czy SSD? Przy Z2M, Node-RED i Mosquitto zalecam SSD po USB 3. Monitorowanie dysku, temperatury i kontenerów. |
| 3.6 | Monitorowanie infrastruktury | kontenery, broker, EMS-ESP, UZG-01, Synology: alerty jak w etapie 1 |

## Etap 4: Nowe HA i profesjonalne panele

| # | Zadanie |
|---|---|
| 4.1 | **Nowa instancja HA w Dockerze obok starej** (bez aktualizacji 2025.1 → 2026.12; skok jest duży, a i tak „zaorujemy”). Encje Z2M, EMS-ESP i Node-RED przyjdą same przez MQTT discovery. **Shelly tylko przez MQTT:** bez natywnej integracji Shelly i bez skryptu `shellies_discovery` (dziś encje Shelly są w HA dwiema drogami naraz). |
| 4.2 | System wizualny: jedna stylistyka dla wszystkich kart. Punkt odniesienia to panel rekuperatora: `exports/2026-12-10/homeassistant/airpack4_dashboard.yaml` + `airpack4.svg` (widok sekcji, ciemny schemat urządzenia `picture-elements`, tylko standardowe karty, bez HACS). Szybka wygrana jeszcze w obecnym HA: SVG do `/config/www/`, sprawdzić `http://192.168.1.43:8123/local/airpack4.svg`, nowy pulpit, edytor raw, wkleić YAML. |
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
| T2: parametry | zmieniać wybrane parametry w zadanych granicach (np. wagi HC2 ±0,1) | tylko przez tematy `ai/set/...`; Node-RED sprawdza granice i zapisuje dziennik |
| T3: nigdy | firmware, usuwanie urządzeń, klucze, sieć | – |

Już ustalone w Twoich wcześniejszych rozmowach (`wiedza-salon-airpack4.md` §5): centralna tabela `logs` (`timestamp`, `source`, `level`, `message`) jako dziennik wszystkich modułów, z dostępem dla agenta. Supabase nie jest postawione, więc tabela trafi do własnej bazy z etapu 3 (D5); proste komendy głosowe w HA przez Ollamę lokalnie, złożone zadania przez API Claude.

Do ustalenia (D7): sprzęt (Synology, mini PC czy osobny serwer z GPU) i model (API Claude: najlepsza jakość, na zewnątrz wychodzą tylko dane telemetryczne; lokalny LLM: wymaga GPU i daje słabsze wyniki przy zmianach kodu; albo hybryda). Nowe HA (2025.2+) ma serwer MCP, czyli standardowe gniazdo dla agentów AI. Agent może też działać jako Claude Code na maszynie w sieci domowej, z dostępem przez Twoje UniFi lub Tailscale.

## Wiosna: ogród

Sterownik 230 V, elektrozawory, czujniki wilgotności na ESPHome, wybór źródła wody. Bez zmian w stosunku do bazy wiedzy.

---

## Decyzje do podjęcia

| # | Decyzja | Rekomendacja | Gdzie opisana |
|---|---|---|---|
| D1 | Sposób włączania HC1 | **podjęta:** 28/17 z obniżonym `maxflowtemp`, potem test krzywej | ogrzewanie-projekt §2 |
| D2 | Temperatura wirtualna HC2 | **podjęta:** najpierw test emulacji; fallback = czujnik RC310 z korektą | ogrzewanie-projekt §4 |
| D3 | Harmonogramy głowic | **podjęta:** harmonogramy w Shelly, HA edytuje przez Node-RED | ogrzewanie-projekt §3 |
| D4 | Watchdog | **podjęta:** w EMS-ESP; do sprawdzenia, czy 3.8.6 ma potrzebne funkcje (inaczej 4c) | ogrzewanie-projekt §5 |
| D5 | Baza danych (pomiary, logi, zdarzenia) | PostgreSQL + TimescaleDB, jedna baza dla wszystkiego (Supabase nie jest postawione); sprzęt zależnie od Synology | etap 3 |
| D6 | Sprzęt dla nowego HA | zależnie od odpowiedzi | etap 4 |
| D7 | Sprzęt i model dla AI | zależnie od budżetu i prywatności | etap 5 |
| D8 | Kanał powiadomień | **Telegram** dla alertów (ten kierunek jest już we flowie salonu v1), bo działa bez HA; aplikacja HA dla domowników | etap 1/2 |

## Pytania otwarte

**Ogrzewanie (najpilniejsze):**

1. ~~Głowice~~: ustalone, 4 głowice na 2 bramkach (`siec-i-bluetooth.md`).
2. ~~HC2: pokoje~~: sypialnia, sypialnia mała, bawialnia. ~~AirGradienty~~: gabinet, sypialnia, salon, balkon (CO₂ i pyły).
3. Pompa HC1: model, czy jest bypass albo zawór różnicy ciśnień?

**Infrastruktura:**

4. Pi4: karta SD czy SSD? Ile RAM?
5. Na jakim sprzęcie działa obecny HAOS?
6. Synology DS220: wersja **+** (Intel, Docker) czy **j** (ARM, bez oficjalnego Dockera)? Ile RAM?
7. ~~Rekuperator~~: Thessla Green AirPack4, Modbus TCP przez Elfin EW11 (192.168.1.42:5001), zakładka Node-RED `Airpack4`.

**Urządzenia:**

8. Sypialnia mała: czy stare `biurko` i `niebo` w konfiguracji zostały zastąpione przez `biurko2` i `niebo2`? Które urządzenie to „lampa góra”?
9. Co to jest `0x003c84fffeabbbfb` (wpis bez nazwy)? Czy masz pilot MiBoxer FUT089Z (konwerter w Z2M)?
10. `00124b002933b2b9` (chip TI) jest w tablicach koordynatora: stary koordynator, router?
11. Kotłownia: zamknięcie drzwi gasi światło, także gdy ktoś jest w środku. Tak ma być? Czy lampa ma też zwykły włącznik?
12. Dzwonek: głośniki to Sonos (Symfonisk) w salonie i sypialni. Który ma grać? Jakie powiadomienia na telefon? Domofon (Smart Unifon) i automatyzacja „Domofon dzwoni” w HA: czy to ten sam temat co dzwonek?
15. ~~Lampa w sypialni małej~~: .75 (`oswietlenie-sypialniamala-lampa`), .82 usunięte.
16. ~~Rezerwacja .9~~: usunięta (DHCP z 10.12).
13. Czujniki okien, które kupiłeś: model i protokół?
17. ~~Oświetlenie salonu~~: opisane w `wiedza-salon-airpack4.md` (v1).
18. Biuro: dwie głowice, a zewnętrzny czujnik ma tylko „prawa”. Przypisać „lewej” ten sam czujnik (Shelly BLU H&T w biurze)?
19. ~~Supabase~~: nie jest postawione; tabela `logs` trafi do własnej bazy (D5).
20. i4 `akcje-salon-stol` (.71) jest nieużywane: zostawić na przyszłość (np. przyciski scen przy stole) czy zdemontować?

**AI:**

14. Jaki sprzęt możesz przeznaczyć na „własne serwery”? Wolisz API (dane telemetryczne wychodzą na zewnątrz), czy wszystko lokalnie?

## Potrzebne eksporty

| # | Co | Jak |
|---|---|---|
| E1 | ~~Wszystkie flowy Node-RED~~ | **jest** (10.12) |
| E2 | Lista palet Node-RED | `/data/package.json` albo zrzut z Manage palette |
| E3 | ~~Zrzut MQTT~~ | **jest** (10.12) |
| E4 | ~~Shelly: konfiguracja, stan, skrypty~~ | **jest** (10.12, 28 urządzeń) |
| E4b | **Ponowny eksport bramek BLU skryptem v2** (wszystkie komponenty i harmonogramy głowic). Oba przesłane 10.12 eksporty zrobiła stara wersja skryptu (8 z 37 komponentów, bez harmonogramów): wszystkie zmiany są na gałęzi `claude/dreamy-noether-4jxodb`, a nie na `main`. | `git fetch origin claude/dreamy-noether-4jxodb`, `git checkout claude/dreamy-noether-4jxodb`, potem `./tools/zbierz-shelly.sh 192.168.1.81 192.168.1.60`; pierwsza linia wyniku: „zbierz-shelly v2” |
| E5 | ~~HA: lista encji~~ | **jest** (10.12) |
| E6 | ~~HA: YAML i grafika panelu rekuperatora~~ | **jest** (10.12) |
| E7 | Aktualny `configuration.yaml` Z2M (przesłany nie ma wentylacji i routera) | jak poprzednio, bez hasła |
| E8 | ~~Flowy z Twoich wcześniejszych rozmów~~ | **są** (10.12): `nodered/`, `exports/2026-12-10/node-red/`. Brakuje jeszcze tylko `airpack4_dashboard_podglad.png` i ewentualnie `copilot_architecture.md` |
