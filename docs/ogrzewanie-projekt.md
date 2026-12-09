# Ogrzewanie: projekt automatyzacji

Status: **projekt, do akceptacji**. Nic jeszcze nie jest wdrożone. Decyzje oznaczone **D1–D4** czekają na Twoją odpowiedź. Przy każdej jest moja rekomendacja.

## 0. Wymagania (z Twoich odpowiedzi)

| # | Wymaganie |
|---|---|
| W1 | **HC1 (grzejniki: łazienka dół, łazienka góra, biuro na antresoli).** Jeśli którakolwiek głowica jest otwarta, `manualtemp` idzie wysoko (np. 28°C), żeby w obiegu była ciepła woda. Gdy wszystkie są zamknięte, nisko (np. 17°C). |
| W2 | Głowice to **Shelly BLU TRV** (Bluetooth). Każda ma własny harmonogram godzin i temperatur. Harmonogramy mają być widoczne i łatwe do zmiany z HA, bez wchodzenia do aplikacji Shelly. |
| W3 | **HC2 (podłogówka: bawialnia, salon z jadalnią, kuchnia, sypialnia, sypialnia mała).** Zadana temperatura jest stała. Zamiast czujnika RC310 (salon, ściana kotłowni, wahania przy pracy suszarki) obieg ma dostawać **wirtualną temperaturę**: średnią ważoną z 3 pokoi z oknami, z wagami zależnymi od pory dnia. |
| W4 | Logika w Node-RED, HA tylko do pokazywania danych i zmiany ustawień. Komunikacja przez MQTT, nie przez integracje. |
| W5 | Każda automatyzacja ma fallback, czyli działa sensownie, gdy Node-RED (albo całe Pi) nie działa. |
| W6 | Docelowo: obecność, urlop, otwarte okna. |

## 1. Schemat

```
 Shelly BLU TRV ×3 ──BLE──> bramka BLU (Shelly) ──MQTT──┐
 czujniki 3 pokoi ─────────────────────────────MQTT─────┤
                                                        v
 HA (UI: encje z MQTT discovery) <──MQTT──> Node-RED (Pi4) ──MQTT──> EMS-ESP ──EMS──> RC310 / MM100 / kocioł
                                               │
                                               └─ heartbeat ──> watchdog w EMS-ESP (D4)
```

Przestrzeń tematów dla własnej automatyki: **`dom/...`**, na przykład `dom/ogrzewanie/...` i `dom/nodered/...`. Urządzenia zostają przy swoich prefiksach (`zigbee2mqtt/`, `ems/`, `shelly/`).

## 2. HC1: przełączanie obiegu według głowic

### Logika

Dane z każdej głowicy, z bramki BLU: położenie zaworu `pos` (%), `target_C`, `current_C`, czas ostatniego odczytu. Nazwy pól trzeba potwierdzić na zrzucie MQTT z Twojej bramki.

```
zapotrzebowanie_i = pos_i >= PROG_ON (15%) przez >= 3 min
brak_i            = pos_i <= PROG_OFF (5%) przez >= 10 min
dane_nieswieze_i  = brak odczytu > 30 min              → traktuj jak zapotrzebowanie (bezpieczniej)

HC1 = ON,  gdy którakolwiek głowica ma zapotrzebowanie (albo nieświeże dane)
HC1 = OFF, gdy wszystkie mają „brak” od >= 15 min
Minimalny czas ON 20 min, minimalny czas OFF 10 min (żeby obieg i kocioł nie taktowały)
Najwyżej 1 zapis do RC310 na 5 min, i tylko przy zmianie stanu (oszczędza pamięć RC310 i magistralę)
```

Pętla jest samoregulująca. Głowica w zimnym pokoju się otwiera, obieg rusza, pokój się nagrzewa, głowica się przymyka. Gdy wszystkie są zamknięte, obieg staje.

