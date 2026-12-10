# Ustalenia z drugiej partii eksportów (10.12.2026)

Pliki: `exports/2026-12-10/` (wszystkie flowy Node-RED, MQTT retained + 300 s ruchu, DHCP z UniFi, lista encji HA, konfiguracja 28 urządzeń Shelly, YAML panelu rekuperatora). Inwentaryzacja sieci, Shelly i BT jest w [`siec-i-bluetooth.md`](siec-i-bluetooth.md).

## 1. MQTT

| # | Ustalenie | Działanie |
|---|---|---|
| M1 | **Zalew wyników skanowania BT:** około 3,9 tys. wiadomości w 5 min (12,8/s, 72% ruchu na żywo, 68% danych) z 5 urządzeń Shelly (`oswietlenie-antresola`, `oswietlenie-salon-szyna`, `oswietlenie-sypialniamala-awaryjne`, `sterownik-antresola-bluetooth`, `zaluzje-salon-prawa`). To skrypt skanera Bluetooth dla HA, którego zdarzenia przy okazji idą do MQTT. Flow `Global state` subskrybuje `shelly/#` i przetwarza każdą z nich. | plan 2.11 (krok po kroku) |
| M2 | **Podwójne discovery EMS-ESP:** 232 zatrzymane konfiguracje pod `homeassistant/+/EMS/...` (stary prefiks, tematy stanu `EMS/...` już nie istnieją) i 227 pod `.../ems/...`. Stąd w HA niedostępne encje `sensor.ems_*`, `climate.ems_thermostat_hc1/hc2`. | usunąć retained `homeassistant/+/EMS/#` (skrypt, etap 2); HA usunie martwe encje |
| M3 | Z2M 2.14.4 publikuje w `bridge/info` tylko `pan_id` i `ext_pan_id`, **bez klucza sieci** | OK |
| M4 | EMS-ESP publikuje co około 10 s, rekuperator co około 27 s, liczniki Pro EM co około 5 s | OK; uwzględnić w retencji (etap 3) |

## 2. Node-RED: wszystkie zakładki

| Zakładka | Węzły | Stan i problemy | Działanie |
|---|---|---|---|
| Oswietlenie-kotlownia | 7 | N1–N4 z ustaleń 9.12 (brak filtra zmian, timer bez resetu) | poprawić |
| Oswietlenie-Spizarnia | 9 | **kopia kotłowni, te same błędy** | poprawić razem z kotłownią (jeden podprzepływ dla obu) |
| Global state | 12 | Osobna konfiguracja brokera `mqtt_monitor`, subskrypcja `shelly/#` i `zigbee2mqtt/#` (z zalewem BT), zapis do kontekstu globalnego, tabela w starym `node-red-dashboard` (wycofany, następca: FlowFuse Dashboard 2) | sprawdzić, kto używa tych zmiennych globalnych; zastąpić |
| Kuchnia-Led-prawy | 5 | przycisk Shelly → **TOGGLE**; aktywne debugi | przepisać na wzorzec (jawne ON/OFF ze stanu urządzenia) |
| Zaluzje | 19 | Pilot `pilot-kotlownia-zaluzje` + RPC po MQTT (`shelly/+/rpc`) z callbackami w kontekście globalnym. Pomysł z RPC po MQTT jest dobry i przyda się dla głowic. | przejrzeć przy audycie |
| Bawialnia - wlacznik dzieciecy | 6 | **Stary antywzorzec: TOGGLE + pętla retry + global** | przepisać na wzorzec |
| SM - wlacznik dzieciecy lampka dol | 8 | **jak wyżej** (remote3) | przepisać na wzorzec |
| Flow 3 | 19 | **Nieukończona automatyka oświetlenia salonu** (potwierdzone 10.12). Scena i auto-jasność: używa **integracji HA** (`select.salon_scene_mode`, `input_boolean.salon_auto_mode`, czujnik lux), węzeł `api-call-service` z akcją `open_valve` (wygląda na pomyłkę), wysyła na `shelly/oswietlenie-salon-szyna/set` (**Shelly Gen2+ nie ma takiego tematu**: polecenia idą przez `<prefiks>/rpc` albo `<prefiks>/command/...`). Nieuruchomione. | przeprojektować według Twojego opisu (plan 2.7 i 2.13) |
| Airpack4 | 191 | Rekuperator: Modbus TCP przez Elfin EW11, 92 funkcje, 69 opóźnień; publikuje `rekuperator/state/*` i własne discovery (nasłuchuje `homeassistant/status`). LWT `rekuperator/status` w głównej konfiguracji brokera ma tu sens, bo Node-RED jest mostem. Lepiej jednak wydzielić osobny status Node-RED. | osobny przegląd; działa, nie ruszać przed etapem 2 |
| Flow 4 | 0 | pusta | usunąć |
| Lazienka - wlacznik (on/off) | 6 | wzorzec docelowy | OK (aktywny debug) |
| SM - wlacznik biurko (on/off) | 7 | wzorzec docelowy | OK |
| SM - wlacznik lampa (on/off) | 7 | wzorzec docelowy; prefiks `oswietlenie-sypialniamala-lampa` to Shelly .75 (wyjaśnione 10.12) | OK |

