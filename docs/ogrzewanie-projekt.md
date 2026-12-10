# Ogrzewanie: projekt automatyzacji

Status: **projekt**. Nic jeszcze nie jest wdrożone. Decyzje D1–D4 podjęte 10.12 (oznaczone niżej). Pokoje do średniej HC2 potwierdzone.

## 0. Wymagania (z Twoich odpowiedzi)

| # | Wymaganie |
|---|---|
| W1 | **HC1 (grzejniki: łazienka dół, łazienka góra, biuro na antresoli).** Jeśli którakolwiek głowica jest otwarta, `manualtemp` idzie wysoko (np. 28°C), żeby w obiegu była ciepła woda. Gdy wszystkie są zamknięte, nisko (np. 17°C). |
| W2 | Głowice to **Shelly BLU TRV** (Bluetooth). Każda ma własny harmonogram godzin i temperatur. Harmonogramy mają być widoczne i łatwe do zmiany z HA, bez wchodzenia do aplikacji Shelly. |
| W3 | **HC2 (podłogówka: bawialnia, salon z jadalnią, kuchnia, sypialnia, sypialnia mała).** Zadana temperatura jest stała. Zamiast czujnika RC310 (salon, ściana kotłowni, wahania przy pracy suszarki) obieg ma dostawać **wirtualną temperaturę**: średnią ważoną z 3 pokoi z oknami, z wagami zależnymi od pory dnia. |
| W4 | Logika w Node-RED, HA tylko do pokazywania danych i zmiany ustawień. Komunikacja przez MQTT, nie przez integracje. |
| W5 | Każda automatyzacja ma fallback, czyli działa sensownie, gdy Node-RED (albo całe Pi) nie działa. |
| W6 | Docelowo: obecność, urlop, otwarte okna. |

## 0a. Sprzęt (stan 10.12, szczegóły w `siec-i-bluetooth.md`)

**Głowice HC1 (4 szt.):**

| Grzejnik | Bramka BLU | Komponent | Zewnętrzny czujnik | Bateria |
|---|---|---|---|---|
| łazienka dół | `sterownik-rekuperator-bluetooth` (.60) | blutrv:200 | Shelly BLU H&T (bthomesensor:206) | 62% |
| łazienka góra | `sterownik-antresola-bluetooth` (.81) | blutrv:202 | bthomesensor:216 | 76% |
| biuro (antresola) lewy | `sterownik-antresola-bluetooth` (.81) | blutrv:201 | **brak** (reguluje według czujnika przy grzejniku) | 100% |
| biuro (antresola) prawy | `sterownik-antresola-bluetooth` (.81) | blutrv:200 | bthomesensor:210 | **25%** |

**Stan głowic jest w MQTT** (korekta 10.12, wcześniej błędnie napisałem, że go nie ma). Bramka publikuje go na `shelly/<bramka>/status/blutrv:<id>` przy każdym odczycie, w praktyce co 40–60 s:

```json
{"id":200,"target_C":20.9,"current_C":20.9,"pos":100,"connected":true,"rssi":-50,"battery":63,
 "packet_id":196,"last_updated_ts":1796860510,"paired":true,"rpc":true,"fw_ver":"v1.2.10"}
```

Node-RED tylko subskrybuje te 4 tematy. RPC po MQTT jest potrzebne wyłącznie do zapisu (harmonogramy, `TRV.SetTarget`).

**Czujniki pokojowe (Bluetooth, BTHome):** sypialnia, sypialnia mała, bawialnia, salon, łazienka dół (termometry Xiaomi z pvvx) oraz trzy Shelly BLU H&T przy głowicach (biuro, łazienki). Termometry Xiaomi widzi dziś tylko HA (dekoduje je u siebie ze skanerów BT). Żeby trafiły do Node-RED, trzeba je **sparować z bramką BLU jako urządzenia BTHome**; bramka opublikuje gotowe wartości na `status/bthomesensor:<id>`. Plan B, gdyby bramka ich nie przyjęła albo nie miała zasięgu: skrypt BLE na najbliższym urządzeniu Shelly, który publikuje tylko te czujniki.

