# keyscoter.nvim

Minimal YAML mapping-key sorting for Neovim.

Given a block mapping such as:

```yaml
ducks:
  northern_pintail:
    common_name: Northern pintail
    scientific_name: Anas acuta

  wood_duck:
    common_name: Wood duck
    scientific_name: Aix sponsa

  common_eider:
    common_name: Common eider
    scientific_name: Somateria mollissima

  mandarin_duck:
    common_name: Mandarin duck
    scientific_name: Aix galericulata
```

`:KeyscoterSort` produces:

```yaml
ducks:
  common_eider:
    common_name: Common eider
    scientific_name: Somateria mollissima

  mandarin_duck:
    common_name: Mandarin duck
    scientific_name: Aix galericulata

  northern_pintail:
    common_name: Northern pintail
    scientific_name: Anas acuta

  wood_duck:
    common_name: Wood duck
    scientific_name: Aix sponsa
```

Each complete mapping entry is moved as a unit, so nested values, comments,
anchors, and sequences stay with their key. The first version intentionally
handles block mappings only; flow mappings and mappings inside sequences are
left untouched.

## Installation

With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "luquor/keyscoter.nvim",
  opts = {},
}
```

The plugin registers YAML filetypes (`yaml`, `yaml.docker-compose`, and
`yaml.ansible`) and creates `:KeyscoterSort`.

## Usage

- `:KeyscoterSort` sorts the shallowest block mappings in the buffer.
- `:%KeyscoterSort` sorts mappings in the supplied range.
- `:KeyscoterSort!` sorts block mappings recursively at every indentation.

The command is also available through Lua:

```lua
local keyscoter = require("keyscoter")

keyscoter.sort({ recursive = true })
```

There is no default keymap. To add one:

```lua
{
  "luquor/keyscoter.nvim",
  opts = {
    keymap = {
      sort = "<leader>ks",      -- :KeyscoterSort
      recursive = "<leader>kS", -- :KeyscoterSort!
    },
  },
}
```

The shorthand `keymap = "<leader>ks"` is also supported and maps only the
non-recursive sort.

## Configuration

```lua
require("keyscoter").setup({
  commands = "KeyscoterSort",
  notify = true,
  case_sensitive = false,
  keymap = false,
})
```