# Sieć, Shelly i Bluetooth: inwentaryzacja

Stan na 10.12.2026. Źródła: eksport DHCP z UniFi, zrzut MQTT (retained + 300 s ruchu), lista encji HA, eksport konfiguracji Shelly (28 urządzeń) i Twoje poprawki z 10.12. Surowe pliki: `exports/2026-12-10/`.

## 1. Infrastruktura (adresy stałe, chyba że zaznaczono)

| IP | Urządzenie | Uwagi |
|---|---|---|
| 192.168.1.40 | Raspberry Pi 4 (`rpi4-primary`) | Docker: Mosquitto, Z2M 2.14.4, Node-RED 4.0.9, Pi-hole |
| 192.168.1.41 | ZigStar UZG-01 (koordynator Zigbee) | `tcp://192.168.1.41:6638` |
| 192.168.1.42 | Elfin EW11 (RS485 → Wi-Fi) | **rekuperator ThesslaGreen AirPack4 300**, Modbus RTU przez TCP, port 5001, unit id 10; obsługuje go zakładka Node-RED `Airpack4` (v8, `wiedza-salon-airpack4.md` §3) |
| 192.168.1.43 | Home Assistant (HAOS) | osobny mini PC (MAC z puli Wyse, czyli prawdopodobnie terminal Dell Wyse) |
| 192.168.1.45 | EMS-ESP (`ems-esp`) | stała (od 10.12) |
| 192.168.1.22 | Synology DS220 | **dynamiczna** (zalecana stała: cel kopii i przyszła baza danych); model (+/j) nadal do potwierdzenia |
| 192.168.1.30 / .31 | Sonos (IKEA Symfonisk): salon, sypialnia | kandydaci na głośnik dzwonka |
| 192.168.1.7 | Smart Unifon (ESP8266) | domofon |
| 192.168.1.26–.29 | AirGradient ×4 (ONE, Open Air) | **głównie CO₂ i pyły (PM)**: gabinet, sypialnia, salon, balkon (Open Air, na zewnątrz). W HA: I-9PSL (ONE), O-1PP (Open Air) |
| 192.168.1.72, .80 | ZAMEL MEW-01 ×2 | liczniki energii |
| 192.168.1.11–.13 | Kamery Reolink: balkon, salon, schody | |
| 192.168.1.144, .182 | WLED ×2 | dynamiczne |
| 192.168.1.16, .17 | Sonoff Smart Wall Switch ×2 | |
| 192.168.1.6, .76, .83 | UniFi U6+ (Reku p13), U6+ (schowek), U6 IW | |
| 192.168.1.134 | UniFi USW Ultra | |

## 2. Shelly (28 urządzeń)

Pełna lista dla skryptu: `tools/shelly-ip.txt`. Stan z eksportu konfiguracji (`exports/2026-12-10/shelly/`) i Twoich poprawek z 10.12.

### 2.1. Stan po poprawkach z 10.12

- **Wszystkie 28 urządzeń publikują po MQTT** (broker 192.168.1.40:1883, polecenia przez MQTT włączone, `enable_control: true`).
- **Adresy** (DHCP z 10.12, 23:03): bramka `sterownik-rekuperator-bluetooth` przeniesiona z .225 na **.60** (stała). **Nadal dynamiczne:** .37 (`oswietlenie-sypialniamala-awaryjne`, bez nazwy w DHCP), .84 (`gniazdko-rack-gora`), .103, .165, .173 (gniazdka). W UniFi: klient → Settings → „Fixed IP Address”. Stara rezerwacja .9 („Piec gazowy”) zniknęła.
- Usunięte albo już nieistniejące: .63 (Dimmer 2, Gen1), .69, .79, .82. Adres .170 nie odpowiedział na eksport (to nie Shelly albo urządzenie jest wyłączone).
- MQTT włączone 10.12: .61 (`oswietlenie-sypialnia-lampa`), .68 (`oswietlenie-schowek-lampy`), .84 (`gniazdko-rack-gora`). .66 to `oswietlenie-kuchnia-wiszace` (miało MQTT).
- .75 to `oswietlenie-sypialniamala-lampa`; nazwa w DHCP poprawiona. Kolizja nazw z .82 zniknęła razem z .82.

