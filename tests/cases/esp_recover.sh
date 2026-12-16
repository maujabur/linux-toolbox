# shellcheck shell=bash
# Simula inclusive a descoberta USB. Nenhum descritor serial é aberto.
simulate_recovery() (
  # shellcheck source=scripts/esp-recover.sh
  source "$ROOT/scripts/esp-recover.sh"
  local scenario=$1
  shift
  sleep() { :; }
  lsof() {
    case $scenario in
      busy) echo 123 ;;
      error)
        echo falha >&2
        return 1
        ;;
      *) return 1 ;;
    esac
  }
  usb_snapshot() {
    echo x >>"$TMP_ROOT/polls"
    local original='/usb/1 AA:BB:CC:DD:EE:FF 7 /dev/ttyACM0'
    if [[ $scenario == absent ]]; then return 1; fi
    if [[ $scenario == race && $(wc -l <"$TMP_ROOT/polls") == 2 ]]; then return 1; fi
    if [[ ! -s $TMP_ROOT/calls || $scenario == unchanged ]]; then
      echo "$original"
    elif [[ $scenario == swapped ]]; then
      echo '/usb/1 AA:BB:CC:DD:EE:00 8 /dev/ttyACM1'
    elif [[ $scenario == moved ]]; then
      echo '/usb/2 AA:BB:CC:DD:EE:FF 8 /dev/ttyACM1'
    elif [[ $(wc -l <"$TMP_ROOT/polls") == 3 ]]; then
      return 1
    else
      echo '/usb/1 AA:BB:CC:DD:EE:FF 8 /dev/ttyACM1'
    fi
  }
  python3() {
    if [[ $2 == -c ]]; then
      case $scenario in
        v5) echo 5.0.0 ;;
        old) echo 4.6.0 ;;
        *) echo 4.14.0 ;;
      esac
      return
    fi
    echo "$*" >>"$TMP_ROOT/calls"
    case $scenario in
      fail)
        echo 'Hard resetting with a watchdog...'
        return 1
        ;;
      fallback) echo 'Hard resetting via RTS pin...' ;;
      *) echo 'Hard resetting with a watchdog...' ;;
    esac
  }
  recover "$@"
)

test_esp_recover() {
  local port=/dev/serial/by-id/usb-test scenario rc expected
  local base="-IB -m esptool --chip esp32s3 --port $port --baud 115200 --no-stub --connect-attempts 1"
  for scenario in missing alias extra old absent busy error race dry fail fallback unchanged swapped moved v4 v5; do
    : >"$TMP_ROOT/calls"
    : >"$TMP_ROOT/polls"
    set -- "$port"
    expected=2
    case $scenario in
      missing) set -- ;;
      alias) set -- /dev/ttyACM0 ;;
      extra) set -- "$port" --erase-all ;;
      dry)
        set -- --dry-run "$port"
        expected=0
        ;;
      fail | fallback) expected=3 ;;
      unchanged | swapped | moved) expected=4 ;;
      v4 | v5) expected=0 ;;
    esac
    rc=0
    simulate_recovery "$scenario" "$@" >"$TMP_ROOT/result" 2>&1 || rc=$?
    assert_eq "esp-recover $scenario código" "$expected" "$rc"
    case $scenario in
      v5) expected="$base --before no-reset --after watchdog-reset read-mac" ;;
      v4 | fail | fallback | unchanged | swapped | moved) expected="$base --before no_reset --after watchdog_reset read_mac" ;;
      *) expected='' ;;
    esac
    assert_eq "esp-recover $scenario chamada única ou nenhuma" "$expected" "$(<"$TMP_ROOT/calls")"
    if [[ $scenario == v4 || $scenario == v5 ]]; then
      check "separa aplicação" grep -q 'Aplicação não verificada' "$TMP_ROOT/result"
      check "aceita novo tty" grep -q 'ttyACM1' "$TMP_ROOT/result"
    fi
  done
}

test_esp_recover_identity() {
  local usb="$TMP_ROOT/sysfs" serial=AA:BB:CC:DD:EE:FF
  mkdir "$usb"
  echo 303a >"$usb/idVendor"
  echo 1001 >"$usb/idProduct"
  echo 42 >"$usb/devnum"
  echo "$serial" >"$usb/serial"
  if (
    # shellcheck source=scripts/esp-recover.sh
    source "$ROOT/scripts/esp-recover.sh"
    [[ $(usb_identity "$usb" tty) == "$usb $serial 42 tty" ]] || exit 1
    echo 0000 >"$usb/idProduct"
    if usb_identity "$usb" tty; then exit 1; fi
    echo 1001 >"$usb/idProduct"
    : >"$usb/serial"
    if usb_identity "$usb" tty; then exit 1; fi
  ); then
    ok "identidade USB no sysfs simulado"
  else
    fail "identidade USB"
  fi
}
