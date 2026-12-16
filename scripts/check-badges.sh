#!/usr/bin/env bash
# Fails if a claim behind a Kini badge in the given files is no longer true.
#   scripts/check-badges.sh README.md
# Needs only curl. KINI_API points it at another copy of the site.
set -uo pipefail
api=${KINI_API:-https://kini-live.vercel.app/api}
badges=$(grep -ohE 'https://kini-live\.vercel\.app/api/badge\?[A-Za-z0-9=&;]+' -- "$@" | sed 's/&amp;/\&/g; s/.*?//' | sort -u)
[ -n "$badges" ] || { echo "No Kini badge found in: $*"; exit 1; }
bad=0
# The answers quote text that strangers wrote. Keep GitHub from reading a line of
# it as a workflow command.
token=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
[ -z "${GITHUB_ACTIONS:-}" ] || echo "::stop-commands::$token"
while read -r query; do
  out=$(curl -sS --max-time 30 --retry 3 -w '\n%{http_code}' "$api/check?$query") || out=$'no answer\n502'
  code=${out##*$'\n'}
  printf '== %s\n%s\n' "$query" "${out%$'\n'*}" | sed 's/##\[/## [/g'
  case $code in
    200) ;;
    409|404) echo "FAILED: $query"; bad=1 ;;
    *) echo "Skipped: the chain did not answer ($code)" ;; # an outage is not a broken claim
  esac
done <<< "$badges"
[ -z "${GITHUB_ACTIONS:-}" ] || echo "::$token::"
exit $bad
