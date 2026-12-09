#!/usr/bin/env bash
# Zrzut ruchu MQTT z brokera (z sygnaturą czasu) oraz osobno tematów zatrzymanych (retained).
# Uruchamiaj na komputerze w sieci domowej. Wymaga mosquitto-clients 2.x (Debian/Ubuntu/Mint:
#   sudo apt install mosquitto-clients).
#
# Użycie:
#   MQTT_PASS='...' ./tools/zrzut-mqtt.sh            # 120 s ruchu
#   MQTT_PASS='...' ./tools/zrzut-mqtt.sh 600        # 10 min ruchu
# Opcjonalnie: MQTT_HOST (domyślnie 192.168.1.40), MQTT_USER (domyślnie mqtt_user).
#
# Wynik: exports/<data>/mqtt/  - spakuj katalog i prześlij. Hasło nie trafia do plików.
set -euo pipefail

HOST="${MQTT_HOST:-192.168.1.40}"
USER_="${MQTT_USER:-mqtt_user}"
PASS="${MQTT_PASS:?Ustaw zmienną MQTT_PASS}"
SECS="${1:-120}"
OUT="exports/$(date +%F)/mqtt"
mkdir -p "$OUT"

echo "Tematy zatrzymane (retained)..."
# -W kończy po N sekundach; kod 27 = koniec czasu, to nie błąd
mosquitto_sub -h "$HOST" -p 1883 -u "$USER_" -P "$PASS" -t '#' -v --retained-only -W 15 \
  > "$OUT/retained.txt" || true

echo "Ruch na żywo przez ${SECS} s..."
mosquitto_sub -h "$HOST" -p 1883 -u "$USER_" -P "$PASS" -t '#' -F '%I %t %p' -W "$SECS" \
  > "$OUT/ruch-${SECS}s.txt" || true

echo "Gotowe: $OUT"
wc -l "$OUT"/*.txt
