# Quickstart: Roadbook computation checks

Prerequisite: Docker running.

1. `tools/test.sh`: ends with `OK`; busted runs the `tests/computation` specs, none failing.
2. In the test image, `lua5.1 /usr/bin/busted tests/computation` runs the new checks only.
3. Remove one `describe("FR-0…")` locally: `coverage_spec.lua` fails and names that requirement. Revert.
4. `tools/bench_compare.sh`: `0 differences with main` (SC-003).
5. Change a constant locally (for example `K.PATH_FACTOR` in `Geo.lua`): the FR-020 check fails. Revert.

The rules the checks follow are in [contracts/requirement-checks.md](contracts/requirement-checks.md).
