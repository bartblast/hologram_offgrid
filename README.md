# Offgrid

A collaborative trip planner, and the demo application for [Hologram](https://hologram.page) -
an Elixir framework that compiles your application to JavaScript and runs it in the browser.

Plan a trip with other people: stops with a day and a time, pins and a route on a map, remarks
on a stop, freehand ink, and who else is looking at it right now - their pointer on the map,
and a mark on the stop and the field they are editing. Everything but signing in works with
the network off and syncs when it comes back.

![Two browser windows on the same trip. Each lists six stops by day down the left, with pins and a route on the map, two people's ink, and the other person's pointer. On the right a stop is open with a remark on it; on the left that stop's row carries a mark showing who has it open.](.github/trip.png)

It runs inside a Phoenix endpoint, and every page, component and layout in it is Hologram's.

## Status

Offgrid runs on Hologram v0.13.1 from Hex, whose local-first data layer keeps the browser's
database in sync with the server.

Not everything here is how a Hologram app will look for good, though. Presence (who is here,
their pointers and what they are editing) is built by hand from realtime broadcasts, and the
forms keep each field in page state themselves - both will get abstractions of their own in
Hologram soon.

## Requirements

- Elixir 1.19 or later and Erlang/OTP 28.1 or later
- Node.js, for the formatting and linting tools `mix setup` installs
- PostgreSQL 15 or later, running locally with a `postgres` user whose password is `postgres`
  and who may create databases

`.tool-versions` pins the exact Elixir, Erlang and Node.js versions CI uses.

## Setup

```bash
git clone https://github.com/bartblast/hologram_offgrid.git
cd hologram_offgrid
mix setup
mix holo.db.reset
```

`mix holo.db.reset` creates the `offgrid_dev` database, builds it from the migrations and runs
the seeds in `app/seeds.exs`. They add the three maps a trip can be drawn on, four accounts, and
three trips to look at - one of them with stops, ink and a remark on it. To start over, run
`mix holo.db.reset` again. It wipes everything, including trips you have made or changed since,
and seeds the database afresh.

## Running it

```bash
mix holo
```

Then open [localhost:4000](http://localhost:4000) and sign in as `bart@offgrid.test` with the
password `japan-2026`. `mix holo` is `mix phx.server` with Hologram switched on - in dev and
test it stays off unless `HOLOGRAM_START=1` is set, which `mix holo` does.

The other three accounts - `emilia@`, `indiana@` and `lara@offgrid.test`, same password - are
on the Japan trip as well. Sign in as one of them in a second browser to see each other's
pointers, edits and ink live.

## Tests

```bash
mix test                  # everything that does not need a browser
mix test --only feature   # feature tests, in a real browser
```

Both need PostgreSQL. Each run builds fresh test databases of its own from the data model, so
the `postgres` user has to be allowed to create databases. Feature tests drive Chrome through
Wallaby, so they also need Chrome and a matching ChromeDriver on your PATH.

## Checks and formatting

```bash
mix check   # compiler, formatters, Credo, Dialyzer, Sobelow, audits, ESLint, migrations and `mix test`
mix f       # formats the Elixir, CSS, JavaScript, JSON and YAML
```

With [lefthook](https://github.com/evilmartians/lefthook) installed, `lefthook install` adds a
pre-commit hook that checks the formatting.

## License

Apache License 2.0 - see [LICENSE](LICENSE).
