#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
umask 077
d=$(mktemp -d)
unset TMUX TMUX_PANE
export HOME=$d XDG_CONFIG_HOME=$d TMUX_TMPDIR=$d
mkdir "$d/lab" "$d/bin"
git init -q "$d/project"
cp "$root/configs/lab/rules.example" "$d/lab/rules"
printf 'demo\n%s\n' "$d/project" >"$d/lab/session"
LAB_TMUX=$(command -v tmux)
export LAB_TMUX
export LAB_SOCKET="$d/socket"
cat >"$d/bin/tmux" <<'WRAPPER'
#!/usr/bin/env bash
exec "${LAB_TMUX:?}" -S "${LAB_SOCKET:?}" -f /dev/null "$@"
WRAPPER
chmod 700 "$d/bin/tmux"
export PATH="$d/bin:$PATH"
cleanup() {
  if [[ -S $LAB_SOCKET ]]; then tmux kill-server || true; fi
  rm -rf -- "$d"
}
trap cleanup EXIT
tmux new-session -ds guard -x 140 -y 35 'sleep 180'
[[ $(tmux display-message -p '#{socket_path}') == "$LAB_SOCKET" ]]
tmux set -g base-index 1
tmux set -g renumber-windows on
recover() { "$root/scripts/lab/lab-session"; }
snapshot() { tmux list-panes -s -t =demo -F '#{window_index} #{window_name} #{pane_id} #{pane_pid} #{pane_current_path} #{pane_dead}'; }
layout() {
  [[ $(tmux list-windows -t =demo -F '#{window_index} #{window_name}') == $'1 console\n2 codex\n3 primo-001\n4 primo-002\n5 primo-003\n6 bancada' ]]
  [[ $(snapshot | wc -l) == 7 ]]
  [[ $(tmux list-panes -t demo:1 -F '#{pane_left}:#{pane_top}:#{pane_dead}:#{@lab_watch}') =~ ^0:0:0:[[:space:]][1-9][0-9]*:0:0:1$ ]]
  [[ $(tmux display-message -t 'demo:1.{left}' -p '#{pane_current_command}') == bash ]]
}
recover
sleep 1
layout
before=$(snapshot)
recover
[[ $before == "$(snapshot)" ]]
for side in right left; do
  tmux kill-pane -t "demo:1.{$side}"
  survivors=$(snapshot)
  recover
  sleep 1
  layout
  after=$(snapshot)
  while IFS= read -r row; do grep -Fxq -- "$row" <<<"$after"; done <<<"$survivors"
done
# Reiniciar somente o monitor no mesmo pane, como na atualização.
right=$(tmux display-message -p -t 'demo:1.{right}' '#{pane_id}')
tmux respawn-pane -k -t "$right" -c "$d/project" env -u NO_COLOR "$root/scripts/lab/lab-watch" demo
for n in {2..5}; do
  tmux respawn-pane -k -t "demo:$n" 'printf "linha%d\n" 1 2 3 4 5 6 7; sleep 120'
done
for size in '80 24' '140 40' '200 69' '40 12'; do
  tmux resize-window -t demo:1 -x "${size% *}" -y "${size#* }"
  sleep 3
  layout
  screen=$(tmux capture-pane -p -t 'demo:1.{right}')
  width=$(tmux display-message -p -t 'demo:1.{right}' '#{pane_width}')
  if ((width < 20)); then
    [[ $screen == *Ampliar* ]]
  else
    [[ $screen == *codex* && $screen == *primo-003* ]]
    if [[ $size == '80 24' ]]; then
      [[ $(grep -c '^linha' <<<"$screen") == 16 ]]
    else
      [[ $(grep -c '^linha' <<<"$screen") == 24 ]]
      mapfile -t rows <<<"$screen"
      for offset in 0 9 18 27; do
        [[ ${#rows[offset]} == "$width" && ${rows[offset]//─/} == '' ]]
        [[ ${rows[offset + 2]} == linha2 && ${rows[offset + 7]} == linha7 ]]
        if ((offset)); then [[ -z ${rows[offset - 1]} ]]; fi
      done
      ansi=$(tmux capture-pane -pe -t "$right")
      for color in 96 95 94 93; do
        [[ $ansi == *$'\033['"${color}m─"* ]]
      done
      for name in codex primo-001 primo-002 primo-003; do
        [[ $ansi == *$'\033[1m'"$name · demo"$'\033[0m\n\033[37mlinha2'* ]]
      done
    fi
  fi
done
# Uma janela de origem mais larga evita corte anterior à captura.
tmux resize-window -t demo:2 -x 600 -y 24
printf -v long '%240s' ''
ascii=${long// /x}
accent=${long// /á}
double=${long// /界}
combining=${long// /é}
emoji=${long// /🙂}
tmux respawn-pane -k -t demo:2 bash -c 'printf "%s\n" "$@"; sleep 120' _ "$ascii" "$accent" "$double" "$combining" "$emoji" fim-largura
check_columns() {
  local width screen cells pairs rows
  sleep 3
  width=$(tmux display-message -p -t "$right" '#{pane_width}')
  cells=$((width - 1))
  pairs=$((cells / 2))
  screen=$(tmux capture-pane -p -t "$right")
  mapfile -t rows <<<"$screen"
  printf 'Pane %d, ASCII %d, esperado %d\n' "$width" "${#rows[2]}" "$cells"
  [[ ${rows[2]} == "${ascii:0:cells}" && ${rows[3]} == "${accent:0:cells}" ]]
  [[ ${rows[4]} == "${double:0:pairs}" && ${rows[5]} == "${combining:0:cells*2}" ]]
  [[ ${rows[6]} == "${emoji:0:pairs}" && ${rows[7]} == fim-largura ]]
  [[ -z ${rows[8]} && ${#rows[9]} == "$width" ]]
}
tmux resize-window -t demo:1 -x 140 -y 40
check_columns
tmux resize-pane -Z -t "$right"
check_columns
tmux resize-window -t demo:1 -x 183 -y 42
check_columns
if [[ $(tmux display-message -p -t "$right" '#{window_zoomed_flag}') == 1 ]]; then
  tmux resize-pane -Z -t "$right"
fi
tmux resize-pane -t "$right" -x 57
check_columns
echo 'OK tmux'
