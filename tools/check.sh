#!/bin/sh
# Static check of the addon files (no game needed):
# - every file listed in the .toc compiles with Lua 5.1 (its limits too: locals, upvalues);
# - luacheck (.luacheckrc) on every Lua file: unknown globals (usually a name from another file that
#   was not imported from ns, or a typo; a real new WoW API: add it to .luacheckrc), unused variables
#   and values, empty branches…
cd "$(dirname "$0")/.." || exit 1
status=0
for f in $(grep -v '^#' ForeverQuestPlanner.toc | grep '\.lua' | tr '\\' '/' | tr -d '\r'); do
  luac5.1 -p "$f" || status=1
done
luacheck --quiet --codes . || status=1
# - every ns.X imported at the top of a file is exported by a file loaded before it,
#   and no file is listed twice in the .toc.
lua5.1 tools/check_imports.lua || status=1
# - the conventions of the new solver (tools/check_solver.lua): a test per function, a test per
#   validated rule, every calculation replaceable by a test.
lua5.1 tools/check_solver.lua static $(find docs/solver tests/solver -type f 2>/dev/null | sort) || status=1
# - the constitution and CLAUDE.md refer only to files tracked by Git (tools/check_constitution.lua).
lua5.1 tools/check_constitution.lua || status=1
[ $status = 0 ] && echo "OK"
exit $status
