#!/bin/bash
# Runs PostgreSQL and the app on one machine, see the Dockerfile for why. The script ends when
# either of them does, so that Fly.io restarts the machine.
set -euo pipefail

data_dir=/data/postgres

as_postgres() {
  setpriv --reuid=postgres --regid=postgres --init-groups "$@"
}

install -d -o postgres -g postgres -m 700 "$data_dir"
install -d -o postgres -g postgres /var/run/postgresql

# Written last by the first boot. Without it, an interrupted setup starts over.
if [ ! -f "$data_dir/.ready" ]; then
  find "$data_dir" -mindepth 1 -delete

  # Only processes on this machine can connect, so there's no password to keep.
  as_postgres initdb --pgdata="$data_dir" --auth=trust --encoding=UTF8 --locale=C.UTF-8

  as_postgres pg_ctl start --pgdata="$data_dir" --wait --options="-c listen_addresses=''"
  as_postgres createuser offgrid
  as_postgres createdb --owner=offgrid offgrid_prod
  as_postgres pg_ctl stop --pgdata="$data_dir" --wait

  as_postgres touch "$data_dir/.ready"
fi

app_pid=
postgres_pid=

# The app goes first, so that its last writes still find the database. The signal is sent again
# until the app is gone, because a BEAM that has only just started loses it. An app that hangs is
# killed after 90 s, which leaves PostgreSQL 30 s of the kill_timeout in fly.toml to stop cleanly.
shut_down() {
  trap '' TERM INT

  # Bash can run the trap after it starts a process, but before the line that keeps its PID.
  if [ -z "$postgres_pid" ]; then
    postgres_pid=${!:-}
  elif [ -z "$app_pid" ] && [ "$!" != "$postgres_pid" ]; then
    app_pid=$!
  fi

  if [ -n "$app_pid" ]; then
    local deadline=$((SECONDS + 90))

    while kill -TERM "$app_pid" 2>/dev/null; do
      if [ "$SECONDS" -ge "$deadline" ]; then
        kill -KILL "$app_pid" 2>/dev/null || true
        break
      fi

      sleep 0.5
    done

    wait "$app_pid" || true
  fi

  # SIGINT is PostgreSQL's fast shutdown: it disconnects clients instead of waiting for them. It's
  # sent again for the same reason, a PostgreSQL that has only just started loses it too.
  if [ -n "$postgres_pid" ]; then
    while kill -INT "$postgres_pid" 2>/dev/null; do
      sleep 0.5
    done

    wait "$postgres_pid" || true
  fi
}

trap 'shut_down; exit 0' TERM INT

# Not through as_postgres: a function in the background gets a shell of its own, which would take the
# signals meant for PostgreSQL.
setpriv --reuid=postgres --regid=postgres --init-groups \
  postgres -D "$data_dir" -c config_file=/etc/offgrid/postgresql.conf \
  -c hba_file="$data_dir/pg_hba.conf" -c ident_file="$data_dir/pg_ident.conf" &
postgres_pid=$!

until pg_isready --quiet --host=localhost --username=offgrid --dbname=offgrid_prod; do
  kill -0 "$postgres_pid"
  sleep 0.2
done

HOME=/app setpriv --reuid=nobody --regid=nogroup --clear-groups /app/bin/offgrid start &
app_pid=$!

status=0
wait -n "$postgres_pid" "$app_pid" || status=$?

echo "PostgreSQL or the app stopped with status $status, shutting down" >&2
shut_down
exit 1
