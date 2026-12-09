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

## Struktura

```
docs/       opisy, plan, projekty
exports/    surowe eksporty z systemów, katalog na każdą datę (bez sekretów)
tools/      skrypty do zbierania eksportów (uruchamiane w sieci domowej)
```

Docelowo dojdą katalogi z konfiguracją jako kodem (`nodered/`, `zigbee2mqtt/`, `homeassistant/`, `ems-esp/`).

## Zasada: żadnych sekretów w repo

Hasła, tokeny, klucze sieci Zigbee (`network_key`, link keys, `tclk_seed`), `flows_cred.json`, `secrets.yaml`, eksport ustawień EMS-ESP (zawiera hasła Wi-Fi i MQTT) trzymamy poza repo. Kopia koordynatora jest tu w wersji z usuniętymi kluczami (`*.redacted.json`).
