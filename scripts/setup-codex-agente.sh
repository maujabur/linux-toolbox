#!/usr/bin/env bash
set -euo pipefail
umask 077
dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
source "$dir/lib.sh"
defaults="$dir/../configs/codex-agente/defaults.toml"
home="$HOME/.config/codex-agente"
file="$home/config.toml"
[[ $# == 1 && ($1 == --dry-run || $1 == --apply) ]] || die "Use --dry-run ou --apply"
[[ -d "$home" && ! -L "$home" && ! -L "$file" && -f "$file" && -O "$file" ]] ||
  die "Esperado config.toml existente do usuário, sem links simbólicos"

# Só acrescenta chaves ausentes. Uma tabela ou política incompatível exige revisão.
render() {
  python3 -I - "$defaults" "$1" <<'PY'
import pathlib, sys, tomllib
defaults, target = (pathlib.Path(p).read_bytes() for p in sys.argv[1:])
def parse(raw):
    return tomllib.loads(raw.decode("utf-8"))
current = parse(target)
if {"permissions", "default_permissions", "profile"} & current.keys():
    sys.exit("Perfil ou permissões explícitas. Revise a configuração manualmente.")
missing = []
for line in defaults.splitlines(keepends=True):
    key = line.split(b"=", 1)[0].decode().strip()
    value, expected = current, parse(line)
    for part in key.split("."):
        expected = expected[part]
        if not isinstance(value, dict) or part not in value:
            missing.append(line)
            break
        value = value[part]
    else:
        if type(value) is not type(expected) or value != expected:
            sys.exit("Valor conflitante em " + key)
result = b"".join(missing) + (b"\n" if missing else b"") + target
parse(result)
sys.stdout.buffer.write(result)
PY
}

if [[ $1 == --dry-run ]]; then
  render "$file" >/dev/null
  log "Configuração compatível. Padrões para $file"
  cat "$defaults"
  exit 0
fi
tmp="$(mktemp -d "$home/.setup.XXXXXXXX")"
trap 'rm -rf -- "$tmp"' EXIT
cp -- "$file" "$tmp/original"
render "$tmp/original" >"$tmp/new"
if cmp -s "$tmp/new" "$tmp/original"; then
  log "Já configurado"
  exit 0
fi
backup="$(backup_copy "$file")"
log "Backup em $backup"
if ! cmp -s "$tmp/original" "$backup" || ! cmp -s "$backup" "$file"; then
  die "Alteração concorrente"
fi
mv -fT -- "$tmp/new" "$file"
log "Padrões aplicados em $file"
