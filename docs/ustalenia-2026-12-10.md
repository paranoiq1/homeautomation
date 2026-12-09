# Ustalenia z drugiej partii eksportów (10.12.2026)

Pliki: `exports/2026-12-10/` (wszystkie flowy Node-RED, MQTT retained + 300 s ruchu, DHCP z UniFi, lista encji HA). Inwentaryzacja sieci, Shelly i BT jest w [`siec-i-bluetooth.md`](siec-i-bluetooth.md).

## 1. MQTT

| # | Ustalenie | Działanie |
|---|---|---|
| M1 | **Zalew wyników skanowania BT:** około 3,9 tys. wiadomości w 5 min (≈ 11/s) z 5 urządzeń Shelly (`oswietlenie-antresola`, `oswietlenie-salon-szyna`, `oswietlenie-sypialniamala-awaryjne`, `sterownik-antresola-bluetooth`, `zaluzje-salon-prawa`). To skrypt skanera Bluetooth dla HA, którego zdarzenia przy okazji idą do MQTT. Flow `Global state` subskrybuje `shelly/#` i przetwarza każdą z nich. | etap 2: czujniki na bramki BLU, mniej skanerów; w Node-RED subskrypcje bez `shelly/#` |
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
| Flow 3 | 19 | Scena i auto-jasność w salonie: używa **integracji HA** (`select.salon_scene_mode`, `input_boolean.salon_auto_mode`, czujnik lux), węzeł `api-call-service` z akcją `open_valve` (wygląda na pomyłkę), wysyła na `shelly/oswietlenie-salon-szyna/set` (**Shelly Gen2+ nie ma takiego tematu**: polecenia idą przez `<prefiks>/rpc` albo `<prefiks>/command/...`). Nieuruchomione. | przeprojektować według Twojego opisu (po MQTT, encje przez discovery z Node-RED) |
| Airpack4 | 191 | Rekuperator: Modbus TCP przez Elfin EW11, 92 funkcje, 69 opóźnień; publikuje `rekuperator/state/*` i własne discovery (nasłuchuje `homeassistant/status`). LWT `rekuperator/status` w głównej konfiguracji brokera ma tu sens, bo Node-RED jest mostem. Lepiej jednak wydzielić osobny status Node-RED. | osobny przegląd; działa, nie ruszać przed etapem 2 |
| Flow 4 | 0 | pusta | usunąć |
| Lazienka - wlacznik (on/off) | 6 | wzorzec docelowy | OK (aktywny debug) |
| SM - wlacznik biurko (on/off) | 7 | wzorzec docelowy | OK |
| SM - wlacznik lampa (on/off) | 7 | wzorzec docelowy; prefiks `oswietlenie-sypialniamala-lampa` należy do Shelly .75 (patrz niespójność nazw) | wyjaśnić, które urządzenie |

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
| D4 | brak odpowiedzi; zostaje rekomendacja (watchdog w EMS-ESP) |
