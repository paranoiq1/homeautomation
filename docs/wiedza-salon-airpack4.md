<!-- Dokument z Twoich wcześniejszych rozmów (oświetlenie salonu v1, AirPack4 v8), dodany do repo 10.12.2026 bez zmian treści. Jak ma się do planu: docs/plan.md (2.7, 2.13, zasada 7) i docs/ustalenia-2026-12-10.md §6. -->

# Eksport wiedzy: oświetlenie salonu i AirPack4

> Stan na 2026-12-10. Moduł Home Assistant centralnego copilota.
> Źródła: czat o oświetleniu salonu (audyt → flow v1), czat „Home Assistant” (AirPack4 v8, dashboard, lampa w sypialni), pamięć projektu, `copilot_architecture.md` z 2026-11-14.
> Ten dokument zastępuje `oswietlenie-salon-dokumentacja.md`. Tamten opisywał wersję z helperami HA i `baselineLux`, z których zrezygnowaliśmy.

---

## 0. Stan w skrócie

| Moduł | Aktualna wersja | Plik | Stan |
|---|---|---|---|
| Oświetlenie salonu | v1 (od zera, niezależna od HA) | `flows_salon_swiatlo_v1.json` | Przetestowane w symulacji (40/40). **Wdrożenie na RPi niepotwierdzone.** |
| AirPack4 | v8 | `flows_airpack4_v8.json` | **Wdrożone i działa** na centrali, 36 encji w HA potwierdzonych. Trzy punkty do weryfikacji na żywo. |
| Dashboard AirPack4 | v1 | `airpack4_dashboard.yaml` + `airpack4.svg` | Dostarczone, instalacja niepotwierdzona. |
| Lampa w sypialni (Shelly) | poprawka | `global_state_shelly.json` + nowy węzeł „Sprawdź i Retry” | Dostarczone, działanie niepotwierdzone. |

---

## 1. Wspólna infrastruktura

### Warstwy

HAOS działa na osobnym mini PC i pełni rolę frontendu z drobnymi automatyzacjami. Node-RED, broker Mosquitto (uwierzytelnianie użytkownikiem `mqtt_user`) i Zigbee2MQTT działają jako kontenery Docker na Raspberry Pi (`rpi4-primary`, katalog `~/home-stack`). Planowana jest migracja tej warstwy na NAS Synology. Koordynator Zigbee jest podłączony przez LAN, nie przez USB.

Podział ról jest stały. Node-RED to lejki danych (serial, Modbus i inne źródła zamieniane na MQTT) oraz „grube” automatyzacje. HA jest frontendem, który dostaje encje przez MQTT Discovery. Marcin nie lubi HAOS, bo trudno ten serwer wykorzystać do czegoś innego i trudno debugować system. Docelowo chce redundancji.

### Wzorzec modułu Node-RED

Oba moduły stosują ten sam wzorzec:

- `<moduł>/state/<nazwa>` to stan publikowany przez Node-RED z flagą retain,
- `<moduł>/set/<nazwa>` to polecenia, z HA albo skądkolwiek,
- `<moduł>/status` to dostępność modułu,
- MQTT Discovery tworzy w HA jedno urządzenie na moduł, a konfiguracje są generowane z jednej tabeli w kodzie,
- po komunikacie `online` na `homeassistant/status` (restart HA) Discovery i stany są publikowane ponownie.

### Konfiguracja Node-RED

Węzeł konfiguracyjny brokera nazywa się `mqtt_broker`, id `aef2564a59ab60e2`, host `mqtt`, port 1883. Jest wspólny dla wszystkich flow. Obecnie ma ustawiony will `rekuperator/status = offline` (QoS 1, retain), co Marcin zrobił ręcznie dla AirPack4. Węzeł Modbus nazywa się `Elfin EW11`.

Zasady Marcina dotyczące flow:
- nigdy nie definiować na nowo węzłów konfiguracyjnych `mqtt_broker` ani `Elfin EW11`, tylko się do nich odwoływać,
- każdy węzeł musi mieć ustawione pozycje x/y,
- woli łatanie istniejących flow niż generowanie ich od nowa.

Persystencja kontekstu, wymagana przez flow oświetlenia v1, w `settings.js`:

```javascript
contextStorage: {
    default: { module: "memory" },
    persist: { module: "localfilesystem" }
}
```

Nazwany magazyn `persist` wybraliśmy zamiast zmiany magazynu domyślnego, żeby nie zmieniać zachowania flow AirPack4.

### Dostępność (LWT): stan obecny i docelowy

Decyzja jest taka, że wszystkie moduły Node-RED mają wspólny will `nodered/status`, a każdy moduł ma dodatkowo własny topic dostępności (dla AirPack4 to zdrowie Modbusa). Encje w HA są dostępne tylko wtedy, gdy oba topiki mówią `online` (`availability_mode: all`).

Przejście nie jest jeszcze zrobione. Kolejność ma znaczenie:
1. Najpierw zaktualizować Discovery AirPack4, żeby sprawdzało `nodered/status` i `rekuperator/status`.
2. Dopiero potem przestawić will brokera z `rekuperator/status` na `nodered/status` i dodać birth `nodered/status = online` (oba retain, QoS 1).

Odwrotna kolejność na chwilę zabierze rekuperatorowi sygnał „Node-RED padł” (zdrowie Modbusa działa dalej). Oświetlenie v1 już teraz oczekuje `nodered/status`. Bez zmiany brokera jego encje w HA będą „niedostępne”, choć sama automatyka będzie działać.

