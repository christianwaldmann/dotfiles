#!/usr/bin/env bash
# Switch tmux to the session of the focused Zed window.

pidfile="${XDG_RUNTIME_DIR:-/tmp}/zed-tmux-follow.pid"
if [[ -f $pidfile ]]; then
    pkill -P "$(cat "$pidfile")" 2>/dev/null
    kill "$(cat "$pidfile")" 2>/dev/null
fi
echo $$ > "$pidfile"

i3-msg -t subscribe -m '["window"]' | jq --unbuffered -r '
    select(.container.window_properties.class // "" | test("zed"; "i"))
    | if .change == "urgent" and .container.urgent then "urgent\t\(.container.id)"
      elif .change == "focus" or (.change == "title" and .container.focused)
      then "focus\t\(.container.name)"
      else empty end' |
while IFS=$'\t' read -r event value; do
    # Don't mark Zed windows opened in the background as urgent
    if [[ $event == urgent ]]; then
        i3-msg "[con_id=$value] urgent deny" >/dev/null
        continue
    fi

    title=$value
    # Window title: "<project> — <file>"
    name=${title%% — *}
    name=${name%%, *}
    [[ -z $name ]] && continue

    [[ -z $(tmux list-clients 2>/dev/null) ]] && continue

    current_path=$(tmux display-message -p '#{session_path}' 2>/dev/null)
    [[ $(basename "$current_path") == "$name" ]] && continue

    session=$(tmux list-sessions -F '#{session_id}	#{session_path}' 2>/dev/null |
        awk -F'\t' -v n="$name" '{ k = split($2, p, "/"); if (p[k] == n) { print $1; exit } }')
    if [[ -n $session ]]; then
        tmux switch-client -t "$session"
        continue
    fi

    # No session yet: create one
    for dir in ~/projects/"$name" ~/repos/"$name" ~/"$name" ~; do
        if [[ -d $dir && $(basename "$dir") == "$name" ]]; then
            session=$(tr . _ <<< "$name")
            tmux new-session -ds "$session" -c "$dir"
            tmux switch-client -t="$session"
            break
        fi
    done
done
