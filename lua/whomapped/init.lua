local M = {}

--- Call this at the top of init.lua, before the plugins.
function M.watch()
  require("whomapped.watch").start()
end

--- What plugin managers call. It only watches from then on, so watch() at the top is better.
function M.setup()
  M.watch()
end

--- Opens the window. With a key, it shows the story of this key.
function M.open(lhs)
  local show = require("whomapped.show")
  if lhs and lhs ~= "" then
    return show.key(lhs)
  end
  return show.problems()
end

--- The same as data, for your own scripts.
function M.problems(buffer)
  return require("whomapped.look").all(buffer or vim.api.nvim_get_current_buf())
end

return M
