-- Forever Quest Planner: the mandatory rules of the new solver (specs/004-solver-rewrite: US2): quests left
-- out before the search, dungeon visits, order rules of the placed steps.

local _, ns = ...
local RouteSolver = ns.RouteSolver
local XP = RouteSolver.XP

local Order = {}

Order.WAVE_DEPTH = 20 -- safety: dungeon visits following one another

-- The quests of the facts in the list's order (their first step's).
function Order.ListOrder(facts)
  local ids, seen = {}, {}
  for _, st in ipairs(facts.steps) do
    local id = st.quest
    if id and facts.quests[id] and not seen[id] then
      seen[id] = true
      ids[#ids + 1] = id
    end
  end
  return ids
end

-- Whether the list l holds v.
function Order.Holds(l, v)
  for _, x in ipairs(l or {}) do
    if x == v then return true end
  end
  return false
end

-- The prerequisite of q left out (left: { [id] = true }) that leaves it out: one of `all`, or the first of
-- `any` when every one is; nil when none.
function Order.MissingPrereq(q, left)
  local prereq = q.prereq or {}
  for _, p in ipairs(prereq.all or {}) do
    if left[p] then return p end
  end
  local any = prereq.any or {}
  if #any == 0 then return nil end
  for _, p in ipairs(any) do
    if not left[p] then return nil end
  end
  return any[1]
end

-- Leaves the quest id out (S: { left, leftOut }) with the code and its args.
function Order.Out(S, id, code, args)
  S.left[id] = true
  S.leftOut[#S.leftOut + 1] = { id = id, code = code, args = args }
end

-- The quests kept and the ones left out before the search: { id, code, args } each (contracts/route-solver.md).
-- The quests forced ({ [id] = true }: their steps found no place in the search, FR-010) first (order); then
-- exclusive quests: the first in the list kept (excluded, FR-009); then, until nothing changes, a required
-- level not reached even with every other quest first (level, FR-006), a prerequisite left out (needs, FR-007).
function Order.LeftOut(facts, forced)
  local ids, kept = Order.ListOrder(facts), {}
  local S = { left = {}, leftOut = {} }
  local left = S.left
  for _, id in ipairs(ids) do
    if forced and forced[id] then Order.Out(S, id, "order") end
  end
  for i, id in ipairs(ids) do
    local q = facts.quests[id]
    for j = 1, i - 1 do
      local o = ids[j]
      if not left[o] and not left[id]
        and (Order.Holds(q.exclusive, o) or Order.Holds(facts.quests[o].exclusive, id)) then
        Order.Out(S, id, "excluded", { o })
      end
    end
  end
  local changed = true
  while changed do
    changed = false
    local reach = XP.Reach(facts, left)
    for _, id in ipairs(ids) do
      local q = facts.quests[id]
      if not left[id] and not q.inLog and (q.reqLevel or 0) > reach[id] then
        Order.Out(S, id, "level", { q.reqLevel, reach[id] })
        changed = true
      end
    end
    for _, id in ipairs(ids) do
      local p = not left[id] and Order.MissingPrereq(facts.quests[id], left)
      if p then
        Order.Out(S, id, "needs", { p })
        changed = true
      end
    end
  end
  for _, id in ipairs(ids) do
    if not left[id] then kept[#kept + 1] = id end
  end
  return kept, S.leftOut
end

-- Place of a step in its quest's order: a profession raised before the pick-up -1, a pick-up 0, an objective
-- or a profession 1, the turn-in 2.
function Order.Phase(st)
  if st.kind == "take" then return 0 end
  if st.kind == "turnin" then return 2 end
  if st.kind == "skill" and st.atPickUp then return -1 end
  return 1
end

-- A quest's steps (qsteps) inside the dungeon d: the visit each one needs after the quest's first one there
-- ({ [step] = offset }: one more each time a step of the quest outside comes between, FR-010), the last
-- offset, and whether a step outside comes before its first step inside.
function Order.Offsets(qsteps, d)
  local inside, outside, offsets = {}, {}, {}
  for _, st in ipairs(qsteps) do
    local list = st.instance == d and inside or outside
    list[Order.Phase(st)] = true
  end
  local at, offset, first, last = {}, 0, nil, nil
  for p = -1, 2 do
    if inside[p] then
      if last then
        for r = last + 1, p - 1 do
          if outside[r] then offset = offset + 1 break end
        end
      end
      first, last, at[p] = first or p, p, offset
    end
  end
  local enters = false
  for r = -1, (first or -2) - 1 do
    if outside[r] then enters = true end
  end
  for _, st in ipairs(qsteps) do
    if st.instance == d then offsets[st] = at[Order.Phase(st)] end
  end
  return offsets, offset, enters
end

-- The first visit of dungeon d the quest id needs (V: { byQuest, quests, wave }): after the last visit of
-- each prerequisite going inside, one later when that prerequisite is turned in outside or the quest starts
-- outside.
function Order.Wave(V, id, d, depth)
  local key = tostring(id) .. "#" .. tostring(d)
  if V.wave[key] then return V.wave[key] end
  V.wave[key] = 0
  local q, w = V.quests[id] or {}, 0
  local _, _, enters = Order.Offsets(V.byQuest[id] or {}, d)
  if depth < Order.WAVE_DEPTH then
    local prereq = q.prereq or {}
    for _, list in ipairs({ prereq.all or {}, prereq.any or {} }) do
      for _, a in ipairs(list) do
        local asteps = V.byQuest[a] or {}
        local offsets, last = Order.Offsets(asteps, d)
        if next(offsets) then
          local turnin = asteps[#asteps]
          local wa = Order.Wave(V, a, d, depth + 1) + last
          if enters or not (turnin and turnin.kind == "turnin" and turnin.instance == d) then wa = wa + 1 end
          if wa > w then w = wa end
        end
      end
    end
  end
  V.wave[key] = w
  return w
end

-- The steps the search places: each step outside a dungeon, and one visit per dungeon and wave holding the
-- steps inside it ({ kind = "dungeon", instance, wave, points, members }), in the order met. Each placed step
-- gets its index `ci`; each given step the index `at` of the step placing it.
function Order.Visits(steps, quests)
  local V = { byQuest = {}, quests = quests, wave = {} }
  for _, st in ipairs(steps) do
    if st.quest then
      local l = V.byQuest[st.quest] or {}
      l[#l + 1] = st
      V.byQuest[st.quest] = l
    end
  end
  local placed, visits = {}, {}
  for _, st in ipairs(steps) do
    local d = st.instance
    if d then
      local offsets = Order.Offsets(V.byQuest[st.quest] or { st }, d)
      local w = Order.Wave(V, st.quest, d, 0) + (offsets[st] or 0)
      local key = tostring(d) .. "#" .. w
      local visit = visits[key]
      if not visit then
        visit = { kind = "dungeon", instance = d, wave = w, key = "dungeon:" .. key, points = st.points,
          members = {} }
        placed[#placed + 1] = visit
        visit.ci = #placed
        visits[key] = visit
      end
      visit.members[#visit.members + 1] = st
      st.at = visit.ci
    else
      placed[#placed + 1] = st
      st.ci, st.at = #placed, #placed
    end
  end
  return placed
end

-- Whether the placed step b comes after a already, by the rules so far.
function Order.After(pred, b, a, seen)
  if a == b then return true end
  seen[b] = true
  for _, x in ipairs(pred[b] or {}) do
    if not seen[x] and Order.After(pred, x, a, seen) then return true end
  end
  return false
end

-- Adds the rule a before b (placed steps) to R, unless it closes a cycle: then dropped, an order warning on
-- the quest id.
function Order.Before(R, a, b, id)
  if a == b then return end
  if Order.After(R.pred, a, b, {}) then
    if id and not R.warned[id] then
      R.warned[id] = true
      R.warnings[#R.warnings + 1] = { id = id, code = "order" }
    end
    return
  end
  R.pred[b] = R.pred[b] or {}
  if not Order.Holds(R.pred[b], a) then table.insert(R.pred[b], a) end
end

-- The order rules of the prepared problem P (P.steps: the facts' steps with `at`, Order.Visits; P.quests;
-- P.factRules: the facts' rules), kept in P.rules: pred[ci] (every one before), anyOf[ci] (groups: one of each
-- before), glue[ci] (pick-ups the step comes right after, the last of them), warnings ({ id, code = "order" }:
-- a rule closing a cycle dropped, spec 003 FR-039). No order among a quest's objectives (FR-015).
function Order.Rules(P)
  if P.rules then return P.rules end
  local R = { pred = {}, anyOf = {}, glue = {}, warnings = {}, warned = {} }
  local byQuest, ids = {}, {}
  for _, st in ipairs(P.steps) do
    if st.quest then
      local l = byQuest[st.quest]
      if not l then
        l = { takes = {}, others = {} }
        byQuest[st.quest], ids[#ids + 1] = l, st.quest
      end
      if st.kind == "take" then l.takes[#l.takes + 1] = st
      elseif st.kind == "turnin" then l.turnin = st
      else l.others[#l.others + 1] = st end
    end
  end
  for _, id in ipairs(ids) do
    local l = byQuest[id]
    for _, s in ipairs(l.others) do
      if s.kind == "skill" and s.atPickUp then
        for _, t in ipairs(l.takes) do Order.Before(R, s.at, t.at, id) end
      else
        for _, t in ipairs(l.takes) do Order.Before(R, t.at, s.at, id) end
      end
      if l.turnin then Order.Before(R, s.at, l.turnin.at, id) end
    end
    if l.turnin then
      for _, t in ipairs(l.takes) do Order.Before(R, t.at, l.turnin.at, id) end
    end
    for _, s in ipairs(l.others) do
      local o = s.objective
      if o and o.needsSource then
        for _, src in ipairs(l.others) do
          if src.objective and src.objective.sourceItem then Order.Before(R, src.at, s.at, id) end
        end
      end
    end
  end
  for _, id in ipairs(ids) do
    local l, prereq = byQuest[id], (P.quests[id] or {}).prereq or {}
    for _, t in ipairs(l.takes) do
      for _, a in ipairs(prereq.all or {}) do
        local f = byQuest[a] and byQuest[a].turnin
        if f then Order.Before(R, f.at, t.at, id) end
      end
      local group = {}
      for _, a in ipairs(prereq.any or {}) do
        local f = byQuest[a] and byQuest[a].turnin
        if f and f.at ~= t.at then group[#group + 1] = f.at end
      end
      if #group > 0 then
        R.anyOf[t.at] = R.anyOf[t.at] or {}
        table.insert(R.anyOf[t.at], group)
      end
    end
  end
  for _, r in ipairs(P.factRules or {}) do
    local a, b = P.steps[r[1]], P.steps[r[2]]
    Order.Before(R, a.at, b.at, b.quest)
  end
  -- An escort (objective, or timed on the turn-in) glued to its pick-ups, none inside a dungeon (spec 003
  -- FR-037, FR-021): what must come before it, other than those pick-ups, comes before them too.
  for _, id in ipairs(ids) do
    local l = byQuest[id]
    local glued = { l.turnin }
    for _, s in ipairs(l.others) do glued[#glued + 1] = s end
    for _, s in ipairs(glued) do
      local g = s.glue and s.at == s.ci and #l.takes > 0 and {}
      for _, t in ipairs(g and l.takes or {}) do
        if g and t.at == t.ci then g[#g + 1] = t.at else g = nil end
      end
      if g then
        R.glue[s.at] = g
        for _, a in ipairs(R.pred[s.at] or {}) do
          for _, t in ipairs(Order.Holds(g, a) and {} or g) do Order.Before(R, a, t, id) end
        end
      end
    end
  end
  P.rules = R
  return R
end

-- Where the placed step s may go in a route whose placed steps are at pos[ci], of n steps: after r[lo..hi],
-- after the steps it needs, one of each group, right after the last pick-up it is glued to. nil: not yet.
function Order.Range(rules, s, pos, n)
  local lo, hi = 1, n
  for _, pc in ipairs(rules.pred[s.ci] or {}) do
    local j = pos[pc]
    if not j then return nil end
    if j > lo then lo = j end
  end
  for _, group in ipairs(rules.anyOf[s.ci] or {}) do
    local first
    for _, pc in ipairs(group) do
      local j = pos[pc]
      if j and (not first or j < first) then first = j end
    end
    if not first then return nil end
    if first > lo then lo = first end
  end
  local glue = rules.glue[s.ci]
  if glue then
    local last = 0
    for _, pc in ipairs(glue) do
      local j = pos[pc]
      if not j then return nil end
      if j > last then last = j end
    end
    lo, hi = last, last
  end
  return lo, hi
end

-- Whether the route (its placed steps, route[1] the start) meets every rule of P: each step after the
-- steps it needs and one of each group, right after its last glued pick-up.
function Order.Valid(P, route)
  local rules, pos = Order.Rules(P), {}
  for i, st in ipairs(route) do
    if st.ci then pos[st.ci] = i end
  end
  for i, st in ipairs(route) do
    if st.ci then
      local lo, hi = Order.Range(rules, st, pos, #route)
      if not lo or lo >= i or (rules.glue[st.ci] and hi ~= i - 1) then return false end
    end
  end
  return true
end

RouteSolver.Order = Order
