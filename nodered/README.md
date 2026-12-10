# Flowy Node-RED

Każdy plik to jedna zakładka. Importuj przez Menu → Import. Pliki **nie zawierają** węzłów konfiguracyjnych `mqtt_broker` (`aef2564a59ab60e2`) ani `Elfin EW11` (`1ab285bb2ccb21cf`): odwołują się do istniejących (zasada 7 w `docs/plan.md`).

| Plik | Zakładka | Stan | Opis |
|---|---|---|---|
| `airpack4.json` | Airpack4 | **wdrożona** (wyciągnięta z eksportu z 10.12) | Rekuperator AirPack4 v8, 191 węzłów: `docs/wiedza-salon-airpack4.md` §3 |
| `salon-oswietlenie-v1.json` | Salon – oświetlenie | **niewdrożona** | Oświetlenie salonu v1: `docs/wiedza-salon-airpack4.md` §2. Kolejność wdrożenia w §2.13 tamtego dokumentu i w `docs/plan.md` (2.7). |

Wcześniejsze wersje i fragmenty (tylko do porównania) leżą w `exports/2026-12-10/node-red/`: pełny eksport `flows.json`, pośrednia wersja AirPack4 `flows_airpack4_v8_step2.json` (157 węzłów, bez funkcji specjalnych i progów bypassu) i `global_state_shelly.json` (już wdrożony w zakładce Global state).