### 2.2. Do poprawienia w urządzeniach

| # | IP | Urządzenie | Problem | Co zrobić |
|---|---|---|---|---|
| S1 | .84 | `gniazdko-rack-gora` (DS220, HA, RPi4) | **Po zaniku prądu startuje WYŁĄCZONE** (`initial_state: off`). Po każdym zaniku prądu NAS, HA i Pi zostają bez zasilania, dopóki ktoś ręcznie nie włączy gniazdka. | **Natychmiast:** Settings → Power on default → **ON**. Do rozważenia: zablokować wyłączanie z HA i Node-RED, UPS dla szafy (plan 0.5–0.6). |
| S2 | .173 | `gniazdko-kotlownia-pralka` | Brak nazwy urządzenia, stary firmware 1.2.3-matter22, po zaniku prądu OFF | nadać nazwę, zaktualizować firmware; stan po zaniku prądu zostawić OFF albo dać „przywróć ostatni” |
| S3 | .68, .75 | schowek-lampy, sypialniamala-lampa | Stary firmware (1.1.99, 1.3.3); .75 ma też stary `client_id` | zaktualizować; sprawdzić, czy Client ID = prefiks |
| S4 | **.75**, .61, .84 | sypialniamala-lampa, sypialnia-lampa, rack-gora | Wyłączone „Generic status update over MQTT” (`status_ntf`), więc brak tematów `status/<komponent>`. **Na .75 to psuje działanie:** zakładka `SM - wlacznik lampa` bierze stan lampy z `shelly/oswietlenie-sypialniamala-lampa/status/switch:0`, więc zna go tylko po starcie Node-RED i potem przełącza według nieaktualnego stanu. | włączyć, na .75 od razu |
| S5 | .37, .56, .73, .77, .81 | skanery BT dla HA | **Zalew wiadomości** `ble.scan_result`: około 13 wiadomości/s, 62% ruchu MQTT | plan 2.11 |
| S6 | .81 | bramka antresola | Firmware 1.7.4-beta1 (obie bramki), wyłączone skrypty „Blu” i „blegw” | skrypty usunąć, jeśli nieużywane; firmware: przejść na stabilny, gdy wyjdzie |
| S7 | .71 | i4 `akcje-salon-stol` | Skrypt „Żaluzje bawialnia” sterował .57 i .58 po HTTP. **i4 nie jest dziś do niczego używane** (Twoja informacja z 10.12). | **usunąć skrypt** (Scripts → „Żaluzje bawialnia” → Delete); wyłączyć też skrypt discovery; o dalszym losie i4 decyzja w planie (pytanie 20) |

### 2.3. Niespójności nazw (kosmetyka, bez wpływu na działanie)

Nazwa urządzenia inna niż prefiks MQTT: .59 (`oswietlenie-kuchnia-puste` / `oswietlenie-kuchnia-led`), .67 (`oswietlenie-kuchnia-szyna` / `oswietlenie-kuchnia`), .239 (`oswietlenie-przedpokoj-lampy` / `...-lampa`), .37 (nazwa z dopiskiem `_wyl`). Przy porządkowaniu (etap 2) ujednolicić według konwencji `<kategoria>-<pomieszczenie>-<urządzenie>`. Zmiana prefiksu wymaga poprawki flowów, które go używają.

### 2.4. Ustawienia MQTT (wzorzec dla nowych urządzeń Gen2+)

Settings → MQTT:
- serwer `192.168.1.40:1883`, użytkownik `mqtt_user`;
- **Client ID = prefiks** (unikalny);
- prefiks według konwencji `<kategoria>-<pomieszczenie>-<urządzenie>`;
- włączone: „RPC status notifications over MQTT” (zdarzenia przycisków w `events/rpc`) i „Generic status update over MQTT” (`status/<komponent>`).

### 2.5. Po co stałe adresy, skoro wszystko idzie po MQTT

