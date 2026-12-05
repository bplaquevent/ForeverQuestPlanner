# Contract: requirements and their checks

- Every `**FR-0xx**` of [spec.md](../spec.md) has at least one `describe("FR-0xx …")` in
  `tests/computation/*_spec.lua`. `tests/computation/coverage_spec.lua` enforces it.
- A describe pins the numbers the specification gives, for example:
  - 135 s, 202.5 s and 130 s for travel;
  - a gain of 270 s for the hearthstone;
  - 225 s and 281.25 s on the spot;
  - 95, 114 and 54 XP for monsters;
  - 80 % for a quest 6 levels below.
- A check of a behaviour under an open question or a known defect carries its label (`[OQ-0xx]`,
  `[KD-00x]`).
- Changing a pinned value is a decision: the specification, its open question or known defect, and the
  check change together.
