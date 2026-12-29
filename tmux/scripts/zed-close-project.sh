#!/usr/bin/env bash
# Close the Zed window of a tmux session that was just closed.
#
#   zed-close-project.sh <session-name>
#
# Run by tmux's session-closed hook. By then the session's directory is gone,
# so the window is matched by name: tmux-sessionizer names sessions after the
# project folder with dots turned into underscores, and Zed titles windows
# "<project> — <file>" (several folders: "a, b — <file>").
# i3's kill asks Zed to close the window politely, so unsaved changes still
# get Zed's save prompt.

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
