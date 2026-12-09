# Ustalenia z eksportów (9.12.2026)

Analiza plików z `exports/2026-12-09/`. Każdy punkt ma ocenę pewności: **pewne** (wynika wprost z danych), **prawdopodobne** (silna przesłanka, trzeba potwierdzić), **hipoteza**.

---

## 1. Ogrzewanie: odczyt z EMS-ESP (9.12.2026, około 21:13, na zewnątrz −3,7°C)

### HC1 (grzejniki: łazienki, biuro)

| Parametr | Wartość | Znaczenie |
|---|---|---|
| `mode` / `manualtemp` | manual / 19 | |
| `currtemp` (RC200 w biurze) | 21,4 | |
| `targetflowtemp` | **0** | obieg nie grzeje, bo w biurze jest cieplej niż zadane 19 |
| `controlmode` / `control` | room / RC200 | regulacja według temperatury w biurze |
| `designtemp` / `maxflowtemp` / `baseflowtemp` | 50 / 60 / 30 | |
| `summersetmode` | winter | grzanie niezależne od temperatury zewnętrznej |
| `nofrostmode` / `nofrosttemp` | outdoor / 5 | ochrona przed zamarzaniem według temperatury zewnętrznej, próg 5°C |
| mieszacz: `pumpstatus` / `activated` / `valvestatus` | on / off / 0% | pompa chodzi, zawór zamknięty |

Wnioski:

1. **Pewne:** teraz łazienki nie dostają ciepła z grzejników. O włączeniu obiegu decyduje temperatura w biurze. Plan „28/17 zależnie od głowic” rozwiązuje dokładnie ten problem.
2. **Prawdopodobne:** pompa HC1 chodzi przy nieaktywnym obiegu przez **ochronę przed zamarzaniem**. Jest ustawiona na temperaturę zewnętrzną z progiem 5°C, a na zewnątrz jest −3,7°C. Regulatory Buderusa przy aktywnej ochronie zwykle włączają pompę obiegu. Jak sprawdzić: pompa powinna się wyłączać, gdy na zewnątrz jest wyraźnie powyżej 5°C. Jeśli tak jest, to zachowanie poprawne. Ewentualne obniżenie progu to decyzja dla instalatora (ryzyko zamarznięcia rur w zimnych miejscach). Wcześniejsza hipoteza o otwierających się głowicach jest mniej prawdopodobna.
3. **Pewne:** w trybie `room` z zadaną 28°C i rzeczywistą około 21°C regulator będzie dążył do maksymalnej temperatury zasilania. To dziś **60°C**. Grzanie będzie działało, ale gorąca woda na powrocie ogranicza kondensację. Szczegóły i opcje są w `ogrzewanie-projekt.md` (decyzja D1).

### HC2 (podłogówka: bawialnia, salon z jadalnią, kuchnia, sypialnia, sypialnia mała)

| Parametr | Wartość | Znaczenie |
|---|---|---|
| `mode` / `manualtemp` | manual / 21 | |
| `currtemp` (RC310 w salonie) | 21,5 | czujnik na ścianie kotłowni |
| `intoffset` | **−1,4** | korekta czujnika RC310, już kompensuje ciepłą ścianę |
| `controlmode` | outside basepoint | regulacja pogodowa z korektą od temperatury pokoju |
| `roominfluence` / `curroominfl` | 3 / **−1,5** | pokój wpływa na zasilanie maksymalnie o ±3 K; teraz obniża o 1,5 K |
| `targetflowtemp` / mieszacz `flowtemphc` / zawór | 29 / 26,1 / 37% | |
| kocioł `selflowtemp` | 34 | = 29 + 5 K zapasu mieszacza (zgodnie z bazą wiedzy) |
| `summersetmode` / `summertemp` | auto / 16 | |

Wnioski:

1. **Pewne:** temperatura pokojowa wpływa na podłogówkę tylko przez `roominfluence`, czyli maksymalnie ±3 K na zasilaniu. To dobra wiadomość dla „wirtualnej temperatury”: nawet błędna wartość nie rozreguluje obiegu bardziej niż o 3 K. Jeśli średnia z pokoi ma mieć większy wpływ, trzeba podnieść `roominfluence`.
2. **Pewne:** pole `remotetemp` istnieje dla HC2 (teraz `null`). EMS-ESP potrafi emulować pilota dla RC310.

### Ciepła woda (CWU)

- Tryb `own prog`, zadana 55°C (eko 40°C), w zasobniku 59,9°C.
- Dezynfekcja: wtorek 07:00, 60°C.
- Pompy cyrkulacyjnej brak (`circpump off`).
- Udział CWU w energii: około 17% (`nrg` 220,95 wobec `nrgheat` 1087,97).
- EMS-ESP wykrywa prysznic (`shower_active`, ostatni trwał 565 s). To przyda się do automatyki CWU.

### Kocioł

- **Ciśnienie 0,9 bar**: bez zmian, nadal do uzupełnienia.
- **Przegląd**: termin minął 24.11.2025.
- Statystyki: 24 881 startów palnika w około 3,2 roku (`ubauptime`), średnio około 21 na dobę. Średni czas pracy palnika około 22 min na start. Taktowania nie widać w sumie, ale warto je obserwować przy małym obciążeniu (sama podłogówka, temperatura dodatnia).
- `lastcode`: `--(2964)` z 08.12.2026 23:21. Kod nieznany, sprawdzić w EMS-ESP (log), czy się powtarza.
- EMS-ESP: 3 ponowne połączenia z MQTT w 12 h pracy (`mqttreconnects`). Pewnie restarty brokera przy dzisiejszych zmianach. Obserwować.