---

## 2. Oświetlenie salonu

### 2.1 Cel i sprzęt

Główne światło salonu to 24 ściemnialne żarówki LED sterowane przez **Shelly Dimmer Gen3** (MQTT prefix `shelly/oswietlenie-salon-szyna`, id urządzenia `shellydimmerg3-b08184f18404`). Shelly zapamiętuje ostatni poziom jasności i wraca do niego po włączeniu. Działa też ustawianie jasności przy zgaszonej lampie: komenda zapisuje poziom, ale nie zapala światła. Marcin sprawdził to na urządzeniu.

Przyciski fizyczne:
- **Przycisk 1 (input:0)** to włącz/wyłącz, obsługiwany natywnie przez Shelly, bez Node-RED. Działa nawet wtedy, gdy padnie Node-RED albo broker.
- **Przycisk 2 (input:1)** to kontroler scen, obsługiwany przez Node-RED.

Czujniki światła to dwa Xiaomi Mi Light Sensor GZCGQ01LM przez Zigbee2MQTT. Wysyłają dane przy zmianie światła, a przy stałym oświetleniu mniej więcej raz na godzinę. Ważne pole to `illuminance` (są też `illuminance_raw`, `battery`, `linkquality`, `voltage`).
- `zigbee2mqtt/czujnik-salon-lux_indoor` jest w salonie i jest używany.
- `zigbee2mqtt/czujnik-salon-lux_outdoor` jest dziś na zewnątrz. Zostanie przeniesiony do salonu, a nazwa zostaje. Potem pętla liczy średnią z obu.

Marcin nie chce czujnika zewnętrznego, bo przez okna wpada mało światła.

### 2.2 Jak doszliśmy do obecnej wersji

To historia decyzji, żeby nikt nie wracał do odrzuconych pomysłów.

1. **Pierwotny plan** zakładał helpery w HA (`input_boolean`, `input_select`, `input_number`, `input_text`), integrację przez `node-red-contrib-home-assistant-websocket` i rekalkulację co 5 minut z rampą 1% co 30 s. Audyt znalazł błędy (brak obsługi LED strip przy double push, brak persystencji, limit znaków `input_text`, brak definicji czujników).
2. **`baselineLux` (osobny pomiar światła dziennego) odrzucony.** Przy zgaszonej lampie bieżący odczyt lux po prostu jest światłem dziennym, więc nie trzeba osobnej koncepcji.
3. **Pętla działa zawsze.** Przy zgaszonej lampie poziom jest przeliczany w całości i wysyłany do Shelly w tle (niewidocznie). Przy zapalonej tylko delikatne korekty. Tryb auto decyduje wyłącznie o tym, czy wynik jest wysyłany, a nie o tym, czy pętla liczy.
4. **Skokowe przejścia między scenami i przy powrocie do auto są akceptowane.**
5. **Audyt starego „Flow 3”** wykazał, że pętla niczego nie wysyłała do Shelly (wyjście szło do debugu, a węzeł MQTT out miał topic z Gen1), korekta mogła iść w złą stronę, encje sceny były niespójne (`input_select` kontra `select`), a stan lampy nie był śledzony.
6. **Decyzja: projektujemy od zera i całość jest niezależna od HA.** HA pokazuje stan i pozwala sterować, ale nigdy nie odpowiada za automatyzację. To odwróciło wcześniejszą decyzję „bez MQTT Discovery”. Problem duplikatów urządzenia Shelly nie występuje, bo Discovery tworzy osobne urządzenie „Salon światło”.
7. **Cel trybu auto jest oddzielony od scen.** Auto ma własny cel lux, a sceny mają stałe wartości i go nie nadpisują.
8. **Kalibracja żarówek jest automatyczna**, co 2%, z obsługą płaskiej strefy.
9. **Logi** idą docelowo do tabeli `logs` w Supabase, nie do `input_text` (stan encji w HA ma twardy limit 255 znaków, więc 10 linii logu nigdy by się nie zmieściło).

### 2.3 Architektura flow v1

Zakładka „Salon – oświetlenie”, 16 węzłów. Cała logika jest w jednym węźle funkcyjnym **„Salon – rdzeń”**. Wszystkie wejścia trafiają do niego, więc stan jest w jednym miejscu i nie ma wyścigów między węzłami.

Wejścia (8 węzłów MQTT in i 2 inject):

| Wejście | Topic | Do czego |
|---|---|---|
| Przycisk i statusy | `shelly/oswietlenie-salon-szyna/events/rpc` | `NotifyEvent` (przycisk), `NotifyStatus` (zmiany lampy) |
| Status lampy | `shelly/oswietlenie-salon-szyna/status/light:0` | pełny status (wymaga „Generic status update over MQTT”) |
| Dostępność Shelly | `shelly/oswietlenie-salon-szyna/online` | true/false |
| Odpowiedzi RPC | `nodered-salon/rpc` | odpowiedzi na `Light.GetStatus` i błędy |
| Czujnik lux | `zigbee2mqtt/czujnik-salon-lux_indoor` | pole `illuminance` |
| Czujnik lux 2 | `zigbee2mqtt/czujnik-salon-lux_outdoor` | ignorowany, dopóki nie zostanie dopisany do `LUX_SENSORS` |
| Polecenia | `salon/swiatlo/set/#` | z HA i skądkolwiek |
| Restart HA | `homeassistant/status` | ponowne Discovery |
| Start | inject raz po 1,5 s | inicjalizacja, Discovery, odczyt stanu lampy |
| Takt | inject co 5 s | pętla, kalibracja, kontrola czujnika |

