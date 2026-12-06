-- Adaptive following (specs/005-adaptive-following): the decision of the check on generated Roadbooks.
local S = dofile("tests/solver/support.lua")
local RS = S.solver()
local Plan, Simulate = RS.Plan, RS.Simulate

-- A group of one quest at x0: take, 0-2 objectives, turnin, in increasing x (the best order inside).
local function group(id, x0, n)
  local steps, x = {}, x0
  local function s(kind) x = x + 40 steps[#steps + 1] = { kind = kind, quest = id, points = { S.pt(x) },
    key = kind .. ":" .. id .. ":" .. #steps, objective = kind == "obj" and { kind = "kill", count = 1 } or nil } end
  s("take")
  for _ = 1, n do s("obj") end
  s("turnin")
  return steps
end

describe("SC-001 two distant groups", function()
  it("computes again with the second group first, exactly when the gain is 30 s or more", function()
    math.randomseed(2005)
    local walk, wrong, big, small = 0, 0, 0, 0
    for _ = 1, 100 do
      local gap = math.random() < 0.3 and math.random(350, 900) or math.random(5000, 8000)
      local a, b = group(1, math.random(0, 200), math.random(0, 2)), group(2, gap, math.random(0, 2))
      local steps = {}
      for _, g in ipairs({ a, b }) do for _, st in ipairs(g) do steps[#steps + 1] = st end end
      local quest = { qLevel = 30, baseXP = 100, inLog = false, prereq = { all = {}, any = {} } }
      local P = Plan.Prepare(S.facts({ player = { pos = S.pt(a[1].points[1].x) },
        quests = { [1] = quest, [2] = quest }, steps = steps }))
      local function total(order)
        local core = { P.start }
        for _, g in ipairs(order) do for _, st in ipairs(g) do
          for _, p in ipairs(P.placed) do if p.key == st.key then core[#core + 1] = p end end
        end end
        return core, Simulate.Value((Simulate.Run(P, core, S.ctx(RS))))
      end
      local keysB = {}
      local firstB = math.random() < 0.5
      for _, g in ipairs(firstB and { b, a } or { a, b }) do
        for _, st in ipairs(g) do keysB[#keysB + 1] = st.key end
      end
      local _, savedTotal = total(firstB and { b, a } or { a, b })
      local _, ab = total({ a, b })
      local _, ba = total({ b, a })
      local real = savedTotal - math.min(ab, ba)
      local out = Plan.Improve(P, keysB, S.ctx(RS))
      local decided = out.saved - out.best >= 30
      if decided ~= (real >= 30) then wrong = wrong + 1 end
      if real >= 30 then big = big + 1 else small = small + 1 end
      walk = walk + 1
    end
    assert.are.equal(100, walk)
    assert.are.equal(0, wrong)
    assert.is_true(big > 10 and small > 10)
  end)
end)
