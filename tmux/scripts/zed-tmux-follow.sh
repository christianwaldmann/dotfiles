#!/usr/bin/env bash
# Keep tmux in step with Zed: whenever a Zed window gets focus (or the focused
# one changes project), switch tmux to that project's session, creating the
# session if needed. Started by i3; a restart replaces the previous instance.

pidfile="${XDG_RUNTIME_DIR:-/tmp}/zed-tmux-follow.pid"
if [[ -f $pidfile ]]; then
    pkill -P "$(cat "$pidfile")" 2>/dev/null
    kill "$(cat "$pidfile")" 2>/dev/null
fi
echo $$ > "$pidfile"

i3-msg -t subscribe -m '["window"]' | jq --unbuffered -r '
    select(.change == "focus" or (.change == "title" and .container.focused))
    | select(.container.window_properties.class // "" | test("zed"; "i"))
    | .container.name' |
while IFS= read -r title; do
    # Zed titles windows "<project> — <file>"; several folders are "a, b — <file>".
    name=${title%% — *}
    name=${name%%, *}
    [[ -z $name ]] && continue

    # Only follow when a tmux client is attached to switch.
    [[ -z $(tmux list-clients 2>/dev/null) ]] && continue

    # Match sessions by their directory, not their name, so sessions not made
    # by tmux-sessionizer (e.g. "0" in $HOME) are found too.
    current_path=$(tmux display-message -p '#{session_path}' 2>/dev/null)
    [[ $(basename "$current_path") == "$name" ]] && continue

    session=$(tmux list-sessions -F '#{session_id}	#{session_path}' 2>/dev/null |
        awk -F'\t' -v n="$name" '{ k = split($2, p, "/"); if (p[k] == n) { print $1; exit } }')
    if [[ -n $session ]]; then
        tmux switch-client -t "$session"
        continue
    fi

    # No session yet: find the project where tmux-sessionizer looks for them.
    for dir in ~/projects/"$name" ~/repos/"$name" ~/"$name" ~; do
        if [[ -d $dir && $(basename "$dir") == "$name" ]]; then
            session=$(tr . _ <<< "$name")
            tmux new-session -ds "$session" -c "$dir"
            tmux switch-client -t="$session"
            break
        fi
    done
done