Wyjścia rdzenia:
1. **MQTT** do jednego węzła MQTT out, który bierze topic, retain i QoS z wiadomości.
2. **Logi** w formacie przyszłej tabeli `logs` (`timestamp`, `source = salon_swiatlo`, `level`, `message`). Dziś idą do wyłączonego debugu.
3. **Alerty** (Shelly offline, czujnik milczy). Dziś idą do debugu, docelowo do Telegrama.

Sterowanie lampą odbywa się wyłącznie przez MQTT RPC na `shelly/oswietlenie-salon-szyna/rpc`, z `src: nodered-salon`, metodami `Light.Set` i `Light.GetStatus`. Encja `light.*` z HA nie jest używana, bo `light.turn_on` zawsze zapala lampę, a logika wymaga ustawiania poziomu przy zgaszonym świetle.

Stan trwały (magazyn `persist`, klucz `salonState`): tryb auto, scena, cel lux, tabela kalibracji, kopia poprzedniej tabeli, ostatnie odczyty lux z czasem, status ostatniej kalibracji. Stan lampy i dostępność Shelly są odtwarzane po starcie (zapytanie `Light.GetStatus`, potem co minutę jako zabezpieczenie).

### 2.4 Logika regulacji

Pętla działa co 30 s (takt co 5 s sprawdza, czy minęło 30 s).

**Światło dzienne.** Przy zgaszonej lampie to po prostu odczyt czujnika. Przy zapalonej system odejmuje od odczytu udział lampy wyliczony z tabeli dla bieżącej jasności. Ten szacunek jest publikowany jako „Światło dzienne (szacunek)”.

**Poziom wyliczony.** Brakujące światło to cel trybu auto minus światło dzienne. Poziom to najniższy procent, który według tabeli daje co najmniej tyle światła. Jeśli światła dziennego wystarcza, poziom to minimum robocze z tabeli. Wynik jest publikowany jako „Jasność wyliczona przez automatykę” zawsze, także poza trybem auto.

**Wysyłka.** Tylko gdy tryb auto jest włączony, Shelly online, a czujnik nadaje.
- **Lampa zgaszona:** wyliczony poziom jest wysyłany od razu, bez ograniczeń. Użytkownik nie widzi zmiany, a po włączeniu przyciskiem 1 lampa zapala się na właściwym poziomie.
- **Lampa zapalona:** korekta o ±1% na iterację. Działa tylko poza pasmem histerezy (10% celu, minimum 3 lx) i nie wcześniej niż 20 s po ostatniej widocznej zmianie (czas na reakcję czujnika). Jasność nie wychodzi poza zakres roboczy z tabeli.

**Powrót do auto** (długie naciśnięcie, wyłączenie światła, przełącznik w HA): wyliczony poziom jest wysyłany od razu, skokowo.

### 2.5 Tryby, sceny i przyciski

Sceny (stałe światło z samej lampy, według tabeli, bez uwzględniania światła dziennego):

| Scena | lux | Poziom wg obecnej tabeli |
|---|---|---|
| relax | 40 | 16% |
| read | 90 | 38% |
| work | 150 | ok. 56% |
| focus | 200 | 68% |
| max | 450 | 100% |

Lista wyboru w HA ma 7 opcji: `auto`, pięć scen i `manual`. Dzięki temu jedna lista zawsze pokazuje prawdziwy stan.

| Zdarzenie | Skutek |
|---|---|
| Przycisk 2, pojedyncze | następna scena w cyklu relax → read → work → focus → max → relax, lampa się zapala, auto wyłączone |
| Przycisk 2, podwójne | 100%, tryb `manual`, auto wyłączone (LED RGB+CCT to TODO) |
| Przycisk 2, długie | tryb auto, skok do wyliczonego poziomu |
| Przycisk 1 (natywnie), wyłączenie | powrót do auto i przygotowanie poziomu startowego |
| Przycisk 1 (natywnie), włączenie | lampa świeci na przygotowanym poziomie, tryb bez zmian |
| Ręczna zmiana jasności przy zapalonej lampie (aplikacja Shelly, encja Shelly w HA, ściemnianie przyciskiem 1) | tryb `manual`, auto wyłączone, żeby automatyka nie walczyła z człowiekiem |
| Scena wybrana w HA | jak z przycisku, lampa się zapala |
| `auto` / `manual` wybrane w HA | włącza / wyłącza auto |

Deduplikacja przycisku: po `ts` ze zdarzenia Shelly, a gdy go brak, okno 500 ms. Echo własnych komend (status przychodzący do 5 s po komendzie) nie jest traktowane jako ręczna zmiana. Nieaktualne statusy (sprzeczne z komendą sprzed mniej niż 3 s) są ignorowane.

### 2.6 Kalibracja żarówek

Uruchamiana przyciskiem „Kalibracja – start” w HA albo poleceniem `salon/swiatlo/set/calibration = start`. Trwa około 22 minut.