Konfiguracje: 2 brokery (`mqtt_broker` z LWT rekuperatora, `mqtt_monitor`), serwer HA (integracja używana tylko we `Flow 3`), klient Modbus `Elfin EW11` 192.168.1.42:5001. W eksporcie nie ma haseł ani tokenów.

## 3. Home Assistant

- 1118 encji (419 `sensor`, 131 `number`, 126 `select`, 117 `binary_sensor`, 102 `switch`, 67 `update`). Dużo z nich ma stan `unavailable`: stare discovery EMS (M2) i część encji Shelly. To argument za czystą instalacją (etap 4).
- **W HA działają automatyzacje** (wbrew zasadzie „wszystko w Node-RED”):

| Automatyzacja | Stan | Co dalej |
|---|---|---|
| 🔔 Domofon dzwoni | **on** | przenieść do Node-RED razem z dzwonkiem (etap 2) |
| Rekuperator off due to PM2.5 level | **on** | przenieść do Node-RED (zakładka Airpack4) |
| Rekuperator on due to PM2.5 | **on** | jak wyżej |
| Shellies Discovery Gen2 | **on** | discovery Shelly po MQTT; sprawdzić, czy encje Shelly nie są zdublowane z natywną integracją |
| Remote Temp RC310 / Remote Temp - RC200 | off | wcześniejsze próby temperatury zdalnej; zastąpi je Node-RED (ogrzewanie) |
| Regulacja offsetu na piecu | off | jak wyżej |
| EMS ESP wymaga zrestartowania | off | zastąpi to alert w Node-RED |
| Podłogowe włącz | unavailable | usunąć |
| Shellies Announce Gen2 | off | – |

- Pomocnicze encje HA związane z ogrzewaniem: `sensor.temperature_average` („Temperatura średnia”), `sensor.average_mean_temperature`, `sensor.temperature_difference(_with_correction)` (niedostępne), `sensor.grzejniki_pozycja` (74%). Pokazują, że podobna logika była już próbowana w HA. W Node-RED zrobimy ją od nowa.
- `input_boolean.urlop` już istnieje (wejście dla trybu urlopowego).

## 4. Decyzje podjęte 10.12

| # | Decyzja |
|---|---|
| D1 | **28/17** w trybie room, z obniżonym `maxflowtemp` HC1. Później test krzywej pogodowej. |
| D2 | **Najpierw test emulacji pilota (RC100H) dla HC2.** Fallback, gdy czujniki nie odpowiadają (bateria, zasięg): wraca stara temperatura, czyli czujnik RC310 z korektą `intoffset` (około −1,5 K). Ograniczenie: korekta działa w zakresie ±3 K, a przy bardzo ciepłej ścianie (suszarka) to za mało. Dlatego fallback ma być tylko awaryjny. |
| D3 | **Harmonogramy głowic zostają w Shelly**, a Shelly sam steruje głowicami. Node-RED niczego nie obchodzi, tylko tłumaczy: HA → Node-RED → zapis do harmonogramu Shelly; odczyt Shelly → encje w HA. |
| D4 | **Watchdog w EMS-ESP (4a)**, do sprawdzenia, czy 3.8.6 ma potrzebne funkcje. |

## 5. Korekty i eksport Shelly (10.12, druga część)

- **Korekta: stan głowic jest w MQTT.** Bramki publikują `pos`, `target_C`, `current_C`, baterię i RSSI na `shelly/<bramka>/status/blutrv:<id>` (w zrzucie 300 s: 28 takich wiadomości, czyli co 40–60 s na głowicę). Wcześniej przeoczyłem ten temat i proponowałem odpytywanie przez RPC. Poprawione w `ogrzewanie-projekt.md` i `siec-i-bluetooth.md`.
- **Pokoje do średniej HC2:** sypialnia, sypialnia mała, bawialnia (potwierdzone). Termometry w salonie i łazience dół: diagnostyka.
- **AirGradient:** gabinet, sypialnia, salon, balkon; służą głównie do CO₂ i pyłów (plan 2.15).
- **Eksport Shelly (28 urządzeń, `exports/2026-12-10/shelly/`):** bez haseł i tokenów (sprawdzone). Najważniejsze:
  - `gniazdko-rack-gora` (.84, DS220 + HA + RPi4) po zaniku prądu startuje **wyłączone**. Pilne (plan 0.5).
  - Skaner BT dla HA (`aioshelly_ble_integration`) działa na .37, .56, .73, .77, .81: to źródło zalewu M1. HA uruchamia ten skrypt sam, więc wyłącza się go w opcjach integracji Shelly w HA, nie w urządzeniu.
  - Skrypt `shellies_discovery_gen2` na prawie wszystkich urządzeniach: co 30 s pełny stan na `status/rpc` (0,8 wiadomości/s).
  - i4 `akcje-salon-stol` (.71): skrypt „Żaluzje bawialnia” steruje żaluzjami .57 i .58 po HTTP (adresy wpisane na sztywno).
  - Bramki: `Schedule.List` pusty, więc harmonogramy głowic nie są zadaniami bramki. `Shelly.GetComponents` zwraca komponenty stronami (na .81: 8 z 37), a `Shelly.GetStatus` nie zawiera głowic. Skrypt eksportu poprawiony (pobiera wszystkie strony, bierze głowice z listy komponentów).
  - Lista zmian do zrobienia w urządzeniach: `siec-i-bluetooth.md` §2.2 (S1–S7).