---

## 2. Zigbee2MQTT: `configuration.yaml`

| # | Ustalenie | Pewność | Działanie |
|---|---|---|---|
| Z1 | `permit_join: true` w pliku. W Z2M 2.x nie działa (dołączanie zawsze ma limit czasu), to pozostałość. | prawdopodobne | usunąć linię |
| Z2 | `external_converters: [external_extensions/fut089z.js]`. W Z2M 2.x tej opcji już nie ma: konwertery ładują się automatycznie z `data/external_converters/`, rozszerzenia z `data/external_extensions/`. Konwerter FUT089Z (pilot MiBoxer) w katalogu rozszerzeń może się nie ładować albo generować błąd. | prawdopodobne | sprawdzić log startowy; czy pilot FUT089Z jest jeszcze używany (nie ma go na liście) |
| Z3 | `mqtt.discovery: true`, `mqtt.discovery_prefix: ha`. To nie są opcje Z2M (discovery ustawia się w `homeassistant:`). Najpewniej śmieci, ignorowane. HA i tak dostaje encje pod `homeassistant/`. | prawdopodobne | usunąć |
| Z4 | Pilot łazienkowy ma `retain: true` (i zbędne `optimistic: true`). Przy retain broker zapamiętuje ostatnią wiadomość z akcją. Po restarcie Node-RED albo ponownym połączeniu z brokerem flow może dostać starą akcję `single` i przełączyć lampę bez naciśnięcia. | prawdopodobne | usunąć `retain` i `optimistic` z pilota i wyczyścić zatrzymany temat |
| Z5 | 4 stare wpisy urządzeń i grupa `1000` (patrz `zigbee-urzadzenia.md`) | pewne | posprzątać |
| Z6 | `serial.port: tcp://192.168.1.41:6638`, czyli UZG-01 ma adres **192.168.1.41** | pewne | dopisane do bazy wiedzy |
| Z7 | `homeassistant.enabled: true` przy planie przejścia na nowe HA: discovery zostaje, nowe HA dostanie encje automatycznie | pewne | – |

---

## 3. Node-RED: zakładka `Oswietlenie-kotlownia`

Przesłano tylko tę jedną zakładkę. **Do dalszej analizy potrzebny jest eksport wszystkich flowów** (Menu → Export → All flows).

Działanie: kontaktron drzwi kotłowni. Otwarcie włącza lampę, zamknięcie ją wyłącza, a po 5 minutach od otwarcia lampa gaśnie sama.

| # | Problem | Skutek | Poprawka |
|---|---|---|---|
| N1 | Brak filtra zmian. Z2M publikuje pełny stan czujnika przy każdym raporcie (bateria, LQI, okresowy raport), a flow reaguje na każdy. | Gdy ktoś włączy światło ręcznie przy zamkniętych drzwiach, najbliższy raport kontaktronu je zgasi. Przy otwartych drzwiach każdy raport zapala światło i przedłuża timer. | węzeł `filter` (RBE) na `payload.contact` |
| N2 | Pole `reset` w węźle trigger ma wartość `payload.state`, a węzeł porównuje je dosłownie z `msg.payload`, więc to porównanie nigdy nie zachodzi. | Zamknięcie drzwi nie kasuje timera. Po 5 minutach idzie zbędne `OFF`, które może zgasić światło włączone w międzyczasie ręcznie. | resetować timer przy zamknięciu drzwi |
| N3 | Logika „zamknięte = zgaś” | Kto zamknie się w kotłowni, zostaje po ciemku. | pytanie do Ciebie: czujnik ruchu, czy zostawić? |
| N4 | Aktywny węzeł debug | szum w logach | wyłączyć |

### Konfiguracja brokera MQTT w Node-RED (wspólna dla wszystkich flowów)

| # | Ustalenie | Działanie |
|---|---|---|
| N5 | **Last Will** (wiadomość wysyłana przez broker po zerwaniu połączenia) ustawiony na `rekuperator/status` = `offline` (retain), bez wiadomości „online” po połączeniu. Każde zerwanie połączenia Node-RED oznacza rekuperator jako offline. Jeśli Node-RED jest mostem do rekuperatora, to może być celowe, ale wtedy brakuje komunikatu „online”. | Pytanie: jak jest podłączony rekuperator? Docelowo LWT jako `nodered/status` (online/offline) i heartbeat. |
| N6 | `broker: mqtt` to nazwa kontenera w Dockerze, nie IP | OK, zapisane w bazie wiedzy |
| N7 | Puste `clientid` (losowe), `cleansession: true` | OK |

---

## 4. Infrastruktura (z odpowiedzi)

- **Raspberry Pi 4**, Docker: Mosquitto, Z2M, Node-RED, Pi-hole (nieskonfigurowany). **Jeden punkt awarii:** gdy padnie Pi, nie działa broker, Zigbee ani automatyka. Kocioł z RC310 i urządzenia z własnymi przyciskami działają dalej.
- **HA**: HAOS (Core 2025.1.4, OS 14.2), wersja sprzed prawie dwóch lat. Docelowo Docker. Kopia tylko HA, na Google Drive.
- **Wersje:** Node-RED 4.0.9, zigbee-herdsman 11.3.0 (Z2M 2.x), frontend windfront 2.15.5, EMS-ESP 3.8.6.
- Brak kopii Pi4 (flowy Node-RED, baza Z2M). **To jest pierwsza rzecz do zrobienia**, przed jakimikolwiek zmianami.
