#!/usr/bin/env bash
# Lints and tests every package against the Gno checkout in $GNOROOT.
# The packages are copied into its examples workspace, so imports resolve from
# the checkout. This also avoids the module cache, whose paths break on Windows.
# pools is left out: it imports GnoSwap, which is on chain but not in the checkout.
# "deploy.sh simulate" checks it against the live chain.
set -euo pipefail
: "${GNOROOT:?set GNOROOT to a gnolang/gno checkout at v1.9.0}"
gno=${GNO:-gno}
cd "$(dirname "$0")/.."
src=$PWD
ws=$(cd "$GNOROOT" && pwd)/examples/gno.land
trap 'rm -rf "$ws/p/nym-kiniapp001" "$ws/r/nym-kiniapp001"' EXIT
rm -rf "$ws/p/nym-kiniapp001" "$ws/r/nym-kiniapp001"
for pkg in p/claim r/kini r/cafe r/office r/sources; do
  dir=$ws/${pkg%%/*}/nym-kiniapp001/${pkg#*/}/v0
  mkdir -p "$dir"
  cp "$src/${pkg#*/}"/* "$dir/"
done
cd "$ws/.."
for pkg in p/claim r/kini r/cafe r/office r/sources; do
  dir=./gno.land/${pkg%%/*}/nym-kiniapp001/${pkg#*/}/v0
  "$gno" lint "$dir"
  "$gno" test "$@" "$dir"
done
