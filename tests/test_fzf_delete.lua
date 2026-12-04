-- Verifies loccy fzf_delete_qf parsing edge cases and native :copen <C-x> deletion.
-- Run: nvim --headless -u NONE -l tests/test_fzf_delete.lua

vim.opt.runtimepath:prepend("/mnt/Dev/development/personal/loccy.nvim")

local fzf = require("loccy.fzf")
local commands = require("loccy.commands")

local failures = 0
local function check(name, got, want)
	if got ~= want then
		failures = failures + 1
		print(("FAIL %s\n  got:  %s\n  want: %s"):format(name, vim.inspect(got), vim.inspect(want)))
	else
		print("ok   " .. name)
	end
end

local buf = vim.api.nvim_create_buf(true, false)
vim.api.nvim_buf_set_name(buf, "/tmp/Pet.java")

-- 1. Items with leading spaces, ANSI \27[m reset codes, colons in text, and duplicate lines at different cols
vim.fn.setqflist({}, "r", {
	title = "lg annotations",
	items = {
		{ bufnr = buf, lnum = 3, col = 0, text = "  String breed;" },
		{ bufnr = buf, lnum = 4, col = 2, text = "AI - fix at 12:30: check null" },
		{ bufnr = buf, lnum = 4, col = 15, text = "AI - fix at 12:30: check null" },
		{ bufnr = buf, lnum = 5, col = 0, text = "  trailing spaces  " },
	},
})

-- Delete item 1 (leading spaces + ANSI reset \27[m)
fzf.delete_qf({ string.format("\27[33m[%d]\27[m\194\160Pet.java:\27[32m3\27[m:\27[34m0\27[m:   String breed;", buf) })
local qf1 = vim.fn.getqflist({ items = 0, title = 0 })
check("deleted indented item", #qf1.items, 3)
check("preserved title after delete", qf1.title, "lg annotations")
check("remaining first item is line 4", qf1.items[1].lnum, 4)

-- Delete item with col=15 specifically (text contains :12:30:)
fzf.delete_qf({ string.format("[%d] Pet.java:4:15: AI - fix at 12:30: check null", buf) })
local qf2 = vim.fn.getqflist()
check("deleted specific col item with colons in text", #qf2, 2)
check("kept col=2 item on same line", qf2[1].col, 2)

-- Delete item when fzf-lua trimmed leading/trailing whitespace
fzf.delete_qf({ string.format("[%d] Pet.java:5:0: trailing spaces", buf) })
local qf3 = vim.fn.getqflist()
check("deleted trimmed-text item", #qf3, 1)

-- 2. Native :copen <C-x> deletes current quickfix item and preserves title
commands.setup()
vim.fn.setqflist({}, "r", {
	title = "custom qf",
	items = {
		{ bufnr = buf, lnum = 1, col = 1, text = "first" },
		{ bufnr = buf, lnum = 2, col = 1, text = "second" },
	},
})
vim.cmd("copen")
local map = vim.fn.maparg("<C-x>", "n", false, true)
check("copen binds <C-x>", type(map.callback), "function")
vim.api.nvim_win_set_cursor(0, { 1, 0 })
map.callback()
local qf4 = vim.fn.getqflist({ items = 0, title = 0 })
check("copen <C-x> removed first item", #qf4.items, 1)
check("copen <C-x> left second item", qf4.items[1].text, "second")
check("copen <C-x> preserved title", qf4.title, "custom qf")
vim.cmd("cclose")

print(failures == 0 and "\nall passed" or ("\n" .. failures .. " failed"))
os.exit(failures == 0 and 0 or 1)
