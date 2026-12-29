#!/usr/bin/env bash
# Switch tmux to the session of the focused Zed window, and close the session
# when its Zed window closes.

pidfile="${XDG_RUNTIME_DIR:-/tmp}/zed-tmux-follow.pid"
if [[ -f $pidfile ]]; then
    pkill -P "$(cat "$pidfile")" 2>/dev/null
    kill "$(cat "$pidfile")" 2>/dev/null
fi
echo $$ > "$pidfile"

session_of() {
    tmux list-sessions -F '#{session_id}	#{session_path}' 2>/dev/null |
        awk -F'\t' -v n="$1" '{ k = split($2, p, "/"); if (p[k] == n) { print $1; exit } }'
}

i3-msg -t subscribe -m '["window"]' | jq --unbuffered -r '
    select(.container.window_properties.class // "" | test("zed"; "i"))
    | if .change == "urgent" and .container.urgent then "urgent\t\(.container.window)"
      elif .change == "close" then "close\t\(.container.name)"
      elif .change == "focus" or (.change == "title" and .container.focused)
      then "focus\t\(.container.name)"
      else empty end' |
while IFS=$'\t' read -r event value; do
    # Don't mark Zed windows opened in the background as urgent
    if [[ $event == urgent ]]; then
        xdotool set_window --urgency 0 "$value"
        continue
    fi

    # Window title: "<project> — <file>"
    name=${value%% — *}
    name=${name%%, *}
    [[ -z $name ]] && continue

    if [[ $event == close ]]; then
        session=$(session_of "$name")
        [[ -z $session ]] && continue
        # Move the client away first, so it isn't detached
        if [[ $(tmux display-message -p '#{session_id}' 2>/dev/null) == "$session" ]]; then
            tmux switch-client -l 2>/dev/null || tmux switch-client -n 2>/dev/null
        fi
        tmux kill-session -t "$session"
        continue
    fi

    [[ -z $(tmux list-clients 2>/dev/null) ]] && continue

    current_path=$(tmux display-message -p '#{session_path}' 2>/dev/null)
    [[ $(basename "$current_path") == "$name" ]] && continue

    session=$(session_of "$name")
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
