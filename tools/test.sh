#!/bin/sh
# Every check and test of the addon, in the test image (tools/docker/Dockerfile): static checks
# (tools/check.sh), then the tests and the coverage of the new solver (tests/run.sh).
# usage: tools/test.sh [command…]   (a command run in the image instead, e.g. lua5.1 tests/test_ui.lua)
# The container follows the OWASP Docker Security Cheat Sheet: unprivileged user (rule 2, set by the
# image), no capability (3), no new privilege (4), default seccomp profile (6), limited resources (7),
# read-only file system and sources (8); no network either.
cd "$(dirname "$0")/.." || exit 1
image=forever-quest-planner-test
docker build -q -t "$image" tools/docker >/dev/null || exit 1
[ $# -gt 0 ] || set -- sh -c 'tools/check.sh && tests/run.sh'
# In a Git worktree the Git folder is outside the sources: mounted too, read-only, at its own path.
common=$(git rev-parse --path-format=absolute --git-common-dir) || exit 1
set -- -w /work "$image" "$@"
case "$common" in
  "$PWD"/*) ;;
  *) set -- -v "$common:$common:ro" "$@" ;;
esac
exec docker run --rm --network none --read-only --tmpfs /tmp --cap-drop all \
  --security-opt no-new-privileges --memory 1g --cpus 2 --ulimit nofile=1024 --ulimit nproc=512 \
  -v "$PWD:/work:ro" "$@"
