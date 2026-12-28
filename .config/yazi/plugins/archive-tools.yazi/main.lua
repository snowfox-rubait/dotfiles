-- archive-tools.yazi -- compress / extract / list / test archives.
-- Keys (keymap.toml, e prefix): e c compress, e x extract to folder,
-- e X extract here, e l list in pager, e t test integrity.
--
-- Engines: 7z for 7z/zip (encryption + splitting), GNU tar for the tar
-- family. RAR creation is not offered (no `rar` binary; extraction of
-- .rar works via 7z). Passwords are NEVER passed as arguments: the
-- plugin passes a bare `-p` and 7z prompts on the terminal, which is
-- handed over (UI hidden, inherited stdio) for every compress/extract
-- so prompts and progress bars work and Ctrl-C cancels.
-- Requires: 7z (Arch pkg 7zip), tar, zstd/xz/gzip/bzip2 for tar formats.

local M = {}

-- ---------- pure logic (unit-testable under plain lua) ----------

function M.split_path(path)
	local dir, name = path:match("^(.*)/([^/]+)$")
	if dir then
		if dir == "" then
			dir = "/"
		end
		return dir, name
	end
	return "", path
end

function M.split_name(name)
	local stem, ext = name:match("^(.+)(%.[^%.]+)$")
	if stem and stem ~= "" then
		return stem, ext
	end
	return name, ""
end

-- Archive name typed by the user (no extension). Returns name or nil.
function M.validate_name(s)
	if type(s) ~= "string" then
		return nil
	end
	s = s:match("^%s*(.-)%s*$")
	if s == "" or s:find("/") or s:sub(1, 1) == "-" or s == "." or s == ".." then
		return nil
	end
	return s
end

-- Split size: "" -> nil (no split). "100m"/"2g"/"500k"/"1048576" -> the
-- normalized string for 7z -v. Invalid -> false.
function M.validate_split(s)
	if type(s) ~= "string" then
		return false
	end
	s = s:match("^%s*(.-)%s*$"):lower()
	if s == "" then
		return nil
	end
	local num, unit = s:match("^([0-9]+)([bkmg]?)$")
	if not num or tonumber(num) == 0 then
		return false
	end
	return num .. unit
end

M.FORMATS = { "7z", "zip", "tar.zst", "tar.xz", "tar.gz", "tar.bz2", "tar" }

function M.supports_encryption(format)
	return format == "7z" or format == "zip"
end

function M.supports_split(format)
	return format == "7z" or format == "zip"
end

function M.dest_filename(name, format)
	return name .. "." .. format
end

-- First file that will appear on disk (volume 1 when splitting).
function M.first_output(name, format, split)
	local dest = M.dest_filename(name, format)
	if split then
		return dest .. ".001"
	end
	return dest
end

