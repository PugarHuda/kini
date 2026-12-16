#!/usr/bin/env bash
# Deploys the packages in dependency order.
#   KEY=<key name> CHAIN=onyx-1 REMOTE=https://rpc.onyx.testnets.gno.land:443 scripts/deploy.sh [simulate]
# Package paths are permanent. Pass "simulate" first: it signs but sends nothing.
#
# A new package stays parked until the chain's approver enables it, and a package
# that imports a parked one cannot go live before it. The script therefore waits
# after each one. Run it again if it times out: packages that are live are skipped.
set -euo pipefail
: "${KEY:?}" "${CHAIN:?}" "${REMOTE:?}"
gnokey=${GNOKEY:-gnokey}
mode=${1:-send}
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

live() { "$gnokey" query vm/qpkgmeta_json -data "$1" -remote "$REMOTE" 2>/dev/null | grep -q '"status":"live"'; }

for pkg in p/claim r/kini r/cafe r/sandbox r/office r/sources r/pools r/govern r/lamp r/pledge r/derive r/notes r/panel r/witness; do
  name=${pkg#*/}
  path=gno.land/${pkg%%/*}/nym-kiniapp001/$name/v0
  if live "$path"; then echo "$path is already live"; continue; fi
  mkdir "$tmp/$name"
  find "$name" -maxdepth 1 -type f ! -name '*_test.gno' -exec cp {} "$tmp/$name/" \;
  gas=40 # thousands of ugnot: the whole fee is charged, used or not
  [ "$name" = kini ] && gas=100
  sim=test
  [ "$mode" = simulate ] && sim=only
  # shellcheck disable=SC2086
  "$gnokey" maketx addpkg -pkgpath "$path" -pkgdir "$tmp/$name" \
    -gas-fee "${gas}000ugnot" -gas-wanted "$((gas * 8 / 10))000000" -max-deposit 10000000ugnot \
    -simulate "$sim" -chainid "$CHAIN" -remote "$REMOTE" ${GNOKEY_FLAGS:-} "$KEY"
  [ "$mode" = simulate ] && continue
  echo "waiting for $path to be enabled"
  for _ in $(seq 1 60); do live "$path" && break; sleep 10; done
  live "$path" || { echo "still parked; look it up on the chain's gpas page, then run this again"; exit 1; }
done
