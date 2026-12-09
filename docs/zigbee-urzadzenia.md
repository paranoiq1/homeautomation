# Zigbee: inwentaryzacja urządzeń

Stan na 9.12.2026, 22:08 (zrzuty z frontendu Z2M). Źródła:

- lista urządzeń z frontendu Z2M (35 wpisów),
- `exports/2026-12-09/zigbee2mqtt/configuration.yaml`,
- `exports/2026-12-09/zigbee2mqtt/coordinator_backup.redacted.json` (kopia koordynatora z **5.12.2026**, klucze usunięte).

Koordynator: UZG-01, IEEE `0x00124b002e143dfd`, PAN `0x1a62`, kanał 11, adres `tcp://192.168.1.41:6638`.

LQI na koordynatorach TI ma inną skalę niż na ConBee (patrz `wiedza.md`). Lepszą miarą jakości łącza jest brak `Timeout` w logach.

## Urządzenia w Z2M (35)

Rola: **R** = router (zasilany z sieci, przekazuje ruch), **E** = urządzenie końcowe (bateria). Rolę przypisałem według modelu. Do potwierdzenia w Z2M (kolumna „Typ”).

| Nazwa | IEEE | Model | Rola | LQI | Dostępność |
|---|---|---|---|---|---|
| czujnik-kotlownia-kontaktron | 0xa4c1389659e68bfb | Tuya TS0203 | E | 120 | w sieci |
| czujnik-salon-lux_indoor | 0x04cf8cdf3c8a21d6 | Xiaomi GZCGQ01LM | E | 80 | **poza siecią** |
| czujnik-salon-lux_outdoor | 0x54ef4410000d6bb0 | Xiaomi GZCGQ01LM | E | 120 | **poza siecią** |
| czujnik-spizarnia-kontaktron | 0xa4c138330377ae72 | Tuya TS0203 | E | 54 | w sieci |
| gniazdko-kotlownia-odkurzacz | 0xa4c13870647fd85b | Tuya TS0001_power | R | 105 | w sieci |
| gniazdko-kotlownia-ogrzewanie | 0xa4c138bad6d8269b | Tuya TS0001_power | R | 109 | w sieci |
| gniazdko-kotlownia-rack | 0xa4c138c64a72759f | Tuya TS0001_power | R | 167 | w sieci |
| gniazdko-kuchnia-ekspres | 0xa4c138a31ee53d38 | Tuya TS0001_power | R | 21 | w sieci |
| gniazdko-kuchnia-lodowka | 0xa4c1381e96eee083 | Tuya TS0001_power | R | **14** | w sieci |
| gniazdko-kuchnia-piekarnik | 0xa4c138e7fe45dfd4 | Tuya TS0001_power | R | 21 | w sieci |
| gniazdko-kuchnia-wentylacja | 0xa4c138bb6a6cc3d3 | Tuya TS0001_switch_module | R | 134 | w sieci |
| gniazdko-kuchnia-zamrazarka | 0xa4c13852c6b4ab1d | Tuya TS0001_power | R | 43 | w sieci |
| gniazdko-przedpokoj-domofon | 0xa4c1386fbc126ce1 | Tuya TS0001_switch_module | R | 98 | w sieci |
| gniazdko-sypialniamala-lozko | 0xa4c13897c76cadfa | Tuya TS0001_switch_module | R | **18** | w sieci |
| gniazdko-sypialniamala-polki | 0xa4c13811e18bf63d | Tuya TS0001_switch_module | R | 83 | w sieci |
| gniazdko-sypialniamala-szafa | 0xa4c1385af58aad51 | Tuya TS0001_switch_module | R | 80 | w sieci |
| oswietlenie-bawialnia-lampa | 0xa4c138f256d3ad59 | Tuya TS110E_1gang_2 (ściemniacz) | R | 29 | w sieci |
| oswietlenie-bawialnia-wlacznik_remote | 0xb43a31fffe101bad | Marmitek Push_LE | E | 43 | w sieci |
| oswietlenie-kotlownia-lampa | 0xa4c13880c6164fc9 | Tuya TS110E_1gang_2 (ściemniacz) | R | 120 | w sieci |
| oswietlenie-kuchnia-led | 0xa4c1383bd0c6e369 | Gledopto GL-C-006P | R | 36 | w sieci |
| oswietlenie-lazienka-lampa | 0xa4c13825efa3688a | Tuya TS0001_switch_module | R | 61 | w sieci |
| oswietlenie-lazienka-wlacznik_remote | 0x70ac08fffe95ca7b | Marmitek Push_LE | E | 80 | w sieci |
| oswietlenie-przedpokoj-podlogowe | 0xa4c138d84c596863 | Tuya TS0001_switch_module | R | 109 | w sieci |
| oswietlenie-schody-lampa | 0xa4c138d2acdc6ac0 | Tuya TS0001_switch_module | R | 83 | w sieci |
| oswietlenie-spizarnia-lampa | 0xa4c1383d31460b41 | Tuya TS110E_1gang_2 (ściemniacz) | R | 54 | w sieci |
| oswietlenie-sypialniamala-biurko2 | 0xa4c138d9318385fa | Gledopto GL-C-006P | R | 54 | w sieci |
| oswietlenie-sypialniamala-lampka_nocna_dol | 0xa4c1383ba058a5a7 | Gledopto GL-C-006P | R | 61 | w sieci |
| oswietlenie-sypialniamala-niebo2 | 0xa4c138c5b2c77d9e | Gledopto GL-S-006P | R | 36 | w sieci |
| oswietlenie-sypialniamala-wlacznik_dol | 0xa4c1383c371b100f | LoraTap SS6400ZB | E | 76 | w sieci |
| oswietlenie-sypialniamala-wlacznik_remote1 | 0xf4b3b1fffec53a43 | Marmitek Push_LE | E | 91 | w sieci |
| oswietlenie-sypialniamala-wlacznik_remote2 | 0xb43a31fffe10101b | Marmitek Push_LE | E | 43 | w sieci |
| oswietlenie-sypialniamala-wlacznik_remote3 | 0xbc026efffe7a4f71 | Marmitek Push_LO | E | 36 | w sieci |
| pilot-kotlownia-zaluzje | 0x6c5cb1fffefabcd7 | Tuya TS0044 | E | 182 | w sieci |
| przedpokoj-dzwonek | 0xa4c138c23228f7ac | Tuya TS0001_power | R | 105 | w sieci |
| sterownik-router-zigbee | 0xc02cedfffe30aee4 | Sonoff ZBDongle-E (router) | R | 109 | poza siecią (odłączony, czeka na montaż) |