1. Lampa gaśnie, po 20 s pomiar tła. Jeśli tło przekracza 5 lx, kalibracja się przerywa („za jasno”).
2. Kroki: 1%, potem co 2% do 100% (51 kroków). Na każdym poziomie 25 s stabilizacji, zapis pary procent → lux minus tło.
3. Na końcu lampa gaśnie ponownie, po 20 s drugi pomiar tła. Jeśli różni się od pierwszego o więcej niż 3 lx, wynik jest odrzucany (ktoś zapalił inne światło albo zaczęło świtać).
4. Walidacja: drobne spadki z szumu są wygładzane (żaden punkt nie może być ciemniejszy od wcześniejszego). Spadek większy niż 5 lx lub 10% oznacza zakłócony pomiar i odrzucenie. Maksimum poniżej 50 lx też oznacza odrzucenie (czujnik nie widzi lampy).
5. Z wyniku wyznaczane są: **minimum robocze** (pierwszy poziom z co najmniej 2 lx) i **praktyczne maksimum** (pierwszy poziom osiągający 98% maksymalnego światła). Przeliczanie lux → procent zawsze wybiera najniższy procent, więc w płaskiej strefie (np. 80–100% daje kilka lux różnicy) system nie pcha żarówek na 100% dla niewidocznej różnicy.
6. Nowa tabela zastępuje starą, stara zostaje jako kopia („Kalibracja – przywróć poprzednią”). Górna granica celu lux w HA ustawia się na realne maksimum. Lampa wraca do stanu sprzed kalibracji.

Każda ingerencja (przycisk, polecenie z HA, ręczne włączenie lub wyłączenie lampy, ręczna zmiana jasności, Shelly offline) przerywa kalibrację i przywraca poprzedni stan.

Kalibracja mierzy to, co widzi czujnik w swoim miejscu. Po przeniesieniu drugiego czujnika i przejściu na średnią trzeba ją powtórzyć.

### 2.7 Tabela startowa (pomiary ręczne Marcina)

To rzeczywiste pomiary dla zainstalowanych żarówek. Przechowywane jako procent → lux, przeliczane w obie strony z interpolacją liniową między punktami.

| % | lux | % | lux | % | lux |
|---|---|---|---|---|---|
| 4 | 5 | 33 | 80 | 68 | 200 |
| 6 | 10 | 38 | 90 | 74 | 230 |
| 8 | 15 | 43 | 100 | 80 | 260 |
| 10 | 20 | 48 | 120 | 86 | 300 |
| 13 | 30 | 53 | 140 | 92 | 350 |
| 16 | 40 | 58 | 160 | 97 | 400 |
| 20 | 50 | 63 | 180 | 100 | 450 |
| 24 | 60 | 28 | 70 | | |

Minimum robocze 4%, maksimum 100%, maksymalne światło 450 lx.

### 2.8 Topiki i polecenia

Stan (`salon/swiatlo/state/…`, retained): `auto` (ON/OFF), `scene`, `target_lux`, `lux` (średnia z czujników), `ambient_lux`, `auto_percent`, `last_event` (do 250 znaków, z polskim czasem), `shelly_online`, `lux_problem`, `calibration`, `calibration_attrs` (JSON: status, źródło, data, minimum, maksimum, tło, dostępność kopii, punkty).

Polecenia (`salon/swiatlo/set/…`):
- `auto` → `ON` / `OFF`
- `scene` → `auto`, `relax`, `read`, `work`, `focus`, `max`, `manual`
- `target_lux` → liczba, zaokrąglana do 5 lx, w zakresie od 5 do realnego maksimum
- `calibration` → `start`, `abort`, `restore`

Dostępność: `salon/swiatlo/status` (online po starcie) oraz wspólne `nodered/status`.

### 2.9 Encje w HA (urządzenie „Salon światło”, 13 encji)

| Typ | Nazwa | Uwagi |
|---|---|---|
| switch | Tryb automatyczny | |
| select | Scena | 7 opcji |
| number | Cel lux (tryb auto) | suwak, krok 5, maksimum z tabeli |
| sensor | Natężenie światła | lx |
| sensor | Światło dzienne (szacunek) | lx |
| sensor | Jasność wyliczona przez automatykę | % |
| sensor | Ostatnie zdarzenie | |
| binary_sensor | Shelly połączenie | connectivity |
| binary_sensor | Czujnik lux – brak danych | problem |
| sensor | Kalibracja | atrybuty z `calibration_attrs` |
| button | Kalibracja – start | kategoria config |
| button | Kalibracja – przerwij | kategoria config |
| button | Kalibracja – przywróć poprzednią | kategoria config |

Unique id mają prefiks `salon_swiatlo_`, urządzenie ma identyfikator `salon_swiatlo_nodered`.

### 2.10 Parametry (sekcja `CFG` w rdzeniu)

| Parametr | Wartość | Znaczenie |
|---|---|---|
| `LOOP_MS` | 30 000 | interwał regulacji |
| `HYST_RATIO` / `HYST_MIN_LUX` | 0,10 / 3 | pasmo histerezy |
| `SETTLE_MS` | 20 000 | brak korekty po widocznej zmianie |
| `RESYNC_MS` | 60 000 | zapasowe odpytanie Shelly o stan |
| `LUX_MAX_AGE_MS` | 2 h | starszy odczyt oznacza problem z czujnikiem |
| `EXT_GRACE_MS` / `STALE_STATUS_MS` | 5 000 / 3 000 | odróżnianie echa od ręcznej zmiany |
| `DEFAULT_TARGET_LUX` | 90 | cel auto przy pierwszym starcie |
| `CAL_DARK_MS` / `CAL_SETTLE_MS` | 20 000 / 25 000 | czasy kalibracji |
| `CAL_MAX_BACKGROUND_LUX` | 5 | maksymalne tło |
| `CAL_BG_DRIFT_LUX` | 3 | dopuszczalna zmiana tła między początkiem a końcem |
| `CAL_MIN_WORKING_LUX` / `CAL_MIN_MAX_LUX` | 2 / 50 | minimum robocze, minimalne sensowne maksimum |
| `CAL_PLATEAU_RATIO` | 0,98 | próg praktycznego maksimum |
| `CAL_DROP_LUX` / `CAL_DROP_RATIO` | 5 / 0,10 | próg zakłóconego pomiaru |
| `LUX_SENSORS` | `[…lux_indoor]` | dopisać `…lux_outdoor` po przeniesieniu |

