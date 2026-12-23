# Contributing

- `watch.lua` writes down who maps a key. It runs in every start of Neovim, so it has to stay small and must never fail.
- `look.lua` finds the problems and returns data.
- `show.lua` draws the window.
- `builtin.lua` is the list of keys that Neovim has itself.

```
nvim --clean -l tests/run.lua
stylua --check .
```

The workflow *Real config* also runs it in kickstart.nvim. When you find a false alarm, please add it to `tests/run.lua`.