Node-RED rozmawia z Shelly **wyłącznie po MQTT**: stan z `shelly/<prefiks>/status/...` i `events/rpc`, polecenia przez RPC po MQTT (`shelly/<prefiks>/rpc`, odpowiedź na własny temat Node-RED). Adres IP nie jest do tego potrzebny. Stały adres przydaje się w innych miejscach:
- skrypty na urządzeniach, które wołają inne urządzenia po HTTP (dziś po usunięciu skryptu z .71 nie zostaje żaden);
- skrypt eksportu `tools/zbierz-shelly.sh` i diagnostyka (strona WWW urządzenia);
- reguły zapory i VLAN (gdy IoT dostanie osobną sieć);
- fallbacki, które nie mogą zależeć od brokera na Pi (np. watchdog D4 rozmawiający z EMS-ESP po HTTP).

## 3. Bluetooth

Źródła: konfiguracja bramek BLU z eksportu Shelly, tematy `status/...` bramek w MQTT oraz dekodowanie reklam BTHome (pakietów rozgłoszeniowych czujników) w wynikach skanowania.

### 3.1. Głowice Shelly BLU TRV (4)

| Grzejnik | Bramka | Komponent | MAC | Nazwa w bramce | Zewnętrzny czujnik temperatury | Bateria |
|---|---|---|---|---|---|---|
| biuro (antresola) prawy | antresola (.81) | blutrv:200 | f8:44:77:25:5f:89 | grzejnik_prawy | bthomesensor:210 | **25%** |
| biuro (antresola) lewy | antresola (.81) | blutrv:201 | 28:68:47:fc:d4:00 | grzejnik_lewy | **brak**: reguluje według własnego czujnika przy grzejniku (zadana 15,5, odczyt 24,2) | 100% |
| łazienka góra | antresola (.81) | blutrv:202 | f8:44:77:20:8d:29 | (bez nazwy) | bthomesensor:216 | 76% |
| łazienka dół | rekuperator (.60) | blutrv:200 | f8:44:77:2d:02:fa | Shelly TRV łazienka dół | bthomesensor:206 (Shelly BLU H&T f8:44:77:2c:cc:3f, `bthomedevice:201`) | 62% |

Propozycja: głowicy „biuro lewy” przypisać ten sam zewnętrzny czujnik co „biuro prawy” (Shelly BLU H&T w biurze). Wtedy obie głowice w jednym pokoju regulują według jednej temperatury i nie walczą ze sobą. Pełne przypisanie czujników do pokoi da paginowany eksport bramek (patrz plan, E4).

### 3.2. Czujniki temperatury (BTHome)

| MAC | Nazwa BLE | Pomieszczenie (encja HA) | Bateria | Najlepszy odbiór (mediana z 5 min) | Rola |
|---|---|---|---|---|---|
| a4:c1:38:44:22:9e | ATC_44229E | sypialnia (`czujnik-sypialnia`) | 95% | salon-szyna (.77) −68 dBm | **średnia HC2** |
| a4:c1:38:74:20:0f | ATC_sypialniamala | sypialnia mała (`czujnik-sypialniamala`) | 66% | sypialniamala-awaryjne (.37, Gen2) −73 dBm | **średnia HC2** |
| a4:c1:38:a7:39:9b | ATC_bawialnia | bawialnia (`czujnik-bawialnia`) | **32%** | bramka antresola (.81) −73 dBm | **średnia HC2** |
| a4:c1:38:ca:c9:0f | ATC_salon | salon (`czujnik_salon`) | 100% | zaluzje-salon-prawa (.56, Gen2) −79 dBm | diagnostyka: porównanie z RC310 na ścianie kotłowni |
| a4:c1:38:ac:8d:2c | ATC_AC8D2C | łazienka dół (`czujnik-lazienkadol`) | 97% | salon-szyna (.77) i antresola (.73) −78 dBm | podgląd; porównanie z czujnikiem głowicy |
| 7c:c6:b6:96:ee:04 | SBHT-003C (Shelly BLU H&T) | biuro (`biuro_sensor_ht`) | 96% | bramka antresola −61 dBm | czujnik głowic w biurze |
| f8:44:77:1d:c5:cf | SBHT-203C (Shelly BLU H&T) | ? (prawdopodobnie łazienka góra) | 76% | antresola −51 dBm | czujnik głowicy |
| f8:44:77:2c:cc:3f | SBHT-203C (Shelly BLU H&T) | łazienka dół | 92% | antresola −69 dBm | czujnik głowicy łazienka dół (bramka .60) |

