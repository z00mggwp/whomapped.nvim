if vim.g.loaded_keythief then
  return
end
vim.g.loaded_keythief = true

vim.api.nvim_create_user_command("Keythief", function(o)
  require("keythief").open(o.args)
end, { nargs = "?", desc = "Show who took which key" })