Wszystkie progi są parametrami, które zmieniasz z HA: `PROG_ON`, `PROG_OFF`, opóźnienia, temperatura ON i OFF.

### D1. Jak „włączać” HC1?

| Opcja | Jak działa | Plusy | Minusy |
|---|---|---|---|
| **1a (Twoja)**: `manualtemp` 28 / 17, regulacja `room` | Przy 28°C regulator widzi duży niedogrzew i podnosi zasilanie do `maxflowtemp` | nic nie trzeba przestawiać w RC310 | zasilanie zawsze idzie do maksimum (dziś **60°C**), więc gorąca woda na powrocie ogranicza kondensację |
| **1b**: regulacja pogodowa (`controlmode: outdoor`, `roominfluence: 0`). ON = normalna zadana (~21), OFF = wyłączenie obiegu (np. `summersetmode: summer`) | temperatura zasilania z krzywej grzewczej, np. około 44°C przy −4°C | niższe temperatury, lepsza kondensacja, łagodniej dla głowic | więcej zmian w RC310; trzeba przetestować, jak RC310 przełącza lato/zima dla jednego obiegu |

**Rekomendacja:** zacząć od **1a**, ale obniżyć `maxflowtemp` HC1 do około 50–55°C i sprawdzić, czy łazienki dogrzewają się przy mrozie. Gdy będą dane (etap 3), sprawdzić 1b. Zmiana między wariantami to tylko inne wartości w jednym węźle, cała logika zostaje.

### Pytania techniczne do HC1

- Pompa obiegu HC1 (PC1 na MM100): jaki model? Czy jest zawór różnicy ciśnień albo bypass? Przy zamkniętych głowicach pompa pracuje na zamknięte zawory.
- Pompa chodzi teraz mimo nieaktywnego obiegu. Najpewniej przyczyną jest ochrona przed zamarzaniem (`nofrostmode: outdoor`, próg 5°C, na zewnątrz −3,7°C). Szczegóły w `ustalenia-2026-12-09.md`.

## 3. Harmonogramy głowic

### D3. Gdzie trzymać harmonogram?

| Opcja | Opis | Plusy | Minusy |
|---|---|---|---|
| 3a | Pomocnik `schedule` w HA dla każdej głowicy plus `input_number` komfort/eko. Do MQTT przez `mqtt_statestream` (integracja HA z konfiguracji YAML, bez automatyzacji). Node-RED ustawia głowice. | natywny edytor tygodniowy w HA, szybko | HA staje się potrzebne do działania; tylko 2 poziomy temperatury |
| 3b | Harmonogram trzymany w Node-RED (JSON z retain pod `dom/ogrzewanie/harmonogram/<glowica>`). Edycja w HA przez encje MQTT discovery. Node-RED sprawdza poprawność i wysyła temperatury do głowic (`BluTrv.Call` → `TRV.SetTarget`). | HA jest tylko edytorem | prosty edytor tekstowy do czasu własnej karty w nowym HA (etap 4) |
| **3c** | Jak 3b, a dodatkowo Node-RED **zapisuje harmonogram w bramce BLU** (harmonogramy Shelly wywołujące `BluTrv.Call`) | harmonogramy działają bez Pi, Node-RED i HA (fallback na poziomie urządzenia) | trzeba sprawdzić, czy harmonogramy bramki obsługują `BluTrv.Call` |

**Rekomendacja: 3c.** Źródłem prawdy jest Node-RED, harmonogram wykonuje bramka, a HA służy do edycji. Ręczna zmiana z HA („do następnego punktu harmonogramu”) to bezpośrednie `TRV.SetTarget`. Następny punkt harmonogramu w bramce sam ją nadpisze. Jeśli sprawdzenie 3c wypadnie źle, zostaje 3b, a przy awarii głowica trzyma ostatnią temperaturę.

## 4. HC2: wirtualna temperatura pokojowa

### Obliczenie

