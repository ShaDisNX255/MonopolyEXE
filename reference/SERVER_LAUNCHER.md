# MonopolyEXE server launcher (Linux)

From the repository root:

```sh
chmod +x run.sh net_battle_server
./run.sh start
./run.sh status
./run.sh logs
./run.sh players
./run.sh matches
./run.sh stop
./run.sh restart
```

Running `./run.sh` without arguments also starts the server. Default port
7777, override with `PORT=7778 ./run.sh start` (or restart). Use the same
PORT override when restarting if you don't want the default. SERVER may
point to another executable. Run as the same Linux account for all lifecycle
commands. Bash, /proc, nohup and flock (util-linux) are required.

The script appends stdout and stderr to log.txt across restarts, with
timestamped startup/shutdown markers. Logs are not truncated. Native output
may retain ANSI escape codes. Use Ctrl+C to leave live logs without stopping
the server. players and matches are history filters, not a live roster or
a persistent player database. Lua records joins/leaves by displayed name,
and existing match start/results/forfeit messages remain in the full log.
The script does not log player identity secrets. Native engine logs are
outside its control; keep log.txt private. No automatic log rotation or
crash restart; archive old logs while the server is stopped as needed.

PID, process start ticks and Linux boot ID guard against stale PID reuse;
flock serializes lifecycle commands. This controls only instances started
with this script. Stop any manually launched instance before first use.
Status checks process existence, not readiness or network availability.
Stop sends TERM and waits up to 10 seconds before escalating to KILL.
Stopping/restarting interrupts in-memory matches; announce maintenance first.

Crawler-only generator, death watcher and advertisement relay were omitted.
The lobby NPCs have fixed directions (Prog down-right, rules Navi down-left)
including during interactions. No map edits are required.