Podsumowanie: około 23 routerów plus dongle, 11 urządzeń na baterie. W sieci Zigbee **nie ma żadnego czujnika temperatury**. Czujniki pokojowe dla ogrzewania trzeba więc wziąć z innego systemu (pytanie otwarte).

Najsłabsze łącza (LQI < 30): kuchnia (lodówka 14, ekspres 21, piekarnik 21), sypialnia mała (łóżko 18), bawialnia (lampa 29). Sprawdzić po montażu routera w korytarzu.

## Rozbieżności między źródłami

### W `configuration.yaml`, ale nie ma ich na liście urządzeń (stare wpisy do usunięcia)

| IEEE | Nazwa w config | Uwagi |
|---|---|---|
| 0xa4c13881fc9a2b3b | `[OŚWIETLENIE][SYPIALNIA] Lampa główna` | stara konwencja nazw |
| 0x003c84fffeabbbfb | (bez nazwy) | nieznane urządzenie, pytanie otwarte |
| 0xa4c138363e8658f8 | oswietlenie-sypialniamala-biurko | prawdopodobnie zastąpione przez `biurko2` |
| 0xa4c13883996f4e90 | oswietlenie-sypialniamala-niebo | prawdopodobnie zastąpione przez `niebo2` |

Do tego grupa `1000` = `[SALON][OŚWIETLENIE] Lampa główna`. Nie wiadomo, czy ma jeszcze członków.

### Na liście, ale nie ma ich w `configuration.yaml`

`gniazdko-kuchnia-wentylacja` i `sterownik-router-zigbee`. Najpewniej przesłany `configuration.yaml` jest starszy niż obecny stan. Do potwierdzenia przy następnym eksporcie.

### Stare moduły („duchy”) z bazy wiedzy