```
T_wirt = Σ w_i(pora) · T_i / Σ w_i(pora)       (sumy tylko po czujnikach „ważnych”)

czujnik ważny = odczyt młodszy niż 30 min, wartość 10–35°C, okno zamknięte (gdy będą czujniki okien)
wygładzenie: średnia z 10 min, zaokrąglenie 0,1°C
żaden czujnik ważny → tryb awaryjny (RC310 wraca do własnego czujnika)
```

Profile pory dnia z przykładowymi wagami. Pokoje i wagi do ustalenia z Tobą, to tylko szkic:

| Profil | Godziny | Pokój A | Pokój B | Pokój C |
|---|---|---|---|---|
| noc | 22:00–06:00 | 0,5 | 0,4 | 0,1 |
| rano | 06:00–09:00 | 0,3 | 0,3 | 0,4 |
| dzień | 09:00–22:00 | 0,1 | 0,2 | 0,7 |

Wagi i godziny zmieniasz w HA. Node-RED publikuje wynik razem ze składnikami, żeby było widać, skąd wzięła się liczba: `dom/ogrzewanie/hc2/temp_wirtualna` → `{"value":20.6,"profil":"noc","skladniki":{...}}`.

Wirtualna temperatura działa w RC310 tylko przez `roominfluence` (dziś **3 K**). Przy regulacji „outside basepoint” błąd temperatury pokoju przesuwa zasilanie najwyżej o ±3 K. To naturalny bezpiecznik. Jeśli wpływ okaże się za słaby, podnosimy `roominfluence`.

**Okna (później):** gdy okno w pokoju jest otwarte, czujnik tego pokoju wypada ze średniej na czas otwarcia plus 30 min. Inaczej każde wietrzenie podnosi temperaturę zasilania podłogówki.

### D2. Jak podać tę temperaturę do RC310?

| Opcja | Jak | Plusy | Minusy / ryzyko |
|---|---|---|---|
| **2a**: emulacja pilota w EMS-ESP | `ems/thermostat/hc2/control` = `RC100H` (dla RC3x0 wymagane RC200 albo RC100H), potem regularnie `ems/thermostat/hc2/remotetemp`. Wyłączenie: `remotetemp = -1`, potem `control` z powrotem na RC310. | „Prawdziwy” mechanizm, RC310 widzi obieg z pilotem | Pierwsza wartość musi przyjść w ciągu około 1 minuty od zmiany `control`, inaczej RC310 zgłosi błąd. Wartość trzeba podtrzymywać. Nie wiadomo, co RC310 robi, gdy pilot „zniknie”: przy HC1 widzieliśmy już błąd A11/3071. **Trzeba przetestować.** |
| **2b**: przesunięcie `manualtemp` | RC310 mierzy dalej sam, a Node-RED liczy `manualtemp = T_zadana + (T_RC310 − T_wirt)`, ograniczone do ±2 K, krok 0,5. Zapis tylko przy zmianie, najwyżej co 15 min. | Bez emulacji, bez ryzyka błędów magistrali. Gdy Node-RED padnie, zostaje ostatnie przesunięcie (najwyżej ±2 K). | Rozwiązanie pośrednie. RC310 pokazuje „dziwną” zadaną. Więcej zapisów do RC310. |

**Rekomendacja:** przetestować **2a** w kontrolowanym oknie (scenariusz w punkcie 7). Jeśli zachowanie przy utracie pilota okaże się złe (błąd, który blokuje grzanie), przejść na **2b**. Logika liczenia średniej jest ta sama, różni się tylko węzeł wyjściowy.

## 5. Bezpieczne stany i fallbacki

Zasada: **przy awarii HC1 ma grzać**, bo ON kosztuje tylko trochę sprawności, a OFF to zimne łazienki. **HC2 wraca do czujnika RC310.**