- **Średnia HC2 (potwierdzone 10.12): sypialnia, sypialnia mała, bawialnia.** Czujnik w bawialni ma 32% baterii.
- **Stan 10.12 wieczorem:** czujniki sypialni i sypialni małej dodane jako BTHome do `oswietlenie-sypialnia-lampa` (.61), bawialni do `oswietlenie-salon-szyna` (.77). Zapasowo: sypialnia i sypialnia mała → .77, bawialnia → .81 (`siec-i-bluetooth.md` §3.4).
- **Jak Node-RED czyta czujniki:** subskrypcja `shelly/+/status/bthomesensor:+`. Numer komponentu na każdym urządzeniu jest inny, więc przy starcie (i co godzinę) Node-RED pobiera przez RPC po MQTT konfigurację komponentów (`Shelly.GetComponents`, pole `addr` i `obj_id`) i mapuje każdy `bthomesensor` na adres MAC czujnika. Ten sam czujnik podpięty do dwóch urządzeń daje dwa źródła: liczy się najświeższy odczyt.
- **Salon** (osobny termometr, nie RC310): diagnostyka. Porównanie z RC310 na ścianie kotłowni i z mocą suszarki pokaże, ile ściana zawyża odczyt. Ewentualnie później czwarty składnik średniej z małą wagą.
- **Łazienka dół** (termometr Xiaomi obok Shelly H&T): podgląd i kontrola czujnika głowicy.
- **AirGradient** (gabinet, sypialnia, salon, balkon): służą do CO₂ i pyłów (plan 2.15). Do ogrzewania tylko temperatura zewnętrzna z balkonu jako porównanie z czujnikiem kotła; temperatury wewnętrzne AirGradientów nie wchodzą do średniej (urządzenie samo się grzeje).

## 1. Schemat

```
 Shelly BLU TRV ×4 ──BLE──> bramki BLU (Shelly) ─MQTT────┐
 czujniki 3 pokoi ──BLE──> bramka BLU ──────────MQTT────┤
                                                        v
 HA (UI: encje z MQTT discovery) <──MQTT──> Node-RED (Pi4) ──MQTT──> EMS-ESP ──EMS──> RC310 / MM100 / kocioł
                                               │
                                               └─ heartbeat ──> watchdog w EMS-ESP (D4)
```

Tematy według wzorca modułów, który już stosujesz w AirPack4 i oświetleniu salonu (`plan.md`, zasada 7): `ogrzewanie/state/<nazwa>` (stan, retain), `ogrzewanie/set/<nazwa>` (polecenia i ustawienia z HA), `ogrzewanie/status` (dostępność modułu) oraz wspólny will `nodered/status`. Urządzenia zostają przy swoich prefiksach (`zigbee2mqtt/`, `ems/`, `shelly/`).

## 2. HC1: przełączanie obiegu według głowic

### Logika

Dane z każdej głowicy, z tematu `shelly/<bramka>/status/blutrv:<id>`: położenie zaworu `pos` (%), `target_C`, `current_C`, `connected`, `battery`, czas ostatniego odczytu `last_updated_ts` (pola potwierdzone 10.12).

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

### D1. Jak „włączać” HC1? (**decyzja 10.12: 1a**)

| Opcja | Jak działa | Plusy | Minusy |
|---|---|---|---|
| **1a (Twoja)**: `manualtemp` 28 / 17, regulacja `room` | Przy 28°C regulator widzi duży niedogrzew i podnosi zasilanie do `maxflowtemp` | nic nie trzeba przestawiać w RC310 | zasilanie zawsze idzie do maksimum (dziś **60°C**), więc gorąca woda na powrocie ogranicza kondensację |
| **1b**: regulacja pogodowa (`controlmode: outdoor`, `roominfluence: 0`). ON = normalna zadana (~21), OFF = wyłączenie obiegu (np. `summersetmode: summer`) | temperatura zasilania z krzywej grzewczej, np. około 44°C przy −4°C | niższe temperatury, lepsza kondensacja, łagodniej dla głowic | więcej zmian w RC310; trzeba przetestować, jak RC310 przełącza lato/zima dla jednego obiegu |

**Rekomendacja:** zacząć od **1a**, ale obniżyć `maxflowtemp` HC1 do około 50–55°C i sprawdzić, czy łazienki dogrzewają się przy mrozie. Gdy będą dane (etap 3), sprawdzić 1b. Zmiana między wariantami to tylko inne wartości w jednym węźle, cała logika zostaje.

### Pytania techniczne do HC1

