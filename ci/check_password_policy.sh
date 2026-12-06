#!/usr/bin/env bash
# Calls POST /api/admin/check-password with weak and strong examples taken from
# the project's password policy (minimum 16 characters, symbol not required).
# Fails if a weak password is accepted or a strong one is rejected.
set -euo pipefail

usage() {
  echo "usage: $0 [base-url]   (default: http://127.0.0.1:8000)" >&2
}

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  usage
  exit 0
fi
if [ "$#" -gt 1 ]; then
  usage
  exit 2
fi

BASE_URL="${1:-http://127.0.0.1:8000}"
failures=0

# check <expected ok: true|false> <password> <label>
check() {
  local expected="$1" password="$2" label="$3" body ok
  body=$(python3 -c 'import json, sys; print(json.dumps({"password": sys.argv[1]}))' "$password")
  ok=$(curl -fsS -X POST "$BASE_URL/api/admin/check-password" \
    -H 'content-type: application/json' -d "$body" |
    python3 -c 'import json, sys; print(str(json.load(sys.stdin)["ok"]).lower())')
  if [ "$ok" = "$expected" ]; then
    echo "PASS  $label (ok=$ok)"
  else
    echo "FAIL  $label: expected ok=$expected, got ok=$ok"
    failures=$((failures + 1))
  fi
}

# weak: must be rejected
check false "password" "common password"
check false "Short1" "too short"
check false "Abcdefgh1234567" "15 characters, one short of the minimum"
check false "abcdefghijklmnop1" "16+ characters but no uppercase letter"

# strong: must be accepted
check true "Abcdefgh12345678" "exactly 16 characters, no symbol"
check true "Str0ng-Passw0rd-2026!" "long, with symbols"

if [ "$failures" -ne 0 ]; then
  echo "$failures check(s) failed" >&2
  exit 1
fi
echo "password policy checks passed"
