# Dom: automatyka, Zigbee, ogrzewanie Buderus. Baza wiedzy

Stan na 9 grudnia 2026 (wieczorem uzupełniony o odpowiedzi na pytania i eksporty, patrz `ustalenia-2026-12-09.md`). Zebrane z rozmów o konfiguracji domu. Rzeczy oznaczone **[do weryfikacji]** to ustalenia, których ostateczny stan nie jest potwierdzony.

> Hasła i tokeny trzymaj poza repo (np. w `secrets.yaml`, `.env` albo w menedżerze haseł). W tym dokumencie ich nie ma celowo.

---

## 1. Architektura w skrócie

| Element | Rola | Gdzie |
|---|---|---|
| Raspberry Pi 4 | Host dla Dockera: Mosquitto, Zigbee2MQTT, Node-RED, Pi-hole (nieskonfigurowany) | `192.168.1.40` |
| Mosquitto | Broker MQTT, wspólny dla wszystkiego; w Dockerze kontener `mqtt` (tak go widzą Z2M i Node-RED) | `192.168.1.40:1883` |
| Zigbee2MQTT | Sieć Zigbee, 35 urządzeń (patrz `zigbee-urzadzenia.md`); Z2M **2.14.4** (herdsman 11.3.0, frontend windfront 2.15.5) | Pi4, frontend `http://192.168.1.40:8080` |
| Node-RED | **Wszystkie automatyzacje**, wersja 4.0.9 | `http://192.168.1.40:1880` |
| Home Assistant | Interfejs, encje, historia (automatyzacje są w Node-RED, nie w HA). HAOS: Core 2025.1.4, Supervisor 2026.06.2, OS 14.2. Docelowo nowa instalacja w Dockerze. | `192.168.1.43` (prawdopodobnie terminal Dell Wyse) |
| Koordynator Zigbee | ZigStar **UZG-01** (CC2652P7), po LAN, `tcp://192.168.1.41:6638` | kotłownia, przy gniazdku (kabli nie przenosimy) |
| EMS-ESP (bramka EMS) | Odczyt i sterowanie kotłem Buderus przez MQTT, firmware 3.8.6 | `192.168.1.45` |
| Shelly | Przekaźniki/wejścia przez MQTT; głowice **Shelly BLU TRV** (Bluetooth) przez bramkę BLU | prefiks `shelly/...` |
| Sieć | UniFi (punkty dostępowe U6+), żaden AP nie pracuje na kanale 1 w 2,4 GHz | — |
| Rekuperator | **Thessla Green AirPack4**, Modbus TCP przez Elfin EW11; obsługuje go Node-RED (zakładka `Airpack4`), publikuje `rekuperator/state/*` i własne discovery. Jedyna ładna karta w HA. | EW11: `192.168.1.42:5001` |
| Bramki Shelly BLU | `sterownik-antresola-bluetooth` (.81) i `sterownik-rekuperator-bluetooth` (.225); 4 głowice BLU TRV i czujniki BT | patrz `siec-i-bluetooth.md` |
| Pozostałe | Synology DS220 (.22, Docker), kamery Reolink (.11–.13), Sonos Symfonisk salon/sypialnia (.30/.31), AirGradient ×4 (.26–.29), liczniki ZAMEL MEW-01 i Shelly Pro EM, Smart Unifon (domofon, .7), Tailscale, ESPHome | pełna lista: `siec-i-bluetooth.md` |

Zasada ogólna: urządzenia rozmawiają przez MQTT, Node-RED subskrybuje i publikuje na brokerze, a HA tylko wyświetla to, co dostaje przez MQTT discovery.

Node-RED: ID konfiguracji brokera MQTT używanej we flowach to `aef2564a59ab60e2` (nazwa `mqtt_broker`, host `mqtt`, port 1883). Nowe flowy importowane z JSON powinny wskazywać na ten sam broker. Uwaga: ta konfiguracja ma ustawiony Last Will na `rekuperator/status` = `offline` (retain), patrz ustalenia N5.

Kopie zapasowe: obecnie tylko HA (Google Drive). Pi4 (Node-RED, Z2M, Mosquitto) **nie ma kopii**. To zadanie 0.2 w `plan.md`.

---

## 2. Zigbee / Zigbee2MQTT

### Sprzęt i radio

