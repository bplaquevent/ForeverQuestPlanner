-- Forever Quest Planner: time on the spot and XP of a step for the new solver (specs/004-solver-rewrite:
-- US4). P is the problem prepared from the facts: W (World.Build), k (the settings), speed, quests,
-- player.

local _, ns = ...
local RouteSolver = ns.RouteSolver
local Walk, Network, Spots, XP = RouteSolver.Walk, RouteSolver.Network, RouteSolver.Spots, RouteSolver.XP

local Objectives = {}

Objectives.USE_TIME = 20    -- seconds to use an object
Objectives.ACTION_TIME = 10 -- seconds to talk, reach a place, buy

-- The monsters an objective's figures come from, with their weights (spec 004 FR-016): the ones with a
-- known drop rate and a spawn, weighted by their spawns; without any rate, every one with a spawn; without
-- any spawn, every one, alike. { { m, w } }.
function Objectives.Set(objective)
  local rated, spawned, all = {}, {}, {}
  for _, m in ipairs(objective.monsters or {}) do
    all[#all + 1] = { m = m, w = 1 }
    if (m.n or 0) > 0 then
      spawned[#spawned + 1] = { m = m, w = m.n }
      if m.rate then rated[#rated + 1] = { m = m, w = m.n } end
    end
  end
  return (#rated > 0 and rated) or (#spawned > 0 and spawned) or all
end

-- Level (rounded mean, among the monsters of known level), elite share and drop rate (means) of an
-- objective's monsters (Objectives.Set); an elite is of rank k.ELITE_RANKS, whatever its level (FR-019).
function Objectives.Monsters(objective, k)
  local lw, lsum, w, elite, rw, rsum = 0, 0, 0, 0, 0, 0
  for _, e in ipairs(Objectives.Set(objective)) do
    local m = e.m
    w = w + e.w
    if k.ELITE_RANKS[m.rank] then elite = elite + e.w end
    if m.level then lw, lsum = lw + e.w, lsum + m.level * e.w end
    if m.rate then rw, rsum = rw + e.w, rsum + m.rate * e.w end
  end
  return { level = lw > 0 and math.floor(lsum / lw + 0.5) or nil, elite = w > 0 and elite / w or 0,
    rate = rw > 0 and rsum / rw or nil }
end

-- Time of one unit of an objective, and the monsters killed for it (spec 003 FR-028): a monster
-- (1 − share) × MOB_TIME + share × ELITE_MOB_TIME; a loot 100 / max(rate, 1) monsters, KILLS_NO_RATE with
-- no rate; an object USE_TIME; anything else ACTION_TIME.
function Objectives.PerUnit(objective, k)
  local kind = objective.kind
  if kind ~= "kill" and kind ~= "loot" then
    return kind == "use" and Objectives.USE_TIME or Objectives.ACTION_TIME, 0
  end
  local f = Objectives.Monsters(objective, k)
  local mob = (1 - f.elite) * k.MOB_TIME + f.elite * k.ELITE_MOB_TIME
  local kills = 1
  if kind == "loot" then kills = (f.rate and f.rate > 0) and 100 / math.max(f.rate, 1) or k.KILLS_NO_RATE end
  return mob * kills, kills
end

-- An escort from a to b: max(0, d / ESCORT_SPEED − d / speed) + ESCORT_MARGIN, d the walk's length (spec 004
-- FR-013), 0 on another continent.
function Objectives.Escort(W, a, b, speed)
  local d = Walk.Length(W, a, b) or 0
  return math.max(0, d / W.k.ESCORT_SPEED - d / speed) + W.k.ESCORT_MARGIN
end

-- Time on the spot of a step at the candidate place c ({ p, spot }), arriving from the point `from`
-- (spec 003 FR-027 to FR-030): pick-up, turn-in, flight master OVERHEAD / 2; bind BIND_WORK; dungeon visit
-- DUNGEON_TIME minutes; service SERVICE_TIME; profession max(1, missing points) × SKILL_TIME; objective
-- count × time per unit, × the spot's factor at a spot. An escort, objective or turn-in, adds its walk
-- with the NPC from `from` (FR-013, FR-021).
function Objectives.OnSpot(P, step, c, from)
  local k, kind = P.k, step.kind
  local t = k.OVERHEAD / 2
  if kind == "obj" then
    local o = step.objective
    local per, kills = Objectives.PerUnit(o, k)
    t = o.count * per
    if c.spot and kills > 0 then t = t * Spots.Factor(c.spot, o.count * kills) end
    if step.escort then t = 0 end
  elseif kind == "skill" then
    t = math.max(1, step.need - step.have) * k.SKILL_TIME
  elseif kind == "bind" then
    t = k.BIND_WORK
  elseif kind == "dungeon" then
    t = k.DUNGEON_TIME * 60
  elseif kind == "service" then
    t = k.SERVICE_TIME
  end
  if step.escort and from then t = t + Objectives.Escort(P.W, from, c.p, P.speed) end
  return t
end

-- The place of a step costing the least travel from `from` (Network.Travel at `level`) plus time on the
-- spot, the first on a tie (spec 004 FR-014): the candidate, its travel and its time on the spot.
function Objectives.Choose(P, net, level, from, step)
  local best, bt, bo, bc = nil, 0, 0, math.huge
  for _, c in ipairs(Spots.Candidates(step)) do
    local travel = from and Network.Travel(P.W, net, level, from, c.p) or 0
    local onSpot = Objectives.OnSpot(P, step, c, from)
    if travel + onSpot < bc then best, bt, bo, bc = c, travel, onSpot, travel + onSpot end
  end
  return best, bt, bo
end

-- Raw XP of a step at `level` (rested bonus apart, XP.Step): an objective's kills × its monsters' XP
-- weighted as their figures (FR-016), a turn-in's quest XP (XP.TurnIn); nothing else.
function Objectives.XP(P, step, level)
  local pl = P.player
  if step.kind == "turnin" then
    return XP.TurnIn(P.quests[step.quest] or {}, level, pl.level, pl.maxLevel)
  end
  local o = step.kind == "obj" and step.objective
  if not (o and (o.kind == "kill" or o.kind == "loot")) or (pl.maxLevel and level >= pl.maxLevel) then return 0 end
  local _, kills = Objectives.PerUnit(o, P.k)
  local w, sum = 0, 0
  for _, e in ipairs(Objectives.Set(o)) do
    w = w + e.w
    sum = sum + e.w * XP.Mob(level, e.m.level, P.k.ELITE_RANKS[e.m.rank])
  end
  return w > 0 and math.floor(o.count * kills * sum / w) or 0
end

RouteSolver.Objectives = Objectives
