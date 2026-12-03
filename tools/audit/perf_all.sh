#!/usr/bin/env bash
# Every measurement in docs/audit/PERF.md (and, with an engine dir, in docs/audit/ENGINE_UPGRADE.md) in one go.
#   tools/audit/perf_all.sh OUTDIR [ENGINE] [LABEL]
# ENGINE: `repo` (default: the repo's stock 4.4.1) or an unpacked web_nothreads_release dir (tools/audit/get_templates.py).
# Stages the game and the two baselines under OUTDIR/sites (outside the repo), then writes OUTDIR/<LABEL>-*.json.
# Needs a pack in game/ form only (game/ is packed fresh; the repo root's index.html and game_*.wasm are not used).
# RUNS=N repeats each survey and idle configuration (default 2; load always 3). SURVEY_SIZES and IDLE_SIZES override the sizes.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
out="${1:?usage: perf_all.sh OUTDIR [ENGINE] [LABEL]}"
engine="${2:-repo}"
label="${3:-$(basename "$engine")}"
runs="${RUNS:-2}"
mkdir -p "$out/sites"
for p in game empty mesh; do python3 "$here/stage_site.py" "$out/sites/$label-$p" --engine="$engine" --pack="$p"; done
S="$out/sites/$label"
node "$here/perf_survey.js" sizes --site="$S-game" --out="$out/$label-sizes.json"
node "$here/perf_survey.js" load --site="$S-game" --runs=3 --sizes=817x645@1 --out="$out/$label-load-game.json"
node "$here/perf_survey.js" load --site="$S-empty" --runs=3 --sizes=817x645@1 --out="$out/$label-load-empty.json"
ISZ="${IDLE_SIZES:-817x645@1,1920x1080@1,844x390@2}"
for p in empty mesh; do
  node "$here/perf_survey.js" idle --site="$S-$p" --sizes="$ISZ" --quality=full --runs="$runs" --wait=30 --out="$out/$label-idle-$p.json"
done
SSZ="${SURVEY_SIZES:-817x645@1,1920x1080@1,844x390@2}"
node "$here/perf_survey.js" survey --site="$S-game" --sizes="$SSZ" --quality=full --runs="$runs" --out="$out/$label-survey-full.json"
node "$here/perf_survey.js" survey --site="$S-game" --sizes="${SAFE_SIZES:-817x645@1,844x390@2}" --quality=safe --runs="$runs" --out="$out/$label-survey-safe.json"
echo "done: $out/$label-*.json"