- Pompa obiegu HC1 (PC1 na MM100): jaki model? Czy jest zawór różnicy ciśnień albo bypass? Przy zamkniętych głowicach pompa pracuje na zamknięte zawory.
- Pompa chodzi teraz mimo nieaktywnego obiegu. Najpewniej przyczyną jest ochrona przed zamarzaniem (`nofrostmode: outdoor`, próg 5°C, na zewnątrz −3,7°C). Szczegóły w `ustalenia-2026-12-09.md`.

## 3. Harmonogramy głowic (**decyzja 10.12: harmonogramy zostają w Shelly**)

Shelly sam steruje głowicami według swoich harmonogramów i nic tego nie obchodzi. Node-RED jest tylko tłumaczem między HA a Shelly:

```
HA (edycja) → MQTT → Node-RED (sprawdzenie poprawności) → RPC po MQTT → harmonogram w Shelly
Shelly (odczyt harmonogramu) → Node-RED → encje w HA (podgląd)
```

- Źródłem prawdy jest **harmonogram w Shelly**. Node-RED odczytuje go przy starcie, co godzinę i po każdej zmianie, więc zmiana zrobiona w aplikacji Shelly też będzie widoczna w HA.
- Przy awarii Node-RED albo HA głowice dalej działają według harmonogramu. To jest fallback na poziomie urządzenia.
- Gdzie dokładnie Shelly trzyma harmonogram głowicy? **W bramkach nie** (`Schedule.List` na obu bramkach jest pusty), więc najpewniej w samej głowicy. Od tego zależy, jakie wywołania RPC użyje Node-RED. Pierwszy eksport tego nie pokazał (stronicowanie listy komponentów), poprawiony skrypt pobiera reguły harmonogramu każdej głowicy: `./tools/zbierz-shelly.sh 192.168.1.81 192.168.1.60`.
- **Format harmonogramu** (dokumentacja Shelly BLU TRV): w głowicy jest do **10 reguł**. Każda ma `rule_id`, `enable`, `timespec` (cron z 6 polami: sekunda minuta godzina dzień miesiąc dzień_tygodnia, bez zer wiodących) i `target_C` (albo `pos`). Metody: `Trv.ListScheduleRules`, `Trv.AddScheduleRule`, `Trv.UpdateScheduleRule`, `Trv.RemoveScheduleRule`, wywoływane przez bramkę: `BluTrv.Call` z `{"id":<blutrv>,"method":"Trv.ListScheduleRules","params":{"id":0}}`. Odpowiedź idzie przez Bluetooth i może trwać do około minuty, więc Node-RED wysyła do bramki jedno wywołanie naraz i po każdym zapisie czyta reguły ponownie (potwierdzenie).
- Edytor w HA: na start 10 „slotów” na głowicę z MQTT discovery (włączony, dni tygodnia, godzina, temperatura). Node-RED zamienia je na cron i z powrotem. W nowym HA (etap 4) własna karta z widokiem tygodnia.
- Ręczna zmiana „do następnego punktu harmonogramu”: `TRV.SetTarget` przez bramkę, bez ruszania harmonogramu.

## 4. HC2: wirtualna temperatura pokojowa

### Obliczenie

```
T_wirt = Σ w_i(pora) · T_i / Σ w_i(pora)       (sumy tylko po czujnikach „ważnych”)

czujnik ważny = odczyt młodszy niż 30 min, wartość 10–35°C, okno zamknięte (gdy będą czujniki okien)
wygładzenie: średnia z 10 min, zaokrąglenie 0,1°C
żaden czujnik ważny → tryb awaryjny (RC310 wraca do własnego czujnika)
```

Profile pory dnia z przykładowymi wagami. Pokoje są potwierdzone, wagi i godziny to szkic do dopracowania w trybie cienia:

| Profil | Godziny | Sypialnia | Sypialnia mała | Bawialnia |
|---|---|---|---|---|
| noc | 22:00–06:00 | 0,5 | 0,4 | 0,1 |
| rano | 06:00–09:00 | 0,3 | 0,3 | 0,4 |
| dzień | 09:00–22:00 | 0,1 | 0,2 | 0,7 |

Wagi i godziny zmieniasz w HA. Node-RED publikuje wynik razem ze składnikami, żeby było widać, skąd wzięła się liczba: `ogrzewanie/state/hc2_temp_wirtualna` → `{"value":20.6,"profil":"noc","skladniki":{...}}`.