- **Koordynator:** UZG-01, chip CC2652P7, firmware Koenkk `20240710` (stabilny). Nowszy istnieje (`CC1352P7_coordinator_20250321`), ale aktualizacja jest opcjonalna.
  - Dla UZG-01 v0.2+ z CC2652P7 właściwy plik firmware ma w nazwie **`CC1352P7`** (to ten sam chip, bez pasma sub-GHz). Pliki `CC1352P2_CC2652P_…` i `CC2652R…` **nie są** dla tego koordynatora.
  - Przy aktualizacji: zatrzymaj Z2M, zrób kopię `coordinator_backup.json`, `configuration.yaml`, `database.db`. Z2M odtworzy sieć z kopii, więc urządzeń nie trzeba parować ponownie.
- **Moc nadawania:** `transmit_power: 20` w `configuration.yaml` Z2M (sekcja `advanced`). Chip z „P” ma mocny wzmacniacz, więc 20 dBm jest dostępne. Większa moc pomaga tylko w jedną stronę: koordynator dalej „krzyczy”, ale nie słyszy lepiej.
- **Kanał Zigbee:** 11. Najbliższy punkt dostępowy UniFi też jest na kanale 11 w 2,4 GHz (Zigbee 11 to około 2405 MHz, Wi-Fi 11 to około 2462 MHz, więc się nie nakładają).
- **ZeroStack (SMLIGHT):** nie dla UZG-01. Jest podpisany pod sprzęt SMLIGHT, a do tego rozwiązuje problemy przepustowości przy 50–300 urządzeniach, a nie słabego zasięgu.
- **Router z anteną:** Sonoff **ZBDongle-E** (grudzień 2026) z firmware **Zigbee Router**, wgrany flasherem Itead (`dongle.sonoff.tech`, w Chrome/Edge). Docelowo zasilany z ładowarki USB przez krótki przedłużacz, antena pionowo, w korytarzu między kotłownią a małą sypialnią. **Stan 9.12: sparowany jako `sterownik-router-zigbee` (`0xc02cedfffe30aee4`), obecnie odłączony, czeka na montaż.** Po montażu sprawdzić, czy trasy z małej sypialni idą przez niego.
  - Na Linuksie ZBDongle-E ma układ CH340, a użytkownik musi być w grupie `dialout`.
  - Firmware E i P **nie są** wymienne (różne chipy).

### Historia: ConBee → UZG-01 i „duchy” w sieci

- Wcześniej koordynatorem był **ConBee2** (adres `0x00212effff09aa31`), a Z2M działał jako dodatek HA. Ten dodatek usunięto. Obecny Z2M to osobna instalacja z tym samym kluczem sieci.
- Skutek: część modułów Tuya była nadal w sieci (jako routery), ale nowy Z2M ich nie znał. Nie dostawały potwierdzeń i ponawiały wiadomości w kółko, zalewając sieć. Do tego miały powiązania raportów (bind) ustawione na adres starego ConBee.
- **Naprawa:** Permit join na „All”, wyłączenie bezpiecznika obwodu na około 10 s, ponowne dołączenie i nadanie starej nazwy. Resetu moduł wymaga tylko wtedy, gdy się nie pojawi.
- Stare nazwy znalezione w danych starego dodatku (`zigbee2mqtt/` w katalogu konfiguracji HA):

| IEEE | Nazwa |
|---|---|
| `0xa4c138c64a72759f` | gniazdka kotłownia szafa rack i a/v (sugerowana nowa nazwa: `gniazdko-kotlownia-rack`) |
| `0xa4c138c23228f7ac` | dzwonek, teraz `przedpokoj-dzwonek` |
| `0xa4c1384fd24d4bbb` | gniazdko kuchnia obok lodówki |
| `0xa4c138bb6a6cc3d3` | kuchnia wentylacja |
| `0xa4c1389071171869` | gniazdko zmywarka |
| `0xa4c138eb6d87dd72` | ściemniacz salon led (nieaktualny wpis) |

### Znane problemy (stan na 9.12.2026)

- **Stan bieżący:** `przedpokoj-dzwonek` już nie zasypuje sieci. Lampy AwoX usunięte. Do naprawy zostały stare moduły obok lodówki (`0xa4c1384fd24d4bbb`) i zmywarki (`0xa4c1389071171869`). **Oba czujniki jasności Xiaomi** (indoor i outdoor) są poza siecią: indoor nie chce się sparować z koordynatorem.
- Głośny dzwonek jest odłączony (pies). Moduł dzwonka (wejście monostabilne) ma sterować powiadomieniami: po 19:00 tylko powiadomienie, w dzień melodia na głośniku, powiadomienie albo dzwonienie na telefon (plan, etap 2).

