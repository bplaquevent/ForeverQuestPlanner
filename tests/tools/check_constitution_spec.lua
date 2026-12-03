-- The integrity check of the project's rules (tools/check_constitution.lua). The texts and file lists
-- written here are made up.
local C = dofile("tools/check_constitution.lua")

describe("check_constitution.WithoutCode", function()
  it("blanks inline code and fenced blocks, keeping the lines", function()
    assert.are.equal("a  b\n\n\n\nc", C.WithoutCode("a `@x` b\n```\n@y\n```\nc"))
  end)
end)

describe("check_constitution.References", function()
  it("reads links and imports outside code", function()
    local text = "@CLAUDE.md\nsee [the tests](tests/run.sh \"title\") and @tools/test.sh; `@no` [x](`no`)"
    assert.are.same({ { kind = "import", target = "CLAUDE.md" }, { kind = "link", target = "tests/run.sh" },
      { kind = "import", target = "tools/test.sh;" } }, C.References(text))
  end)
  it("does not take a word with @ inside for an import", function()
    assert.are.same({}, C.References("name@example.org"))
  end)
end)

describe("check_constitution.Resolve", function()
  it("resolves a path from the file's folder", function()
    assert.are.equal("tools/test.sh", C.Resolve(".specify/memory/constitution.md", "../../tools/test.sh"))
    assert.are.equal(".specify/memory/constitution.md", C.Resolve("CLAUDE.md", "./.specify/memory/constitution.md"))
    assert.are.equal("README.md", C.Resolve("CLAUDE.md", "README.md#tests"))
  end)
  it("leaves web links and anchors of the same page out", function()
    assert.are.same({ nil, "external" }, { C.Resolve("CLAUDE.md", "https://cheatsheetseries.owasp.org/") })
    assert.are.same({ nil, "external" }, { C.Resolve("CLAUDE.md", "#files") })
  end)
  it("refuses absolute, home and other-scheme paths", function()
    assert.are.same({ nil, "not a relative path" }, { C.Resolve("CLAUDE.md", "/etc/passwd") })
    assert.are.same({ nil, "not a relative path" }, { C.Resolve("CLAUDE.md", "~/.claude/CLAUDE.md") })
    assert.are.same({ nil, "not a relative path" }, { C.Resolve("CLAUDE.md", "file:///tmp/x") })
  end)
  it("refuses a path out of the repository", function()
    assert.are.same({ nil, "outside the repository" }, { C.Resolve("CLAUDE.md", "../other/README.md") })
  end)
end)

describe("check_constitution.Tracked", function()
  it("knows the files and their folders", function()
    assert.are.same({ ["tools/test.sh"] = true, tools = true, ["a/b/c.md"] = true, a = true, ["a/b"] = true },
      C.Tracked("tools/test.sh\na/b/c.md\n"))
  end)
end)

describe("check_constitution.Problems", function()
  local tracked = C.Tracked("CLAUDE.md\ntools/test.sh\n")
  it("accepts references to tracked files and folders, and web links", function()
    assert.are.same({}, C.Problems("CLAUDE.md", "@tools/test.sh [t](tools) [o](https://owasp.org)", tracked))
  end)
  it("reports a reference out of the repository's tracked files", function()
    assert.are.same({ "CLAUDE.md: import ~/.claude/CLAUDE.md: not a relative path",
      "CLAUDE.md: link notes.md: not a file tracked by Git" },
      C.Problems("CLAUDE.md", "@~/.claude/CLAUDE.md\n[n](notes.md)", tracked))
  end)
end)

describe("check_constitution.Read", function()
  it("reads a whole file", function()
    assert.truthy(C.Read("tools/check_constitution.lua"):match("^%-%- Integrity"))
  end)
end)
