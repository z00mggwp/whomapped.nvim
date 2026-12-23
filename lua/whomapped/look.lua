-- Finds the problems. Shows nothing.
local watch = require("whomapped.watch")
local M = {}

--- A path as a person would say it: the plugin, and the file in it.
function M.place(file, line)
  if not file or file == "" then
    return { owner = "somebody", short = nil }
  end
  -- The files that are built into Neovim have names like vim/_core/defaults or vim/_defaults.lua
  local inside = file:match("^vim/.*") or file:match("[/\\](vim[/\\]_[%w_/\\]+)$") or file:match("[/\\](vim[/\\]_[%w_/\\]+%.lua)$")
  file = vim.fs.normalize(file)
  local at = line and line > 0 and (":" .. line) or ""
  if inside then
    return { owner = "Neovim", short = inside .. at }
  end
  local owner, rest
  for _, pattern in ipairs({ "/pack/[^/]+/start/([^/]+)/(.*)", "/pack/[^/]+/opt/([^/]+)/(.*)", "/lazy/([^/]+)/(.*)", "/plugged/([^/]+)/(.*)", "/bundle/([^/]+)/(.*)", "/mini%.deps/([^/]+)/(.*)" }) do
    owner, rest = file:match(pattern)
    if owner then
      return { owner = owner, short = rest .. at, file = file, line = line }
    end
  end
  local runtime = vim.fs.normalize(vim.env.VIMRUNTIME or "")
  if runtime ~= "" and vim.startswith(file, runtime .. "/") then
    return { owner = "Neovim", short = file:sub(#runtime + 2) .. at, file = file, line = line }
  end
  local config = vim.fs.normalize(vim.fn.stdpath("config"))
  if vim.startswith(file, config .. "/") then
    return { owner = "your config", short = file:sub(#config + 2) .. at, file = file, line = line }
  end
  return { owner = vim.fs.basename(file), short = file .. at, file = file, line = line }
end

local function script(sid)
  if sid and sid > 0 then
    local ok, found = pcall(vim.fn.getscriptinfo)
    for _, one in ipairs(ok and found or {}) do
      if one.sid == sid then
        return one.name
      end
    end
  end
end

-- <Space>f, but \f and not <Bslash>f
local function name(raw)
  return (vim.fn.keytrans(raw):gsub("<Bslash>", "\\"):gsub("<Bar>", "|"))
end

local function same(a, b)
  return (a.rhs or "") == (b.rhs or "") and a.callback == b.callback
end

--- Every key that works now, with the place that set it.
function M.maps(buffer)
  local out = {}
  local function add(list, mode, local_to)
    for _, map in ipairs(list) do
      -- <Plug> and <SNR> are names between plugins, nobody can press them
      if not map.lhs:find("^<Plug>") and not map.lhs:find("^<SNR>") and not map.lhs:find("^<[Pp]lug") then
        local raw = map.lhsraw or watch.raw(map.lhs)
        local one = { mode = mode, lhs = map.lhs, raw = raw, buffer = local_to, rhs = map.rhs, callback = map.callback, desc = map.desc, nowait = map.nowait == 1 }
        for i = #watch.history, 1, -1 do
          local h = watch.history[i]
          if h.buffer == local_to and h.raw == raw and vim.tbl_contains(h.modes, mode) then
            one.file, one.line = h.what == "set" and h.file or nil, h.what == "set" and h.line or nil
            break
          end
        end
        if not one.file then
          one.file, one.line = script(map.sid), map.lnum
        end
        if not one.file and map.callback then
          local info = debug.getinfo(map.callback, "S")
          if info.source:sub(1, 1) == "@" then
            one.file, one.line = info.source:sub(2), info.linedefined
          end
        end
        one.place = M.place(one.file, one.line)
        if not one.file and watch.before[mode .. raw] == (map.rhs or map.callback or "") then
          one.place = { owner = "Neovim" }
        end
        table.insert(out, one)
      end
    end
  end
  for _, mode in ipairs({ "n", "x", "s", "o", "i", "c", "t" }) do
    add(vim.api.nvim_get_keymap(mode), mode, nil)
    add(vim.api.nvim_buf_get_keymap(buffer, mode), mode, buffer)
  end
  return out
end

-- One line for n, x and o instead of three
local function gather(list, key)
  local seen, out = {}, {}
  for _, one in ipairs(list) do
    local id = key(one)
    if seen[id] then
      if not vim.tbl_contains(seen[id].modes, one.mode) then
        table.insert(seen[id].modes, one.mode)
      end
    else
      one.modes = { one.mode }
      seen[id] = one
      table.insert(out, one)
    end
  end
  table.sort(out, function(a, b)
    if a.lhs ~= b.lhs then
      return a.lhs < b.lhs
    end
    return table.concat(a.modes) < table.concat(b.modes)
  end)
  return out
end

--- Two places wanted the same key, and only the last one has it.
function M.taken()
  local now, out = {}, {}
  for _, h in ipairs(watch.history) do
    for _, mode in ipairs(h.modes) do
      local id = mode .. "\0" .. (h.buffer or "") .. "\0" .. h.raw
      local before = now[id]
      if h.what == "del" then
        now[id] = nil
      else
        if before and not same(before, h) and before.file and h.file then
          local from, to = M.place(before.file, before.line), M.place(h.file, h.line)
          -- What Neovim brings is made to be replaced
          if from.owner ~= "Neovim" and before.file .. before.line ~= h.file .. h.line then
            table.insert(out, { mode = mode, lhs = h.lhs, raw = h.raw, from = from, to = to, old = before.desc or before.rhs, new = h.desc or h.rhs })
          end
        end
        now[id] = h
      end
    end
  end
  return gather(out, function(o)
    return table.concat({ o.raw, o.from.short or "", o.to.short or "" }, "\0")
  end)
end

--- Keys that have to wait, because a longer one starts the same way.
--- When one plugin has all of them, like gc and gcc, that is on purpose (meant).
function M.slow(maps)
  local out = {}
  local by_mode = {}
  for _, map in ipairs(maps) do
    by_mode[map.mode] = by_mode[map.mode] or {}
    table.insert(by_mode[map.mode], map)
  end
  for _, list in pairs(by_mode) do
    table.sort(list, function(a, b)
      return a.raw < b.raw
    end)
    for i, map in ipairs(list) do
      local longer, meant = {}, map.place.owner ~= "your config" and map.place.owner ~= "somebody"
      for j = i + 1, #list do
        local other = list[j]
        if other.raw:sub(1, #map.raw) ~= map.raw then
          break
        end
        if #other.raw > #map.raw and not vim.tbl_contains(longer, other.lhs) then
          table.insert(longer, other.lhs)
          meant = meant and other.place.owner == map.place.owner
        end
      end
      if #longer > 0 and not map.nowait then
        table.insert(out, { mode = map.mode, lhs = map.lhs, raw = map.raw, longer = longer, meant = meant, place = map.place, what = map.desc or map.rhs })
      end
    end
  end
  return gather(out, function(o)
    return table.concat({ o.raw, o.place.short or "", table.concat(o.longer, " ") }, "\0")
  end)
end

--- <leader> means what mapleader is at that moment. Set it later, and the key is lost.
function M.leader()
  local out, seen = {}, {}
  for _, h in ipairs(watch.history) do
    for _, which in ipairs({ "leader", "localleader" }) do
      local now = vim.g["map" .. which] or "\\"
      if h.what == "set" and h[which] and h[which] ~= now then
        local id = h.lhs .. (h.file or "") .. (h.line or "")
        if not seen[id] then
          seen[id] = true
          table.insert(out, { mode = h.modes[1], modes = h.modes, lhs = h.lhs, was = name(h.raw), key = name(now), name = "map" .. which, place = M.place(h.file, h.line), what = h.desc or h.rhs })
        end
      end
    end
  end
  return out
end

--- Useful keys of Neovim that somebody covers.
function M.covered(maps)
  local out, builtin = {}, require("whomapped.builtin")
  local raw = {}
  for mode, keys in pairs(builtin) do
    raw[mode] = {}
    for lhs, what in pairs(keys) do
      raw[mode][watch.raw(lhs)] = what
    end
  end
  for _, map in ipairs(maps) do
    local what = raw[map.mode] and raw[map.mode][map.raw]
    if what and map.place.owner ~= "Neovim" then
      table.insert(out, { mode = map.mode, lhs = map.lhs, raw = map.raw, lost = what, place = map.place, what = map.desc or map.rhs, buffer = map.buffer })
    end
  end
  return gather(out, function(o)
    return table.concat({ o.raw, o.mode, o.place.short or "" }, "\0")
  end)
end

--- Everything about one key: who set it, in order, and what works now.
function M.key(lhs, buffer)
  local raw, story = watch.raw(lhs), {}
  for _, h in ipairs(watch.history) do
    if h.raw == raw and (h.buffer == nil or h.buffer == buffer) then
      table.insert(story, { modes = h.modes, gone = h.what == "del", place = M.place(h.file, h.line), what = h.desc or h.rhs, buffer = h.buffer })
    end
  end
  local now = vim.tbl_filter(function(map)
    return map.raw == raw
  end, M.maps(buffer))
  -- Set by Vimscript, or before whomapped started
  if #story == 0 then
    local set = gather(vim.deepcopy(now), function(o)
      return (o.place.short or "") .. (o.buffer or "")
    end)
    for _, map in ipairs(set) do
      table.insert(story, { modes = map.modes, place = map.place, what = map.desc or map.rhs, buffer = map.buffer })
    end
  end
  local builtin = {}
  for mode, keys in pairs(require("whomapped.builtin")) do
    for key, what in pairs(keys) do
      if watch.raw(key) == raw then
        builtin[mode] = what
      end
    end
  end
  return { lhs = name(raw), story = story, now = now, builtin = builtin }
end

function M.all(buffer)
  local maps = M.maps(buffer)
  return { count = #maps, taken = M.taken(), slow = M.slow(maps), leader = M.leader(), covered = M.covered(maps) }
end

return M