Historia problemów:

- **`przedpokoj-dzwonek`** wysyłał około 5 wiadomości na sekundę w prywatnym klastrze Tuya (57344). Z2M loguje `Failed to parse frame: Read for '2' not available`, czyli nie umie sparsować ramki, nie potwierdza jej, a moduł ponawia. Opcje: bezpiecznik, zwykłe **Remove** (nie Force), jeśli niepotrzebny w Zigbee, albo zgłoszenie na GitHub Z2M lub własny konwerter.
- **Lampy w przedpokoju** (`lampa1–3`, żarówki AwoX) są odcinane włącznikiem. Żarówki Zigbee działają jako routery, więc znikający router psuje trasy. Decyzja: usunąć z sieci zwykłym **Remove przy zapalonym świetle**. Force remove przy zgaszonym świetle tworzy kolejnego „ducha”.
- **Czujnik lux indoor (Xiaomi)** gubił się przy łączeniu przez routery Tuya. Urządzenia Xiaomi na baterie są znane z niezgodności z routerami innych marek.
- Moduły kuchenne (obok lodówki, wentylacja, zmywarka) przed dodaniem wysyłały każdą wiadomość 5 razy (brak potwierdzeń). Po dodaniu do Z2M problem znika.

### Diagnostyka

- **LQI z ConBee i z koordynatorów TI nie są porównywalne.** 60–90 na TI może odpowiadać około 170 na ConBee. Lepsza miara to brak `Timeout` w logach Z2M i natychmiastowa reakcja urządzeń.
- Lokalizacja koordynatora w kotłowni (metal, piec, rury, skraj domu) to najbardziej prawdopodobna przyczyna słabszego zasięgu. UZG-01 obsługuje **PoE**, więc można go przenieść w centralne miejsce jednym kablem.
- Przydatne:
  ```bash
  mosquitto_sub -h 192.168.1.40 -p 1883 -u mqtt_user -P '<hasło>' -t 'zigbee2mqtt/<urządzenie>/#' -v
  ```
- Aktualizacje: **jedna zmiana naraz** (najpierw Z2M, obserwacja, potem osobno Node-RED). Przed aktualizacją Node-RED kopia `/data`: `flows.json`, `flows_cred.json`, `settings.js` (klucz do credentials), `package.json`.

---

## 3. Node-RED: wzorce i zasady

### Sterowanie światłem z pilota (wzorzec docelowy)

Wnioski z flow łazienki (`oswietlenie-lazienka-wlacznik_remote` → `oswietlenie-lazienka-lampa`, pilot Marmitek TS0041, przekaźnik Tuya TS0001):

1. **Bez pętli retry w Node-RED.** Z2M czeka na odpowiedź do 10 s, a warstwa Zigbee sama ponawia. Retry w flow nakładał się, mnożył polecenia i zatykał kolejkę.
2. **Jawne `ON`/`OFF` zamiast `TOGGLE`.** Koordynator powtarza niepotwierdzone polecenia, a powtórzony TOGGLE przełącza z powrotem.
3. **Stan bierz z raportów samego urządzenia** (`zigbee2mqtt/<lampa>` → `payload.state`), zapisuj w `flow` context. Nie bierz go z globalnej, osobno aktualizowanej zmiennej.
4. **Debounce 700 ms** na zdarzenia z pilota (podwójne `single`).
5. Topic polecenia: `zigbee2mqtt/<nazwa>/set`, payload `{"state":"ON"}` / `{"state":"OFF"}`.

Szkielet funkcji:

```javascript
const LAMP = "zigbee2mqtt/oswietlenie-lazienka-lampa";

// raport stanu z lampy: tylko zapamiętaj
if (msg.topic === LAMP) {
    if (msg.payload && msg.payload.state) {
        flow.set("lampState", String(msg.payload.state).toUpperCase());
    }
    return null;
}

// naciśnięcie pilota
if (msg.payload !== "single") return null;
const now = Date.now();
if (now - (context.get("last") || 0) < 700) return null;
context.set("last", now);

const next = (flow.get("lampState") || "OFF") === "ON" ? "OFF" : "ON";
return { topic: LAMP + "/set", payload: { state: next } };
```

Ten sam wzorzec zastosowano do `oswietlenie-sypialniamala-biurko2` (pilot remote2) oraz lampy na Shelly (remote1).

