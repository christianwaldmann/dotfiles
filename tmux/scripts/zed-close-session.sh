#!/usr/bin/env bash
# Close the Zed window of a closed tmux session.
# Usage: zed-close-session.sh <session-name>

session=$1
[[ -z $session ]] && exit 0

i3-msg -t get_tree | jq -r --arg s "$session" '
    recurse(.nodes[], .floating_nodes[])
    | select(.window_properties.class // "" | test("zed"; "i"))
    | select((.name // "" | split(" — ")[0] | split(", ")[0] | gsub("\\."; "_")) == $s)
    | .id' |
while read -r con_id; do
    i3-msg "[con_id=$con_id] kill" >/dev/null
done