Czujniki ATC to termometry Xiaomi z firmware pvvx, nadające w BTHome. Pola `opening` i `power` w ich pakietach to nieużywane wejście firmware, a nie czujnik okna.

### 3.3. Jak dane BT trafiają do MQTT

- **Głowice: są w MQTT.** Bramka publikuje pełny stan każdej głowicy na `shelly/<bramka>/status/blutrv:<id>`, przy każdym nowym odczycie, w praktyce co 40–60 s. Przykład (łazienka dół): `{"id":200,"target_C":20.9,"current_C":20.9,"pos":100,"connected":true,"rssi":-50,"battery":63,"last_updated_ts":...,"fw_ver":"v1.2.10"}`. `pos` to położenie zaworu w %. Node-RED po prostu subskrybuje te tematy; odpytywanie przez RPC nie jest potrzebne.
- **Czujniki sparowane z bramką** (H&T przy głowicach): wartości na `shelly/<bramka>/status/bthomesensor:<id>` (publikowane przy zmianie), bateria i RSSI na `status/bthomedevice:<id>`.
- **Czujniki ATC (sypialnia, sypialnia mała, bawialnia, salon, łazienka dół):** dziś widzi je tylko HA, przez skanery BT w Shelly. Do MQTT trafiają jedynie surowe pakiety w zalewie `ble.scan_result`. Żeby Node-RED miał gotowe temperatury, trzeba je **dodać jako urządzenia BTHome** do urządzeń Shelly Gen3, które je słyszą (§3.4, plan 1.3). Plan B: skrypt BLE na urządzeniu Shelly Gen2 w pobliżu, który dekoduje tylko te adresy MAC i publikuje gotowe wartości.
- **Zalew `ble.scan_result`:** patrz plan 2.11.

### 3.4. Dodawanie czujników BTHome (plan 1.3)

Czujnik BTHome można dodać tylko do urządzenia Shelly **Gen3 albo Pro**. Starsze Plus (Gen2) nie mają komponentu BTHome. Wartości dodanego czujnika urządzenie publikuje na `shelly/<prefiks>/status/bthomesensor:<id>`, więc dla Node-RED nie ma znaczenia, które urządzenie go „trzyma”. Liczy się tylko zasięg.

Urządzenia, które mogą przyjąć czujnik: bramki BLU .81 (antresola) i .60 (przy rekuperatorze; do 10.12 pod .225), Dimmer Gen3 .61 (sypialnia) i .77 (salon), 1 Mini Gen3 .66 (kuchnia) i .239 (przedpokój), Plug S Gen3 .84, .103, .165, .173, Pro EM .74 i .78 (w rozdzielni, słaby kandydat).

Siła sygnału (mediana z 5 min zrzutu, z urządzeń, które skanują dla HA; .61, .60 i gniazdka nie skanują, więc dla nich brak pomiaru):

| Czujnik | Najlepszy odbiór na urządzeniu Gen3 | Najlepszy odbiór w ogóle | Propozycja |
|---|---|---|---|
| sypialnia `ATC_44229E` | .77 salon-szyna −68 dBm | to samo | **.61** (dimmer w tym samym pokoju), w razie problemów .77 |
| bawialnia `ATC_bawialnia` | .81 bramka antresola −73 dBm | to samo | **.81** |
| sypialnia mała `ATC_sypialniamala` | .77 −82 dBm | .37 (Plus 1, Gen2) −73 dBm | do testu: najpierw .61, potem .77. −82 dBm wystarczy, jeśli dochodzi choć część pakietów |
| salon `ATC_salon` (diagnostyka) | .77 −82 dBm | .56 (Gen2) −79 dBm | .77 |
| łazienka dół `ATC_AC8D2C` (podgląd) | .77 −78 dBm | to samo | .77 albo .60 |