- **Panel rekuperatora:** `exports/2026-12-10/homeassistant/airpack4_dashboard.yaml`. Wzorzec stylu dla etapu 4; brakuje grafiki `airpack4.svg`.

## 6. Wiedza z Twoich wcześniejszych rozmów i druga część eksportów (10.12)

- **Dokument [`wiedza-salon-airpack4.md`](wiedza-salon-airpack4.md)** (oświetlenie salonu v1, AirPack4 v8) dodany do repo bez zmian. Wnioski dla planu:
  - **Oświetlenie salonu v1** jest gotowe i przetestowane w symulacji, ale **nie jest wdrożone**: w eksporcie flowów z 10.12 nie ma jego zakładki, jest stary Flow 3. Mój wcześniejszy wpis „przeprojektować Flow 3 od zera” jest nieaktualny. Wdrażamy v1 (plan 2.7).
  - **AirPack4 v8** jest wdrożony (w eksporcie zakładka `Airpack4`, 191 węzłów). Otwarte punkty z §3.10–3.11 tamtego dokumentu trafiły do planu 2.13.
  - Przejmuję Twoje konwencje (plan, zasada 7): tematy `<moduł>/state|set|status`, wspólny will `nodered/status`, magazyn `persist`, łatki zamiast generowania flowów od nowa. Ogrzewanie dostaje tematy `ogrzewanie/...` zamiast proponowanych przeze mnie `dom/...`.
  - Kierunki już ustalone: alerty przez Telegram (D8), logi w tabeli `logs` w Supabase, komendy głosowe przez Ollamę, złożone zadania przez API Claude (etap 5).
  - Rozbieżność: §4 tamtego dokumentu opisuje lampę w sypialni małej z „Toggle + Retry” i stanem z `deviceStates`. Wdrożona zakładka `SM - wlacznik lampa` działa inaczej: czyta `shelly/oswietlenie-sypialniamala-lampa/status/switch:0` bezpośrednio. Ten Shelly (.75) ma jednak wyłączone „Generic status update over MQTT”, więc zakładka zna stan lampy tylko po starcie (`siec-i-bluetooth.md`, S4).
- **i4 `akcje-salon-stol` (.71):** nieużywane, skrypt „Żaluzje bawialnia” do usunięcia (S7).
- **Drugi eksport bramek BLU** zrobiła jeszcze stara wersja skryptu (bez stronicowania i bez harmonogramów). Treść jest taka sama jak w pierwszym, więc nie trafił do repo. Skrypt wypisuje teraz na starcie „zbierz-shelly v2”, żeby było widać, która wersja działa.
- **Harmonogramy głowic** (z dokumentacji Shelly): do 10 reguł w głowicy, `Trv.ListScheduleRules` i pokrewne przez `BluTrv.Call`. Szczegóły w `ogrzewanie-projekt.md` §3.
- **BTHome:** czujnik można dodać tylko do urządzenia Shelly Gen3 albo Pro. Lista urządzeń, zasięg i instrukcja: `siec-i-bluetooth.md` §3.4.

## 7. Wieczór 10.12: flowy, czujniki BTHome, nowy DHCP

- **Flowy w repo:** `nodered/salon-oswietlenie-v1.json` (do wdrożenia), `nodered/airpack4.json` (wdrożona wersja, wyciągnięta z eksportu). Przesłany `flows_airpack4_v8_step2.json` to wersja pośrednia (157 węzłów, bez funkcji specjalnych, progów bypassu i otwartych okien), więc trafił tylko do `exports/`. `global_state_shelly.json` jest już wdrożony (zakładka Global state, ale na brokerze `mqtt_monitor`).
- **Kto czyta `deviceStates`:** tabela w starym dashboardzie oraz zakładki „Bawialnia” i „SM lampka dół” (tylko lampy Zigbee). Część Shelly czyta wyłącznie tabela, więc subskrypcję `shelly/#` można usunąć bez skutków dla automatyki.
- **Czujniki BTHome:** sypialnia i sypialnia mała → .61, bawialnia → .77. Propozycja zapasowych: `siec-i-bluetooth.md` §3.4.
- **DHCP (23:03):** bramka rekuperatora jest teraz pod **.60** (była .225). Nadal dynamiczne: .37, .84, .103, .165, .173, DS220 (.22). Rezerwacja .9 usunięta, EMS-ESP stałe.
- **Eksport .81** znów ze starej wersji skryptu (8 z 37 komponentów). Przyczyna: zmiany są na gałęzi `claude/dreamy-noether-4jxodb`, nie na `main`.
- **Supabase** nie jest postawione: tabela `logs` trafi do własnej bazy (plan D5).

