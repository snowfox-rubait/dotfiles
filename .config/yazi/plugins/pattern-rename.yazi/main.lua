-- pattern-rename.yazi -- GUI-style batch rename for Yazi.
-- Bound to `R` in keymap.toml; native `r` (inline / $EDITOR bulk rename) is untouched.
--
-- Operates on selected files, else the hovered file. Targets are sorted by
-- name (plain string sort) so numbering is deterministic. All operations act
-- on the stem (name without extension) except numbering, which builds the
-- whole new name from a pattern. Nothing is renamed until the full batch
-- validates and the preview is confirmed; renames go through temporary names
-- so swaps (a->b, b->a) work.

local M = {}

-- ---------- pure logic (unit-testable under plain lua) ----------

-- Split "archive.tar.gz" -> "archive.tar", ".gz". Hidden files (".bashrc")
-- have no extension. Extension includes the dot, "" when absent.
function M.split_name(name)
	local stem, ext = name:match("^(.+)(%.[^%.]+)$")
	if stem and stem ~= "" then
		return stem, ext
	end
	return name, ""
end

local function plain_replace(s, find, repl)
	local out, i = {}, 1
	while true do
		local a, b = s:find(find, i, true)
		if not a then
			out[#out + 1] = s:sub(i)
			break
		end
		out[#out + 1] = s:sub(i, a - 1)
		out[#out + 1] = repl
		i = b + 1
	end
	return table.concat(out)
end
M.plain_replace = plain_replace

local function title_case(s)
	return (s:lower():gsub("(%a)([%w']*)", function(a, b)
		return a:upper() .. b
	end))
end

-- names: list of file names. op/params per operation.
-- Returns list of new names, or nil + error message.
function M.transform(names, op, params)
	params = params or {}
	local out = {}
	for idx, name in ipairs(names) do
		local stem, ext = M.split_name(name)
		if op == "numbering" then
			local n = (params.start or 1) + idx - 1
			local new = params.pattern
			new = new:gsub("{n:(%d+)}", function(w)
				return string.format("%0" .. tonumber(w) .. "d", n)
			end)
			new = plain_replace(new, "{n}", tostring(n))
			new = plain_replace(new, "{name}", stem)
			new = plain_replace(new, "{ext}", ext)
			out[idx] = new
		elseif op == "prefix" then
			out[idx] = params.text .. stem .. ext
		elseif op == "suffix" then
			out[idx] = stem .. params.text .. ext
		elseif op == "replace" then
			if params.find == "" then
				return nil, "Find text is empty"
			end
			out[idx] = plain_replace(stem, params.find, params.repl) .. ext
		elseif op == "case" then
			local s
			if params.mode == "lower" then
				s = stem:lower()
			elseif params.mode == "upper" then
				s = stem:upper()
			else
				s = title_case(stem)
			end
			out[idx] = s .. ext
		else
			return nil, "Unknown operation: " .. tostring(op)
		end
	end
	return out
end

-- entries: list of { dir=, name=, new_name= } (only changed entries).
-- exists_fn(full_path) -> boolean.
-- Returns list of problem strings (empty when the batch is safe).
function M.validate(entries, exists_fn)
	local problems = {}
	local sources, seen = {}, {}
	for _, e in ipairs(entries) do
		sources[e.dir .. "/" .. e.name] = true
	end
	for _, e in ipairs(entries) do
		local dst = e.dir .. "/" .. e.new_name
		if e.new_name == "" or e.new_name == "." or e.new_name == ".." or e.new_name:find("/", 1, true) then
			problems[#problems + 1] = string.format("Invalid name: %q", e.new_name)
		elseif seen[dst] then
			problems[#problems + 1] = string.format("Duplicate target: %s", e.new_name)
		elseif exists_fn(dst) and not sources[dst] then
			problems[#problems + 1] = string.format("Already exists: %s", e.new_name)
		end
		seen[dst] = true
	end
	return problems
end

-- ---------- Yazi glue ----------

local function notify(content, level)
	ya.notify({ title = "Pattern rename", content = content, timeout = 6, level = level or "info" })
end

local get_targets
if ya and ya.sync then
	get_targets = ya.sync(function()
		local tab, paths = cx.active, {}
		for _, u in pairs(tab.selected) do
			paths[#paths + 1] = tostring(u.url)
		end
		if #paths == 0 and tab.current.hovered then
			paths[1] = tostring(tab.current.hovered.url)
		end
		return paths
	end)
end

local function prompt(title, value)
	local v, event = ya.input({
		pos = { "top-center", y = 3, w = 60 },
		title = title,
		value = value or "",
	})
	if event ~= 1 then
		return nil
	end
	return v
end

local function ask_operation()
	local cand = ya.which({
		cands = {
			{ on = "n", desc = "Numbering" },
			{ on = "p", desc = "Add prefix" },
			{ on = "s", desc = "Add suffix" },
			{ on = "f", desc = "Find / replace" },
			{ on = "c", desc = "Change case" },
		},
	})
	if not cand then
		return nil
	end
	if cand == 1 then
		local pattern = prompt("Pattern ({name} {n} {n:03} {ext}):", "{name}-{n:03}{ext}")
		if not pattern or pattern == "" then
			return nil
		end
		local start_s = prompt("Start numbering at:", "1")
		if start_s == nil then
			return nil
		end
		local start = tonumber(start_s)
		if not start or start % 1 ~= 0 then
			notify("Start must be a whole number", "error")
			return nil
		end
		return "numbering", { pattern = pattern, start = start }
	elseif cand == 2 then
		local text = prompt("Prefix:")
		if text == nil then
			return nil
		end
		return "prefix", { text = text }
	elseif cand == 3 then
		local text = prompt("Suffix (before extension):")
		if text == nil then
			return nil
		end
		return "suffix", { text = text }
	elseif cand == 4 then
		local find = prompt("Find (plain text, in name without extension):")
		if find == nil then
			return nil
		end
		if find == "" then
			notify("Find text is empty, aborted", "warn")
			return nil
		end
		local repl = prompt("Replace with:")
		if repl == nil then
			return nil
		end
		return "replace", { find = find, repl = repl }
	else
		local mode = ya.which({
			cands = {
				{ on = "l", desc = "lowercase" },
				{ on = "u", desc = "UPPERCASE" },
				{ on = "t", desc = "Title Case" },
			},
		})
		if not mode then
			return nil
		end
		return "case", { mode = ({ "lower", "upper", "title" })[mode] }
	end
end

local function exists(path)
	local cha = fs.cha(Url(path))
	return cha ~= nil
end

local function entry_inner()
	-- Flush any visual-mode range into the selection before reading it.
	ya.emit("escape", { visual = true })
	ya.sleep(0.1)

	local paths = get_targets()
	if #paths == 0 then
		notify("No file selected or hovered", "warn")
		return
	end

	local entries = {}
	for _, p in ipairs(paths) do
		local dir, name = p:match("^(.*)/([^/]+)$")
		if dir and name then
			entries[#entries + 1] = { dir = dir, name = name, src = p }
		end
	end
	table.sort(entries, function(a, b)
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.src < b.src
	end)

	local op, params = ask_operation()
	if not op then
		return
	end

	local names = {}
	for i, e in ipairs(entries) do
		names[i] = e.name
	end
	local new_names, err = M.transform(names, op, params)
	if not new_names then
		notify(err, "error")
		return
	end

	local changed = {}
	for i, e in ipairs(entries) do
		if new_names[i] ~= e.name then
			e.new_name = new_names[i]
			e.dst = e.dir .. "/" .. e.new_name
			changed[#changed + 1] = e
		end
	end
	if #changed == 0 then
		notify("No names would change")
		return
	end

	local problems = M.validate(changed, exists)
	if #problems > 0 then
		notify("Aborted, nothing renamed:\n" .. table.concat(problems, "\n"), "error")
		return
	end

	local lines = {}
	for i, e in ipairs(changed) do
		if i > 20 then
			lines[#lines + 1] = string.format("... and %d more", #changed - 20)
			break
		end
		lines[#lines + 1] = string.format("%s -> %s", e.name, e.new_name)
	end
	local ok = ya.confirm({
		pos = { "center", w = 90, h = math.min(30, #lines + 4) },
		title = string.format("Rename %d file(s)?", #changed),
		body = table.concat(lines, "\n"),
	})
	if not ok then
		return
	end

	-- Phase 1: move everything to unique temp names in the same directory.
	local stamp = tostring(os.time())
	for i, e in ipairs(changed) do
		local tmp = string.format("%s/.yazi-pattern-rename-%s-%d", e.dir, stamp, i)
		local k = 0
		while exists(tmp) do
			k = k + 1
			tmp = string.format("%s/.yazi-pattern-rename-%s-%d-%d", e.dir, stamp, i, k)
		end
		e.tmp = tmp
	end

	local function rollback(done_phase2)
		local notes = {}
		for _, e in ipairs(changed) do
			if e.state == "done" and not done_phase2 then
				-- leave finished renames alone unless asked
			elseif e.state == "done" then
				local rok = fs.rename(Url(e.dst), Url(e.src))
				notes[#notes + 1] = rok and ("restored " .. e.name) or ("FAILED to restore " .. e.dst)
			elseif e.state == "temp" then
				local rok = fs.rename(Url(e.tmp), Url(e.src))
				notes[#notes + 1] = rok and ("restored " .. e.name) or ("left at temp name " .. e.tmp)
			end
		end
		return notes
	end

	for _, e in ipairs(changed) do
		local rok, rerr = fs.rename(Url(e.src), Url(e.tmp))
		if not rok then
			local notes = rollback(false)
			notify(
				string.format(
					"Failed moving %s to temp name (%s). Rolled back:\n%s",
					e.name,
					tostring(rerr),
					table.concat(notes, "\n")
				),
				"error"
			)
			return
		end
		e.state = "temp"
	end

	-- Phase 2: temp -> final. Destinations are free now (checked + vacated).
	for _, e in ipairs(changed) do
		local rok, rerr = fs.rename(Url(e.tmp), Url(e.dst))
		if not rok then
			local notes = rollback(true)
			notify(
				string.format(
					"Failed renaming %s -> %s (%s). Rollback:\n%s",
					e.name,
					e.new_name,
					tostring(rerr),
					table.concat(notes, "\n")
				),
				"error"
			)
			return
		end
		e.state = "done"
	end

	ya.emit("escape", {})
	notify(string.format("Renamed %d file(s)", #changed))
end


local function entry(self, job)
	local ok, err = pcall(entry_inner, self, job)
	if not ok then
		ya.notify({ title = "Pattern rename", content = "Pattern rename plugin error: " .. tostring(err), timeout = 15, level = "error" })
	end
end

return { entry = entry, _logic = M }
