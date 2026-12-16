#!/usr/bin/env bash
# Publishes the first articles. Run once, after the realms are live.
#   KEY=<key name> CHAIN=<chain id> REMOTE=<rpc url> scripts/seed.sh
# Extra gnokey flags, such as -home, can go in GNOKEY_FLAGS.
set -euo pipefail
: "${KEY:?}" "${CHAIN:?}" "${REMOTE:?}"
gnokey=${GNOKEY:-gnokey}
ns=gno.land/r/nym-kiniapp001

call() { # realm function [args...]
  local realm=$1 func=$2 args=() a
  shift 2
  for a in "$@"; do args+=(-args "$a"); done
  # shellcheck disable=SC2086
  "$gnokey" maketx call -pkgpath "$ns/$realm/v0" -func "$func" "${args[@]}" \
    -gas-fee 80000ugnot -gas-wanted 80000000 -max-deposit 3000000ugnot \
    -chainid "$CHAIN" -remote "$REMOTE" ${GNOKEY_FLAGS:-} "$KEY"
}
publish() { call kini Publish "$@" | tee /dev/stderr | sed -n 's/^(\([0-9]*\) int)$/\1/p'; }

fresh=150000 # blocks, several days: these numbers move slowly

call cafe SetPrice 25000
call sources Refresh
[ "$CHAIN" = dev ] || call pools Refresh # a local chain has no GnoSwap

id=$(publish "What a coffee costs at Cafe Kini" \
"Cafe Kini is a small realm with one product. This article quotes its price.

Open the [cafe](/r/nym-kiniapp001/cafe/v0), change the price, and come back. Nobody edits this page, but its status will change.")
call kini AddClaim "$id" "A coffee costs 25000" "$ns/cafe/v0:coffee-price" is 25000 0
call kini AddClaim "$id" "You can always get a coffee for 50000 or less" "$ns/cafe/v0:coffee-price" at-most 50000 0
# The office published its own terms when it was deployed. Rest a conclusion on them.
terms=$("$gnokey" query vm/qrender -data "$ns/office/v0:" -remote "$REMOTE" | sed -n 's#.*kini/v0:a/\([0-9]*\)).*#\1#p')
call kini AddConclusion "$id" "The office keeps buying its coffee here" "$terms.1"

id=$(publish "Are the Gno.land docs still right about names?" \
"The page on [users and teams](https://docs.gno.land/resources/users-and-teams) said on 16 December 2026 that username-based namespaces are \"not currently supported\". The first claim below is that sentence, checked against the chain.

Names do work today. Register one such as nym-alice123 in [r/sys/namereg](/r/sys/namereg/v0), then deploy under it. Kini itself lives under a registered name.")
call kini AddClaim "$id" "Docs: username-based namespaces are not supported (0 registered names)" "$ns/sources/v0:registered-names" is 0 $fresh
call kini AddClaim "$id" "Anyone can register a name such as nym-alice123" "$ns/sources/v0:names-open" is yes $fresh
call kini AddConclusion "$id" "You do not have to deploy under a raw g1 address" "!$id.1, $id.2"

id=$(publish "How busy is this chain?" \
"Three numbers, read on chain by the [sources realm](/r/nym-kiniapp001/sources/v0). Anyone can refresh them, and no server is involved.

A report older than 150,000 blocks, several days, is marked stale instead of being trusted.")
call kini AddClaim "$id" "At least 15 validators secure the chain" "$ns/sources/v0:validators" at-least 15 $fresh
call kini AddClaim "$id" "More than 100 names are registered" "$ns/sources/v0:registered-names" at-least 101 $fresh
call kini AddClaim "$id" "At least one million GNOT is wrapped" "$ns/sources/v0:wrapped-gnot" at-least 1000000 $fresh

[ "$CHAIN" = dev ] && exit 0
id=$(publish "Are the GnoSwap docs still right about fees?" \
"The [fees page](https://docs.gnoswap.io/core-concepts/fees) of GnoSwap names its prices, and governance can change them at any time. These claims compare that page with what the [pool realm](/r/gnoswap/pool) charges now.

They also name the code this article was written for. If GnoSwap replaces it, the last line stops holding, and everything here needs a new look. This is not financial advice.")
call kini AddClaim "$id" "Creating a pool costs 100 GNS" "$ns/pools/v0:creation-fee-gns" is 100 $fresh
call kini AddClaim "$id" "GnoSwap keeps 1% of the swap fees you collect" "$ns/pools/v0:withdrawal-fee-bps" is 100 $fresh
call kini AddClaim "$id" "The pools run the code this article describes, pool/v1" "$ns/pools/v0:pool-code" is gno.land/r/gnoswap/pool/v1 $fresh
call kini AddConclusion "$id" "The fees page is up to date" "$id.1, $id.2, $id.3"
call kini Pick "$id" true
