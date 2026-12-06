-- Forever Quest Planner: XP and levels of the new solver (specs/004-solver-rewrite: US5). From facts only:
-- the monsters' and quests' levels, the quests' base XP and the game's figures (data-model.md).

local _, ns = ...
local RouteSolver = ns.RouteSolver

local XP = {}

-- Monster XP (Classic formula: level difference, gray monsters, elites x2; spec 003 FR-031). 0 when the
-- monster's level is unknown (spec 004 FR-019).
function XP.Mob(clevel, mlevel, elite)
  if not mlevel or mlevel <= 0 then return 0 end
  local gray
  if clevel <= 5 then gray = 0
  elseif clevel <= 39 then gray = clevel - math.floor(clevel / 10) - 5
  else gray = clevel - math.floor(clevel / 5) - 1 end
  if mlevel <= gray then return 0 end
  local base = clevel * 5 + 45
  local xp
  if mlevel >= clevel then
    xp = base * (1 + 0.05 * math.min(mlevel - clevel, 4))
  else
    local zd = (clevel <= 7 and 5) or (clevel <= 9 and 6) or (clevel <= 11 and 7) or (clevel <= 15 and 8)
      or (clevel <= 19 and 9) or (clevel <= 29 and 11) or (clevel <= 39 and 12) or (clevel <= 44 and 13)
      or (clevel <= 49 and 14) or (clevel <= 54 and 15) or (clevel <= 59 and 16) or 17
    xp = base * (1 - (clevel - mlevel) / zd)
  end
  if elite then xp = xp * 2 end
  return math.max(0, math.floor(xp))
end

-- Quest XP at level `level`: the base XP × Forever's fraction (100 % up to quest level + 5, 80 % at + 6,
-- 60 % at + 7, 50 % from + 8: spec 004 FR-030), rounded as the game does (spec 003 FR-032); 0 at the
-- maximum level.
function XP.Quest(qLevel, base, level, maxLevel)
  if not qLevel or qLevel <= 0 or not base or base <= 0 then return 0 end
  if maxLevel and level >= maxLevel then return 0 end
  local mult = math.max(5, math.min(10, 2 * (qLevel - level) + 20))
  local xp = base * mult / 10
  if xp <= 100 then xp = 5 * math.floor((xp + 2) / 5)
  elseif xp <= 500 then xp = 10 * math.floor((xp + 5) / 10)
  elseif xp <= 1000 then xp = 25 * math.floor((xp + 12) / 25)
  else xp = 50 * math.floor((xp + 25) / 50) end
  return math.floor(xp)
end

-- XP of quest q (facts' quests[id]) turned in at `level`: the game's figure (xpNow, read at the current
-- level) scaled by the formula's change from `current` to `level`; the formula without it; the game's
-- figure alone when the database gives no XP (spec 003 FR-032).
function XP.TurnIn(q, level, current, maxLevel)
  if maxLevel and level >= maxLevel then return 0 end
  local xp = XP.Quest(q.qLevel, q.baseXP, level, maxLevel)
  local ref = XP.Quest(q.qLevel, q.baseXP, current, maxLevel)
  if ref == 0 then return q.xpNow or 0 end
  if q.xpNow then xp = math.floor(xp * q.xpNow / ref + 0.5) end
  return xp
end

-- XP from `level` to the next one: the game's figure `base` when given (the current level's), else the
-- table's; none: never reached.
function XP.Needed(xpTable, level, base)
  return base or xpTable[level] or math.huge
end

-- State { level, xp, need } after `gain` XP: the levels it pays for, up to the maximum (spec 003 FR-033).
-- Changes and returns state.
function XP.LevelUp(state, gain, xpTable, maxLevel)
  local level, xp, need = state.level, state.xp + gain, XP.Needed(xpTable, state.level, state.need)
  while level < maxLevel and xp >= need do
    xp, level = xp - need, level + 1
    need = XP.Needed(xpTable, level)
  end
  state.level, state.xp, state.need = level, xp, need
  return state
end

-- XP a step gives from its raw XP: a quest's ("turnin") as it is; an objective's or a monster's doubled
-- while the rested bonus lasts, which it uses up (spec 004 FR-023). Changes state.rested; returns the XP
-- and state.
function XP.Step(state, kind, raw)
  if kind == "turnin" or not (state.rested and state.rested > 0) then return raw, state end
  local bonus = math.min(state.rested, raw)
  state.rested = state.rested - bonus
  return raw + bonus, state
end

-- Whether quest q can be done now: in the log or its required level reached, its prerequisites done
-- (all of `all`, one of `any`).
function XP.Ready(q, level, done)
  if not (q.inLog or (q.reqLevel or 0) <= level) then return false end
  local prereq = q.prereq or {}
  for _, p in ipairs(prereq.all or {}) do
    if not done[p] then return false end
  end
  if #(prereq.any or {}) == 0 then return true end
  for _, p in ipairs(prereq.any) do
    if done[p] then return true end
  end
  return false
end

-- The quests that follow quest id, directly or not (its prerequisite, of either kind), id included.
function XP.Followers(quests, id)
  local out, changed = { [id] = true }, true
  while changed do
    changed = false
    for qid, q in pairs(quests) do
      if not out[qid] then
        local prereq = q.prereq or {}
        for _, list in ipairs({ prereq.all or {}, prereq.any or {} }) do
          for _, p in ipairs(list) do
            if out[p] and not out[qid] then out[qid], changed = true, true end
          end
        end
      end
    end
  end
  return out
end

-- The level reached by the quests' XP alone, doing the quests not left out in the order they become ready
-- (the lowest required level first, then the id).
function XP.Climb(facts, ids, left)
  local pl = facts.player
  local state, done = { level = pl.level, xp = pl.xp or 0, need = pl.xpMax }, {}
  local pick = true
  while pick do
    pick = nil
    for _, id in ipairs(ids) do
      local q = facts.quests[id]
      if not (left[id] or done[id]) and XP.Ready(q, state.level, done)
        and (not pick or (q.reqLevel or 0) < (facts.quests[pick].reqLevel or 0)) then
        pick = id
      end
    end
    if pick then
      done[pick] = true
      XP.LevelUp(state, XP.TurnIn(facts.quests[pick], state.level, pl.level, pl.maxLevel), facts.xpTable, pl.maxLevel)
    end
  end
  return state.level
end

-- Per quest of the facts, the highest level reached before it: every other quest that does not follow it
-- done first, as soon as it is ready (spec 004 FR-006). without: { [id] = true } quests left out.
-- Returns { [id] = level }.
function XP.Reach(facts, without)
  without = without or {}
  local ids = {}
  for id in pairs(facts.quests) do
    if not without[id] then ids[#ids + 1] = id end
  end
  table.sort(ids)
  local out = {}
  for _, id in ipairs(ids) do
    local left = XP.Followers(facts.quests, id)
    for w in pairs(without) do left[w] = true end
    out[id] = XP.Climb(facts, ids, left)
  end
  return out
end

RouteSolver.XP = XP
