-- For the picture in the README: what often goes wrong in a config
vim.keymap.set("n", "<leader>sf", "<cmd>Explore<cr>", { desc = "Show the folder" })
vim.keymap.set("n", "<C-l>", "<cmd>nohlsearch<cr>", { desc = "Clear the search" })
vim.keymap.set("n", "s", "<cmd>write<cr>", { desc = "Save" })
vim.g.mapleader = ","
vim.keymap.set("n", "<leader>w", "<cmd>write<cr>", { desc = "Save" })
vim.keymap.set("n", "<leader>ww", "<cmd>wall<cr>", { desc = "Save all" })
vim.g.mapleader = " "
