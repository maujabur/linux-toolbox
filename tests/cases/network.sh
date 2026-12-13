# shellcheck shell=bash
# shellcheck disable=SC2016
# Testes da lista de pacotes network (ferramentas de rede) e de seu uso em perfis e menu.

test_network_list_is_well_formed() {
  local f="$ROOT/packages/network.txt" pkgs
  check "a lista existe" test -f "$f"
  pkgs="$(sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$f" | tr '\n' ' ')"
  assert_eq "pacotes esperados, na ordem" "nmap bind9-dnsutils mtr-tiny tcpdump iperf3 whois netcat-openbsd arp-scan " "$pkgs"
  check_not "não usa o pacote obsoleto dnsutils (não existe no Debian 13)" grep -qE '^[[:space:]]*dnsutils([[:space:]]|$)' "$f"
  check_not "não traz o net-tools (netstat obsoleto)" grep -qE '^[[:space:]]*net-tools' "$f"
  check "avisa para usar só em redes autorizadas" grep -qi 'autoriza' "$f"
}

test_network_dry_run_plans_the_install() {
  new_env
  local before out
  before="$(snapshot "$HOME_DIR")"
  out="$(in_env bash "$ROOT/scripts/install-packages.sh" --dry-run network 2>&1)"
  assert_contains "mostra a lista" "$out" "Lista de pacotes: network (8 pacotes)"
  assert_contains "o comando inclui nmap e bind9-dnsutils" "$out" "apt-get install -y nmap bind9-dnsutils mtr-tiny tcpdump iperf3 whois netcat-openbsd arp-scan"
  assert_eq "dry-run não altera HOME" "$before" "$(snapshot "$HOME_DIR")"
  assert_eq "dry-run não chama sudo nem apt" "" "$(cat "$CALL_LOG")"
}

test_network_install_asks_confirmation_and_runs_apt() {
  new_env
  local rc=0
  in_env bash "$ROOT/scripts/install-packages.sh" network >/dev/null 2>&1 || rc=$?
  assert_eq "sem confirmação cancela" "1" "$rc"
  assert_eq "nada foi chamado" "" "$(cat "$CALL_LOG")"
  in_env_input 's\n' bash "$ROOT/scripts/install-packages.sh" network >/dev/null 2>&1
  assert_contains "instala a lista" "$(cat "$CALL_LOG")" "apt-get install -y nmap bind9-dnsutils"
  assert_eq "sem criar o link do fd (só o perfil agents faz isso)" "" "$(find "$HOME_DIR" -mindepth 1)"
}

test_network_is_optional_in_every_profile() {
  new_prof_env
  local f name out
  for f in "$ROOT"/profiles/*.conf; do
    name="$(basename "$f" .conf)"
    check "$name declara network como opcional" grep -qE '^network[[:space:]]*=[[:space:]]*opcional' "$f"
    out="$(prof show "$name" 2>/dev/null)"
    assert_contains "$name: network aparece entre os opcionais não incluídos" "$out" "network"
    assert_not_contains "$name: network não está no plano padrão" "$(grep -E '^ +[0-9]+\.' <<<"$out")" "network"
  done
}

test_network_with_flag_installs_it_through_a_profile() {
  new_prof_env
  prof run debian-server --only network --yes >/dev/null 2>&1
  assert_contains "--only network instala a lista" "$(cat "$CALL_LOG")" "apt-get install -y nmap bind9-dnsutils"
  new_prof_env
  prof run debian-server --with network --yes >/dev/null 2>&1
  assert_contains "--with network entra no plano" "$(cat "$CALL_LOG")" "nmap"
  assert_contains "o padrão continua instalando a base" "$(cat "$CALL_LOG")" "apt-get install -y git curl"
  new_prof_env
  prof run raspberry-pi-headless --user-only --with network --yes >/dev/null 2>&1
  assert_eq "--user-only continua sem sudo mesmo com --with network" "" "$(cat "$CALL_LOG")"
}

test_network_menu_option_11() {
  new_env
  local out
  out="$(in_env_input '0\n' bash "$ROOT/bootstrap.sh" 2>&1)"
  assert_contains "o menu lista a opção" "$out" "11) Instalar ferramentas de rede (usa sudo)"
  assert_contains "as opções anteriores seguem iguais" "$out" "10) Aplicar perfil de máquina..."
  in_env_input '11\nn\n\n0\n' bash "$ROOT/bootstrap.sh" >/dev/null 2>&1
  assert_eq "recusar a confirmação não chama apt" "" "$(cat "$CALL_LOG")"
  in_env_input '11\ns\n\n0\n' bash "$ROOT/bootstrap.sh" >/dev/null 2>&1
  assert_contains "confirmar instala a lista" "$(cat "$CALL_LOG")" "apt-get install -y nmap"
  new_env
  local before
  before="$(snapshot "$HOME_DIR")"
  in_env_input '11\n\n0\n' bash "$ROOT/bootstrap.sh" --dry-run >/dev/null 2>&1
  assert_eq "dry-run pelo menu não altera nada" "$before" "$(snapshot "$HOME_DIR")"
  assert_eq "dry-run pelo menu não chama sudo/apt" "" "$(cat "$CALL_LOG")"
}

test_network_readme_documents_list_and_warning() {
  check "README descreve a opção 11 do menu" grep -q 'opção \*\*11' "$ROOT/README.md"
  check "README cita o pacote bind9-dnsutils" grep -q 'bind9-dnsutils' "$ROOT/README.md"
  check "README mantém o aviso de uso autorizado" grep -q 'seus ou com autorização expressa' "$ROOT/README.md"
  check "README diz que a lista não entra por padrão" grep -q 'só entra com `--with network`' "$ROOT/README.md"
}

test_network_readme_explains_arp_scan_path_and_message_is_precise() {
  check "README explica que o arp-scan fica em /usr/sbin" grep -q '/usr/sbin' "$ROOT/README.md"
  check "README mostra o comando com sudo" grep -q 'sudo arp-scan --localnet' "$ROOT/README.md"
  new_env
  local out
  out="$(in_env bash "$ROOT/scripts/install-packages.sh" --yes network 2>&1)"
  assert_contains "a mensagem fala em pacotes presentes, não só instalados agora" "$out" "Lista de pacotes network: 8 pacotes presentes no sistema."
  assert_not_contains "e não diz mais que a lista foi instalada" "$out" "network instalada"
}
