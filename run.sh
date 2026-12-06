#!/usr/bin/env bash
# MonopolyEXE Linux server control, adapted from onb_crawler/run.sh.
set -euo pipefail

DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR"

SERVER="${SERVER:-$DIR/net_battle_server}"
PORT="${PORT:-8888}"
LOG="$DIR/log.txt"
PIDFILE="$DIR/server.pid"
LOCK="$DIR/.server.lock"

# /proc identity guards against stale PID files and PID reuse.
# Field 22 of /proc/PID/stat is starttime; field 3 is the state.
proc_start() {
    local pid="$1" stat
    local -a fields
    [[ "$pid" =~ ^[1-9][0-9]*$ ]] || return 1
    [[ -r "/proc/$pid/stat" ]] || return 1
    IFS= read -r stat < "/proc/$pid/stat" || return 1
    read -r -a fields <<< "${stat##*) }"
    [[ "${fields[0]:-}" != Z && "${fields[0]:-}" != X ]] || return 1
    [[ "${fields[19]:-}" =~ ^[0-9]+$ ]] || return 1
    printf '%s\n' "${fields[19]}"
}

BOOT_ID="$(cat /proc/sys/kernel/random/boot_id)"
pid="" started="" boot="" running_port=""
read_record() {
    pid="" started="" boot="" running_port=""
    [[ -f "$PIDFILE" ]] || return 1
    read -r pid started boot running_port < "$PIDFILE" || return 1
    [[ "$boot" == "$BOOT_ID" && "$started" =~ ^[0-9]+$ &&
       "$pid" =~ ^[1-9][0-9]*$ ]] || return 1
    local current
    current="$(proc_start "$pid")" || return 1
    [[ "$current" == "$started" ]]
}
same_process() {
    local current
    current="$(proc_start "$pid")" || return 1
    [[ "$current" == "$started" && "$boot" == "$BOOT_ID" ]]
}
stamp() {
    printf '\n[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S %z')" "$*" >> "$LOG"
}

start_server() {
    if read_record; then
        echo "MonopolyEXE already running (PID $pid, port $running_port)."
        return 0
    fi
    rm -f -- "$PIDFILE"
    if [[ ! -x "$SERVER" ]]; then
        echo "Server executable missing or not executable: $SERVER" >&2
        echo "Try: chmod +x net_battle_server" >&2
        return 1
    fi
    if [[ ! "$PORT" =~ ^[0-9]{1,5}$ ]] || (( 10#$PORT < 1 || 10#$PORT > 65535 )); then
        echo "Invalid PORT: $PORT" >&2
        return 1
    fi
    local -a cmd=("$SERVER" -p "$PORT")
    if command -v stdbuf >/dev/null 2>&1; then
        cmd=(stdbuf -oL -eL "${cmd[@]}")
    fi
    stamp "MonopolyEXE starting on port $PORT"
    # Direct redirection keeps PID tracking tied to the actual server,
    # not a tee/sed pipeline. Close the inherited control lock in the child.
    nohup "${cmd[@]}" </dev/null >> "$LOG" 2>&1 9>&- &
    pid=$!
    boot="$BOOT_ID"
    started="$(proc_start "$pid")" || {
        echo "Server exited during launch. See $LOG" >&2
        return 1
    }
    printf '%s %s %s %s\n' "$pid" "$started" "$boot" "$PORT" > "$PIDFILE"
    sleep 1
    if ! same_process; then
        rm -f -- "$PIDFILE"
        stamp "MonopolyEXE exited during startup"
        echo "Server exited during startup. Last log lines:" >&2
        tail -n 20 -- "$LOG" >&2
        return 1
    fi
    echo "MonopolyEXE started (PID $pid, port $PORT)."
    echo "Logs: $LOG"
}

stop_server() {
    if ! read_record; then
        rm -f -- "$PIDFILE"
        echo "MonopolyEXE is not running."
        return 0
    fi
    echo "Stopping MonopolyEXE (PID $pid)..."
    if same_process; then kill -TERM "$pid" 2>/dev/null || true; fi
    for _ in {1..40}; do
        same_process || break
        sleep 0.25
    done
    if same_process; then
        echo "Server did not stop within 10 seconds; forcing shutdown."
        kill -KILL "$pid" 2>/dev/null || true
        for _ in {1..20}; do
            same_process || break
            sleep 0.25
        done
    fi
    if same_process; then
        echo "Could not stop server. PID file retained." >&2
        return 1
    fi
    rm -f -- "$PIDFILE"
    stamp "MonopolyEXE stopped"
    echo "MonopolyEXE stopped."
}

status_server() {
    if read_record; then
        echo "MonopolyEXE: running (PID $pid, port $running_port)"
        ps -p "$pid" -o etime=,%cpu=,%mem=,rss= |
            awk '{printf "Uptime: %s | CPU: %s%% | RAM: %s%% (%s KiB)\n", $1,$2,$3,$4}'
    else
        echo "MonopolyEXE: stopped"
        [[ ! -f "$PIDFILE" ]] || echo "Stale PID file; start/stop will clean it."
    fi
    echo "Logs: $LOG"
}

show_history() {
    if [[ ! -f "$LOG" ]]; then
        echo "No log file yet."
        return 0
    fi
    grep -E -- "$1" "$LOG" || true
}

case "${1:-start}" in
    logs|log)
        touch "$LOG"
        exec tail -n 50 -F -- "$LOG"
        ;;
    players)
        show_history '\[MonopolyEXE\] PLAYER_(JOIN|LEAVE):'
        exit 0
        ;;
    matches)
        show_history '\[MonopolyEXE\] (Starting [0-9]+ player match|Results:|Ending match:|P[0-9]+ (disconnected|reconnected|forfeited)|Match resumed)'
        exit 0
        ;;
    start|--daemon|stop|restart|status) ;;
    -h|--help|help)
        echo "Usage: $0 {start|stop|restart|status|logs|players|matches}"
        echo "Defaults: start; PORT=7777; SERVER=$DIR/net_battle_server"
        exit 0
        ;;
    *)
        echo "Unknown command: $1. Use $0 help." >&2
        exit 2
        ;;
esac

# Serialize lifecycle commands; never inherit this lock in the server.
if ! command -v flock >/dev/null 2>&1; then
    echo "flock is required (util-linux)." >&2
    exit 1
fi
exec 9>"$LOCK"
flock -x 9
case "${1:-start}" in
    start|--daemon) start_server ;;
    stop) stop_server ;;
    restart) stop_server; start_server ;;
    status) status_server ;;
esac
