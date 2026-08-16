#!/usr/bin/env bash
# Read-only smoke tests for Server Health Check.
set -u
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SCRIPT="$ROOT/server-health-check.sh"
TMPDIR_TEST=$(mktemp -d)
trap 'rm -rf "$TMPDIR_TEST"' EXIT
FAIL=0

assert_contains() { grep -Fq "$2" "$1" || { echo "FAIL: expected '$2'" >&2; FAIL=1; }; }

bash "$SCRIPT" --help > "$TMPDIR_TEST/help" || FAIL=1
assert_contains "$TMPDIR_TEST/help" "Usage:"
bash "$SCRIPT" --privacy --output "$TMPDIR_TEST/report.txt" > "$TMPDIR_TEST/stdout"; RC=$?
[ "$RC" -le 2 ] || { echo "FAIL: unexpected exit code $RC" >&2; FAIL=1; }
[ -s "$TMPDIR_TEST/report.txt" ] || { echo "FAIL: report was not generated" >&2; FAIL=1; }
for heading in "SYSTEM" "CPU" "MEMORY" "DISK" "INODES" "APACHE" "NGINX" "PHP" "DATABASE" "SYSTEMD" "LISTENING PORTS" "DOCKER (OPTIONAL)" "SERVER HEALTH SUMMARY"; do assert_contains "$TMPDIR_TEST/report.txt" "$heading"; done
assert_contains "$TMPDIR_TEST/report.txt" "Hostname: [REDACTED]"
assert_contains "$TMPDIR_TEST/report.txt" "Architecture:"
assert_contains "$TMPDIR_TEST/report.txt" "Report saved:"

if [ "$FAIL" -eq 0 ]; then echo "All read-only tests passed."; exit 0; fi
exit 1
