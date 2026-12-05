-- Teleports and binds of the new solver (specs/004-solver-rewrite: US6; spec 003 FR-042, FR-043).
local M = dofile("tests/solver/support.lua")
local RS = M.solver()
local World, Network, Recall = RS.World, RS.Network, RS.Recall
local pt = M.pt

local walk = 1.35 / 7 -- seconds per yard walked straight

local function hearth(extra)
  local s = { key = "hearth", bind = true, cast = 30, cd = 3600, ready = 0, name = "Hearthstone" }
  for k, v in pairs(extra or {}) do s[k] = v end
  return s
end

-- A prepared problem on an empty world (no flight point), with these teleports and bind point.
local function problem(recall, bind)
  local facts = M.facts({ world = { recall = recall, bind = bind } })
  local W = World.Build(facts.world, facts.settings)
  return { world = facts.world, W = W, k = facts.settings }, Network.Build(W, {}, 7)
end

-- A route from (0, 0) through these x, and its evaluation without teleports, walking, at level 30.
local function walked(net, xs, bind)
  local route, base = { { kind = "start", p = pt(0) } }, { endAt = { 0 }, travel = { 0 }, level = { 30 },
    net = {}, bind = {}, point = { pt(0) } }
  for i, x in ipairs(xs) do
    local k = i + 1
    route[k] = { kind = "take", p = pt(x) }
    base.point[k], base.net[k], base.bind[k], base.level[k] = pt(x), net, bind, 30
    base.travel[k] = math.abs(x - base.point[k - 1].x) * walk
    base.endAt[k] = base.endAt[k - 1] + base.travel[k] + 10
  end
  return route, base
end

local function count(route)
  local n = 0
  for _, s in ipairs(route) do if s.kind == "hearth" then n = n + 1 end end
  return n
end

describe("Recall.Pool", function()
  it("counts the charges on the reagent, else on the teleport", function()
    assert.are.equal("rune", Recall.Pool({ key = 556, reagent = "rune" }))
    assert.are.equal("556", Recall.Pool({ key = 556 }))
  end)
end)

describe("Recall.Bind", function()
  it("gives the bind point and the arrivals: the bind point for the hearthstone (spec 003 FR-043)", function()
    local P = problem({ hearth(), { key = 556, p = pt(500), cast = 30 }, { key = 3561, cast = 30 } }, pt(3000))
    local bind, arrivals = Recall.Bind(P)
    assert.are.equal(3000, bind.x)
    assert.are.same({ 3000, 500 }, { arrivals.hearth.x, arrivals["556"].x })
    assert.is_nil(arrivals["3561"])
    assert.are.same({}, select(2, Recall.Bind({})))
  end)
end)

describe("Recall.Add", function()
  it("teleports when it gains 120 s or more", function()
    local P, net = problem({ hearth() }, pt(3000))
    local route, base = walked(net, { 4000 }, pt(3000))
    local r = Recall.Add(P, route, base)
    assert.are.same({ "hearth", "hearth", true, 3000 }, { r[2].kind, r[2].via, r[2].bindDest, r[2].p.x })
    assert.near(4000 * walk - (30 + 1000 * walk), r[2].gain, 1e-9)
    assert.are.equal(route[2], r[3])
    route, base = walked(net, { 500 }, pt(450))
    assert.are.equal(route, Recall.Add(P, route, base))
  end)
  it("never before a glued step, nothing without a teleport or an arrival", function()
    local P, net = problem({ hearth() }, pt(3000))
    local route, base = walked(net, { 4000 }, pt(3000))
    route[2].glue = true
    assert.are.equal(0, count(Recall.Add(P, route, base)))
    route[2].glue = nil
    assert.are.equal(route, Recall.Add((problem({}, pt(3000))), route, base))
    route, base = walked(net, { 4000 }, nil)
    assert.are.equal(route, Recall.Add((problem({ hearth() }, nil)), route, base))
  end)
  it("takes one teleport per leg, the one gaining most", function()
    local P, net = problem({ hearth(), { key = 3561, p = pt(3900), cast = 30, cd = 0, ready = 0 } }, pt(3000))
    local route, base = walked(net, { 4000 }, pt(3000))
    local r = Recall.Add(P, route, base)
    assert.are.equal(1, count(r))
    assert.are.equal(3561, r[2].via)
  end)
  it("keeps the cooldown between two uses, none before it is ready", function()
    local P, net = problem({ hearth() }, pt(0))
    local route, base = walked(net, { 4000, 100, 4000, 100 }, pt(0))
    assert.are.equal(1, count(Recall.Add(P, route, base)))
    P = problem({ hearth({ ready = 10000 }) }, pt(0))
    assert.are.equal(0, count(Recall.Add(P, route, base)))
    P = problem({ hearth({ cd = 0 }) }, pt(0))
    assert.are.equal(2, count(Recall.Add(P, route, base)))
  end)
  it("counts the charges on the reagent shared", function()
    local spells = { { key = 1, p = pt(0), cast = 10, cd = 0, charges = 1, reagent = "rune" },
      { key = 2, p = pt(0), cast = 10, cd = 0, charges = 1, reagent = "rune" } }
    local P, net = problem(spells)
    local route, base = walked(net, { 4000, 100, 4000, 100 })
    assert.are.equal(1, count(Recall.Add(P, route, base)))
  end)
end)
