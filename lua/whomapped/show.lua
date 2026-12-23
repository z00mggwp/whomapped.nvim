-- The window
local look = require("whomapped.look")
local M = {}
local space = vim.api.nvim_create_namespace("whomapped")

local links = { WhomappedTitle = "Title", WhomappedKey = "Special", WhomappedMode = "Comment", WhomappedOwner = "Function", WhomappedPlace = "Comment", WhomappedBad = "DiagnosticError", WhomappedHelp = "Comment", WhomappedGood = "DiagnosticOk" }

-- Lines made of coloured pieces, each with the place that <CR> goes to
local function page()
  local p = { lines = {}, marks = {}, jumps = {} }
  function p.add(pieces, jump)
    local text = ""
    for _, piece in ipairs(pieces or {}) do
      local part, group = piece[1], piece[2]
      if piece.width then
        part = part .. (" "):rep(math.max(1, piece.width - vim.fn.strdisplaywidth(part)))
      end
      part = part:gsub("\n", " ")
      if group then
        table.insert(p.marks, { #p.lines, #text, #text + #part, group })
      end
      text = text .. part
    end
    table.insert(p.lines, (text:gsub("%s+$", "")))
    p.jumps[#p.lines] = jump
  end
  return p
end

local function key(o, first)
  return { { "  " }, { first and table.concat(o.modes, "") or "", "WhomappedMode", width = 6 }, { first and o.lhs or "", "WhomappedKey", width = 16 } }
end

local function with(pieces, more)
  return vim.list_extend(pieces, more)
end

local function said(what)
  what = what and vim.trim(what) or ""
  return what ~= "" and (#what > 46 and what:sub(1, 45) .. "…" or what) or "a function"
end

local function head(p, title, help, count)
  p.add()
  p.add({ { "  " }, { title .. " " .. count, "WhomappedTitle" }, { "   " .. help, "WhomappedHelp" } })
  p.add()
end

function M.page(found, everything)
  local p = page()
  local slow = vim.tbl_filter(function(o)
    return everything or not o.meant
  end, found.slow)
  local real = vim.tbl_filter(function(o)
    return not o.meant
  end, found.slow)
  local problems = #found.taken + #real + #found.leader
  p.add()
  p.add({ { "  " }, { problems == 0 and "Nobody took a key" or problems == 1 and "1 problem" or problems .. " problems", problems == 0 and "WhomappedGood" or "WhomappedBad" }, { ("   %d mappings here"):format(found.count), "WhomappedHelp" } })
  if not require("whomapped.watch").on then
    p.add()
    p.add({ { "  whomapped does not watch yet, so it cannot see who had a key before." } })
    p.add({ { '  Put this at the top of your init.lua:  require("whomapped").watch()' } })
  end
  if #found.taken > 0 then
    head(p, "Taken", "two places want the key, and only the last one gets it", #found.taken)
    for _, o in ipairs(found.taken) do
      p.add(with(key(o, true), { { o.to.owner, "WhomappedOwner", width = 22 }, { said(o.new), nil, width = 30 }, { o.to.short or "", "WhomappedPlace" } }), o.to)
      p.add(with(key(o, false), { { "from ", "WhomappedBad" }, { o.from.owner, "WhomappedOwner", width = 17 }, { said(o.old), nil, width = 30 }, { o.from.short or "", "WhomappedPlace" } }), o.from)
    end
  end
  if #found.leader > 0 then
    head(p, "Lost leader", "mapleader was set after these keys", #found.leader)
    for _, o in ipairs(found.leader) do
      p.add(with(key(o, true), { { "works as " }, { o.was, "WhomappedBad", width = 13 }, { said(o.what), nil, width = 30 }, { o.place.short or "", "WhomappedPlace" } }), o.place)
    end
  end
  if #slow > 0 then
    head(p, "Slow", ("Neovim waits %d ms, because a longer key starts the same way"):format(vim.o.timeoutlen), #slow)
    for _, o in ipairs(slow) do
      local few = vim.list_slice(o.longer, 1, 4)
      local more = #o.longer > 4 and (" and %d more"):format(#o.longer - 4) or ""
      p.add(with(key(o, true), { { o.place.owner, "WhomappedOwner", width = 22 }, { "waits for " .. table.concat(few, "  ") .. more, nil, width = 30 }, { o.place.short or "", "WhomappedPlace" } }), o.place)
    end
  end
  local quiet = #found.covered + #found.slow - #real
  if quiet > 0 then
    if everything then
      head(p, "Covered", "what these keys do in Neovim without a mapping", #found.covered)
      for _, o in ipairs(found.covered) do
        p.add(with(key(o, true), { { o.place.owner, "WhomappedOwner", width = 22 }, { o.lost, nil, width = 30 }, { o.place.short or "", "WhomappedPlace" } }), o.place)
      end
    else
      p.add()
      p.add({ { ("  Press a for %d keys that wait on purpose, and %d of Neovim itself that do something else now."):format(#found.slow - #real, #found.covered), "WhomappedHelp" } })
    end
  end
  p.add()
  p.add({ { "  <CR> go there   a all   r look again   q close", "WhomappedHelp" } })
  return p
end

function M.key_page(found)
  local p = page()
  p.add()
  p.add({ { "  " }, { found.lhs, "WhomappedKey" } })
  p.add()
  if #found.story == 0 then
    p.add({ { "  Nobody maps this key." } })
  end
  for i, one in ipairs(found.story) do
    p.add({ { "  " }, { i .. ".", "WhomappedMode", width = 4 }, { table.concat(one.modes, ""), "WhomappedMode", width = 6 }, { one.place.owner, "WhomappedOwner", width = 22 }, { one.gone and "takes it away" or said(one.what), one.gone and "WhomappedBad" or nil, width = 30 }, { (one.place.short or "") .. (one.buffer and "  (only in this buffer)" or ""), "WhomappedPlace" } }, one.place)
  end
  for _, mode in ipairs({ "n", "i" }) do
    if found.builtin[mode] then
      p.add()
      p.add({ { "  Without a mapping: " .. found.builtin[mode] .. (mode == "i" and " (insert mode)" or ""), "WhomappedHelp" } })
    end
  end
  if #found.story > 1 then
    p.add()
    p.add({ { "  The last one in each mode has the key. A key of the buffer goes before the others.", "WhomappedHelp" } })
  end
  p.add()
  p.add({ { "  <CR> go there   q close", "WhomappedHelp" } })
  return p
end

local function fill(buffer, p)
  vim.bo[buffer].modifiable = true
  vim.api.nvim_buf_set_lines(buffer, 0, -1, false, p.lines)
  vim.bo[buffer].modifiable = false
  vim.api.nvim_buf_clear_namespace(buffer, space, 0, -1)
  for _, m in ipairs(p.marks) do
    local length = #p.lines[m[1] + 1]
    if m[2] < length then
      vim.api.nvim_buf_set_extmark(buffer, space, m[1], m[2], { end_col = math.min(m[3], length), hl_group = m[4] })
    end
  end
end

function M.open(make)
  for name, link in pairs(links) do
    vim.api.nvim_set_hl(0, name, { link = link, default = true })
  end
  local from = vim.api.nvim_get_current_win()
  local buffer = vim.api.nvim_create_buf(false, true)
  local everything = false
  local p = make(everything)
  local widest = 60
  for _, line in ipairs(p.lines) do
    widest = math.max(widest, vim.fn.strdisplaywidth(line) + 3)
  end
  local width = math.min(widest, vim.o.columns - 4)
  local height = math.min(#p.lines, vim.o.lines - 5)
  local win = vim.api.nvim_open_win(buffer, true, { relative = "editor", style = "minimal", border = "rounded", title = " whomapped ", title_pos = "center", width = width, height = math.max(1, height), col = math.floor((vim.o.columns - width) / 2), row = math.max(0, math.floor((vim.o.lines - height) / 2) - 1) })
  vim.wo[win].wrap = false
  vim.wo[win].cursorline = true
  vim.bo[buffer].bufhidden = "wipe"
  vim.bo[buffer].filetype = "whomapped"
  local function draw()
    p = make(everything)
    fill(buffer, p)
    vim.api.nvim_win_set_height(win, math.max(1, math.min(#p.lines, vim.o.lines - 5)))
  end
  fill(buffer, p)
  for line in ipairs(p.lines) do
    if p.jumps[line] then
      vim.api.nvim_win_set_cursor(win, { line, 2 })
      break
    end
  end
  local function press(lhs, act)
    vim.keymap.set("n", lhs, act, { buffer = buffer, nowait = true, silent = true })
  end
  local function close()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end
  press("q", close)
  press("<Esc>", close)
  press("r", draw)
  press("a", function()
    everything = not everything
    draw()
  end)
  press("<CR>", function()
    local jump = p.jumps[vim.api.nvim_win_get_cursor(win)[1]]
    if not jump or not jump.file or vim.fn.filereadable(jump.file) == 0 then
      return
    end
    close()
    if vim.api.nvim_win_is_valid(from) then
      vim.api.nvim_set_current_win(from)
    end
    vim.cmd.edit(vim.fn.fnameescape(jump.file))
    pcall(vim.api.nvim_win_set_cursor, 0, { math.max(1, jump.line or 1), 0 })
    vim.cmd("normal! zz")
  end)
  return buffer, win
end

function M.problems()
  local buffer = vim.api.nvim_get_current_buf()
  return M.open(function(everything)
    return M.page(look.all(vim.api.nvim_buf_is_valid(buffer) and buffer or 0), everything)
  end)
end

function M.key(lhs)
  local buffer = vim.api.nvim_get_current_buf()
  return M.open(function()
    return M.key_page(look.key(lhs, buffer))
  end)
end

return M
