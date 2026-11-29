#!/bin/sh
# Tests of the addon with the game faked (tests/harness.lua), no game needed. Each tests/test_*.lua
# runs alone. The specs (tests/**/*_spec.lua, busted: the new solver and the tools) follow, with the
# coverage of the new solver. The former solver has its own test bench: tools/bench.lua (see
# tools/bench_compare.sh). Runs in the test image: tools/test.sh.
cd "$(dirname "$0")/.." || exit 1
if [ ! -f /usr/bin/busted ]; then
  echo "busted is missing: run tools/test.sh (the test image)"
  exit 1
fi
status=0
for t in tests/test_*.lua; do
  out=$(lua5.1 "$t" 2>&1) || status=1
  printf '%s: %s\n' "$t" "$(printf '%s\n' "$out" | tail -n 1)"
  printf '%s\n' "$out" | grep -v ' checks, ' | grep -E 'FAIL|lua5\.1:|stack traceback' | sed 's/^/  /'
done
# (busted is run by lua5.1 itself: its launcher would take whatever "lua" is)
lua5.1 /usr/bin/busted || status=1
lua5.1 /usr/local/bin/luacov && lua5.1 tools/check_solver.lua coverage /tmp/luacov.report.out || status=1
[ $status = 0 ] && echo "OK"
exit $status