Inne flowy: `Oswietlenie-kotlownia` (kontaktron drzwi → lampa, wyłączenie po 5 min; uwagi N1–N4 w ustaleniach), automatyka oświetlenia salonu według czujnika lux (`Flow 3`: **nieukończona**, nieuruchomiona; plan 2.7 i 2.13). Pełna lista po eksporcie wszystkich flowów.

Fallbacki, o których trzeba pamiętać: sterowniki Gledopto w sypialni małej (niebo, biurko, lampa dół, lampa góra) mają też pilot 2,4 GHz, który działa bez Zigbee i bez Node-RED.

### Shelly Gen2 przez MQTT

- Polecenia: `<prefiks>/command/switch:0` (z **dwukropkiem**, nie slashem). Wartości: `on` / `off` / `toggle`.
- Stan: topic `<prefiks>/status/switch:0`, pole JSON `output: true/false`, a nie `"ON"/"OFF"`.
- Zdarzenia przycisku: `<prefiks>/events/rpc`, `params.events[]` z `component: "input:0"` i `event: "single_push"`.
- Przykład: `shelly/oswietlenie-kuchnia/events/rpc` → przycisk Shelly w kuchni przełącza Zigbee `oswietlenie-kuchnia-led`.
- Polecenia RPC po MQTT (dowolna metoda, np. `Light.Set`, `Cover.GoToPosition`, `BluTrv.Call`): wiadomość `{"id":1,"src":"<temat-odpowiedzi>","method":"...","params":{...}}` na `<prefiks>/rpc`; odpowiedź przychodzi na `<temat-odpowiedzi>/rpc`. Adres IP urządzenia nie jest do tego potrzebny.
- Bramka BLU: głowica na `<prefiks>/status/blutrv:<id>` (`pos` w %, `target_C`, `current_C`, `battery`, `connected`), czujniki sparowane z bramką na `status/bthomesensor:<id>` (wartość) i `status/bthomedevice:<id>` (bateria, RSSI).
- Prefiks sprawdzisz w panelu Shelly: Settings → MQTT.

### Konwencja nazw urządzeń

`<kategoria>-<pomieszczenie>-<urządzenie>`, np. `oswietlenie-lazienka-lampa`, `oswietlenie-sypialniamala-biurko2`, `gniazdko-kuchnia-zamrazarka`, `przedpokoj-dzwonek`, `router-korytarz`.

---

## 4. Ogrzewanie: Buderus + EMS-ESP

### Sprzęt

| Urządzenie | Rola |
|---|---|
| Kocioł **Buderus Logamax Plus GB122** (ACU-LOP13), 15 kW, kondensacyjny | źródło ciepła + CWU |
| **RC310** | regulator systemowy (master) dla całej instalacji. Wisi w salonie **na ścianie kotłowni** (ciepła ściana, wahania przy pracy suszarki; korekta czujnika `intoffset` −1,4 K) |
| **RC200** | **pilot (Fernbedienung)** dla HC1, mierzy temperaturę w pokoju. Wisi w **gabinecie/biurze na antresoli** |
| **Shelly BLU TRV** | głowice termostatyczne na grzejnikach HC1 (Bluetooth, przez bramkę BLU) |
| **MM100** (HC1) | moduł mieszacza obiegu grzejników |
| **MM100** (HC2) | moduł mieszacza obiegu podłogówki |
| **EMS-ESP** | bramka na magistrali EMS, publikuje do MQTT |

### Obiegi

| Obieg | Co | Sterowanie | Tryb docelowy |
|---|---|---|---|
| **HC1** | grzejniki: **łazienka dół, łazienka góra, biuro (antresola)** | RC310 + pilot RC200, sterowanie „room” (wg temperatury pokoju z RC200) | `manual`; docelowo 28/17 zależnie od głowic, patrz `ogrzewanie-projekt.md` |
| **HC2** | podłogówka: **bawialnia, salon z jadalnią, kuchnia, sypialnia, sypialnia mała** | RC310 (sam mierzy temperaturę pokoju), sterowanie „outside basepoint”, max zasilanie 36°C, wpływ pokoju `roominfluence` 3 K | `manual` (stała temperatura); docelowo wirtualna temperatura ze średniej ważonej 3 pokoi |

Kluczowe parametry (po zmianach z 9.12.2026):

