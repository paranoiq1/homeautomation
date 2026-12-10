#!/usr/bin/env bash
# Zbiera konfigurację, stan, harmonogramy, webhooki i skrypty z urządzeń Shelly.
# Gen2/Gen3/Gen4 (RPC) oraz Gen1 (/settings, /status). Uruchamiaj w sieci domowej.
# Wymaga: curl, jq (sudo apt install curl jq).
#
# Użycie:
#   ./tools/zbierz-shelly.sh 192.168.1.50 192.168.1.51 ...
#   ./tools/zbierz-shelly.sh -f lista-ip.txt          # jedno IP w linii, '#' = komentarz
# Jeśli urządzenia mają hasło: SHELLY_PASS='...' (użytkownik admin, uwierzytelnianie digest).
#
# Shelly nie zwraca haseł Wi-Fi ani MQTT w tych odpowiedziach. Mimo to przejrzyj pliki przed wysłaniem.
# Wynik: exports/<data>/shelly/<ip>/*.json
set -uo pipefail

if [ "${1:-}" = "-f" ]; then
  mapfile -t IPS < <(grep -v '^\s*#' "${2:?Podaj plik z listą IP}" | awk 'NF{print $1}')
else
  IPS=("$@")
fi
[ "${#IPS[@]}" -gt 0 ] || { echo "Podaj adresy IP albo -f plik"; exit 1; }

AUTH=()
[ -n "${SHELLY_PASS:-}" ] && AUTH=(--digest -u "admin:${SHELLY_PASS}")
OUT="exports/$(date +%F)/shelly"
RPC=(Shelly.GetDeviceInfo Shelly.GetConfig Shelly.GetStatus Schedule.List Webhook.List Script.List KVS.GetMany)

get() { curl -fsS --max-time 8 "${AUTH[@]}" "$1" -o "$2"; }
# POST JSON-RPC; bez -f, żeby zapisać też odpowiedź z błędem (np. nieznana metoda)
post() { curl -sS --max-time 20 "${AUTH[@]}" -H 'Content-Type: application/json' -d "$2" "$1" -o "$3"; }

# Shelly.GetComponents zwraca komponenty stronami (np. 8 z 37), więc pobieramy wszystkie strony i łączymy.
# Tylko tu są komponenty dynamiczne bramek BLU (blutrv, bthomedevice, bthomesensor). Shelly.GetStatus ich nie zawiera.
get_components() {
  local ip=$1 out=$2 off=0 total=1 n tmp
  tmp=$(mktemp -d)
  while [ "$off" -lt "$total" ]; do
    get "http://$ip/rpc/Shelly.GetComponents?offset=$off" "$tmp/$off.json" || break
    total=$(jq -r '.total // 0' "$tmp/$off.json")
    n=$(jq -r '.components | length' "$tmp/$off.json")
    [ "$n" -gt 0 ] || break
    off=$((off + n))
  done
  if ls "$tmp"/*.json >/dev/null 2>&1; then
    jq -s '{total: (.[0].total), cfg_rev: (.[0].cfg_rev), components: (map(.components) | add)}' $(ls "$tmp"/*.json | sort -V) > "$out"
    echo "   komponenty: $(jq '.components | length' "$out") z $(jq '.total' "$out")"
  else
    echo "   - Shelly.GetComponents: brak"
  fi
  rm -rf "$tmp"
}

echo "zbierz-shelly v2 (wszystkie strony komponentów, harmonogramy głowic BLU TRV)"
for ip in "${IPS[@]}"; do
  d="$OUT/$ip"; mkdir -p "$d"
  if get "http://$ip/rpc/Shelly.GetDeviceInfo" "$d/Shelly.GetDeviceInfo.json"; then
    name=$(jq -r '.name // .id' "$d/Shelly.GetDeviceInfo.json" 2>/dev/null)
    echo "$ip  Gen2+  $name"
    for m in "${RPC[@]:1}"; do
      get "http://$ip/rpc/$m" "$d/$m.json" || { echo "   - $m: brak"; rm -f "$d/$m.json"; }
    done
    get_components "$ip" "$d/Shelly.GetComponents.json"
    # Bramki BLU: pełny stan, konfiguracja i harmonogram każdej głowicy (zapytanie idzie przez Bluetooth, bywa wolne)
    if [ -s "$d/Shelly.GetComponents.json" ]; then
      for id in $(jq -r '.components[].key | select(startswith("blutrv:")) | ltrimstr("blutrv:")' "$d/Shelly.GetComponents.json" 2>/dev/null); do
        echo "   głowica blutrv:$id"
        get "http://$ip/rpc/BluTrv.GetRemoteStatus?id=$id" "$d/BluTrv.GetRemoteStatus-$id.json" || echo "   - GetRemoteStatus $id: brak"
        get "http://$ip/rpc/BluTrv.GetRemoteConfig?id=$id" "$d/BluTrv.GetRemoteConfig-$id.json" || echo "   - GetRemoteConfig $id: brak"
        get "http://$ip/rpc/BluTrv.GetConfig?id=$id" "$d/BluTrv.GetConfig-$id.json" || echo "   - GetConfig $id: brak"
        # Harmonogram jest w głowicy (do 10 reguł). Dokumentacja Shelly pisze nazwę raz jako Trv., raz jako TRV., więc próbujemy obu.
        for m in Trv.ListScheduleRules TRV.ListScheduleRules; do
          post "http://$ip/rpc" "{\"id\":1,\"method\":\"BluTrv.Call\",\"params\":{\"id\":$id,\"method\":\"$m\",\"params\":{\"id\":0}}}" \
            "$d/$m-$id.json" || echo "   - $m $id: brak"
        done
      done
    fi
    if [ -s "$d/Script.List.json" ]; then
      for id in $(jq -r '.scripts[]?.id' "$d/Script.List.json"); do
        get "http://$ip/rpc/Script.GetCode?id=$id" "$d/Script.GetCode-$id.json" || echo "   - skrypt $id: brak"
      done
    fi
  elif get "http://$ip/shelly" "$d/shelly.json"; then
    echo "$ip  Gen1"
    get "http://$ip/settings" "$d/settings.json" || echo "   - settings: brak"
    get "http://$ip/status"   "$d/status.json"   || echo "   - status: brak"
  else
    echo "$ip  NIE ODPOWIADA"; rmdir "$d" 2>/dev/null
  fi
done
echo "Gotowe: $OUT"
