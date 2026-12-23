-- Remembers who sets which key. Neovim itself only knows the last one.
local M = { history = {}, on = false, before = {} }

local own = debug.getinfo(1, "S").source

--- The place in a config or plugin that called, not the helpers of Neovim in between.
function M.caller()
  local level = 3
  while true do
    local info = debug.getinfo(level, "Sl")
    if not info then
      return nil
    end
    local source = info.source
    if source:sub(1, 1) == "@" and source ~= own and not source:find("vim/keymap%.lua$") and not source:find("^@vim/") and not source:find("/lua/vim/") then
      return { file = source:sub(2), line = info.currentline }
    end
    level = level + 1
  end
end

--- What a user means with a mode: "" is n, x, s and o together.
function M.modes(mode)
  local groups = { [""] = { "n", "x", "s", "o" }, [" "] = { "n", "x", "s", "o" }, v = { "x", "s" }, ["!"] = { "i", "c" }, l = { "i", "c" } }
  return groups[mode] or { mode:sub(1, 1) }
end

function M.raw(lhs)
  return vim.api.nvim_replace_termcodes(lhs, true, true, true)
end

local function remember(what, buffer, mode, lhs, rhs, opts)
  if type(lhs) ~= "string" or type(mode) ~= "string" then
    return
  end
  local place = M.caller()
  local lower = lhs:lower()
  local entry = {
    what = what,
    buffer = buffer,
    modes = M.modes(mode),
    lhs = lhs,
    raw = M.raw(lhs),
    rhs = rhs,
    desc = opts and opts.desc,
    callback = opts and opts.callback,
    file = place and place.file,
    line = place and place.line,
    leader = lower:find("<leader>", 1, true) and (vim.g.mapleader or "\\") or nil,
    localleader = lower:find("<localleader>", 1, true) and (vim.g.maplocalleader or "\\") or nil,
  }
  table.insert(M.history, entry)
end

--- Has to run before the other plugins, or their keys are not seen.
function M.start()
  if M.on then
    return
  end
  M.on = true
  local api = vim.api
  -- What is mapped now and has no script comes from Neovim
  for _, mode in ipairs({ "n", "x", "s", "o", "i", "c", "t" }) do
    for _, map in ipairs(api.nvim_get_keymap(mode)) do
      M.before[mode .. (map.lhsraw or map.lhs)] = map.rhs or map.callback or ""
    end
  end
  local set, buf_set, del, buf_del = api.nvim_set_keymap, api.nvim_buf_set_keymap, api.nvim_del_keymap, api.nvim_buf_del_keymap
  local function number(buffer)
    return buffer == 0 and api.nvim_get_current_buf() or buffer
  end
  -- First the real call: when it fails, there is nothing to remember
  api.nvim_set_keymap = function(mode, lhs, rhs, opts)
    set(mode, lhs, rhs, opts)
    remember("set", nil, mode, lhs, rhs, opts)
  end
  api.nvim_buf_set_keymap = function(buffer, mode, lhs, rhs, opts)
    buf_set(buffer, mode, lhs, rhs, opts)
    remember("set", number(buffer), mode, lhs, rhs, opts)
  end
  api.nvim_del_keymap = function(mode, lhs)
    del(mode, lhs)
    remember("del", nil, mode, lhs)
  end
  api.nvim_buf_del_keymap = function(buffer, mode, lhs)
    buf_del(buffer, mode, lhs)
    remember("del", number(buffer), mode, lhs)
  end
end

return M
