#!/usr/bin/env bash
# Deploys the packages in dependency order.
#   KEY=<key name> CHAIN=onyx-1 REMOTE=https://rpc.onyx.testnets.gno.land:443 scripts/deploy.sh [simulate]
# Package paths are permanent. Pass "simulate" first: it signs but sends nothing.
#
# A new package stays parked until the chain's approver enables it, and one that
# imports a parked package has to wait for that first. Sending is not held up by
# this, so everything is sent at once, and the approver works through it layer by
# layer. On 16 December 2026 a layer took under a minute on the testnet and about
# an hour on mainnet; there are four. Run this again at any time: it only sends
# what the chain does not have, and says what is still parked.
set -euo pipefail
: "${KEY:?}" "${CHAIN:?}" "${REMOTE:?}"
gnokey=${GNOKEY:-gnokey}
mode=${1:-send}
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

status() { # live, inert or nothing; fails if the node does not answer
  local out
  out=$("$gnokey" query vm/qpkgmeta_json -data "$1" -remote "$REMOTE" 2>&1) || true
  grep -o '"status":"[a-z]*"' <<< "$out" | cut -d'"' -f4 && return
  grep -qi "not found\|InvalidP\|unknown" <<< "$out" && return
  echo "cannot tell whether $1 is there: $out" >&2
  return 1
}

parked=()

for pkg in p/claim r/kini r/cafe r/sandbox r/office r/sources r/pools r/govern r/lamp r/pledge r/derive r/notes r/panel r/witness; do
  name=${pkg#*/}
  path=gno.land/${pkg%%/*}/nym-kiniapp001/$name/v0
  now=$(status "$path")
  [ "$now" = live ] && { echo "$path is live"; continue; }
  parked+=("$path")
  [ "$now" = inert ] && { echo "$path was sent before"; continue; }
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
done
[ "$mode" = simulate ] && exit 0

until=$((SECONDS + ${WAIT:-600})) # seconds to wait for the approver
while [ "${#parked[@]}" -gt 0 ]; do
  left=()
  for path in "${parked[@]}"; do
    if [ "$(status "$path" || true)" = live ]; then echo "$path is live"; else left+=("$path"); fi
  done
  parked=("${left[@]}")
  [ "${#parked[@]}" = 0 ] && break
  [ $SECONDS -lt $until ] || { printf 'still parked:\n'; printf '  %s\n' "${parked[@]}"; exit 1; }
  sleep 20
done
echo "everything is live"
