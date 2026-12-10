# homeautomation

Dokumentacja, plan i konfiguracje automatyki domu: Zigbee2MQTT, Node-RED, Home Assistant, Buderus + EMS-ESP, Shelly.

## Od czego zacząć

| Plik | Co zawiera |
|---|---|
| [`docs/plan.md`](docs/plan.md) | **Plan etapów**, zasady, decyzje do podjęcia, pytania otwarte, lista potrzebnych eksportów |
| [`docs/ogrzewanie-projekt.md`](docs/ogrzewanie-projekt.md) | Projekt automatyzacji ogrzewania (priorytet 1) |
| [`docs/wiedza.md`](docs/wiedza.md) | Baza wiedzy: architektura, Zigbee, Node-RED, Buderus/EMS-ESP, HA |
| [`docs/ustalenia-2026-12-09.md`](docs/ustalenia-2026-12-09.md) | Co wynika z eksportów (EMS-ESP, Z2M, Node-RED) |
| [`docs/zigbee-urzadzenia.md`](docs/zigbee-urzadzenia.md) | Inwentaryzacja urządzeń Zigbee i rozbieżności |
| [`docs/siec-i-bluetooth.md`](docs/siec-i-bluetooth.md) | Adresy IP, Shelly (stan i lista poprawek), głowice i czujniki Bluetooth, droga danych BT do MQTT |
| [`docs/wiedza-salon-airpack4.md`](docs/wiedza-salon-airpack4.md) | Twoja wiedza z wcześniejszych rozmów: oświetlenie salonu v1, rekuperator AirPack4 v8, panel |
| [`docs/ustalenia-2026-12-10.md`](docs/ustalenia-2026-12-10.md) | Audyt wszystkich flowów Node-RED, MQTT, automatyzacje w HA, eksport Shelly, decyzje D1–D4 |

## Struktura

```
docs/       opisy, plan, projekty
exports/    surowe eksporty z systemów, katalog na każdą datę (bez sekretów)
tools/      skrypty do zbierania eksportów (uruchamiane w sieci domowej)
nodered/    flowy Node-RED, jedna zakładka na plik (opis w nodered/README.md)
```

Docelowo dojdą katalogi z konfiguracją jako kodem (`zigbee2mqtt/`, `homeassistant/`, `ems-esp/`).

## Zasada: żadnych sekretów w repo

Hasła, tokeny, klucze sieci Zigbee (`network_key`, link keys, `tclk_seed`), `flows_cred.json`, `secrets.yaml`, eksport ustawień EMS-ESP (zawiera hasła Wi-Fi i MQTT) trzymamy poza repo. Kopia koordynatora jest tu w wersji z usuniętymi kluczami (`*.redacted.json`).
