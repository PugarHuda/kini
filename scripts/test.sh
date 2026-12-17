#!/usr/bin/env bash
# Lints and tests every package against the Gno checkout in $GNOROOT.
# The packages are copied into its examples workspace, so imports resolve from
# the checkout. This also avoids the module cache, whose paths break on Windows.
# pools, lamp and neighbours import realms of other teams, which are on chain but
# not in the checkout. They are tested only if you copied those packages into it.
set -euo pipefail
: "${GNOROOT:?set GNOROOT to a gnolang/gno checkout at v1.9.0}"
gno=${GNO:-gno}
cd "$(dirname "$0")/.."
src=$PWD
ws=$(cd "$GNOROOT" && pwd)/examples/gno.land
pkgs="${PKGS:-p/claim r/kini r/cafe r/office r/sources r/govern r/pledge r/notes r/panel r/witness r/sandbox r/derive r/tipjar r/vault}"
[ -z "${PKGS:-}" ] && [ -d "$ws/r/nym-ololade001/guildhall" ] && [ -d "$ws/r/g1vnnne2qlv0uxesvga7tqse7dhen4jt0sra2cp5/bell" ] && pkgs="$pkgs r/neighbours"
lamplighter=$ws/r/g1zjumaghw5cgzhyj46eygvd452p6the6n56dppx/lamplighter/registry/v2
[ -z "${PKGS:-}" ] && [ -d "$ws/r/gnoswap/pool" ] && [ -d "$lamplighter" ] && pkgs="$pkgs r/pools r/lamp"
trap 'rm -rf "$ws/p/nym-kiniapp001" "$ws/r/nym-kiniapp001"' EXIT
rm -rf "$ws/p/nym-kiniapp001" "$ws/r/nym-kiniapp001"
for pkg in $pkgs; do
  dir=$ws/${pkg%%/*}/nym-kiniapp001/${pkg#*/}/v0
  mkdir -p "$dir"
  from=$src/${pkg#*/}
  [ -d "$from" ] || from=$src/examples/${pkg#*/}
  cp "$from"/* "$dir/"
done
cd "$ws/.."
for pkg in $pkgs; do
  dir=./gno.land/${pkg%%/*}/nym-kiniapp001/${pkg#*/}/v0
  "$gno" lint "$dir"
  "$gno" test "$@" "$dir"
done
