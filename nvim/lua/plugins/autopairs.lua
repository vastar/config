local npairs = require("nvim-autopairs")
local Rule = require("nvim-autopairs.rule")
local cond = require("nvim-autopairs.conds")

npairs.setup({
  -- Handle <CR> ourselves so Enter never accepts an LSP completion item
  map_cr = false,
})

-- C# raw string literals: """|""" and expand both delimiters when typing more quotes
npairs.add_rule(
  Rule('"""+$', '^"""+', "cs")
    :use_regex(true, '"')
    :replace_endpair(function(opts)
      if opts.next_char:match('^"+') then
        return '"'
      end
      return opts.prev_char:match('"+$') or ""
    end)
    :with_del(cond.none())
)

vim.keymap.set("i", "<CR>", function()
  -- Convert raw K_SPECIAL keycodes (e.g. <Cmd>) to key notation; expr mappings insert them literally otherwise
  local cr = vim.fn.keytrans(require("nvim-autopairs").autopairs_cr())
  if vim.fn.pumvisible() == 1 then
    -- Cancel completion (restore typed prefix) and insert a regular newline
    return "<C-e>" .. cr
  end
  return cr
end, { expr = true, desc = "Insert newline without accepting completion" })
