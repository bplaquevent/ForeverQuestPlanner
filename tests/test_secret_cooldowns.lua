-- Cooldowns the game hides from addons (secret values, in a fight): read without failing, the last end read kept.
local H = dofile("tests/harness.lua")
local check, finish = H.checker()
local env, ns = H.session()
local Geo = ns.Geo

-- A hidden value: comparing it with a number errors, as in game.
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
env.issecretvalue = function(v) return v == SECRET end
local now, spellCd, itemCd = 200, { 0, 0 }, { 0, 0 }
env.GetTime = function() return now end
env.C_Spell = env.C_Spell or {}
env.C_Spell.GetSpellCooldown = function() return { startTime = spellCd[1], duration = spellCd[2] } end
env.C_Container = env.C_Container or {}
env.C_Container.GetItemCooldown = function() return itemCd[1], itemCd[2] end
env.C_Item = env.C_Item or {}
env.C_Item.GetItemCount = function() return 1 end
env.IsPlayerSpell = function(spell) return spell == 556 end -- Astral Recall only
env.IsSpellKnown = env.IsPlayerSpell
env.GetBindLocation = function() return "Grom'gol" end
env.time = function() return 1000000 end

local function Try(fn, ...)
  local ok, v = pcall(fn, ...)
  return ok and v or nil, not ok
end

-- Hidden before any readable read: ready (0), no error.
spellCd = { SECRET, SECRET }
local left, failed = Try(Geo.SpellReady, 556)
check("spell hidden, never read: 0, no error", not failed and left == 0)
-- Readable on cooldown, then hidden: the end last read.
spellCd = { 100, 600 }
left = Try(Geo.SpellReady, 556)
check("spell on cooldown: time left", left == 500)
now, spellCd = 300, { SECRET, SECRET }
left, failed = Try(Geo.SpellReady, 556)
check("spell hidden afterwards: the end last read", not failed and left == 400)
-- The global cooldown does not count.
spellCd = { 299, 1.5 }
check("global cooldown: ready", Try(Geo.SpellReady, 556) == 0)

-- The hearthstone, the same way.
itemCd = { SECRET, SECRET }
left, failed = Try(Geo.HearthReady)
check("hearthstone hidden, never read: 0, no error", not failed and left == 0)
itemCd = { 250, 1800 }
check("hearthstone on cooldown: time left", Try(Geo.HearthReady) == 1750)
now, itemCd = 400, { SECRET, SECRET }
left, failed = Try(Geo.HearthReady)
check("hearthstone hidden afterwards: the end last read", not failed and left == 1650)

-- The state of the ways back saved with a Roadbook, with everything hidden.
spellCd = { SECRET, SECRET }
local state
state, failed = Try(Geo.RecallState)
check("ways back state with hidden cooldowns: no error", not failed and type(state) == "table")
finish()
