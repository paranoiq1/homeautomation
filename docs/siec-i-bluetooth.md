# Sieć, Shelly i Bluetooth: inwentaryzacja

Stan na 10.12.2026, około 00:10. Źródła: eksport DHCP z UniFi, zrzut MQTT (retained + 300 s ruchu), lista encji HA. Surowe pliki: `exports/2026-12-10/`.

## 1. Infrastruktura (adresy stałe, chyba że zaznaczono)

| IP | Urządzenie | Uwagi |
|---|---|---|
| 192.168.1.40 | Raspberry Pi 4 (`rpi4-primary`) | Docker: Mosquitto, Z2M 2.14.4, Node-RED 4.0.9, Pi-hole |
| 192.168.1.41 | ZigStar UZG-01 (koordynator Zigbee) | `tcp://192.168.1.41:6638` |
| 192.168.1.42 | Elfin EW11 (RS485 → Wi-Fi) | **rekuperator Thessla Green AirPack4**, Modbus TCP, port 5001; obsługuje go zakładka Node-RED `Airpack4` |
| 192.168.1.43 | Home Assistant (HAOS) | MAC z puli Wyse, czyli prawdopodobnie terminal Dell Wyse |
| 192.168.1.45 | EMS-ESP (`ems-esp`) | **dzierżawa dynamiczna**, zalecana stała |
| 192.168.1.9 | „Piec gazowy (EMS ESP Gateway)” | stała rezerwacja, inny MAC niż obecny EMS-ESP; stara bramka? do wyjaśnienia lub usunięcia |
| 192.168.1.22 | Synology DS220 | dynamiczna; model (+/j) nadal do potwierdzenia |
| 192.168.1.30 / .31 | Sonos (IKEA Symfonisk): salon, sypialnia | kandydaci na głośnik dzwonka |
| 192.168.1.7 | Smart Unifon (ESP8266) | domofon |
| 192.168.1.26–.29 | AirGradient ×4 (ONE, Open Air) | temperatura, wilgotność, CO₂, PM. W HA: I-9PSL (ONE), O-1PP (Open Air, zewnętrzny) |
| 192.168.1.72, .80 | ZAMEL MEW-01 ×2 | liczniki energii |
| 192.168.1.11–.13 | Kamery Reolink: balkon, salon, schody | |
| 192.168.1.144, .182 | WLED ×2 | dynamiczne |
| 192.168.1.16, .17 | Sonoff Smart Wall Switch ×2 | |
| 192.168.1.6, .76, .83 | UniFi U6+ (Reku p13), U6+ (schowek), U6 IW | |
| 192.168.1.134 | UniFi USW Ultra | |

## 2. Shelly (33 adresy w DHCP)

Pełna lista dla skryptu: `tools/shelly-ip.txt`. Stan MQTT ustalony z ruchu i z tematów `shelly/<prefiks>/online`.

### 2.1. Publikują po MQTT (25)

Bramki BLU: `sterownik-antresola-bluetooth` (.81), `sterownik-rekuperator-bluetooth` (.225, dynamiczna).
Żaluzje (8): `zaluzje-sypialniamala` (.51), `-sypialnia-lewa` (.52), `-sypialnia-srodkowa` (.53), `-sypialnia-prawa` (.54), `-salon-lewa` (.55), `-salon-prawa` (.56), `-bawialnia-lewa` (.57), `-bawialnia-prawa` (.58).
Oświetlenie: `oswietlenie-sypialniamala-awaryjne` (.37), `oswietlenie-kuchnia-led` (.59), `oswietlenie-kuchnia` (.67), `oswietlenie-antresola` (.73), `oswietlenie-sypialniamala-lampa` (**.75**, patrz 2.3), `oswietlenie-salon-szyna` (.77), oraz bez dopasowanego IP: `oswietlenie-salon-stol` (prawdopodobnie .70), `akcje-salon-stol` (prawdopodobnie .71, i4), `oswietlenie-przedpokoj-lampa` (prawdopodobnie .239), `oswietlenie-kuchnia-wiszace` (jeden z 1 Mini Gen3: .66, .68 albo .69).
Gniazdka: `gniazdko-antresola-rekuperator` (.103), `gniazdko-kotlownia-suszarka` (.165), `gniazdko-kotlownia-pralka` (.173).
Liczniki: `licznik-rozdzielnia-prad_1` (.74), `licznik-rozdzielnia-prad_2` (.78).

### 2.2. Nie publikują po MQTT (do włączenia)

| IP | Model | Nazwa w DHCP | Uwagi |
|---|---|---|---|
| 192.168.1.61 | Dimmer Gen3 | oświetlenie-sypialnia-lampa | dynamiczna; nazwa jak .79 |
| 192.168.1.63 | Dimmer 2 (**Gen1**) | Shelly dimmer - Salon | w Gen1 włączenie MQTT wyłącza Shelly Cloud; inne tematy (`shellies/...`) |
| 192.168.1.79 | Plus 1 | oswietlenie-sypialnia-lampa | nazwa jak .61 |
| 192.168.1.82 | Plus 1 | oswietlenie-sypialniamala-lampa | **kolizja nazw z .75**, patrz 2.3 |
| 192.168.1.84 | Plug S Gen3 | (bez nazwy) | dynamiczna |
| 2 z 3: .66 / .68 / .69 | 1 Mini Gen3 | (bez nazwy) / schowek-lampy / kuchnia-lampki | jeden z nich to `oswietlenie-kuchnia-wiszace` (ma MQTT). Sprawdź w Settings → MQTT, który. |
| 192.168.1.170 | ? | brak nazwy hosta | MAC z puli Shelly; może to Shelly |

### 2.3. Niespójności nazw

