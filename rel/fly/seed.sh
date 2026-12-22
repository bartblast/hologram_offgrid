#!/bin/bash
# Seeds the deployed demo. Run it once, on the empty database.
set -euo pipefail

# In one transaction, so a run that fails or is cut off leaves nothing behind and can be repeated.
# With no time limit, since a machine out of CPU burst takes longer than the default 15 seconds.
exec /app/bin/offgrid rpc \
  '{:ok, _result} =
     Hologram.DB.transaction(
       fn -> {:ok, Code.eval_file("/app/seeds.exs")} end,
       timeout: :infinity
     )'
