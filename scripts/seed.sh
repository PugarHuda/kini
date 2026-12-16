#!/usr/bin/env bash
# Publishes the first articles. Run once, after the realms are live.
#   KEY=<key name> CHAIN=<chain id> REMOTE=<rpc url> scripts/seed.sh
# Extra gnokey flags, such as -home, can go in GNOKEY_FLAGS.
# It writes down every call that went through in $STATE. If it stops half way, run
# it again with the same STATE: it goes on where it stopped and publishes nothing
# twice. A node that answers with a timeout may have passed the call on, so the
# number of transactions of the account decides whether it did.
set -euo pipefail
: "${KEY:?}" "${CHAIN:?}" "${REMOTE:?}"
gnokey=${GNOKEY:-gnokey}
ns=gno.land/r/nym-kiniapp001
payee=${PAYEE:-g15qvlxrwtsh86nwj5rwzdyyqlaxnkcewnujlzlx} # of the demo grant: the Kini wallet itself
# shellcheck disable=SC2086
sender=$("$gnokey" list ${GNOKEY_FLAGS:-} | sed -n "s/^[0-9]*\\. $KEY (.*addr: \\(g1[a-z0-9]*\\).*/\\1/p")
[ -n "$sender" ] || { echo "there is no key named $KEY"; exit 1; }
state=${STATE:-seed-$CHAIN.state}
touch "$state"
echo 0 > "$state.at" # calls so far in this run, in a file because $(...) is a subshell

show() { "$gnokey" query vm/qrender -data "$1" -remote "$REMOTE"; }
sent() { # transactions of the account so far
  local n
  for _ in 1 2 3 4 5; do
    n=$("$gnokey" query "auth/accounts/$sender" -remote "$REMOTE" 2> /dev/null | sed -n 's/.*"sequence": "\([0-9]*\)".*/\1/p') || true
    [ -n "$n" ] && { echo "$n"; return; }
    sleep 5
  done
  echo "the node does not answer" >&2
  return 1
}

# mine finds the article of this account with a title, if there is exactly one that
# the state does not have yet.
mine() { # title state
  local id new=()
  for id in $(show "$ns/kini/v0:json" | sed 's/{"id":/\n/g' | grep -F ",\"title\":\"$1\",\"author\":\"$sender\"" | sed 's/^\([0-9]*\).*/\1/'); do
    grep -q " $id$" "$2" || new+=("$id")
  done
  [ "${#new[@]}" = 1 ] && echo "${new[0]}"
  return 0
}

gas=30 # thousands of ugnot per call: the whole fee is charged, used or not
call() { # realm function [args...]; prints what the function returned
  local realm=$1 func=$2 args=() a at before out try
  shift 2
  at=$(($(cat "$state.at") + 1))
  echo "$at" > "$state.at"
  if grep -q "^$at " "$state"; then # done in an earlier run
    sed -n "s/^$at //p" "$state"
    return
  fi
  for a in "$@"; do args+=(-args "$a"); done
  echo "$at: $realm.$func" >&2
  before=$(sent)
  for try in 1 2 3; do
    # shellcheck disable=SC2086
    if out=$("$gnokey" maketx call -pkgpath "$ns/$realm/v0" -func "$func" "${args[@]}" \
      -gas-fee "${gas}000ugnot" -gas-wanted "$((gas * 8 / 10))000000" -max-deposit 3000000ugnot ${SEND:+-send "$SEND"} \
      -chainid "$CHAIN" -remote "$REMOTE" ${GNOKEY_FLAGS:-} "$KEY" 2>&1); then
      out=$(sed -n 's/^(\(.*\) int)$/\1/p' <<< "$out")
      echo "$at $out" >> "$state"
      echo "$out"
      return
    fi
    if ! grep -qi "timeout\|timed out\|EOF\|connection" <<< "$out"; then
      echo "$out" >&2
      return 1
    fi
    echo "no answer, looking whether it went through" >&2
    for _ in $(seq 1 12); do
      sleep 5
      if [ "$(sent)" -gt "$before" ]; then
        # what it returned is lost, so find it, and stop rather than guess
        out=""
        [ "$func" = Publish ] && out=$(mine "$1" "$state")
        case "$func/$out" in
          Publish/ | Define/)
            echo "$realm.$func went through, but not which number it got. Look it up, then: echo '$at <number>' >> $state" >&2
            return 1 ;;
        esac
        echo "$at $out" >> "$state"
        echo "$out"
        return
      fi
    done
  done
  echo "gave up on $realm.$func; run this again later with STATE=$state" >&2
  return 1
}
publish() { call kini Publish "$@"; }

