-- General editor options

vim.g.mapleader = " "

vim.o.swapfile = false -- Do not use a swapfile for the buffer
vim.o.fileencodings = "ucs-bom,utf-8,cp1251,koi8-r"

vim.o.number = true -- Print the line number in front of each line
vim.o.relativenumber = true -- Show the line number relative to the line with the cursor in front of each line
vim.o.numberwidth = 2 -- Minimal number of columns to use for the line number

vim.o.expandtab = true -- Use the appropriate number of spaces to insert a Tab
vim.o.tabstop = 2 -- Defines the column multiple used to display the Horizontal Tab character
vim.o.softtabstop = 2 -- Create soft tab stops, separated by 'softtabstop' number of columns
vim.o.autoindent = true -- Copy indent from current line when starting a new line
vim.o.smartindent = true -- Do smart autoindenting when starting a new line
vim.o.virtualedit = "insert" -- Keep virtual column on empty lines in Insert mode without inserting spaces
vim.o.shiftwidth = 2 -- Number of columns that make up one level of (auto)indentation
vim.o.shiftround = true -- Round indent to multiple of 'shiftwidth'

vim.o.wrap = false -- When off lines will not wrap and only part of long lines will be displayed
vim.o.scrolloff = 8 -- Minimal number of screen lines to keep above and below the cursor

vim.o.ignorecase = true -- Ignore case in search patterns
vim.o.smartcase = true -- Override the 'ignorecase' option if the search pattern contains upper case characters

vim.o.inccommand = "nosplit" -- Shows the effects of a command incrementally in the buffer

vim.o.splitright = true
vim.o.splitbelow = true

vim.o.completeopt = "fuzzy,menuone,noinsert,popup" -- Options for Insert mode completion

vim.o.keymap = "russian-jcukenwin"
vim.o.iminsert = 0
vim.o.imsearch = 0

-- Appearance

vim.o.termguicolors = true
vim.o.cursorline = true
vim.o.colorcolumn = "120"
vim.o.list = true
-- Render tabs as a line ending with a tabstop arrow
vim.o.listchars = "multispace:·,lead:·,trail:·,tab:──▸,nbsp:+"
vim.o.pumborder = "single"
vim.o.winborder = "single"
-- Pseudo-transparency for popup/dropdown menus and floating windows
vim.o.pumblend = 10
vim.o.winblend = 10