- **.75** (Plus 2PM, w DHCP „oswietlenie-salon-ledy”) publikuje jako `oswietlenie-sypialniamala-lampa`, a **.82** (Plus 1, w DHCP „oswietlenie-sypialniamala-lampa”) nie publikuje wcale. Z tego prefiksu korzysta flow `SM - wlacznik lampa` (pilot remote1). Przed włączeniem MQTT na .82 trzeba ustalić, które urządzenie fizycznie steruje lampą w sypialni małej. Inaczej dwa urządzenia będą publikować pod tym samym prefiksem.
- .59: w DHCP „kuchnia-pusty”, w MQTT `oswietlenie-kuchnia-led`, w HA `oswietlenie_kuchnia_puste`.
- .61 i .79: ta sama nazwa „oswietlenie-sypialnia-lampa” (dimmer i Plus 1).
- 8 urządzeń Shelly ma dzierżawę dynamiczną (.37, .61, .66, .84, .103, .165, .173 i **bramka BLU .225**). Dla MQTT to bez znaczenia, ale bramki BLU i EMS-ESP powinny mieć stałe adresy.

### 2.4. Ustawienia MQTT do włączenia (Gen2+)

Settings → MQTT:
- serwer `192.168.1.40:1883`, użytkownik `mqtt_user`;
- **Client ID = prefiks** (unikalny);
- prefiks według konwencji `<kategoria>-<pomieszczenie>-<urządzenie>`;
- włączone: „RPC status notifications over MQTT” (zdarzenia przycisków w `events/rpc`) i „Generic status update over MQTT” (`status/<komponent>`).

## 3. Bluetooth

Odczyt z reklam BTHome (pakiety rozgłoszeniowe czujników) w wynikach skanowania Shelly. Przypisanie do encji HA po zgodnych wartościach temperatury.

### 3.1. Głowice Shelly BLU TRV (4)

| MAC | Nazwa BLE | Grzejnik | Bramka | Komponent | Bateria | Zawór (HA) |
|---|---|---|---|---|---|---|
| 28:68:47:fc:d4:00 | SBTR-EUD400 | antresola (biuro) lewy | antresola (.81) | blutrv:201 | 100% | 0% |
| f8:44:77:25:5f:89 | SBTR-EU5F89 | antresola (biuro) prawy | antresola (.81) | blutrv:200 | **25%** | 0% |
| f8:44:77:20:8d:29 | SBTR-EU8D29 | łazienka góra | antresola (.81) | blutrv:202 | 77% | 6% |
| f8:44:77:2d:02:fa | SBTR-EU02FA | łazienka dół | rekuperator (.225) | blutrv:200 | 63% | 68% |

Przypisanie MAC do grzejnika wynika z poziomów baterii. Potwierdzi je eksport z bramek.

### 3.2. Czujniki temperatury (BTHome)

| MAC | Nazwa BLE | Pomieszczenie (encja HA) | Bateria | Najlepszy odbiór |
|---|---|---|---|---|
| a4:c1:38:44:22:9e | ATC_44229E | sypialnia (`czujnik-sypialnia`) | 95% | salon-szyna −66 dBm |
| a4:c1:38:74:20:0f | ATC_sypialniamala | sypialnia mała (`czujnik-sypialniamala`) | 66% | antresola −76 dBm |
| a4:c1:38:a7:39:9b | ATC_bawialnia | bawialnia (`czujnik-bawialnia`) | **32%** | salon-szyna −73 dBm |
| a4:c1:38:ca:c9:0f | ATC_salon | salon (`czujnik_salon`) | 100% | salon-szyna −79 dBm |
| a4:c1:38:ac:8d:2c | ATC_AC8D2C | łazienka dół (`czujnik-lazienkadol`) | 97% | antresola −77 dBm |
| 7c:c6:b6:96:ee:04 | SBHT-003C (Shelly BLU H&T) | biuro (`biuro_sensor_ht`) | 96% | bramka antresola −61 dBm |
| f8:44:77:1d:c5:cf | SBHT-203C (Shelly BLU H&T) | ? | 76% | antresola −51 dBm |
| f8:44:77:2c:cc:3f | SBHT-203C (Shelly BLU H&T) | ? | 92% | antresola −69 dBm |

Czujniki ATC to termometry Xiaomi z firmware pvvx, nadające w BTHome. Pola `opening` i `power` w ich pakietach to nieużywane wejście firmware, a nie czujnik okna.

### 3.3. Jak dane BT trafiają do HA dziś, a jak powinny do Node-RED

- **Dziś:** HA używa 5 urządzeń Shelly jako skanerów Bluetooth (skrypt emituje `ble.scan_result`). Te zdarzenia przy okazji lecą do MQTT: **około 11 wiadomości na sekundę**, ponad połowa całego ruchu. HA dekoduje czujniki u siebie, więc w MQTT nie ma gotowych temperatur, tylko surowe pakiety.
- **Głowice:** bramki publikują w MQTT tylko `last_updated_ts`, `packet_id`, `rssi`. Położenie zaworu i temperatury HA pobiera przez natywną integrację Shelly (RPC).
- **Propozycja:**
  1. czujniki pokojowe dla HC2 sparować z bramką BLU jako urządzenia BTHome; bramka sama opublikuje dekodowane wartości (`bthomesensor:<id>`) w MQTT;
  2. położenie zaworów i stan głowic Node-RED odczytuje przez **RPC po MQTT** (`BluTrv.GetRemoteStatus` na temat `<prefiks bramki>/rpc`), co 1–2 min;
  3. po przeniesieniu czujników na bramki ograniczyć liczbę skanerów BT w HA albo wyłączyć je, co usunie zalew wiadomości.
