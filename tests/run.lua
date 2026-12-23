-- nvim --clean -l tests/run.lua
vim.opt.rtp:prepend(vim.fn.getcwd())
vim.cmd("runtime plugin/whomapped.lua")
local count, failed = 0, 0
local function is(got, want, what)
  count = count + 1
  if not vim.deep_equal(got, want) then
    failed = failed + 1
    print(("FAILED %s\n  got    %s\n  wanted %s"):format(what, vim.inspect(got), vim.inspect(want)))
  end
end

-- Small plugins in the folders that plugin managers use
local base = vim.fs.normalize(vim.fn.tempname())
local function write(path, text)
  vim.fn.mkdir(vim.fs.dirname(base .. "/" .. path), "p")
  local file = assert(io.open(base .. "/" .. path, "w"))
  file:write(text)
  file:close()
  return base .. "/" .. path
end
local finder = write("lazy/finder.nvim/lua/finder.lua", 'vim.keymap.set("n", "<leader>f", "<cmd>Find<cr>", { desc = "Find files" })\nvim.keymap.set({ "n", "x" }, "gc", function() end, { desc = "Comment" })\nvim.keymap.set("n", "gcc", "x")\nvim.keymap.set("n", "s", "<Plug>(jump)")\n')
local tree = write("site/pack/a/start/tree.nvim/plugin/tree.lua", 'vim.keymap.set("n", "<Leader>f", "<cmd>Tree<cr>", { desc = "Files" })\nvim.api.nvim_set_keymap("n", "gs", "a", { nowait = true })\nvim.api.nvim_set_keymap("n", "gsa", "b", {})\nvim.keymap.set("n", "gzx", "c")\n')
local old = write("plugged/old.vim/plugin/old.vim", "nnoremap <silent> gz :echo 1<CR>\nnnoremap gzz :echo 2<CR>\nnnoremap <Plug>(old) x\n")

vim.keymap.set("n", "<leader>early", "x")
is(require("whomapped.watch").on, false, "it does not watch by itself")
require("whomapped").watch()
require("whomapped").watch()
vim.keymap.set("n", "<leader>q", ":q<cr>", { desc = "Quit" })
vim.g.mapleader = " "
dofile(finder)
dofile(tree)
vim.cmd.source(old)

local found = require("whomapped").problems()
local function by(list, lhs)
  for _, o in ipairs(list) do
    if o.lhs:lower() == lhs:lower() then
      return o
    end
  end
end

is(#found.taken, 1, "one key was taken")
local t = found.taken[1] or { from = {}, to = {} }
is({ t.from.owner, t.from.short, t.old }, { "finder.nvim", "lua/finder.lua:1", "Find files" }, "who had it")
is({ t.to.owner, t.to.short, t.new }, { "tree.nvim", "plugin/tree.lua:1", "Files" }, "who has it")

is(#found.leader, 1, "one key was set before the leader")
is({ found.leader[1].lhs, found.leader[1].was, found.leader[1].what }, { "<leader>q", "\\q", "Quit" }, "and works with another one")

is((by(found.slow, "gc") or {}).longer, { "gcc" }, "gc waits for gcc")
is((by(found.slow, "gc") or {}).modes, { "n" }, "but only in normal mode")
is((by(found.slow, "gc") or {}).meant, true, "and that is meant")
is((by(found.slow, "gz") or {}).meant, false, "gz waits for the key of another plugin")
is(by(found.slow, "gs"), nil, "nowait does not wait")
is(by(found.covered, "&"), nil, "what Neovim maps itself is not covered")
is((by(found.slow, "gz") or { place = {} }).place.owner, "old.vim", "finds the owner of a Vimscript key")
is((by(found.slow, "gz") or { place = {} }).place.short, "plugin/old.vim:1", "and the line")

is((by(found.covered, "s") or { place = {} }).place.owner, "finder.nvim", "s of Neovim is covered")
is(by(found.covered, "gs").lost, "sleep", "knows what gs did")

-- Setting the same thing twice, or taking it away in between, is no theft
local before = #found.taken
vim.keymap.set("n", "gy", "1")
vim.keymap.set("n", "gy", "1")
vim.keymap.del("n", "gy")
vim.keymap.set("n", "gy", "2")
is(#require("whomapped").problems().taken, before, "no false alarms")
pcall(vim.keymap.set, "wrong", "a", "b")
is(#require("whomapped.look").key("a", 0).story, 0, "a mistake is not remembered")

-- In a buffer
local buffer = vim.api.nvim_get_current_buf()
vim.keymap.set("n", "<leader>f", "3", { buffer = true, desc = "Here" })
is(#require("whomapped").problems().taken, before, "a key of the buffer takes nothing away")
local story = require("whomapped.look").key("<leader>f", buffer).story
is(#story, 3, "the story of a key")
is({ story[1].place.owner, story[2].place.owner, story[3].buffer }, { "finder.nvim", "tree.nvim", buffer }, "in order")
is(require("whomapped.look").key("<C-w>", buffer).builtin.n, "all window commands", "what a key does without a mapping")
is(#require("whomapped.look").key("gz", buffer).story, 1, "a Vimscript key has a story too")

-- The window
vim.o.columns, vim.o.lines = 140, 45
vim.cmd("Whomapped")
local text = table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n")
is(vim.bo.filetype, "whomapped", "the window opens")
for _, part in ipairs({ "Taken 1", "tree.nvim", "from finder.nvim", "Lost leader 1", "works as \\q", "gzx", "1 keys that wait on purpose" }) do
  is(text:find(part, 1, true) ~= nil, true, "the window says " .. part)
end
if os.getenv("SHOW") then
  print(text)
end
vim.api.nvim_feedkeys("a", "x", false)
is(table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"):find("sleep.*gcc") ~= nil or table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"):find("gcc.*sleep") ~= nil, true, "a shows all")
vim.api.nvim_feedkeys(vim.keycode and vim.keycode("<CR>") or "\r", "x", false)
is(vim.fs.normalize(vim.api.nvim_buf_get_name(0)):find("tree.lua", 1, true) ~= nil, true, "Enter goes to the place")
vim.cmd("Whomapped gc")
is(vim.api.nvim_buf_get_lines(0, 1, 2, false)[1], "  gc", "the window of one key")
vim.api.nvim_feedkeys("q", "x", false)
is(vim.bo.filetype ~= "whomapped", true, "q closes")
vim.cmd("checkhealth whomapped")
local healthy = vim.wait(8000, function()
  return table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), "\n"):find("tree.nvim took", 1, true) ~= nil
end, 50)
is(healthy, true, "checkhealth")

print(("%d checks, %d failed"):format(count, failed))
vim.fn.delete(base, "rf")
os.exit(failed == 0 and 0 or 1)