fresh=150000 # blocks, several days: these numbers move slowly
slow=400000  # about 18 days: for facts that change rarely and that the lamp does not refresh

call cafe SetPrice 25000
call sandbox Set 7
gas=100
call sources Refresh
call govern Refresh
[ "$CHAIN" = dev ] || call pools Refresh # a local chain has no GnoSwap
gas=30

id=$(publish "What a coffee costs at Cafe Kini" \
"Cafe Kini is a small realm with one product. A coffee costs **{{$ns/cafe/v0:coffee-price}}** right now. That number is read from the shop each time you open this page. The claims below say what the author expected when they wrote it.

Open the [cafe](/r/nym-kiniapp001/cafe/v0), change the price, and come back. Nobody edits this page, but its status will change.")
call kini AddClaim "$id" "A coffee costs 25000" "$ns/cafe/v0:coffee-price" is 25000 0
call kini AddClaim "$id" "You can always get a coffee for 50000 or less" "$ns/cafe/v0:coffee-price" at-most 50000 0
# The office published its own terms when it was deployed. Rest a conclusion on them.
terms=$(show "$ns/office/v0:" | sed -n 's#.*kini/v0:a/\([0-9]*\)).*#\1#p')
call kini AddConclusion "$id" "The office keeps buying its coffee here" "$terms.1"

busy="How busy is this chain?"
about="Right now {{$ns/sources/v0:validators}} validators secure this chain, {{$ns/sources/v0:registered-names}} names are registered, and {{$ns/sources/v0:wrapped-gnot}} GNOT is wrapped so that apps can use it.

The [sources realm](/r/nym-kiniapp001/sources/v0) reads these numbers on chain. Anyone can refresh them, and no server is involved. A report that is too old is marked stale instead of being trusted: after about a week for names and wrapped GNOT, which change every day."
busyid=$(publish "$busy" "$about")
call kini AddClaim "$busyid" "Between 10 and 100 validators secure the chain" "$ns/sources/v0:validators" within 10..100 $slow
call kini AddClaim "$busyid" "More than 100 names are registered" "$ns/sources/v0:registered-names" at-least 101 $fresh
call kini AddClaim "$busyid" "At least 1000 GNOT is wrapped" "$ns/sources/v0:wrapped-gnot" at-least 1000 $fresh

id=$(publish "Can you run a script with gnokey here?" \
"The docs teach [maketx run](https://docs.gno.land/resources/gnokey), which sends a short Gno program instead of a single call. They add that a chain can limit it to a list of addresses, and that you should check the list first. This page checks it for you.

On this chain the list holds **{{$ns/govern/v0:run-allowlist}}** addresses. An empty list would mean that everybody can use it. GovDAO can change the list by vote, so a tutorial that depends on the command can stop working without any edit.

If you are not on the list, call a function of a deployed realm instead, or deploy your own package.")
call kini AddClaim "$id" "Anyone can use maketx run (the list is empty)" "$ns/govern/v0:run-allowlist" is 0 $slow
call kini AddConclusion "$id" "Without a place on the list, you need a deployed package" "!$id.1"

id=$(publish "Does GovDAO vote the way its constitution says?" \
"The [constitution](https://docs.gno.land/constitution) gives a T1 member 3 votes, a T2 member 2 and a T3 member 1. It also sets a target of at least 70 T1 members in 7 years. The code of [GovDAO](/r/gov/dao) has its own numbers. This page compares the two.

In the code, the votes are {{$ns/govern/v0:t1-votes}}, {{$ns/govern/v0:t2-votes}} and {{$ns/govern/v0:t3-votes}}. GovDAO has received {{$ns/govern/v0:proposals}} proposals so far, and a proposal can change these rules. The caps on the total votes of T2 and T3 are not checked here.")
call kini AddClaim "$id" "A T1 member has 3 votes" "$ns/govern/v0:t1-votes" is 3 $slow
call kini AddClaim "$id" "A T2 member has 2 votes before the cap" "$ns/govern/v0:t2-votes" is 2 $slow
call kini AddClaim "$id" "A T3 member has 1 vote before the cap" "$ns/govern/v0:t3-votes" is 1 $slow
call kini AddClaim "$id" "The code aims for at least 70 T1 members" "$ns/govern/v0:t1-target" is 70 $slow
call kini AddClaim "$id" "GovDAO runs the code this article describes, impl/v0" "$ns/govern/v0:code" is gno.land/r/gov/dao/impl/v0 $slow
call kini AddConclusion "$id" "Votes count the way the constitution says" "$id.1, $id.2, $id.3, $id.5"

names=$(publish "Are the Gno.land docs still right about names?" \
"The page on [users and teams](https://docs.gno.land/resources/users-and-teams) said on 16 December 2026 that username-based namespaces are \"not currently supported\". The first claim below is that sentence, checked against the chain.

Names do work today: {{$ns/sources/v0:registered-names}} of them are registered. Register one such as nym-alice123 in [r/sys/namereg](/r/sys/namereg/v0), then deploy under it. Kini itself lives under a registered name. [claim 2]")
call kini AddClaim "$names" "Docs: username-based namespaces are not supported (0 registered names)" "$ns/sources/v0:registered-names" is 0 $fresh
call kini AddClaim "$names" "Anyone can register a name such as nym-alice123" "$ns/sources/v0:names-open" is yes $slow
call kini AddClaim "$names" "Only the holder of a name can deploy under it" "$ns/govern/v0:names-enforced" is yes $slow
call kini AddConclusion "$names" "You do not have to deploy under a raw g1 address" "!$names.1, $names.2"

if [ "$CHAIN" != dev ]; then # a local chain has no GnoSwap
id=$(publish "Are the GnoSwap docs still right about fees?" \
"The [fees page](https://docs.gnoswap.io/core-concepts/fees) of GnoSwap names its prices, and governance can change them at any time. These claims compare that page with what the [pool](/r/gnoswap/pool), [router](/r/gnoswap/router) and [staker](/r/gnoswap/staker) realms charge now.

The main pool holds {{$ns/pools/v0:gnot-in-gns-pool}} GNOT, and one GNOT buys {{$ns/pools/v0:gns-per-gnot}} GNS there. A single large swap can move that price, so do not build on it.

The article also names the code it was written for. If GnoSwap replaces it, that line stops holding, and everything here needs a new look. This is not financial advice.")
call kini AddClaim "$id" "Creating a pool costs 100 GNS" "$ns/pools/v0:creation-fee-gns" is 100 $slow
call kini AddClaim "$id" "GnoSwap keeps 1% of the swap fees you collect" "$ns/pools/v0:withdrawal-fee-bps" is 100 $slow
call kini AddClaim "$id" "A swap through the router costs 0.15% (15 basis points)" "$ns/pools/v0:router-fee-bps" is 15 $slow
call kini AddClaim "$id" "GnoSwap keeps 1% of your staking rewards" "$ns/pools/v0:unstaking-fee-bps" is 100 $slow
call kini AddClaim "$id" "The pools run the code this article describes, pool/v1" "$ns/pools/v0:pool-code" is gno.land/r/gnoswap/pool/v1 $slow
call kini AddConclusion "$id" "The fees page is up to date" "$id.1, $id.2, $id.3, $id.4, $id.5"
call kini Pick "$id" true
fi

id=$(publish "Break this article yourself" \
"This article is about one number, kept in the [sandbox realm](/r/nym-kiniapp001/sandbox/v0). Anyone can change it. Right now it is **{{$ns/sandbox/v0:number}}**, and it has been changed {{$ns/sandbox/v0:uses}} times.

The number is 10 or less, so the sandbox is calm. [claim 1]

Set it to 11 and come back. The first claim breaks, the conclusion that rests on it breaks too, and the paragraph above is struck out. Set it back to 7 and all of it holds again. Nobody edits this page.")
call kini AddClaim "$id" "The number is 10 or less" "$ns/sandbox/v0:number" at-most 10 0
call kini AddConclusion "$id" "The sandbox is calm" "$id.1"
call kini Pick "$id" true

id=$(publish "A grant that pays itself" \
"Grants usually pay when somebody reviews a milestone. This one pays when the chain shows it. The [pledge realm](/r/nym-kiniapp001/pledge/v0) holds the money and sends it to the grantee once the claim below is TRUE. If that does not happen within 30 days, the money goes back.

The milestone is small on purpose: the sandbox has to be used **50** times. It has been used {{$ns/sandbox/v0:uses}} times so far, so every reader who breaks the sandbox article brings it closer. The grantee here is the author's own address, so this is a demonstration, not a real grant.

A real grant could wait for a realm to reach a number of users, or for the conclusion of an article to hold. Nobody has to judge the milestone, and nobody can hold the money back once it is reached.")
call kini AddClaim "$id" "The sandbox has been used at least 50 times" "$ns/sandbox/v0:uses" at-least 50 0
SEND=500000ugnot call pledge Lock "$payee" "$id" 1 720

id=$(publish "Seberapa sibuk chain ini?" \
"Saat ini {{$ns/sources/v0:validators}} validator menjaga chain ini, dan {{$ns/sources/v0:registered-names}} nama sudah terdaftar. Angka ini dibaca langsung dari chain setiap kali halaman ini dibuka.

Klaim di bawah memeriksa tulisan ini terus-menerus. Kalau jumlah validator keluar dari rentang 10 sampai 100, statusnya berubah sendiri, dan paragraf ini dicoret, tanpa ada yang menyunting halaman ini. [claim 1]

[Read this in English](/r/nym-kiniapp001/kini/v0:a/$busyid)")
call kini Edit "$busyid" "$busy" "$about

[Baca dalam bahasa Indonesia](/r/nym-kiniapp001/kini/v0:a/$id)"
call kini AddClaim "$id" "Ada 10 sampai 100 validator" "$ns/sources/v0:validators" within 10..100 $slow
call kini AddClaim "$id" "Lebih dari 100 nama sudah terdaftar" "$ns/sources/v0:registered-names" at-least 101 $fresh

id=$(publish "What does it take to run a validator here?" \
"Registering as a validator operator costs **{{$ns/govern/v0:validator-fee}} ugnot** right now. The fee is a setting that GovDAO can change by vote, so a guide that says it is free can become wrong overnight. [claim 1]

A validator can replace its signing key once every {{$ns/govern/v0:key-rotation-blocks}} blocks. {{$ns/sources/v0:validators}} validators are active. Registering does not make you one: GovDAO votes on the active set.

These numbers come from [r/sys/params](/r/sys/params) and [r/sys/validators](/r/sys/validators/v0).")
call kini AddClaim "$id" "Registering as a validator operator is free" "$ns/govern/v0:validator-fee" is 0 $slow
call kini AddClaim "$id" "A signing key can be replaced once every 600 blocks" "$ns/govern/v0:key-rotation-blocks" is 600 $slow

id=$(publish "Is the Gnome Tavern hackathon still open?" \
"Entries need a link to a realm on mainnet before the deadline below. A deadline is the one kind of claim that needs no data: it holds until its moment, and from then on this page says so by itself. [claim 1]")
call kini AddDeadline "$id" "Mainnet links can still be added to an entry" 2026-12-18T01:00:00Z

[ "$CHAIN" = dev ] && exit 0
share=$(call derive Define "Wrapped GNOT that sits in the main GnoSwap pool, in percent" "$ns/pools/v0:gnot-in-gns-pool" percent-of "$ns/sources/v0:wrapped-gnot" $slow)
call derive Report "$share"
id=$(publish "How much of the wrapped GNOT sits in GnoSwap?" \
"**{{$ns/derive/v0:d-$share}}%** of all wrapped GNOT is in the GNOT and GNS pool of GnoSwap: {{$ns/pools/v0:gnot-in-gns-pool}} of {{$ns/sources/v0:wrapped-gnot}} GNOT.

No realm reports that percentage. The [derive realm](/r/nym-kiniapp001/derive/v0) works it out from two facts that other realms report, and refuses to do so when one of them is old. A claim can rest on it like on any other fact.

This is not financial advice.")
call kini AddClaim "$id" "Most wrapped GNOT sits in this pool" "$ns/derive/v0:d-$share" at-least 50 $slow
