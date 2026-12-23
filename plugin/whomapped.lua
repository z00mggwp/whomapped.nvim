if vim.g.loaded_whomapped then
  return
end
vim.g.loaded_whomapped = true

vim.api.nvim_create_user_command("Whomapped", function(o)
  require("whomapped").open(o.args)
end, { nargs = "?", desc = "Show who took which key" })
