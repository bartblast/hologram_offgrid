# Builds the demo deployed at https://offgrid.hologram.page.
#
# The final image runs PostgreSQL next to the app. That is a shortcut to host a demo cheaply on one
# small machine, and only fine because its data can be thrown away and seeded again. For a real app,
# leave PostgreSQL and rel/fly/start.sh out, start the release with
# `CMD ["/app/bin/offgrid", "start"]`, and point DATABASE_URL at a database server of its own.

# Keep the Elixir and Erlang versions in step with .tool-versions.
ARG ELIXIR_VERSION=1.20.0
ARG OTP_VERSION=29.0.1
ARG DEBIAN_VERSION=trixie-20260610-slim

FROM hexpm/elixir:${ELIXIR_VERSION}-erlang-${OTP_VERSION}-debian-${DEBIAN_VERSION} AS builder

RUN apt-get update \
  && apt-get install -y --no-install-recommends build-essential ca-certificates git \
  && rm -rf /var/lib/apt/lists/*

WORKDIR /app

RUN mix local.hex --force && mix local.rebar --force

ENV MIX_ENV=prod

COPY mix.exs mix.lock ./
RUN mix deps.get --only prod

# Only the config that dependencies are compiled with, so other changes keep them cached.
COPY config/config.exs config/prod.exs config/
RUN mix deps.compile

COPY priv priv
COPY lib lib
COPY app app
RUN mix compile && mix assets.deploy

COPY config/runtime.exs config/
RUN mix release

FROM debian:${DEBIAN_VERSION}

# The database files on the volume belong to this UID and GID, so a rebuilt image must not change
# them. The PostgreSQL package picks its own unless the user and the group exist already.
RUN groupadd --system --gid 999 postgres \
  && useradd --system --uid 999 --gid postgres --home-dir /var/lib/postgresql --no-create-home \
    --shell /bin/bash postgres

# Debian's package would otherwise create a database cluster in the image, outside the volume.
RUN mkdir -p /etc/postgresql-common \
  && echo "create_main_cluster = false" > /etc/postgresql-common/createcluster.conf \
  && apt-get update \
  && apt-get install -y --no-install-recommends \
    ca-certificates libncurses6 libstdc++6 openssl postgresql-17 \
  && rm -rf /var/lib/apt/lists/*

ENV LANG=C.UTF-8 MIX_ENV=prod PATH="/usr/lib/postgresql/17/bin:${PATH}"

WORKDIR /app

COPY --from=builder --chown=nobody:nogroup /app/_build/prod/rel/offgrid ./
COPY --chown=nobody:nogroup app/seeds.exs ./seeds.exs
COPY rel/fly/postgresql.conf rel/fly/seed.sh rel/fly/start.sh /etc/offgrid/
RUN chown nobody:nogroup /app && chmod 755 /etc/offgrid/seed.sh /etc/offgrid/start.sh

CMD ["/etc/offgrid/start.sh"]