| Awaria | HC1 | HC2 | Głowice | CWU |
|---|---|---|---|---|
| Node-RED nie działa | watchdog ustawia `manualtemp` 28 (ON) | 2a: watchdog wyłącza emulację; 2b: zostaje ostatnie przesunięcie (≤ ±2 K) | 3c: harmonogram w bramce działa dalej | RC310, własny program |
| Całe Pi4 nie działa | jak wyżej (watchdog w EMS-ESP nie potrzebuje Pi) | jak wyżej | jak wyżej | jak wyżej |
| HA nie działa | bez wpływu (nie da się tylko zmieniać ustawień) | bez wpływu | bez wpływu | bez wpływu |
| EMS-ESP nie działa | RC310 trzyma ostatnią wartość, **ryzyko: 17 = zimne łazienki**, potrzebny alert | 2a: RC310 traci pilota, do przetestowania; 2b: OK | – | – |
| Bramka BLU nie działa | brak danych z głowic = zapotrzebowanie, więc HC1 ON | – | głowice trzymają ostatnią temperaturę | – |
| Padł czujnik w pokoju | – | wypada ze średniej; gdy padną wszystkie, RC310 wraca do własnego czujnika | – | – |

### D4. Gdzie działa watchdog?

| Opcja | Opis |
|---|---|
| **4a**: w EMS-ESP | Node-RED co minutę zapisuje heartbeat do własnej encji EMS-ESP (w RAM). Harmonogram EMS-ESP co około 10 min sprawdza, czy heartbeat się zmienił. Jeśli nie, ustawia bezpieczne wartości (HC1 ON, HC2 bez emulacji). Działa niezależnie od Pi4. **Do sprawdzenia w EMS-ESP 3.8.6:** encje w RAM i warunki w harmonogramie. |
| 4b: automatyzacja w HA | jedyny wyjątek od zasady „bez automatyzacji w HA”. Musiałaby mówić do EMS-ESP przez HTTP, bo broker na Pi może leżeć. |
| 4c: osobny mały kontener (np. na Synology) | kolejny element do utrzymania |

**Rekomendacja: 4a.** EMS-ESP jest najbliżej kotła i nie zależy od Pi. Jeśli funkcje 3.8.6 na to nie pozwolą, to 4c.

## 6. Encje w HA i tematy MQTT

Node-RED publikuje encje przez **MQTT discovery** (retain). Dzięki temu pojawią się w obecnym HA i same w nowym po migracji, bez ręcznego przenoszenia.

| Encja (przykład) | Typ | Temat stanu / polecenia |
|---|---|---|
| Ogrzewanie: automatyka | switch | `dom/ogrzewanie/automatyka` (OFF = Node-RED nic nie zapisuje do RC310) |
| HC1: zapotrzebowanie | binary_sensor + atrybuty (która głowica) | `dom/ogrzewanie/hc1/zapotrzebowanie` |
| HC1: temp. ON / OFF | number | `dom/ogrzewanie/config/hc1/temp_on`, `.../temp_off` |
| HC1: próg otwarcia, opóźnienia | number | `dom/ogrzewanie/config/hc1/...` |
| HC2: temperatura wirtualna | sensor + składniki | `dom/ogrzewanie/hc2/temp_wirtualna` |
| HC2: temperatura zadana | number | `dom/ogrzewanie/config/hc2/temp_zadana` |
| HC2: wagi i godziny profili | number / text | `dom/ogrzewanie/config/hc2/profil/<nazwa>/...` |
| Głowica X: harmonogram | text (do czasu własnej karty) | `dom/ogrzewanie/harmonogram/<glowica>` |
| Node-RED: status | binary_sensor (LWT) | `dom/nodered/status` online/offline |

Konfiguracja jest w MQTT z retain, więc po restarcie Node-RED wraca do tych samych ustawień. Kopia trafia do backupu.

## 7. Wdrożenie krok po kroku

