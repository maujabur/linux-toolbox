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
for size in '80 24' '140 40' '40 12'; do
  tmux resize-window -t demo:1 -x "${size% *}" -y "${size#* }"
  sleep 3
  layout
  screen=$(tmux capture-pane -p -t 'demo:1.{right}')
  width=$(tmux display-message -p -t 'demo:1.{right}' '#{pane_width}')
  if ((width < 20)); then
    [[ $screen == *Ampliar* ]]
  else
    [[ $screen == *codex* && $screen == *primo-003* ]]
  fi
done
echo 'OK tmux'
