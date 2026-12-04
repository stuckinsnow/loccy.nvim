local protect = require("loccy.protect")

local M = {}

local function strip_ansi(s)
	return (s or ""):gsub("\27%[[%d;]*[A-Za-z]", "")
end

local function parse_selection(sel)
	local clean = strip_ansi(sel)
	local bufnr = tonumber(clean:match("^%[(%d+)%]"))
	local lnum, col, text = clean:match(":(%d+):(%d+): ?(.*)$")
	if not lnum then
		lnum, text = clean:match(":(%d+): ?(.*)$")
	end
	return bufnr, tonumber(lnum), tonumber(col), text
end

local function find_match(items, to_remove, bufnr, lnum, col, text)
	local trimmed_text = text and vim.trim(text) or nil
	-- Pass 1: exact text + col; Pass 2: trimmed text + col; Pass 3: trimmed text (ignore col)
	for pass = 1, 3 do
		for i, item in ipairs(items) do
			if not to_remove[i] then
				local item_text = strip_ansi((item.text or ""):gsub("\r?\n", " "))
				local buf_ok = (not bufnr or item.bufnr == bufnr)
				local line_ok = (not lnum or item.lnum == lnum)
				local col_ok = (pass == 3 or not col or item.col == col)
				local text_ok
				if not text then
					text_ok = true
				elseif pass == 1 then
					text_ok = (item_text == text)
				else
					text_ok = (vim.trim(item_text) == trimmed_text)
				end
				if buf_ok and line_ok and col_ok and text_ok then
					return i
				end
			end
		end
	end
	return nil
end

local function remove_selected(items, selected, on_remove)
	if not items or #items == 0 or not selected or #selected == 0 then
		return false
	end

	local to_remove = {}
	for _, sel in ipairs(selected) do
		local bufnr, lnum, col, text = parse_selection(sel)
		local idx = find_match(items, to_remove, bufnr, lnum, col, text)
		if idx then
			to_remove[idx] = true
		end
	end

	local indices = {}
	for i in pairs(to_remove) do
		table.insert(indices, i)
	end
	if #indices == 0 then
		return false
	end

	table.sort(indices, function(a, b) return a > b end)
	for _, i in ipairs(indices) do
		table.remove(items, i)
		if on_remove then on_remove(i) end
	end
	return true
end

--- Delete selected item(s) from the quickfix list (for fzf-lua action with `reload = true`).
--- @param selected string[]
function M.delete_qf(selected)
	local info = vim.fn.getqflist({ items = 0, title = 0 })
	local items = info.items or {}
	if remove_selected(items, selected, protect.remove_qf) then
		vim.fn.setqflist({}, "r", { items = items, title = info.title })
	end
end

--- Delete selected item(s) from the location list (for fzf-lua action with `reload = true`).
--- @param selected string[]
function M.delete_loclist(selected)
	local ok, fzf_utils = pcall(require, "fzf-lua.utils")
	local winid = (ok and fzf_utils.CTX and fzf_utils.CTX().winid) or vim.fn.win_getid(vim.fn.winnr("#"))
	if not winid or winid == 0 or not vim.api.nvim_win_is_valid(winid) then
		winid = 0
	end

	local info = vim.fn.getloclist(winid, { items = 0, title = 0 })
	local items = info.items or {}
	if remove_selected(items, selected, protect.remove_loclist) then
		vim.fn.setloclist(winid, {}, "r", { items = items, title = info.title })
	end
end

return M
