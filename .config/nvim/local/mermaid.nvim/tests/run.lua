-- nvim --headless -u NONE -l tests/run.lua   (from local/mermaid.nvim)
-- The render tests need mmdr on PATH and are skipped without it.
vim.opt.rtp:prepend(".")
vim.env.XDG_CACHE_HOME = vim.fn.tempname()

local passed, failed = 0, 0
local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    passed = passed + 1
  else
    failed = failed + 1
    io.stderr:write(("FAIL %s\n  %s\n"):format(name, err))
  end
end
local function eq(a, b, what)
  assert(vim.deep_equal(a, b), ("%s: expected %s, got %s"):format(what or "value", vim.inspect(b), vim.inspect(a)))
end

local kitty = require("mermaid.kitty")
local blocks = require("mermaid.blocks")
local render = require("mermaid.render")
local mermaid = require("mermaid")
render.dir = vim.fn.tempname()

test("grid encodes row and column marks on every cell", function()
  local lines = kitty.grid(2, 3, 2, 4)
  eq(#lines, 2, "rows")
  local chars = vim.fn.split(lines[1], "\\zs")
  eq(#chars, 4, "cells") -- each cell is one base char plus two combining marks
  local cps = vim.fn.str2list(lines[1])
  eq(cps[1], 0x10EEEE, "placeholder")
  eq(cps[2], 0x030E, "row 2")
  eq(cps[3], 0x0310, "col 3")
  eq(vim.fn.strdisplaywidth(lines[1]), 4, "display width")
  eq(kitty.MAX_CELLS, 297, "mark count")
end)

local function markdown(lines)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].filetype = "markdown"
  return buf
end

test("finds mermaid fences and nothing else", function()
  local buf = markdown({
    "# doc",
    "```lua",
    "print(1)",
    "```",
    "```mermaid",
    "flowchart TD",
    "  a --> b",
    "```",
    "- item",
    "  ```mermaid",
    "  sequenceDiagram",
    "  ```",
  })
  local found = blocks.find(buf)
  eq(#found, 2, "blocks")
  eq({ found[1].row, found[1].anchor, found[1].indent }, { 5, 7, 0 }, "first block position")
  eq(found[1].text, "flowchart TD\n  a --> b", "first block text")
  eq({ found[2].anchor, found[2].indent }, { 11, 2 }, "indented block position")
  eq(blocks.at(found, 0), 1, "cursor above every block")
  eq(blocks.at(found, 10), 2, "cursor in the second block")
end)

test("an unclosed fence anchors at the end of the buffer", function()
  local found = blocks.find(markdown({ "```mermaid", "flowchart TD", "  a --> b" }))
  eq(#found, 1, "blocks")
  eq(found[1].anchor, 2, "anchor")
end)

test("a mermaid buffer is one diagram, trailing blank lines dropped", function()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "flowchart TD", "  a --> b", "", "" })
  vim.bo[buf].filetype = "mermaid"
  local found = blocks.find(buf)
  eq(#found, 1, "blocks")
  eq({ found[1].anchor, found[1].text }, { 1, "flowchart TD\n  a --> b" }, "block")
end)

test("theme JSON is stable and follows highlight groups", function()
  vim.api.nvim_set_hl(0, "Normal", { fg = 0xcad3f5, bg = 0x24273a })
  vim.api.nvim_set_hl(0, "Function", { fg = 0x8aadf4 })
  local vars = render.theme_variables(mermaid.config)
  eq(vars.primaryTextColor, "#cad3f5", "text color")
  eq(vars.primaryBorderColor, "#8aadf4", "border color")
  eq(render._encode_sorted({ b = 1, a = "x", c = true }), '{"a":"x","b":1,"c":true}', "sorted encoding")
  local _, k1 = render.theme_file(mermaid.config)
  local _, k2 = render.theme_file(mermaid.config)
  eq(k1, k2, "theme key")
  local over = render.theme_variables(vim.tbl_extend("force", mermaid.config, { theme = { lineColor = "#ff0000" } }))
  eq(over.lineColor, "#ff0000", "table override")
end)

test("errors point at the offending line", function()
  local src = "flowchart TD\n  a --> b\n  b -->> ]]"
  local e = render.parse_error(src, "error: invalid flowchart edge syntax: b -->> ]]\n")
  eq(e, { message = "invalid flowchart edge syntax: b -->> ]]", line = 2 }, "mmdr")
  e = render.parse_error(
    src,
    "Error: Parse error on line 3:\n...-->> ]]\n-------^\nExpecting 'SEMI', got 'EOF'\n  at stack"
  )
  eq(e, { message = "Parse error on line 3: Expecting 'SEMI', got 'EOF'", line = 2 }, "mmdc")
  e = render.parse_error(src, "error: unknown or missing Mermaid diagram header")
  eq(e.line, 0, "no fragment found")
end)

test("natural size draws diagram text about as tall as a cell's font", function()
  local cell = kitty.cell_size()
  local _, rows = mermaid.cells(16, 16) -- one line of 16px mermaid text
  eq(rows, 0.75, "rows for one text line")
  local cols = mermaid.cells(cell.width, cell.height)
  eq(cols, 0.75 * cell.height / 16, "aspect follows the cell")
end)

test("fit keeps aspect ratio and never enlarges inline", function()
  local cw, ch = mermaid.cells(1, 1)
  local c, r = mermaid.fit(40 / cw, 10 / ch, 120, 30)
  eq({ c, r }, { 40, 10 }, "natural size fits")
  c, r = mermaid.fit(200 / cw, 20 / ch, 100, 30)
  eq({ c, r }, { 100, 10 }, "shrunk to width")
  c, r = mermaid.fit(10 / cw, 5 / ch, 100, 30, true)
  eq({ c, r }, { 60, 30 }, "grown to fill")
end)

test("placer puts wide-window diagrams beside their source", function()
  local buf = markdown({ "```mermaid", "flowchart TD", "  a --> b", "```" })
  local found = blocks.find(buf)
  local cw, ch = mermaid.cells(1, 1)
  local small = { 20 / cw, 10 / ch } -- 20x10 cells
  local p = mermaid.placer(buf, found[1], { width = 100, height = 50 })(small[1], small[2])
  eq({ p.layout, p.col, p.cols, p.rows }, { "beside", 16, 20, 10 }, "beside, after the longest line + gap")
  p = mermaid.placer(buf, found[1], { width = 30, height = 50 })(small[1], small[2])
  eq(p.layout, "below", "too narrow to fit beside")
  local wide = { 200 / cw, 20 / ch }
  p = mermaid.placer(buf, found[1], { width = 100, height = 50 })(wide[1], wide[2])
  eq({ p.layout, p.cols }, { "below", 99 }, "below when that shows it larger")
  p = mermaid.placer(buf, found[1], { width = 100, height = 50 })(20 / cw, 100 / ch)
  eq({ p.layout, p.rows }, { "beside", 40 }, "height capped at 80% of the window")
end)

test("png_size reads the IHDR chunk", function()
  local path = vim.fn.tempname()
  local f = assert(io.open(path, "wb"))
  f:write("\137PNG\r\n\26\n\0\0\0\13IHDR\0\0\1\44\0\0\0\200")
  f:close()
  eq({ render.png_size(path) }, { 300, 200 }, "size")
end)

if vim.fn.executable("mmdr") == 1 and vim.system({ "mmdr", "--version" }):wait().code == 0 then
  local function wait_render(src, target)
    local result, err
    render.render(src, mermaid.config, target, function(e, r)
      err, result = e or false, r
    end)
    assert(
      vim.wait(10000, function()
        return err ~= nil
      end),
      "render timed out"
    )
    return err, result
  end

  test("mmdr renders at the requested pixel size", function()
    local err, res = wait_render("flowchart LR\n  a[Alpha] --> b[Beta]", function(w, h)
      return math.floor(w * 2), math.floor(h * 2)
    end)
    assert(not err, err and err.message)
    eq({ render.png_size(res.path) }, { res.width, res.height }, "png matches target")
    assert(res.natural.width > 0, "natural size")
    local again
    render.render("flowchart LR\n  a[Alpha] --> b[Beta]", mermaid.config, function(w, h)
      return math.floor(w * 2), math.floor(h * 2)
    end, function(_, r)
      again = r
    end)
    assert(again and again.path == res.path, "second render is a synchronous cache hit")
  end)

  test("mmdr errors come back with a message", function()
    local err = wait_render("notadiagram\n  x", function(w, h)
      return w, h
    end)
    assert(err and err.message:find("header"), vim.inspect(err))
  end)

  test("refresh draws virtual lines and diagnostics", function()
    vim.o.termguicolors = true
    vim.env.TERM_PROGRAM = "rex"
    local buf = markdown({ "```mermaid", "flowchart TD", "  a --> b", "```", "", "```mermaid", "notadiagram", "```" })
    vim.api.nvim_set_current_buf(buf)
    mermaid.setup({})
    mermaid.attach(buf)
    assert(
      vim.wait(10000, function()
        return #vim.diagnostic.get(buf, { namespace = mermaid.ns }) > 0
      end),
      "no diagnostics"
    )
    local diag = vim.diagnostic.get(buf, { namespace = mermaid.ns })
    eq(#diag, 1, "one diagnostic")
    eq(diag[1].lnum, 6, "on the broken diagram")

    -- 80 columns leaves room beside the 12-wide source
    local marks = vim.api.nvim_buf_get_extmarks(buf, mermaid.ns, 0, -1, { details = true })
    assert(#marks >= 2, "beside: one mark per source line, " .. #marks)
    eq({ marks[1][2], marks[1][4].virt_text_win_col }, { 0, 16 }, "first image row beside the opening fence")
    mermaid.detach(buf)
    eq(#vim.api.nvim_buf_get_extmarks(buf, mermaid.ns, 0, -1, {}), 0, "detach clears marks")

    mermaid.setup({ inline = { layout = "below" } })
    mermaid.attach(buf)
    assert(
      vim.wait(10000, function()
        return #vim.api.nvim_buf_get_extmarks(buf, mermaid.ns, 0, -1, {}) > 0
      end),
      "no image below"
    )
    marks = vim.api.nvim_buf_get_extmarks(buf, mermaid.ns, 0, -1, { details = true })
    eq(#marks, 1, "below: one mark")
    eq(marks[1][2], 3, "under the closing fence")
    assert(#marks[1][4].virt_lines > 0, "virtual lines")
    mermaid.detach(buf)
  end)
else
  io.stdout:write("mmdr not available: skipping render tests\n")
end

io.stdout:write(("%d passed, %d failed\n"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