**Stan 10.12 wieczorem:** `czujnik-sypialnia` i `czujnik-sypialniamala` są dodane do .61 (`oswietlenie-sypialnia-lampa`), `czujnik-bawialnia` do .77 (`oswietlenie-salon-szyna`).

**Zapasowe podpięcie** (ten sam czujnik dodany do drugiego urządzenia; oba publikują, Node-RED rozpoznaje czujnik po adresie MAC i bierze najświeższy odczyt):

| Czujnik | Główne | Zapasowe | Dlaczego |
|---|---|---|---|
| `czujnik-bawialnia` | .77 | **.81** (bramka antresola) | najlepszy odbiór ze wszystkich urządzeń: −73 dBm |
| `czujnik-sypialnia` | .61 | **.77** | −68 dBm; bramka .81 słyszy go słabo (−85 dBm, 9 pakietów w 5 min) |
| `czujnik-sypialniamala` | .61 | **.77** | −82 dBm; bramka .81 **nie słyszała go wcale** w 5-minutowym zrzucie |
| `czujnik_salon` (diagnostyka) | **.77** | niepotrzebne | z urządzeń Gen3 słyszy go dobrze tylko .77 (−82 dBm); .81 słabo (−88 dBm, 9 pakietów) |

**Bramka rekuperatora (.60) jako zapas dla sypialni:** technicznie można (bramka BLU Gen3 przyjmuje BTHome), ale z .60 nie ma pomiaru, bo nie skanuje dla HA. Głowica łazienki dół ma do niej −50 dBm, więc bramka stoi blisko łazienki dół. Sprawdzenie zajmuje minutę: w panelu .60 uruchomić wyszukiwanie BTHome (niżej, krok 1) i odczytać siłę sygnału `ATC_44229E` i `ATC_sypialniamala`. Jeśli .60 słyszy czujnik lepiej niż .77 (sypialnia −68 dBm, sypialnia mała −82 dBm), zapas na .60; jeśli gorzej, zostaje .77. Orientacyjnie: powyżej −80 dBm dobrze, −80 do −88 działa z gubieniem części pakietów (przy temperaturze pokoju to nie szkodzi), poniżej −90 nie.

**W panelu WWW urządzenia** (np. `http://192.168.1.61`):
1. Components → przy „Bluetooth (BTHome) devices” kliknąć **„+”**. Urządzenie przez około 30 s szuka urządzeń BTHome.
2. Na liście czujnik pojawi się pod nazwą BLE (np. `ATC_44229E`), z siłą sygnału. Wybrać go i nazwać według konwencji, np. `czujnik-sypialnia`.
3. Potem „Configure”: zaznaczyć temperaturę (i ewentualnie wilgotność).
4. Sprawdzenie: po kilku minutach w Components jest aktualna temperatura, a w MQTT pojawia się `shelly/<prefiks>/status/bthomesensor:<id>`.

Jeśli czujnik nie pojawi się na liście, to albo urządzenie go nie słyszy (spróbować innego z tabeli), albo nie przyjmuje czujnika BTHome innej firmy. Dokumentacja Shelly pokazuje tylko urządzenia Shelly, ale zgłasza też dane nieszyfrowane, więc powinno działać. Termometry nadają w BTHome v2 bez szyfrowania (sprawdzone na zrzucie).

**To samo przez RPC** (gdyby panel nie pozwalał), na `http://<ip>/rpc`:
1. `BTHome.StartDeviceDiscovery` `{"duration":30}`: zdarzenia `device_discovered` z `addr`, `local_name`, `rssi`.
2. `BTHome.AddDevice` `{"config":{"addr":"a4:c1:38:44:22:9e","name":"czujnik-sypialnia"}}` → `{"added":"bthomedevice:2xx"}`.
3. `BTHomeDevice.GetKnownObjects` `{"id":2xx}`: jakie obiekty urządzenie widzi w pakietach.
4. `BTHome.AddSensor` `{"config":{"addr":"a4:c1:38:44:22:9e","obj_id":2,"idx":0,"name":"temperatura"}}`. W pvvx: `obj_id` 2 = temperatura, 3 = wilgotność, 1 = bateria. Dokumentacja raz pisze `idx`, raz `obj_idx`; sprawdzić na urządzeniu.