-- True when `filename` is the destination archive or one of its volumes
-- (name.7z, name.7z.001, name.7z.002, ...). Used for collision checks:
-- `7z a` APPENDS to an existing archive, so collisions must be explicit.
function M.is_collision_file(filename, name, format)
	local dest = M.dest_filename(name, format)
	if filename == dest then
		return true
	end
	local prefix = dest .. "."
	if filename:sub(1, #prefix) == prefix then
		local rest = filename:sub(#prefix + 1)
		return rest:match("^%d%d%d$") ~= nil
	end
	return false
end

-- Relative path from cwd to path (both absolute), for clean archive
-- member names. Returns nil when path == cwd.
function M.rel_path(cwd, path)
	local function parts(p)
		local t = {}
		for seg in p:gmatch("[^/]+") do
			t[#t + 1] = seg
		end
		return t
	end
	local c, p = parts(cwd), parts(path)
	local i = 1
	while c[i] and p[i] and c[i] == p[i] do
		i = i + 1
	end
	local out = {}
	for _ = i, #c do
		out[#out + 1] = ".."
	end
	for j = i, #p do
		out[#out + 1] = p[j]
	end
	if #out == 0 then
		return nil
	end
	return table.concat(out, "/")
end

-- Default archive base name: single target -> its stem; else cwd name.
function M.default_name(targets, cwd)
	if #targets == 1 then
		local _, name = M.split_path(targets[1])
		local stem = M.split_name(name)
		return stem
	end
	local _, name = M.split_path(cwd)
	if name == "" then
		return "archive"
	end
	return name
end

local LEVELS_7Z = { 0, 1, 5, 9 } -- store, fast, normal, max
local TAR_PROG = {
	["tar.zst"] = { prog = "zstd", levels = { 1, 3, 10, 19 } },
	["tar.xz"] = { prog = "xz", levels = { 0, 1, 6, 9 } },
	["tar.gz"] = { prog = "gzip", levels = { 1, 1, 6, 9 } },
	["tar.bz2"] = { prog = "bzip2", levels = { 1, 1, 6, 9 } },
}

-- Exact argv for compression. opts: format, name, level (1..4),
-- encryption ("none"|"password"|"header"), split (string|nil),
-- targets (relative paths). Returns argv table, or nil + reason when
-- the combination is refused (tar + encryption, tar + split,
-- header encryption on non-7z).
function M.compress_argv(opts)
	local format, level = opts.format, opts.level or 3
	local enc = opts.encryption or "none"
	local dest = M.dest_filename(opts.name, format)
	if enc ~= "none" and not M.supports_encryption(format) then
		return nil, format .. " cannot be encrypted; use 7z (wrap the tar in 7z if needed)"
	end
	if enc == "header" and format ~= "7z" then
		return nil, "header encryption is 7z-only"
	end
	if opts.split and not M.supports_split(format) then
		return nil, "splitting is supported for 7z/zip only, not " .. format
	end
	local argv
	if format == "7z" or format == "zip" then
		argv = { "7z", "a", "-t" .. format, "-mx=" .. LEVELS_7Z[level], "-snl" }
		if format == "zip" and enc ~= "none" then
			argv[#argv + 1] = "-mem=AES256"
		end
		if enc == "header" then
			argv[#argv + 1] = "-mhe=on"
		end
		if enc ~= "none" then
			argv[#argv + 1] = "-p" -- bare: 7z prompts on the terminal
		end
		if opts.split then
			argv[#argv + 1] = "-v" .. opts.split
		end
	else
		argv = { "tar", "-cf", dest }
		local tp = TAR_PROG[format]
		if tp then
			argv[#argv + 1] = "-I"
			argv[#argv + 1] = tp.prog .. " -" .. tp.levels[level]
		end
		argv[#argv + 1] = "--"
		for _, t in ipairs(opts.targets) do
			argv[#argv + 1] = t
		end
		return argv
	end
	argv[#argv + 1] = "--"
	argv[#argv + 1] = dest
	for _, t in ipairs(opts.targets) do
		argv[#argv + 1] = t
	end
	return argv
end

-- Classify an archive filename. Returns family, stem, volume_number:
-- family "7z"|"zip"|"rar"|"tar"|"iso"|"other"|nil(unknown),
-- stem = name without archive extension(s), volume_number for
-- name.7z.001-style split parts (nil when not a volume).
function M.archive_family(filename)
	local lower = filename:lower()
	local base, vol = lower:match("^(.-)%.(%d%d%d)$")
	local stem_source = filename
	if base and (base:match("%.7z$") or base:match("%.zip$") or base:match("%.rar$")) then
		stem_source = filename:sub(1, #filename - 4)
		local fam = base:match("%.(%w+)$")
		local stem = stem_source:sub(1, #stem_source - #fam - 1)
		return fam, stem, tonumber(vol)
	end
	for _, ext in ipairs({ ".tar.gz", ".tar.bz2", ".tar.xz", ".tar.zst", ".tar.lz4", ".tgz", ".tbz2", ".txz" }) do
		if lower:sub(-#ext) == ext then
			return "tar", filename:sub(1, #filename - #ext), nil
		end
	end
	if lower:match("%.tar$") then
		return "tar", filename:sub(1, #filename - 4), nil
	end
	local stem, ext = M.split_name(filename)
	ext = ext:lower()
	local map = {
		[".7z"] = "7z", [".zip"] = "zip", [".rar"] = "rar", [".iso"] = "iso",
		[".cab"] = "other", [".arj"] = "other", [".lzh"] = "other",
		[".gz"] = "other", [".xz"] = "other", [".zst"] = "other", [".bz2"] = "other",
	}
	if map[ext] then
		return map[ext], stem, nil
	end
	return nil, stem, nil
end

function M.extract_argv(path, destdir, family)
	if family == "tar" then
		return { "tar", "-xf", path, "-C", destdir }
	end
	return { "7z", "x", "-o" .. destdir, "--", path }
end

function M.list_argv(path, family)
	if family == "tar" then
		return { "tar", "-tvf", path }
	end
	return { "7z", "l", "--", path }
end

function M.test_argv(path, family)
	if family == "tar" then
		return { "tar", "-tf", path }
	end
	return { "7z", "t", "--", path }
end

-- ---------- Yazi glue ----------

local function notify(content, level, timeout)
	ya.notify({ title = "Archive", content = content, timeout = timeout or 6, level = level or "info" })
end

local get_state
if ya and ya.sync then
	get_state = ya.sync(function()
		local tab, paths = cx.active, {}
		for _, u in pairs(tab.selected) do
			paths[#paths + 1] = tostring(u.url)
		end
		if #paths == 0 and tab.current.hovered then
			paths[1] = tostring(tab.current.hovered.url)
		end
		return { paths = paths, cwd = tostring(tab.current.cwd) }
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

local function exists(path)
	return fs.cha(Url(path)) ~= nil
end

-- Run argv with the terminal handed over (password prompts, progress).
-- Optional cwd via a sh wrapper that execs argv untouched ("$@").
local function run_terminal(argv, cwd)
	-- Yazi's blocking shell action owns the TTY (password prompts, pager).
	-- ui.hide() hangs in tmux/pty-driven Yazi on 26.9.1 (builtin fzf too),
	-- and inherited stdio races Yazi's own stdin reader, so neither works.
	-- Completion/exit code come back via a sentinel file we poll.
	local sentinel = string.format("/tmp/yazi-archive-%d-%d.status", os.time(), math.random(100000, 999999))
	local parts = {}
	if cwd then
		parts[#parts + 1] = "cd " .. ya.quote(cwd) .. " &&"
	end
	for _, a in ipairs(argv) do
		parts[#parts + 1] = ya.quote(a)
	end
	local command = table.concat(parts, " ")
		.. "; echo $? > " .. ya.quote(sentinel)
	-- Shell action splats %s/%h/... in the command; double literal %.
	command = command:gsub("%%", "%%%%")
	ya.emit("shell", { command, block = true })
	while true do
		if fs.cha(Url(sentinel)) then
			local out = Command("cat"):arg(sentinel):output()
			Command("rm"):arg({ "-f", sentinel }):output()
			local code = out and tonumber((out.stdout or ""):match("%d+")) or nil
			if code == nil then
				return false, "no exit status"
			end
			return code == 0, code
		end
		ya.sleep(0.2)
	end
end

local function capture(argv)
	local cmd = Command(argv[1])
	for i = 2, #argv do
		cmd = cmd:arg(argv[i])
	end
	local output, err = cmd:output()
	if err or not output then
		return nil
	end
	return output
end

local function human_size(bytes)
	local units = { "B", "KiB", "MiB", "GiB", "TiB" }
	local n, i = bytes, 1
	while n >= 1024 and i < #units do
		n, i = n / 1024, i + 1
	end
	return string.format("%.1f %s", n, units[i])
end

local function compress(state)
	local targets = state.paths
	if #targets == 0 then
		notify("Nothing selected or hovered", "warn")
		return
	end
	local rel = {}
	for _, p in ipairs(targets) do
		local r = M.rel_path(state.cwd, p)
		if not r then
			notify("Cannot archive the current directory itself", "error")
			return
		end
		if r:sub(1, 1) == "-" then
			r = "./" .. r
		end
		rel[#rel + 1] = r
	end

	local name = prompt("Archive name (no extension):", M.default_name(targets, state.cwd))
	if name == nil then
		return
	end
	name = M.validate_name(name)
	if not name then
		notify("Invalid archive name (empty, contains /, or starts with -)", "error")
		return
	end

	local fmt_cands = {
		{ on = "7", desc = "7z (encryption + split)" },
		{ on = "z", desc = "zip (encryption + split)" },
		{ on = "s", desc = "tar.zst" },
		{ on = "x", desc = "tar.xz" },
		{ on = "g", desc = "tar.gz" },
		{ on = "b", desc = "tar.bz2" },
		{ on = "t", desc = "tar (no compression)" },
	}
	local fc = ya.which({ cands = fmt_cands })
	if not fc then
		return
	end
	local format = M.FORMATS[fc]

	local encryption = "none"
	if M.supports_encryption(format) then
		local cands = {
			{ on = "n", desc = "No encryption" },
			{ on = "p", desc = "Password (AES-256)" },
		}
		if format == "7z" then
			cands[#cands + 1] = { on = "h", desc = "Password + header encryption" }
		end
		local ec = ya.which({ cands = cands })
		if not ec then
			return
		end
		encryption = ({ "none", "password", "header" })[ec]
	end

	local split_input = prompt("Split volume size (e.g. 100m, 2g; empty = no split):", "")
	if split_input == nil then
		return
	end
	local split = M.validate_split(split_input)
	if split == false then
		notify("Invalid split size: " .. split_input .. " (use e.g. 100m, 2g, 500k)", "error")
		return
	end

	local lc = ya.which({
		cands = {
			{ on = "s", desc = "Store / fastest" },
			{ on = "f", desc = "Fast" },
			{ on = "n", desc = "Normal" },
			{ on = "m", desc = "Maximum (slow)" },
		},
	})
	if not lc then
		return
	end

	local argv, refusal = M.compress_argv({
		format = format, name = name, level = lc,
		encryption = encryption, split = split, targets = rel,
	})
	if not argv then
		notify(refusal, "error")
		return
	end

	-- Collision: 7z appends to existing archives, tar overwrites.
	-- Both must be explicit.
	local listing = capture({ "ls", "-a", state.cwd })
	local collisions = {}
	if listing then
		for line in listing.stdout:gmatch("[^\n]+") do
			if M.is_collision_file(line, name, format) then
				collisions[#collisions + 1] = line
			end
		end
	end
	if #collisions > 0 then
		local ok = ya.confirm({
			pos = { "center", w = 70, h = 12 },
			title = "Overwrite existing archive?",
			body = "These files exist and will be deleted first:\n  "
				.. table.concat(collisions, "\n  "),
		})
		if not ok then
			notify("Aborted; existing archive kept")
			return
		end
		local rm = { "rm", "--" }
		for _, f in ipairs(collisions) do
			rm[#rm + 1] = state.cwd .. "/" .. f
		end
		local out = capture(rm)
		if not out or not out.status.success then
			notify("Failed to remove existing archive files", "error")
			return
		end
	end

	local ok, code = run_terminal(argv, state.cwd)
	if not ok then
		notify("Compression failed (exit " .. tostring(code) .. ")", "error", 10)
		return
	end

	local first = state.cwd .. "/" .. M.first_output(name, format, split)
	local size_note = ""
	local st = capture({ "stat", "-c", "%s", first })
	if st and st.status.success then
		size_note = " (" .. human_size(tonumber(st.stdout) or 0)
		if split then
			local ls = capture({ "ls", "-a", state.cwd })
			local vols = 0
			if ls then
				for line in ls.stdout:gmatch("[^\n]+") do
					if M.is_collision_file(line, name, format) then
						vols = vols + 1
					end
				end
			end
			size_note = size_note .. " first volume, " .. vols .. " volume(s) total"
		end
		size_note = size_note .. ")"
	end

	-- Verify unencrypted archives; encrypted would re-prompt for password.
	if encryption == "none" then
		local family = M.archive_family(M.dest_filename(name, format))
		local test = capture(M.test_argv(first, family))
		if test and test.status.success then
			notify("Created " .. M.first_output(name, format, split) .. size_note .. " — verified OK")
		else
			notify("Created but verification FAILED: " .. M.first_output(name, format, split), "error", 10)
		end
	else
		notify("Created encrypted " .. M.first_output(name, format, split) .. size_note
			.. " — not test-verified (would re-prompt for password)")
	end
end

local function archive_targets(state)
	local out, skipped = {}, {}
	for _, p in ipairs(state.paths) do
		local _, name = M.split_path(p)
		local family, stem, vol = M.archive_family(name)
		if not family then
			skipped[#skipped + 1] = name .. " (not a known archive)"
		elseif vol and vol ~= 1 then
			skipped[#skipped + 1] = name .. " (split volume; select the .001 part)"
		else
			out[#out + 1] = { path = p, name = name, family = family, stem = stem }
		end
	end
	return out, skipped
end

local function extract_one(state, a, to_folder)
	local destdir = state.cwd
	if to_folder then
		destdir = state.cwd .. "/" .. a.stem
		if exists(destdir) then
			local ls = capture({ "ls", "-A", destdir })
			if ls and ls.stdout ~= "" then
				local ok = ya.confirm({
					pos = { "center", w = 70, h = 10 },
					title = "Extract into non-empty folder?",
					body = destdir .. " exists and is not empty. Extractor may prompt on overwrite.",
				})
				if not ok then
					return "skip", a.name .. " (destination exists)"
				end
			end
		else
			local mk = capture({ "mkdir", "--", destdir })
			if not mk or not mk.status.success then
				return "fail", a.name .. " (cannot create " .. a.stem .. "/)"
			end
		end
	end
	local ok, code = run_terminal(M.extract_argv(a.path, destdir, a.family))
	if ok then
		return "done", nil
	end
	return "fail", a.name .. " (exit " .. tostring(code) .. ")"
end

local function extract(state, to_folder)
	local archives, skipped = archive_targets(state)
	local done, failed = 0, {}
	for _, a in ipairs(archives) do
		local result, msg = extract_one(state, a, to_folder)
		if result == "done" then
			done = done + 1
		elseif result == "skip" then
			skipped[#skipped + 1] = msg
		else
			failed[#failed + 1] = msg
		end
	end
	local parts = { string.format("Extracted %d archive(s)", done) }
	if #skipped > 0 then
		parts[#parts + 1] = "Skipped: " .. table.concat(skipped, "; ")
	end
	if #failed > 0 then
		parts[#parts + 1] = "Failed: " .. table.concat(failed, "; ")
	end
	notify(table.concat(parts, "\n"), #failed > 0 and "error" or "info", #failed > 0 and 10 or 6)
end

local function list(state)
	local archives, skipped = archive_targets(state)
	if #archives == 0 then
		notify("No archive selected: " .. table.concat(skipped, "; "), "warn")
		return
	end
	local a = archives[1]
	local argv = M.list_argv(a.path, a.family)
	local quoted = {}
	for _, x in ipairs(argv) do
		quoted[#quoted + 1] = ya.quote(x)
	end
	local ok, code = run_terminal({ "sh", "-c", table.concat(quoted, " ") .. " | less -R" })
	if not ok then
		notify("Failed to list archive (exit " .. tostring(code) .. ")", "error")
	end
end

local function test(state)
	local archives, skipped = archive_targets(state)
	local results = {}
	for _, a in ipairs(archives) do
		-- Terminal handover so encrypted archives can prompt.
		local ok = run_terminal(M.test_argv(a.path, a.family))
		results[#results + 1] = a.name .. ": " .. (ok and "OK" or "FAILED")
	end
	if #skipped > 0 then
		results[#results + 1] = "Skipped: " .. table.concat(skipped, "; ")
	end
	if #results == 0 then
		notify("No archive selected", "warn")
		return
	end
	local bad = table.concat(results, "\n"):find("FAILED") ~= nil
	notify(table.concat(results, "\n"), bad and "error" or "info", 10)
end

local function entry_inner(self, job)
	local mode = job and job.args and job.args[1]
	local state = get_state()
	if #state.paths == 0 then
		notify("Nothing selected or hovered", "warn")
		return
	end
	if mode == "compress" then
		compress(state)
	elseif mode == "extract-folder" then
		extract(state, true)
	elseif mode == "extract-here" then
		extract(state, false)
	elseif mode == "list" then
		list(state)
	elseif mode == "test" then
		test(state)
	else
		notify("Unknown mode: " .. tostring(mode), "error")
	end
end

local function entry(self, job)
	local ok, err = pcall(entry_inner, self, job)
	if not ok then
		notify("Archive plugin error: " .. tostring(err), "error", 15)
	end
end

return { entry = entry, _logic = M }
