> **Note:** This project is no longer actively developed. The code and releases stay available.

# whomapped.nvim

[![CI](https://github.com/z00mggwp/whomapped.nvim/actions/workflows/ci.yml/badge.svg)](https://github.com/z00mggwp/whomapped.nvim/actions/workflows/ci.yml)

You press `<leader>sf`, and something else opens. Some plugin took the key, but which one?

Neovim only knows who mapped a key **last**. whomapped remembers everybody, and shows what is wrong with your keys:

![The window with keys that were taken, keys that work with another leader, and keys that wait](docs/window.png)

| It finds | |
| --- | --- |
| **Taken** | Two places map the same key, and only the last one gets it |
| **Lost leader** | A key was mapped before `vim.g.mapleader` was set, so it listens to another key than you think |
| **Slow** | The key waits for `timeoutlen`, because a longer one starts the same way |
| **Covered** | A useful key of Neovim itself that does something else now. Press `a` to see them |

Press Enter on a line to go to the place in your config or in the plugin.

`:Whomapped <leader>sf` tells the story of one key: who mapped it, in which order, and what it does without a mapping.

## Install

It has to start before the other plugins, or it cannot see their keys. With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{ "z00mggwp/whomapped.nvim", lazy = false, priority = 10000, opts = {} }
```

Keys that your `init.lua` maps before lazy.nvim starts are then not seen. To see them too, put this into the first line of `init.lua` once the plugin is installed:

```lua
vim.opt.rtp:prepend(vim.fn.stdpath("data") .. "/lazy/whomapped.nvim")
require("whomapped").watch()
```

With `vim.pack` or another manager, call `require("whomapped").watch()` before the rest.

Neovim 0.9.5 or newer. It has no options, maps no key and does nothing until you call it, apart from writing down who maps what.

## Use

| | |
| --- | --- |
| `:Whomapped` | Show the problems |
| `:Whomapped gd` | The story of one key |
| `:checkhealth whomapped` | The same as a list |
| `require("whomapped").problems()` | The same as data, for example to check your config in CI |

## Good to know

- Keys that only work in one buffer are looked at in the buffer where you call it. They do not take a key away, they only go first there.
- Vimscript plugins map keys without telling Lua. whomapped knows who has such a key now, but not who had it before.
- For keys in the `keys = { }` of lazy.nvim, the place is lazy.nvim, because it maps them. Their `desc` tells which one it is.
- A slow key is not always a mistake. When one plugin has the short and the long key, such as `gc` and `gcc`, it is only shown after `a`.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). [MIT](LICENSE)
