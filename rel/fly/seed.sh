#!/bin/bash
# Seeds the deployed demo. Run it once, on the empty database.
set -euo pipefail

exec /app/bin/offgrid rpc 'Code.eval_file("/app/seeds.exs")'