### 2.11 Odporność na awarie

- **Padnie HA:** oświetlenie działa dalej bez zmian.
- **Padnie Node-RED lub broker:** przycisk 1 nadal włącza i wyłącza lampę na ostatnim ustawionym poziomie. Przycisk 2 nie działa.
- **Shelly offline:** pętla przestaje wysyłać, alert, kalibracja się przerywa. Po powrocie odczyt stanu i natychmiastowe przeliczenie.
- **Czujnik milczy ponad 2 h:** korekty wstrzymane, alert, `lux_problem = ON`. Po powrocie automatycznie wznawia.
- **Restart Node-RED:** tryb, scena, cel, tabela i ostatnie odczyty lux są odtwarzane z pliku, więc automatyka nie czeka nawet godziny na pierwszy raport czujnika.

### 2.12 Testy

Kod rdzenia został uruchomiony w symulacji z modelem lampy, czujnika i Shelly (opóźnienia statusów, raportowanie czujnika przy zmianie). 40 z 40 sprawdzeń przeszło. Scenariusze: poziom startowy przy zgaszonej lampie, włączenie przyciskiem 1 bez skoku, zmierzch z korektami o 1%, sceny z przycisku i deduplikacja, powrót do auto przy zapalonej lampie, ręczna zmiana jasności, wyłączenie światła, double i long push, kalibracja przy jasnym pokoju, przerwana przyciskiem, pełna kalibracja żarówek z płaską górą, cel w płaskiej strefie, przywrócenie tabeli, kalibracja zakłócona chwilowo i trwale, czujnik milczący 2 h, Shelly offline, restart z odtworzeniem stanu. Kod osadzony w pliku flow jest identyczny z testowanym.

Jedna rzecz wymaga sprawdzenia na urządzeniu: czy Shelly odpowiada na topic `nodered-salon/rpc`. Status pod węzłem rdzenia pokazuje np. `auto | 33% | 10→90 lx`. Znak zapytania zamiast procentu oznacza, że odpowiedzi nie docierają.

### 2.13 Wdrożenie (kolejność)

1. `settings.js`: magazyn `persist` (sekcja 1), restart Node-RED.
2. Shelly, ustawienia MQTT: „RPC status notifications over MQTT” oraz „Generic status update over MQTT”. Bez drugiej opcji stan lampy odświeża się co minutę zamiast od razu.
3. Wyłączyć lub usunąć stary „Flow 3”, bo reaguje na te same zdarzenia przycisku.
4. Import `flows_salon_swiatlo_v1.json`, deploy. Flow używa istniejącego brokera.
5. Broker: will i birth na `nodered/status`, po wcześniejszej aktualizacji Discovery AirPack4 (sekcja 1).
6. Jeśli w HA zostały helpery ze starej wersji (`input_boolean.salon_auto_mode`, `input_select.salon_scene_mode`, `input_number.salon_target_lux`, `input_text.salon_log_raw`), usunąć je.

**Status:** niepotwierdzone.

### 2.14 Otwarte tematy

- Potwierdzić wdrożenie i odpowiedzi RPC na `nodered-salon/rpc`.
- Przeniesienie drugiego czujnika, dopisanie go do `LUX_SENSORS`, ponowna kalibracja.
- Double push: listwy LED RGB+CCT (biały, maksymalna jasność).
- Podpięcie wyjścia logów do tabeli `logs` w Supabase.
- Podpięcie wyjścia alertów do Telegrama.
- Pierwsza kalibracja na żywo, żeby porównać z pomiarami ręcznymi.
- Wcześniejszy pomysł z planu, nieprzeniesiony do v1: fallback w samym Shelly przy braku MQTT (ping brokera, jasność według pory dnia). Przycisk 1 i tak działa natywnie, więc niski priorytet.

---

## 3. AirPack4 (rekuperator)

### 3.1 Sprzęt i połączenie

Centrala ThesslaGreen AirPack4 300 (300 m³/h), prawdopodobnie w wersji CF (stały przepływ). Instalacja ma spore straty, głównie na czerpni: około 3 m kanału w podbitce dachowej z nieizolowanym filtrem wstępnym. Marcin planuje dołożyć wentylator wspomagający 390 m³/h na torze nawiewu, żeby podbić przepływ o około 50 m³/h.

Połączenie: Modbus RTU przez bramkę **Elfin EW11** (TCP `192.168.1.42:5001`), unit id **10**. Wcześniej centrala była podłączona bezpośrednio do HA przez Modbus. Tę konfigurację (`modbus:` w `configuration.yaml`) trzeba było usunąć, bo dwa klienty na jednej magistrali RTU dają kolizje i duplikaty encji.

