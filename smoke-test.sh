#!/usr/bin/env bash
# Smoke test for ocs against a throwaway session. Needs a running opencode service.
set -u
OCS="$(cd "$(dirname "$0")" && pwd)/ocs"
DIR="${TMPDIR:-/tmp}"
fail=0
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1 (expected '$3', got '$2')"; fail=1; fi; }

T=$(opencode api post /api/session --data "{\"location\":{\"directory\":\"$DIR\"},\"title\":\"ocs-smoke\"}" |
  node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>console.log(JSON.parse(s).data.id))')
trap 'opencode api delete "/api/session/$T" >/dev/null 2>&1' EXIT

check "send --wait" "$("$OCS" send "$T" "Reply exactly: R1. No tools." --wait --no-from | tail -n 1)" "R1."
check "notify --queue --wait" "$("$OCS" notify "$T" "Reply exactly: R2. No tools." --queue --wait --no-from | tail -n 1)" "R2."
check "read shows reply" "$("$OCS" read "$T" --limit 20 | grep -c '^R2\.$')" "1"
check "wait" "$("$OCS" wait "$T")" "idle"

# A staged revert stops the session from running; --wait must not return an old reply.
FIRST=$("$OCS" read "$T" --limit 50 | awk '/^--- user /{print $3; exit}')
opencode api post "/api/session/$T/revert/stage" --data "{\"messageID\":\"$FIRST\",\"files\":false}" >/dev/null
"$OCS" notify "$T" "Reply exactly: NEW" --wait --no-from >/dev/null 2>&1
check "staged revert --wait exits 3" "$?" "3"

"$OCS" send "$T" --no-resume --no-from -- "--literal" >/dev/null
check "-- literal text in inbox" "$("$OCS" inbox "$T" | grep -c -- '--literal')" "1"
printf '  a "b"\n\n' | "$OCS" send "$T" - --no-resume --no-from >/dev/null
check "stdin whitespace kept" "$("$OCS" inbox "$T" | grep -c '"  a \\"b\\"\\n\\n"')" "1"

HDR=$(OPENCODE_SESSION_ID=ses_fake123 "$OCS" send "$T" "header probe" --no-resume)
check "header text added" "$(echo "$HDR" | grep -c 'not the user.*ses_fake123.*header probe')" "1"
check "metadata stored" "$(echo "$HDR" | grep -c '"metadata":{"via":"ocs","from":"ses_fake123"}')" "1"
NOHDR=$(OPENCODE_SESSION_ID=ses_fake123 "$OCS" send "$T" "bare probe" --no-resume --no-from)
check "--no-from drops header, keeps metadata" "$(echo "$NOHDR" | grep -c '"text":"bare probe","metadata":{"via":"ocs","from":"ses_fake123"}')" "1"

"$OCS" ls --limti 1 >/dev/null 2>&1; check "unknown option exits 2" "$?" "2"
"$OCS" ls --limit 0 >/dev/null 2>&1; check "bad limit exits 2" "$?" "2"
"$OCS" send "$T" hi --description >/dev/null 2>&1; check "missing value exits 2" "$?" "2"
"$OCS" bogus >/dev/null 2>&1; check "unknown command exits 2" "$?" "2"

exit $fail
