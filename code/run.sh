#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
# Change the default to standard or full only when retraining is intended.
mode="${1:-${CST_MODE:-quick}}"
echo "CST mode: $mode"
for py in /opt/cst/bin/python /opt/compat/bin/python; do
  if [[ -x "$py" ]] && "$py" -c 'from importlib.metadata import version; print("Training backend:", version("keras"), version("tensorflow"))'; then
    export RETICULATE_PYTHON="$py"
    break
  fi
done
Rscript --vanilla 00_run_analysis.R "$mode"
for table in ../results/Table{1..4}.csv; do
  if [[ -f "$table" ]]; then cat "$table"; fi
done