### 3.2 Historia wersji

- **Flow wyjściowy Marcina** (13 pętli odczytu, 3 zapisy) miał poważne błędy: skalowanie nie działało (dispatcher nie przekazywał `scale`, temperatury szły jako 215 zamiast 21,5), `TRYB_PRACY` czytał temperaturę zewnętrzną (fc 4, adres 16 zamiast fc 3, 4208), przepływy i intensywności miały błędne `scale: 0.1`, zapis `temp_fan_speed` nie przełączał trybu chwilowego, kolejka FIFO miała 500 ms i przecinek w `nbRateUnits`.
- **v2** (wygenerowana dawno) nigdy nie została wdrożona i miała błędy (m.in. przesunięte offsety alarmów S28/S29). Nie używać.
- **Spec v8.0** z czasów ChatGPT przeszła audyt. Odrzucone z niej: odsyłanie odpowiedzi przez `link_in` (zbędne), zasada „jeden rejestr = jedna pętla” dla alarmów.
- **v8** powstała w krokach (1b, step2, potem funkcje specjalne i pełny bypass), z testami w prawdziwym Node-RED 3.1 z atrapą Modbusa. Wynik: 194 węzły, 34 pętle odczytu, 16 komend SET, 36 encji. Marcin potwierdził: „jest i działa”.

### 3.3 Architektura flow v8

- **Jedna kolejka FIFO** (10 zapytań na sekundę) dla odczytów i zapisów, za nią dispatcher kierujący do `modbus-flex-getter` albo `modbus-flex-write`.
- **Pętle odczytu**: każdy rejestr ma swoją pętlę z częstotliwością według specyfikacji (30 s, 60 s, 5 min). Alarmy są czytane czterema blokami co 60 s, co jest świadomym wyjątkiem od zasady jednej pętli na rejestr.
- **Ochrona generacji**: każdy Start nadaje nowy numer generacji, stare tokeny pętli giną. Po częściowym deployu nie ma zdublowanych pętli.
- **Fast polling** (co 5 s przez 30 s): po każdym SET, po starcie oraz po wykryciu zmiany nastaw na panelu (zmiana wartości zadanej bez naszego SET; pomiary są wykluczone z wykrywania).
- **Watchdog dostępności**: `rekuperator/status = online`, gdy centrala odpowiedziała w ciągu ostatnich 90 s. W teście po odcięciu Modbusa status przeszedł na offline po około 110 s, a pętle chodziły dalej, więc odczyty wróciły same.
- **Discovery** generowane z jednej tabeli, publikowane około 3 s po deployu jako retained i ponownie po restarcie HA. ID encji w HA wynikają ze `slugify('AirPack4 ' + nazwa)`, np. `sensor.airpack4_kody_alarmow`.

### 3.4 Zasady protokołu (pułapki)

- Odczyt: fc 3 (holding) albo fc 4 (input), zależnie od sekcji protokołu. Zapis: fc 6 (pojedynczy rejestr) albo fc 16 (grupa). **fc 3 w zapisie nie działa.**
- **Tryb chwilowy włącza się wyłącznie zapisem grupy 4400–4402 `[2, wartość, 1]` w jednej operacji** (fc 16). Sam zapis do 4211 zmienia nastawę, ale nie przełącza trybu. Przełączenie `tryb_pracy` na 2 używa ostatnio ustawionej intensywności chwilowej. Tryby 0 i 1 to prosty zapis do 4208.
- Temperatury: int16 ze znakiem, skala 0,1. Wartość 0x8000 oznacza brak odczytu i nie jest publikowana.
- Przepływy (256, 257) czytane przez fc 3. Wartość 65535 oznacza nieaktywny Constant Flow.
- `bypass_off` jest odwrócony (1 = wyłączony), dlatego w HA jest przełącznik „Bypass dozwolony”, gdzie ON znaczy aktywny.
- **Bypassu nie da się wymusić komendą.** Steruje się nim przez zezwolenie, sposób działania i progi temperatur (4321–4323). Fizyczny stan przepustnicy czyta się z cewki 9 (fc 1).
- Funkcje specjalne (rejestr 4224): z HA da się aktywować tylko 0 (wyłącz), 2 (kominek), 7 (wietrzenie), 10 (otwarte okna), 11 (pusty dom). Pozostałe stany (okap, higrostat, wietrzenie łazienkowe 3–6, harmonogram 8–9) uruchamiają się z wejść lub harmonogramu i są tylko do odczytu.

### 3.5 Mapa rejestrów (znane adresy)

Pełna, autorytatywna mapa jest w tabeli odczytów w `flows_airpack4_v8.json`. Poniżej adresy potwierdzone w rozmowach.

