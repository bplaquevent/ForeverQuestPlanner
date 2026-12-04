-- The tests run on the game's language: busted could run on another Lua of the machine.
describe("test environment", function()
  it("runs on Lua 5.1", function()
    assert.are.equal("Lua 5.1", _VERSION)
  end)
end)