| IEEE | Dawna nazwa | Stan |
|---|---|---|
| 0xa4c138c64a72759f | gniazdka kotłownia rack | naprawione, teraz `gniazdko-kotlownia-rack` |
| 0xa4c138c23228f7ac | dzwonek | naprawione, teraz `przedpokoj-dzwonek` |
| 0xa4c138bb6a6cc3d3 | kuchnia wentylacja | naprawione, teraz `gniazdko-kuchnia-wentylacja` |
| 0xa4c1384fd24d4bbb | gniazdko kuchnia obok lodówki | **do naprawy** (brak w Z2M i w koordynatorze) |
| 0xa4c1389071171869 | gniazdko zmywarka | **do naprawy** (brak w Z2M i w koordynatorze) |
| 0xa4c138eb6d87dd72 | ściemniacz salon led | nie ma go w Z2M, ale **jest w tablicach koordynatora** (z kluczem). Sprawdzić, czy fizycznie jeszcze istnieje |

### Adresy znane koordynatorowi, nieobecne w Z2M (43)

Kopia koordynatora zawiera 74 adresy. 43 z nich nie odpowiadają żadnemu urządzeniu w Z2M. **To nie znaczy, że wszystkie są aktywnymi duchami.** Koordynator przechowuje wpisy także po urządzeniach usuniętych albo sparowanych ponownie (np. żarówki AwoX, stare moduły). Lista przyda się przy szukaniu źródeł ruchu: jeśli w logach Z2M pojawi się nieznany adres sieciowy (NWK), można go tu odnaleźć.

| IEEE | NWK | Uwagi |
|---|---|---|
| a4c1385a139727ac | 0xa824 | |
| a4c138cac90f1d94 | 0xbe70 | bez klucza |
| a4c13815f3bb8c9e | 0x1564 | |
| a4c1382efc77d8e9 | 0x964c | |
| a4c1388b250dc845 | 0x4a84 | |
| a4c138977903b49d | 0x3fd9 | |
| a4c13836b2f6e6dc | 0x7e0a | |
| a4c138981e3c4cfa | 0x7cb0 | |
| a4c138e889303a77 | 0x653e | |
| a4c13837b9762d81 | 0x1609 | |
| a4c1384cb9f14c1f | 0xad5f | |
| a4c138bea6a1f365 | 0x0796 | |
| a4c13817bd2a8181 | 0x8c15 | |
| a4c1387581dda9af | 0x6cf0 | |
| a4c138be59ea9d3d | 0x2977 | |
| a4c1384c46767c9f | 0xd051 | |
| a4c138797567c2f8 | 0x6296 | |
| a4c13844229e7b14 | 0x860e | |
| a4c13825e104e776 | 0x201e | |
| a4c13816f84eefdd | 0xf71c | |
| a4c1381236d593f5 | 0x6b1b | |
| a4c138ace5770c24 | 0xfa42 | bez klucza |
| 003c84fffec26c4f | 0xa67a | bez klucza; prefiks jak nieznane `0x003c84fffeabbbfb` |
| a4c138ac8d2c17b0 | 0x0776 | |
| a4c138430ba57d06 | 0xa72a | |
| a4c138ef81ec16d1 | 0x1202 | bez klucza |
| a4c1381036fa675b | 0x0100 | |
| a4c13874200f1c72 | 0x46cf | bez klucza |
| a4c13831564d4c76 | 0xd3a9 | |
| a4c1381f176d395a | 0xc828 | |
| a4c1389313c9782c | 0x758b | |
| a4c1385141c40ed0 | 0xe335 | |
| a4c138eb6d87dd72 | 0x5b5d | stary ściemniacz salon led |
| a4c138747e09b953 | 0x2619 | bez klucza |
| a4c138a7399b4763 | 0x2436 | |
| 00124b002933b2b9 | 0xd5d8 | chip TI; stary koordynator albo router? |
| 70b3d52b6004cd3f | 0xe8d5 | ten sam producent co niżej |
| 70b3d52b6004b58b | 0x122c | |
| 94deb8fffec55758 | 0x3f98 | bez klucza |
| a4c13866d77f8805 | 0x1957 | |
| a4c138641f55b3a1 | 0x0f83 | |
| a4c138d9ae3f4f0a | 0xa07b | bez klucza |
| a4c138c7024cdc7b | 0xea34 | bez klucza |

Prefiks `a4c138` to moduły Tuya. Wpisów Tuya jest dużo więcej, niż obecnie jest ich w sieci, co pasuje do historii ponownego parowania.
