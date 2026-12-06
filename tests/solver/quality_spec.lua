-- The search's quality on small lists (specs/004-solver-rewrite: US8 scenario 1, SC-003).
local M = dofile("tests/solver/support.lua")
local RS = M.solver()
local Plan, Order, Simulate = RS.Plan, RS.Order, RS.Simulate
local pt = M.pt

-- A list of 1 to 3 quests drawn with the generator rand(n) (points on one continent, no network): each a
-- pick-up or already in the log, up to one objective, a turn-in.
local function list(rand)
  local quests, steps = {}, {}
  for id = 1, rand(3) do
    local inLog = rand(4) == 1
    quests[id] = { qLevel = 30, baseXP = 100, inLog = inLog, prereq = { all = {}, any = {} } }
    if not inLog then steps[#steps + 1] = { kind = "take", quest = id, points = { pt(rand(2000), rand(2000)) } } end
    if rand(2) == 1 then
      steps[#steps + 1] = { kind = "obj", quest = id, points = { pt(rand(2000), rand(2000)) },
        objective = { kind = "use", count = 1 } }
    end
    steps[#steps + 1] = { kind = "turnin", quest = id, points = { pt(rand(2000), rand(2000)) } }
  end
  return M.facts({ quests = quests, steps = steps })
end

-- The least total of every order of the placed steps the rules allow.
local function best(P)
  local least, ctx = math.huge, M.ctx(RS, { maxEvals = math.huge })
  local function extend(r, left)
    if #left == 0 then
      if Order.Valid(P, r) then least = math.min(least, Simulate.Value((Simulate.Run(P, r, ctx)))) end
      return
    end
    local pos = {}
    for i, st in ipairs(r) do
      if st.ci then pos[st.ci] = i end
    end
    for k, s in ipairs(left) do
      if Order.Range(P.rules, s, pos, #r) then
        local rest = {}
        for j, o in ipairs(left) do
          if j ~= k then rest[#rest + 1] = o end
        end
        r[#r + 1] = s
        extend(r, rest)
        r[#r] = nil
      end
    end
  end
  local left = {}
  for _, s in ipairs(P.placed) do left[#left + 1] = s end
  extend({ P.start }, left)
  return least
end

describe("SC-003 small lists are optimal", function()
  it("finds the least total of every order the rules allow, on 100 lists of 1 to 3 quests", function()
    local ctx = M.ctx(RS)
    local function rand(n) return RS.Context.Random(ctx, n) end
    local misses = {}
    for n = 1, 100 do
      local f = list(rand)
      local out = Plan.Run(f, M.ctx(RS))
      local least = best(Plan.Prepare(f))
      if math.abs(out.total - least) > 1e-6 then
        misses[#misses + 1] = string.format("%d: %.3f > %.3f", n, out.total, least)
      end
    end
    assert.are.same({}, misses)
  end)
end)
