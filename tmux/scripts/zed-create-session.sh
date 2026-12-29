#!/usr/bin/env bash
# Open the Zed window of a tmux session, and focus it with --focus.
# Usage: zed-create-session.sh [--focus] [dir]

EDITOR_WS=3

focus=false
if [[ $1 == "--focus" ]]; then
    focus=true
    shift
fi

dir=${1:-$(tmux display-message -p '#{session_path}' 2>/dev/null)}

if [[ -z $dir ]]; then
    $focus && i3-msg "workspace number $EDITOR_WS" >/dev/null
    exit 0
fi

name=$(basename "$dir")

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
