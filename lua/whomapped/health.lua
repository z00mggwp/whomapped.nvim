local M = {}

function M.check()
  local health = vim.health
  health.start("whomapped")
  if require("whomapped.watch").on then
    health.ok("It watches who sets a key")
  else
    health.warn("It does not watch, so it cannot see who had a key before", { 'Put require("whomapped").watch() at the top of your init.lua' })
  end
  local found = require("whomapped").problems()
  for _, o in ipairs(found.leader) do
    health.error(("%s works as %s, because %s was set later (%s)"):format(o.lhs, o.was, o.name, o.place.short or "?"), { "Set vim.g." .. o.name .. " before the first key" })
  end
  for _, o in ipairs(found.taken) do
    health.warn(("%s: %s took %s from %s"):format(table.concat(o.modes, ""), o.to.owner, o.lhs, o.from.owner), { (o.from.short or "?") .. " and " .. (o.to.short or "?") })
  end
  if #found.slow > 0 then
    health.info(("%d keys wait %d ms for a longer one. See :Whomapped"):format(#found.slow, vim.o.timeoutlen))
  end
end

return M