| Adres | fc | Nazwa | Uwagi |
|---|---|---|---|
| 16–19 | 4 | temperatury: zewnętrzna, nawiew, wywiew, FPX | int16, ×0,1 |
| 256 / 257 | 3 | `supply_flow` / `exhaust_flow` | m³/h |
| 272 / 273 | 4 | intensywność nawiewu / wywiewu | % |
| 274 / 275 | 4 | `supply_flowrate_raw` / `exhaust_flowrate_raw` | przepływy zadane |
| 4192 / 4198 | 3 | `antifreeze_mode` / `antifreeze_stage` | FPX, 5 min |
| 4208 | 3 | `tryb_pracy` | 0 auto, 1 manual, 2 chwilowy |
| 4209 | 3 | `season_mode` | |
| 4210 | 3 | `manual_supply_rate` | intensywność manualna |
| 4211 | 3 | `temp_fan_speed` | intensywność chwilowa |
| 4224 | 3 | `special_mode` | funkcje specjalne |
| 4230 | 3 | `airing_coef` | intensywność wietrzenia |
| 4232 | 3 | `empty_house_coef` | |
| 4233 | 3 | `airing_panel_time` | czas wietrzenia, 1–45 min |
| 4320 | 3 | `bypass_off` | odwrócony |
| 4321–4323 | 3 | progi temperatur bypassu | °C, krok 0,5 |
| 4330 | 3 | `bypass_mode` | status |
| 4331 | 3 | `bypass_user_mode` | sposób działania |
| 4333 | 3 | `bypass_coef2` | |
| 4387 | 3 | `on_off` | zasilanie |
| 4400–4402 | 16 (zapis) | grupa trybu chwilowego | `[2, wartość, 1]` |
| cewka 9 | 1 | przepustnica bypassu otwarta | stan fizyczny |
| 8192, 8208, 8291, 8330 | 3 | początki bloków alarmów | 4 bloki |

Intensywność „otwarte okna” przyjmuje 10–100%, a 101 oznacza intensywność z bieżącego trybu (adres w pliku flow).

### 3.6 Komendy SET

Topic `rekuperator/set/<nazwa>`, każda komenda z walidacją zakresu (np. 99 dla pustego domu albo 4 dla bypassu są odrzucane). Po każdym SET włącza się fast polling. Znane komendy: `on_off`, `tryb_pracy`, `season_mode`, `manual_supply_rate`, `temp_fan_speed`, `airing_coef`, `empty_house_coef`, `airing_panel_time`, `bypass_off`, `bypass_user_mode`, `bypass_coef2`. Pozostałe z 16 to funkcje specjalne (cztery przełączniki), intensywność otwartych okien i progi temperatur bypassu.

### 3.7 Encje w HA (urządzenie „AirPack4”, 36 encji)

Grupy: temperatury (4), przepływy rzeczywiste i zadane, intensywności, tryb pracy (lista z polskimi nazwami, np. „automatyczny” w HA, 0 do centrali), sezon, zasilanie, intensywność manualna i chwilowa, czujnik „Funkcja specjalna” (wszystkie 12 stanów po polsku), cztery przełączniki (Wietrzenie, Otwarte okna, Pusty dom, Kominek), ustawienia wietrzenia, pustego domu i otwartych okien, bypass (status, „Bypass dozwolony”, sposób działania, „Przepustnica bypass otwarta”, trzy progi), FPX (tryb, stopień), alarm (binary_sensor problemu) i kody alarmów (z atrybutami).

Stan przełączników funkcji specjalnych pochodzi z odczytu centrali, więc włączenie na panelu też zapala przełącznik w HA. Przełącznik „Wietrzenie” świeci tylko przy wietrzeniu ręcznym (7). Otwarte pytanie: czy ma świecić przy każdym wietrzeniu (wtedy jego wyłączenie przerywałoby też wietrzenie z harmonogramu lub łazienki).

### 3.8 Alarmy

Cztery bloki odczytu co 60 s, 46 kodów: S2–S31, E99–E108, E138–E152, F142–F147. Wynik idzie na `rekuperator/state/alarms` jako jeden JSON (`problem`, `warning`, `error`, `count`, `codes`, `alarms[]` z kodem i opisem), publikowany przy zmianie albo co 5 minut. Offsety są liczone automatycznie z adresów. Flaga bez kodu w mapie daje „Nieznane ostrzeżenie” zamiast ciszy.

### 3.9 Dashboard

Pliki `airpack4_dashboard.yaml` (widok typu sections) i `airpack4.svg` (schemat dla picture-elements). Tylko standardowe karty, bez HACS. Zawartość: schemat centrali z czterema kanałami i wartościami na żywo, karta odzysku ciepła (sprawność wymiennika z temperatur i moc odzysku w kW; przy aktywnym bypassie lub za małej różnicy temperatur komunikat zamiast liczby), zegary przepływów, czerwona karta alarmów widoczna tylko przy alarmie, sterowanie, funkcje specjalne, wykresy z 24 h, bypass i FPX. YAML używa dokładnie wszystkich 36 encji.

Instalacja: SVG do `/config/www/` (bez katalogu `www` trzeba go utworzyć i zrestartować HA), nowy pulpit od zera, edytor raw, wklejenie YAML. Sprawdzenie grafiki: `http://<IP_HA>:8123/local/airpack4.svg`. **Status: niepotwierdzone.**

### 3.10 Do zweryfikowania na centrali

1. Przepływy po zmianie na fc 3: przy 70% powinny być w okolicy 210 m³/h.
2. Bloki alarmów: czy centrala nie odrzuca ich błędem „Illegal data address” przy adresach 8192, 8208, 8291 albo 8330. Jeśli tak, bloki trzeba podzielić.
3. Przełączenie trybu z HA na automatyczny: czy centrala wraca z trybu chwilowego.

### 3.11 Otwarte tematy

