-- Adaptive following (specs/005-adaptive-following): the messages.
local Coverage = dofile("tests/coverage.lua")

describe("FR-009 messages translated", function()
  local frFR = Coverage.Read("Locales/frFR.lua")
  for _, key in ipairs({ "Faster order found (%s saved): ", "Faster order found: ",
    "No faster order found: the Roadbook stays as it is." }) do
    it("has a French text for \"" .. key .. "\"", function()
      local at = frFR:find('L["' .. key .. '"] = "', 1, true)
      assert.is_truthy(at)
      assert.is_truthy(frFR:match('L%["' .. key:gsub("%p", "%%%0") .. '"%] = "[^"]+"'))
    end)
  end
end)
