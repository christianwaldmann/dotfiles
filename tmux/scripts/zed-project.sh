#!/usr/bin/env bash
# Open (or focus) the Zed window belonging to a project.
#
#   zed-project.sh [--focus] [dir]
#
# dir defaults to the directory of the active tmux session.
# Without --focus, a missing window is opened in the background (i3 assigns
# it to the editor workspace) and an existing one is left alone.
# With --focus, the project's window is focused, opening it if needed.

EDITOR_WS=3

focus=false
if [[ $1 == "--focus" ]]; then
    focus=true
    shift
fi

dir=${1:-$(tmux display-message -p '#{session_path}' 2>/dev/null)}

# No project known (e.g. tmux not running): behave like a plain workspace switch.
if [[ -z $dir ]]; then
    $focus && i3-msg "workspace number $EDITOR_WS" >/dev/null
    exit 0
fi

name=$(basename "$dir")

# Zed titles its windows "<project> — <file>" (or just "<project>").
con_id=$(i3-msg -t get_tree | jq -r --arg n "$name" '
    [recurse(.nodes[], .floating_nodes[])
     | select(.window_properties.class // "" | test("zed"; "i"))
     | select(.name == $n or (.name // "" | startswith($n + " ")))
     | .id] | first // empty')

if [[ -n $con_id ]]; then
    $focus && i3-msg "[con_id=$con_id] focus" >/dev/null
    exit 0
fi

$focus && i3-msg "workspace number $EDITOR_WS" >/dev/null
setsid -f zeditor --new "$dir" >/dev/null 2>&1