1. **Etap 0:** kopia Pi4 i pełne eksporty (patrz `plan.md`).
2. **Tryb cienia (3–7 dni):** Node-RED liczy zapotrzebowanie HC1 i temperaturę wirtualną HC2 i publikuje je pod `dom/...`, ale **nic nie zapisuje do EMS-ESP**. W HA widać, co by zrobił. Na tym etapie dobieramy wagi i progi.
3. **Test HC1 ręcznie:** z MQTT `manualtemp` 28, potem 17. Obserwacja: temperatura zasilania, czas nagrzania łazienek, pompa. Ustalenie `maxflowtemp`.
4. **Test 2a (emulacja pilota HC2)** w dzień, przy Tobie:
   - `control` = RC100H, `remotetemp` w ciągu 1 min, potem co minutę. Obserwacja: kody błędów, `currtemp`, `curroominfl`, `targetflowtemp`.
   - Symulacja awarii: przestać wysyłać na 15 i 60 min. Co robi RC310?
   - Wyjście: `remotetemp -1`, `control` RC310. Czy wszystko wraca bez błędów?
5. **Włączenie HC1** (zapis), obserwacja przez kilka dni.
6. **Włączenie HC2** (2a albo 2b, zależnie od testu 4).
7. **Watchdog:** konfiguracja i test przez zatrzymanie kontenera Node-RED. Czy po około 10 min pojawiają się bezpieczne stany?
8. **Harmonogramy głowic** (3c).
9. **Alerty** (punkt 8).

## 8. Alerty ogrzewania (deterministyczne, w Node-RED)

| Alert | Próg |
|---|---|
| Ciśnienie instalacji | < 1,0 bar ostrzeżenie, < 0,8 bar krytyczny |
| Nowy kod błędu kotła albo RC310 | zmiana `lastcode` / kod serwisowy |
| EMS-ESP bez heartbeatu | > 3 min |
| Czujnik pokojowy albo głowica bez danych | > 60 min; niska bateria |
| HC1 ON nieprzerwanie | > 6 h (głowica się zacięła?) |
| CWU rano za zimna | < 40°C o 06:30 |
| Dezynfekcja się nie wykonała | brak `disinfecting` we wtorek |
| Przegląd kotła | data minęła |

Kanał powiadomień do wyboru (`plan.md`, decyzja D8).

## 9. Później (po ustabilizowaniu)

- **Okna:** głowica w pokoju z otwartym oknem przechodzi na ochronę (np. 7°C), a pokój wypada ze średniej HC2.
- **Urlop:** HC2 −2 K (podłogówka ma dużą bezwładność, więc powrót do normy na 24–36 h przed przyjazdem), głowice na eko, CWU na eko albo wyłączona. Przed powrotem dezynfekcja i ładowanie.
- **Obecność:** eko dla głowic, gdy nikogo nie ma. Na podłogówkę ma to mały wpływ.
- **CWU (pomysły):** przycisk „naładuj teraz” w HA (`dhw/charge`), dopasowanie harmonogramu do wykrytych pryszniców (EMS-ESP liczy ich czas), tryb urlopowy, alert przy nieudanej dezynfekcji, statystyki gazu: CWU wobec ogrzewania.
- **Prognoza pogody:** dla podłogówki sterowanie z wyprzedzeniem ma sens (bezwładność), ale dopiero gdy będą dane historyczne do oceny.

## 10. Czego potrzebuję do ogrzewania

1. Lista głowic: pokój, nazwa w Shelly, przez którą bramkę.
2. Model i firmware bramki BLU, jej prefiks MQTT, zrzut `<prefiks bramki>/#` z około 5 minut (stan głowic z polami).
3. Czujniki dla HC2: **które 3 pokoje** i jakie czujniki (model, jak trafiają do MQTT). W Zigbee nie ma żadnego czujnika temperatury.
4. Szkic wag i godzin profili (może być luźny, dopracujemy w trybie cienia).
5. Pompa HC1 i bypass (punkt 2).
