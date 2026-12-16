#!/usr/bin/env bash
# Recuperação única pela ROM do ESP32-S3 com USB Serial/JTAG nativo.
set -euo pipefail

stop_recovery() {
  printf '%s\n' "$2" >&2
  exit "$1"
}

# tty e devnum podem mudar. Vincular o retorno ao mesmo serial e caminho USB.
usb_snapshot() {
  local tty usb
  tty=$(readlink -e -- "$1") || return 1
  [[ $tty =~ ^/dev/ttyACM[0-9]+$ && -c $tty && -r $tty && -w $tty ]] || return 1
  usb=$(readlink -e "/sys/class/tty/${tty##*/}/device/..") || return 1
  usb_identity "$usb" "$tty"
}

usb_identity() {
  local usb=$1 tty=$2 serial number
  [[ $(<"$usb/idVendor") == 303a && $(<"$usb/idProduct") == 1001 ]] || return 1
  serial=$(<"$usb/serial") || return 1
  number=$(<"$usb/devnum") || return 1
  [[ $serial =~ ^([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}$ && $number =~ ^[0-9]+$ ]] || return 1
  printf '%s %s %s %s\n' "$usb" "$serial" "$number" "$tty"
}

recover() {
  local dry=0 port version before after op initial path serial num tty owners
  local snapshot new_path new_serial new_num new_tty output i
  local usage='Uso: esp-recover.sh [--dry-run] /dev/serial/by-id/ID (ESP32-S3 já em download)'
  if [[ ${1:-} == --help ]]; then
    echo "$usage"
    exit 0
  fi
  if [[ ${1:-} == --dry-run ]]; then
    dry=1
    shift
  fi
  [[ $# == 1 && $1 =~ ^/dev/serial/by-id/[[:alnum:]_.:+-]+$ ]] || stop_recovery 2 "$usage"
  port=$1
  version=$(python3 -IB -c 'import esptool; print(esptool.__version__)') ||
    stop_recovery 2 'Ative o ambiente Python com esptool.'
  case "$version" in
    4.14.*) before=no_reset after=watchdog_reset op=read_mac ;;
    5.*) before=no-reset after=watchdog-reset op=read-mac ;;
    *) stop_recovery 2 "esptool sem suporte: $version" ;;
  esac
  initial=$(usb_snapshot "$port") || stop_recovery 2 'Porta inacessível ou USB inesperado.'
  read -r path serial num tty <<<"$initial"
  echo "ESP32-S3 esperado | esptool $version | $port -> $tty | USB 303a:1001 $serial devnum=$num"
  if owners=$(lsof -nP -F p "$tty" 2>&1) || [[ $? != 1 || -n $owners ]]; then
    stop_recovery 2 "Porta ocupada ou disponibilidade incerta: $owners"
  fi
  local cmd=(python3 -IB -m esptool --chip esp32s3 --port "$port" --baud 115200
    --no-stub --connect-attempts 1 --before "$before" --after "$after" "$op")
  if ((dry)); then
    printf '%q ' "${cmd[@]}"
    printf '\n'
    exit 0
  fi
  [[ $(usb_snapshot "$port") == "$initial" ]] || stop_recovery 2 'Porta mudou antes da tentativa.'
  output=$(NO_COLOR=1 "${cmd[@]}" 2>&1) || stop_recovery 3 "$output
Falha do esptool. Estado do reset incerto."
  printf '%s\n' "$output"
  [[ $output == *'Hard resetting with a watchdog'* ]] || stop_recovery 3 'Watchdog sem confirmação.'
  echo 'Watchdog executado pelo esptool. Aplicação não verificada.'
  for ((i = 0; i < 50; i++)); do
    sleep 0.1
    snapshot=$(usb_snapshot "$port" 2>/dev/null) || continue
    read -r new_path new_serial new_num new_tty <<<"$snapshot"
    [[ $new_path == "$path" && $new_serial == "$serial" ]] || stop_recovery 4 'Identidade USB mudou.'
    if [[ $new_num != "$num" ]]; then
      echo "USB reenumerado em $new_tty devnum=$new_num. Verifique a aplicação externamente."
      exit 0
    fi
  done
  stop_recovery 4 'Reenumeração USB sem confirmação.'
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  recover "$@"
fi