Wirtualna temperatura działa w RC310 tylko przez `roominfluence` (dziś **3 K**). Przy regulacji „outside basepoint” błąd temperatury pokoju przesuwa zasilanie najwyżej o ±3 K. To naturalny bezpiecznik. Jeśli wpływ okaże się za słaby, podnosimy `roominfluence`.

**Okna (później):** gdy okno w pokoju jest otwarte, czujnik tego pokoju wypada ze średniej na czas otwarcia plus 30 min. Inaczej każde wietrzenie podnosi temperaturę zasilania podłogówki.

### D2. Jak podać tę temperaturę do RC310? (**decyzja 10.12: najpierw test 2a**)

| Opcja | Jak | Plusy | Minusy / ryzyko |
|---|---|---|---|
| **2a**: emulacja pilota w EMS-ESP | `ems/thermostat/hc2/control` = `RC100H` (dla RC3x0 wymagane RC200 albo RC100H), potem regularnie `ems/thermostat/hc2/remotetemp`. Wyłączenie: `remotetemp = -1`, potem `control` z powrotem na RC310. | „Prawdziwy” mechanizm, RC310 widzi obieg z pilotem | Pierwsza wartość musi przyjść w ciągu około 1 minuty od zmiany `control`, inaczej RC310 zgłosi błąd. Wartość trzeba podtrzymywać. Nie wiadomo, co RC310 robi, gdy pilot „zniknie”: przy HC1 widzieliśmy już błąd A11/3071. **Trzeba przetestować.** |
| **2b**: przesunięcie `manualtemp` | RC310 mierzy dalej sam, a Node-RED liczy `manualtemp = T_zadana + (T_RC310 − T_wirt)`, ograniczone do ±2 K, krok 0,5. Zapis tylko przy zmianie, najwyżej co 15 min. | Bez emulacji, bez ryzyka błędów magistrali. Gdy Node-RED padnie, zostaje ostatnie przesunięcie (najwyżej ±2 K). | Rozwiązanie pośrednie. RC310 pokazuje „dziwną” zadaną. Więcej zapisów do RC310. |

**Rekomendacja:** przetestować **2a** w kontrolowanym oknie (scenariusz w punkcie 7). Jeśli zachowanie przy utracie pilota okaże się złe (błąd, który blokuje grzanie), przejść na **2b**. Logika liczenia średniej jest ta sama, różni się tylko węzeł wyjściowy.

**Fallback (ustalony 10.12):** gdy czujniki nie odpowiadają (bateria, zasięg) albo Node-RED nie działa, wraca „stara” temperatura, czyli czujnik RC310 z korektą `intoffset` (około −1,5 K). Korekta działa tylko w zakresie ±3 K, a przy bardzo ciepłej ścianie (suszarka) to za mało. Dlatego jest to stan awaryjny, a nie docelowy. Do rozważenia później: Shelly `gniazdko-kotlownia-suszarka` mierzy moc suszarki, więc Node-RED wie, kiedy ściana się grzeje, i może to pokazać albo uwzględnić.

## 5. Bezpieczne stany i fallbacki

Zasada: **przy awarii HC1 ma grzać**, bo ON kosztuje tylko trochę sprawności, a OFF to zimne łazienki. **HC2 wraca do czujnika RC310.**

| Awaria | HC1 | HC2 | Głowice | CWU |
|---|---|---|---|---|
| Node-RED nie działa | watchdog ustawia `manualtemp` 28 (ON) | 2a: watchdog wyłącza emulację, RC310 wraca do własnego czujnika z korektą | harmonogramy w Shelly działają dalej | RC310, własny program |
| Całe Pi4 nie działa | jak wyżej (watchdog w EMS-ESP nie potrzebuje Pi) | jak wyżej | jak wyżej | jak wyżej |
| HA nie działa | bez wpływu (nie da się tylko zmieniać ustawień) | bez wpływu | bez wpływu | bez wpływu |
| EMS-ESP nie działa | RC310 trzyma ostatnią wartość, **ryzyko: 17 = zimne łazienki**, potrzebny alert | 2a: RC310 traci pilota, do przetestowania; 2b: OK | – | – |
| Bramka BLU nie działa | brak danych z głowic = zapotrzebowanie, więc HC1 ON | – | głowice trzymają ostatnią temperaturę | – |
| Padł czujnik w pokoju | – | wypada ze średniej; gdy padną wszystkie, RC310 wraca do własnego czujnika | – | – |

