# shellcheck shell=bash
test_codex_agente() {
  new_env
  local script="$ROOT/scripts/setup-codex-agente.sh" dir="$HOME_DIR/.config/codex-agente"
  mkdir -p "$dir"
  printf '[tui]\nkey = true\n' >"$dir/config.toml"
  cp "$dir/config.toml" "$ENV_DIR/original"
  check "simula" in_env bash "$script" --dry-run
  check "preserva original" cmp "$ENV_DIR/original" "$dir/config.toml"
  check "aplica" in_env bash "$script" --apply
  check "backup íntegro" cmp "$ENV_DIR/original" "$dir"/config.toml.bak.*
  check "mantém tabela" grep -Fx '[tui]' "$dir/config.toml"
  check "rede habilitada" grep -Fx 'sandbox_workspace_write.network_access = true' "$dir/config.toml"
  check "reaplica" in_env bash "$script" --apply
  assert_eq "um backup" 1 "$(find "$dir" -name '*.bak.*' | wc -l)"
  printf 'approval_policy = "never"\n' >"$dir/config.toml"
  check_not "recusa conflito" in_env bash "$script" --apply
  check "não troca política existente" grep -Fx 'approval_policy = "never"' "$dir/config.toml"
}