- HC1: temperatura projektowa **50°C** (zmienione z 75), max zasilania 60°C, typ: radiator.
- HC2: temperatura projektowa 39°C, bazowa 20°C, max 36°C, typ: floor, integral time floor 250 min.
- MM100 dodaje do zadanej temperatury obiegu zapas **5 K** (`flow temperature offset for mixer`). Przykład: HC2 chce 27°C, więc kocioł dostaje zadanie 32°C.
- Kocioł: wewnętrzne `heatingcurve`, `heating temperature` itp. nie mają znaczenia, kiedy steruje RC310.

### Rozwiązany problem (grudzień 2026): dwa mastery

**Objawy:** A61/1081, A11/3071, A11/3091. RC310 nie dawał zmieniać temperatury HC1, kocioł słuchał RC200.

**Przyczyna:** RC200 był skonfigurowany jako **regulator (master)** zamiast **pilota**. W instalacji z RC310 RC200 musi być pilotem.

| Kod | Znaczenie |
|---|---|
| A61/1081 | Dwa sterowniki master w systemie (obieg 1) |
| A11/3071 | Brak komunikacji z pilotem dla obiegu 1 (konfiguracja wymaga pilota) |
| A11/3091 | „Czujnik temperatury pomieszczenia uszkodzony” dla obiegu 1. W praktyce RC310 nie dostawał temperatury z RC200 |
| H08/1018 | Kocioł: minęła data przeglądu |

**Naprawa:** RC200 → poziom instalatora → Dane systemu → *Bedieneinheit* = **Fernbedienung**, *HK-Zuordnung* = **1**. Na RC310 HC1 ma pilota = RC200, potem ponowna autokonfiguracja (wszystkie urządzenia na magistrali).

**Jak poznać, że jest dobrze:** w EMS-ESP RC200 pokazuje tylko encję `hc1 RF room temperature sensor`, a RC310 ma `hc1 current room temperature` równą odczytowi z RC200.

Uwaga: gdy obieg ma przypisanego pilota RC200, RC310 nie udostępnia dla niego wszystkich ustawień.

### Zachowanie trybów (ważne przy automatyzacji)

- W trybie **auto** zmiana `manualtemp` nic nie robi.
- W trybie **auto + program „absolute”** zmiana `comforttemp` też nic nie robi (temperatury są w punktach programu). Wtedy `seltemp` / `tempautotemp` to zmiana **tymczasowa** do następnego punktu programu.
- Przy przełączaniu na `manual`: **najpierw** ustaw `manualtemp` na docelową wartość, **potem** `mode=manual`. Inaczej obieg skoczy do starej wartości `manualtemp`.
- HC1 nie grzeje, gdy temperatura pokoju jest wyższa od zadanej (zadane zasilanie = 0, mieszacz nieaktywny). To jest poprawne zachowanie.

### Do sprawdzenia na koniec

- **Pompa mieszacza HC1** pokazuje `on`, mimo że obieg jest nieaktywny. Nowa, bardziej prawdopodobna hipoteza (9.12): **ochrona przed zamarzaniem** (`nofrostmode: outdoor`, próg 5°C, na zewnątrz było −3,7°C). Sprawdzić, czy pompa staje, gdy na zewnątrz jest wyraźnie powyżej 5°C. Poprzednia hipoteza: termostaty grzejnikowe się otwierają i przez grzejniki płynie woda o temperaturze zbliżonej do podłogówki.
- **Ciśnienie instalacji 0,9 bar**: dopuścić do około 1,2–1,5 bar na zimnej instalacji (wartość potwierdzić w instrukcji kotła).
- **Data przeglądu** w kotle: 24.11.2025. H08 wróci, dopóki nie przestawisz daty albo nie zrobisz serwisu (`boiler/maintenance`, `boiler/maintenancedate`, `boiler/reset`).

### EMS-ESP: konfiguracja MQTT

| Ustawienie | Wartość |
|---|---|
| Broker | `192.168.1.40:1883`, użytkownik `mqtt_user` |
| Prefiks bazowy | **`ems`** (zmieniony z `EMS`, rozróżnia wielkość liter) |
| ID klienta | `ems-esp` (unikalne; dwa klienty z tym samym ID wyrzucają się nawzajem z brokera) |
| Retain | włączony (dotyczy stanów i discovery publikowanych przez bramkę; komend do bramki nie wysyłamy z retain) |
| Publikowanie | jako oddzielne tematy, odpowiedzi w `ems/response` |
| MQTT discovery | Home Assistant, prefiks `homeassistant`, Entity ID: krótka nazwa (latest), liczby jako Box |
| Interwały | 10 s (kotły, termostaty, mieszacze, czujniki), heartbeat 60 s |

