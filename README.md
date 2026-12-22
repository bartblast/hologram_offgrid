# Offgrid

A collaborative trip planner, and the demo application for [Hologram](https://hologram.page) -
an Elixir framework that compiles your application to JavaScript and runs it in the browser.

Plan a trip with other people: stops with a day and a time, pins and a route on a map, remarks
on a stop, freehand ink, and who else is looking at it right now - their pointer on the map,
and a mark on the stop and the field they are editing. Everything but signing in works with
the network off and syncs when it comes back.

![Two browser windows on the same trip. Each lists six stops by day down the left, with pins and a route on the map, two people's ink, and the other person's pointer. On the right a stop is open with a remark on it; on the left that stop's row carries a mark showing who has it open.](.github/trip.png)

There's a live demo at [offgrid.hologram.page](https://offgrid.hologram.page). Open the same trip
in two browsers, with a different [seeded account](#running-it) in each, and edit it in one while
you watch the other.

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

## Deploying a copy

The [live demo](https://offgrid.hologram.page) runs on [Fly.io](https://fly.io), and the same
files deploy a copy of your own. You need a Fly.io account and
[flyctl](https://fly.io/docs/flyctl/install/), logged in.

First change three values in `fly.toml`:

- `app` is the name of your app, unique across Fly.io
- `primary_region` is the [region](https://fly.io/docs/reference/regions/) it runs in
- `PHX_HOST` is the domain people open, `<app>.fly.dev` unless you use your own

Then create the app and its volume, in the same region as in `fly.toml`, and deploy:

```bash
fly apps create <app>
fly volumes create offgrid_data --size 1 --region <region>
fly secrets set SECRET_KEY_BASE="$(openssl rand -base64 48)"
bin/deploy
```

Once the app is up, seed its empty database. Do this once:

```bash
fly ssh console -C /etc/offgrid/seed.sh
```

For a domain of your own, run `fly certs add <domain>` and create the DNS records it prints.

Keep the app on one machine. The database is on that machine's volume, so a second machine would
have a separate database.

### Suspending the demo

To take the demo offline, so its machine costs nothing, and to bring it back later:

```bash
bin/suspend
bin/restore
```

`bin/suspend` destroys the machine and keeps the volume, which still costs money. The database is
on that volume, so don't delete it. `bin/restore` starts a new machine with it, and the accounts and
trips are the same as before. The demo can take a couple of minutes to answer after that.

Don't create a second volume, even when fly suggests it, since Fly.io could then start the demo
with the empty one.

`bin/restore` stops with an error when it can't find the volume, instead of starting with an empty
database. If you suspended the demo only just now, wait a few minutes and try again.

To deploy to a suspended demo, run `bin/restore` first, since `bin/deploy` doesn't check the volume.
The one exception is when `bin/restore` fails because Fly.io no longer has the app's image. Then use
`bin/deploy` to bring the demo back.

### Resetting the demo

Anyone can sign in with a seeded account and change its trips. To go back to the seeds, delete
the file that marks the database as set up, restart, and seed again:

```bash
fly ssh console -C "rm /data/postgres/.ready"
fly apps restart <app>
fly ssh console -C /etc/offgrid/seed.sh
```

The restart wipes the whole database, including accounts and trips people have added since, and
creates an empty one.

### When the volume fills up

The volume is 1 GB, and Hologram's change log grows with every write. `fly volumes extend` makes
the volume bigger, for example to 3 GB with `--size 3`. It can't be made smaller again.

### Don't copy this for a real app

PostgreSQL runs in the same container as the app here. That's a shortcut to keep a demo cheap,
and it's only acceptable because the data can be thrown away. In a real app, give PostgreSQL a
server of its own, or use a managed one, and point `DATABASE_URL` at it. The comment at the top
of the `Dockerfile` says what to leave out.

## License

Apache License 2.0 - see [LICENSE](LICENSE).