### D4. Gdzie działa watchdog? (**decyzja 10.12: 4a, do sprawdzenia w EMS-ESP 3.8.6**)

| Opcja | Opis |
|---|---|
| **4a**: w EMS-ESP | Node-RED co minutę zapisuje heartbeat do własnej encji EMS-ESP (w RAM). Harmonogram EMS-ESP co około 10 min sprawdza, czy heartbeat się zmienił. Jeśli nie, ustawia bezpieczne wartości (HC1 ON, HC2 bez emulacji). Działa niezależnie od Pi4. **Do sprawdzenia w EMS-ESP 3.8.6:** encje w RAM i warunki w harmonogramie. |
| 4b: automatyzacja w HA | jedyny wyjątek od zasady „bez automatyzacji w HA”. Musiałaby mówić do EMS-ESP przez HTTP, bo broker na Pi może leżeć. |
| 4c: osobny mały kontener (np. na Synology) | kolejny element do utrzymania |

**Rekomendacja: 4a.** EMS-ESP jest najbliżej kotła i nie zależy od Pi. Jeśli funkcje 3.8.6 na to nie pozwolą, to 4c.

## 6. Encje w HA i tematy MQTT

Node-RED publikuje encje przez **MQTT discovery** (retain). Dzięki temu pojawią się w obecnym HA i same w nowym po migracji, bez ręcznego przenoszenia.

| Encja (przykład) | Typ | Stan / polecenie |
|---|---|---|
| Ogrzewanie: automatyka | switch | `ogrzewanie/state/automatyka` / `ogrzewanie/set/automatyka` (OFF = Node-RED nic nie zapisuje do RC310) |
| HC1: zapotrzebowanie | binary_sensor + atrybuty (która głowica) | `ogrzewanie/state/hc1_zapotrzebowanie` |
| HC1: temp. ON / OFF | number | `ogrzewanie/state/hc1_temp_on` / `ogrzewanie/set/hc1_temp_on` (i `hc1_temp_off`) |
| HC1: próg otwarcia, opóźnienia | number | `ogrzewanie/state/hc1_...` / `ogrzewanie/set/hc1_...` |
| HC2: temperatura wirtualna | sensor + składniki | `ogrzewanie/state/hc2_temp_wirtualna` |
| HC2: temperatura zadana | number | `ogrzewanie/state/hc2_temp_zadana` / `ogrzewanie/set/hc2_temp_zadana` |
| HC2: wagi i godziny profili | number / time | `ogrzewanie/state/hc2_profil_<nazwa>_<pole>` / `ogrzewanie/set/...` |
| Głowica X: reguły harmonogramu (do 10) | switch / time / select dni / number | `ogrzewanie/state/harmonogram_<glowica>` (JSON) / `ogrzewanie/set/harmonogram_<glowica>` |
| Dostępność | – | encje mają `availability_mode: all` na `nodered/status` i `ogrzewanie/status` |

Ustawienia są w stanie `ogrzewanie/state/...` (retain) i w magazynie kontekstu `persist` Node-RED, więc po restarcie Node-RED wraca do tych samych wartości. Kopia trafia do backupu.

## 7. Wdrożenie krok po kroku

1. **Etap 0:** kopia Pi4 i pełne eksporty (patrz `plan.md`).
2. **Tryb cienia (3–7 dni):** Node-RED liczy zapotrzebowanie HC1 i temperaturę wirtualną HC2 i publikuje je pod `ogrzewanie/state/...`, ale **nic nie zapisuje do EMS-ESP**. W HA widać, co by zrobił. Na tym etapie dobieramy wagi i progi.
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

| # | Co | Stan |
|---|---|---|
| 1 | Lista głowic i bramek | **jest** (punkt 0a) |
| 2 | Eksport z bramek BLU: komponenty, harmonogramy głowic | pierwszy jest; ponowny poprawionym skryptem: `./tools/zbierz-shelly.sh 192.168.1.81 192.168.1.60` |
| 3 | Pokoje dla średniej HC2: sypialnia, sypialnia mała, bawialnia | **potwierdzone**; następny krok: test parowania czujników z bramką BLU |
| 4 | Szkic wag i godzin profili | luźno, dopracujemy w trybie cienia |
| 5 | Pompa HC1: model, bypass | pytanie |
| 6 | Wymiana baterii: głowica biuro prawy (25%), czujnik bawialnia (32%) | do zrobienia |