Po zmianie prefiksu `EMS` → `ems`: usunąć zachowane (retained) tematy `EMS/#` i stare konfiguracje discovery z brokera (np. MQTT Explorer), a w HA niedostępne zduplikowane encje.

### EMS-ESP: komendy MQTT

Format: topic `ems/<urządzenie>/[<obieg>/]<komenda>`, payload = sama wartość. **Bez retain.** Wynik pojawi się w `ems/response`.

| Cel | Topic | Payload |
|---|---|---|
| Temperatura grzejników (HC1) | `ems/thermostat/hc1/manualtemp` | `21` |
| Temperatura podłogówki (HC2) | `ems/thermostat/hc2/manualtemp` | `21.5` |
| Tryb obiegu | `ems/thermostat/hc2/mode` | `manual` / `auto` |
| Zmiana tymczasowa w auto | `ems/thermostat/hc2/seltemp` | `21` |
| Ładowanie CWU jednorazowe | `ems/thermostat/dhw/charge` | `on` |
| Reset przypomnienia o przeglądzie | `ems/boiler/reset` | `maintenance` |

Odczyty: `ems/thermostat_data`, `ems/boiler_data`, `ems/mixer_data` (dokładne nazwy tematów zależą od ustawienia „oddzielne tematy”; sprawdź w MQTT Explorer pod `ems/#`).

Przydatne encje (nazwy jak w EMS-ESP):

- RC310: `hc1/hc2 current room temperature`, `selected room temperature`, `manual temperature`, `operating mode`, `target flow temperature`, `last error code`.
- MM100: `hc2 flow temperature (TC1)`, `mixing valve actuator (VC1)`, `pump status (PC1)`, `setpoint flow temperature`.
- Kocioł: `selected flow temperature`, `current flow temperature`, `burner current power`, `system pressure`, `outside temperature`, `last error code`.

### Plan automatyzacji

Pełny projekt: **`ogrzewanie-projekt.md`**. W skrócie: HC1 włączany według głowic Shelly BLU TRV (28/17), harmonogramy głowic edytowane z HA, HC2 z wirtualną temperaturą (średnia ważona 3 pokoi według pory dnia), watchdog z bezpiecznymi stanami, gdy Node-RED nie działa.

CWU: harmonogram później; pompy cyrkulacyjnej nie ma; dezynfekcja raz w tygodniu (wtorek 07:00, 60°C).

---

## 5. Home Assistant

- Instancja self-hosted z HACS. Rola: interfejs i encje. Zigbee2MQTT jako dodatek HA został usunięty, a Z2M działa osobno.
- Encje z Z2M i EMS-ESP przychodzą przez MQTT discovery (prefiks `homeassistant`).
- EMS-ESP tworzy encję `climate` na obieg (np. `climate.thermostat_hc1`). Zmiana temperatury na niej wysyła `seltemp`, więc dla obiegów w trybie manual pewniejsze jest sterowanie `manualtemp` (encja `number`).
- Zamrażarka w kuchni na gniazdku z pomiarem mocy: `gniazdko-kuchnia-zamrazarka`.
- Kopie: tylko HA, na Google Drive.
- Docelowo: nowa instalacja w Dockerze, wszystkie panele (wszystko widoczne i edytowalne), profesjonalna prezentacja danych. Plan w `plan.md`, etap 4.
- Integracja Teams (status rozmowy → światło; **jeszcze nie stworzona**): MS365 zablokowane przez brak uprawnień w Entra ID, obejście przez `teams-status-rs` (AntoineGS, lokalne WebSocket API Teams, token HA w `conf.ini`, sensor `sensor.teams_activity`, automatyzacja na `"In a call"`). W Teams trzeba włączyć Third-Party API w Settings → Privacy.

---

## 6. Ogród (powiązane z automatyką)

- Zakopane 230 V i rury nawadniania (4 wejścia PE25, każde rozgałęzione na 2 wyjścia, najdłuższy odcinek około 13 m). **Brak jeszcze elektrozaworów.**
- Plan: sterownik nawadniania 230 V (Rain Bird/Hunter) z elektrozaworami, czujniki wilgotności gleby na ESPHome/ESP32 w HA.
- Źródło wody nierozstrzygnięte: studnia vs. kran z balkonu. Zasilanie ogrodu i tak idzie z balkonu.
- **Temat odłożony na wiosnę 2027.**