- **Opóźnienie 5 s przy funkcjach specjalnych.** Po SET stan w HA zmienia się dopiero przy pierwszym odczycie fast pollingu. Poprawka: natychmiastowa publikacja stanu po potwierdzeniu zapisu przez Modbus, potem natychmiastowy odczyt kontrolny tego rejestru (cofnięcie stanu, jeśli centrala nie przyjęła).
- **Discovery z dwoma topikami dostępności** (`nodered/status` i `rekuperator/status`), przed zmianą willa brokera.
- Ewentualne automatyczne wyłączenie „otwartych okien” po zadanym czasie (osobna encja z czasem).
- Decyzja o przełączniku „Wietrzenie” (sekcja 3.7).
- Instalacja dashboardu.
- Wentylator wspomagający na nawiewie (sprzęt).

---

## 4. Powiązane: lampa w sypialni na Shelly

Lampa `oswietlenie-sypialniamala-lampa` przeszła z Zigbee na Shelly. Flow pilota ma węzły „Toggle + Retry Init” i „Sprawdź i Retry”. Init przełącza (toggle) według stanu z globalnego `deviceStates`.

Problem: zakładka „Global state” subskrybowała tylko `zigbee2mqtt/#`, więc `deviceStates` nigdy nie dostawało stanu Shelly. Rozwiązanie w `global_state_shelly.json` (5 węzłów do dodania na tej zakładce, bez zastępowania istniejących):
- subskrypcja `shelly/#`, filtr na urządzenia `oswietlenie-*`, klucz w formacie Zigbee, np. `oswietlenie-sypialniamala-lampa/switch/0`, stan „ON”/„OFF”; obsługa `status/<komponent>` i `NotifyStatus` (częściowe powiadomienia są scalane, nie kasują stanu); obsługa także dimmerów (`light:0` z jasnością),
- `status_update` do każdego Shelly z listy po starcie i co 5 minut.

Nowy „Sprawdź i Retry” używa klucza i topicu Shelly (`shelly/oswietlenie-sypialniamala-lampa/command/switch:0`, payload „on”/„off”), normalizuje stan, robi do 3 ponowień i pokazuje status pod węzłem. Opóźnienie ponowienia powinno wynosić 2 s, zgodnie z nazwą węzła (było 1 s). W Shelly trzeba włączyć obie opcje MQTT (generic status i RPC notifications). **Status: niepotwierdzone.**

---

## 5. Decyzje architektoniczne (zebrane)

1. Oświetlenie salonu jest niezależne od HA. Node-RED jest właścicielem stanu i logiki, HA dostaje encje przez MQTT Discovery jako osobne urządzenie.
2. Cel trybu auto jest oddzielny od scen.
3. Wspólny will `nodered/status` dla wszystkich modułów Node-RED, plus własny topic dostępności każdego modułu, `availability_mode: all`.
4. Persystencja Node-RED przez nazwany magazyn `persist` (localfilesystem), nie przez zmianę magazynu domyślnego.
5. Każde polecenie jest potwierdzane w stanie natychmiast (oświetlenie już tak działa, AirPack4 do poprawki).
6. AirPack4: availability to zdrowie Modbusa, alarmy czytane blokami, Discovery z jednej tabeli, ochrona generacji pętli.
7. Centralna tabela `logs` w Supabase (`timestamp`, `source`, `level`, `message`) jako logger wszystkich serwisów, z dostępem dla agenta.
8. Proste komendy głosowe w HA przez Ollamę lokalnie (mały podzbiór encji), złożone zadania przez Claude API.

---

## 6. Niespójności do wyjaśnienia

1. **Tabela `logs` a instrukcje projektu.** Instrukcje mówią: „Tabela `events` jest wspólna dla wszystkich domen — nie twórz osobnych tabel logów”. Decyzja z rozmowy o oświetleniu to osobna tabela `logs` na surowe logi techniczne, właśnie po to, żeby nie zaśmiecać `events`. Trzeba zaktualizować regułę w instrukcjach albo zmienić decyzję.
2. **Instrukcje projektu wskazują `flows_airpack4_v2.json`.** Aktualny plik to `flows_airpack4_v8.json`. Instrukcje trzeba poprawić ręcznie w ustawieniach projektu.
3. **`copilot_architecture.md` ma nieaktualny opis oświetlenia** („pełna specyfikacja + audyt”, `input_text.salon_log_raw`). Nie zna wersji v1, niezależności od HA ani kalibracji. Opis AirPack4 nie zna przejścia na `nodered/status`.
4. **Wpis w pamięci projektu** mówi o persystencji przez `localfilesystem` jako magazyn domyślny. Aktualna decyzja to nazwany magazyn `persist`.
5. **Will brokera** jest dziś ustawiony na `rekuperator/status`, a oświetlenie v1 oczekuje `nodered/status`. Do rozwiązania kolejnością z sekcji 1.

---

## 7. Pliki

| Plik | Zawartość | Skąd |
|---|---|---|
| `flows_salon_swiatlo_v1.json` | flow oświetlenia v1, 16 węzłów | czat o oświetleniu |
| `flows_airpack4_v8.json` | flow AirPack4, 194 węzły | czat „Home Assistant” |
| `airpack4_dashboard.yaml`, `airpack4.svg`, `airpack4_dashboard_podglad.png` | dashboard rekuperatora | czat „Home Assistant” |
| `global_state_shelly.json` | 5 węzłów stanu Shelly dla „Global state” | czat „Home Assistant” |
| `oswietlenie-salon-dokumentacja.md` | **nieaktualny** opis oświetlenia sprzed v1 | czat o oświetleniu |
| `flows_airpack4_v2.json` | **nie używać**, błędy | czat „Home Assistant” |
