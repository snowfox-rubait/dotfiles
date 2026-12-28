-- metadata.yazi -- view/edit file metadata via exiftool.
-- Keys (keymap.toml, M prefix): M v view, M e edit field,
-- M g strip GPS, M x strip all metadata.
--
-- Policy: every write uses -overwrite_original, so exiftool does NOT leave
-- "<file>_original" backups. Flip that here if you want backups back.
-- Requires: exiftool (Arch package perl-image-exiftool), less for the pager.

local FIELDS = {
	{ on = "t", tag = "Title", desc = "Title" },
	{ on = "d", tag = "Description", desc = "Description" },
	{ on = "a", tag = "Artist", desc = "Artist / Author" },
	{ on = "c", tag = "Copyright", desc = "Copyright" },
	{ on = "D", tag = "DateTimeOriginal", desc = "DateTimeOriginal" },
	{ on = "k", tag = "Keywords", desc = "Keywords" },
	{ on = "m", tag = "Comment", desc = "Comment" },
	{ on = "x", tag = nil, desc = "Custom tag name..." },
}


-- Extensions exiftool can write metadata into (conservative set).
-- Edit/strip refuse anything else: writing into a file whose extension
-- does not match a known writable type (e.g. PNG bytes named .haw) is
-- how files become unrecognizable. View is allowed for any file.
local WRITABLE_EXT = {}
for _, e in ipairs({
	"jpg", "jpeg", "png", "tif", "tiff", "webp", "gif", "bmp",
	"heic", "heif", "avif", "jxl", "mp4", "mov", "m4v", "pdf",
	"mp3", "flac", "ogg", "opus", "wav", "m4a",
}) do
	WRITABLE_EXT[e] = true
end

local function writable_ext(path)
	local ext = path:match("%.([^%./]+)$")
	return ext ~= nil and WRITABLE_EXT[ext:lower()] == true
end

-- Split paths into writable / refused (by extension).
local function partition_writable(paths)
	local ok, refused = {}, {}
	for _, path in ipairs(paths) do
		if writable_ext(path) then
			ok[#ok + 1] = path
		else
			refused[#refused + 1] = path
		end
	end
	return ok, refused
end

local function notify(content, level, timeout)
	ya.notify({ title = "Metadata", content = content, timeout = timeout or 6, level = level or "info" })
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

local function have_exiftool()
	local output, err = Command("exiftool"):arg("-ver"):output()
	if err or not output or not output.status.success then
		notify("exiftool not found. Install: pkexec pacman -S perl-image-exiftool", "error")
		return false
	end
	return true
end

-- Run exiftool with args + paths, capture output, notify result.
local function run_exiftool(args, paths, success_msg)
	local cmd = Command("exiftool")
	for _, a in ipairs(args) do
		cmd = cmd:arg(a)
	end
	for _, p in ipairs(paths) do
		cmd = cmd:arg(p)
	end
	local output, err = cmd:output()
	if err or not output then
		notify("Failed to run exiftool: " .. tostring(err), "error")
		return false
	end
	if not output.status.success then
		local msg = (output.stderr ~= "" and output.stderr) or output.stdout
		notify("exiftool failed:\n" .. msg, "error")
		return false
	end
	notify(string.format("%s (%d file(s))", success_msg, #paths))
	return true
end


-- Run a shell command string with Yazi's blocking shell action owning
-- the TTY (password prompts, pager). ui.hide() hangs in tmux/pty Yazi
-- on 26.9.1 and inherited stdio races Yazi's stdin reader. Exit code
-- returns via a sentinel file. Note: blocking shell spawn can lag a
-- few seconds on this build; polling handles it.
local function run_terminal_shell(command, tag)
	local sentinel = string.format("/tmp/yazi-%s-%d-%d.status", tag, os.time(), math.random(100000, 999999))
	command = (command .. "; echo $? > " .. ya.quote(sentinel)):gsub("%%", "%%%%")
	ya.emit("shell", { command, block = true })
	while true do
		if fs.cha(Url(sentinel)) then
			local out = Command("cat"):arg(sentinel):output()
			Command("rm"):arg({ "-f", sentinel }):output()
			local code = out and tonumber((out.stdout or ""):match("%d+")) or nil
			return code == 0, code
		end
		ya.sleep(0.2)
	end
end

local function view(paths)
	local quoted = {}
	for _, path in ipairs(paths) do
		quoted[#quoted + 1] = ya.quote(path)
	end
	local ok, code = run_terminal_shell(
		"exiftool " .. table.concat(quoted, " ") .. " | less -R", "metadata")
	if not ok then
		notify("Failed to open metadata pager (exit " .. tostring(code) .. ")", "error")
	end
end

local function edit(paths)
	local cands = {}
	for _, f in ipairs(FIELDS) do
		cands[#cands + 1] = { on = f.on, desc = f.desc }
	end
	local cand = ya.which({ cands = cands })
	if not cand then
		return
	end
	local tag = FIELDS[cand].tag
	if not tag then
		tag = prompt("Tag name (e.g. XMP:Creator, EXIF:Make):")
		if not tag or tag == "" then
			return
		end
		if not tag:match("^[%w][%w:._%-]*$") then
			notify("Invalid tag name: " .. tag, "error")
			return
		end
	end
	local value = prompt(string.format("Set %s on %d file(s) (empty value deletes the tag):", tag, #paths))
	if value == nil then
		return
	end
	local action = value == "" and ("Deleted " .. tag) or ("Set " .. tag)
	run_exiftool({ "-overwrite_original", "-" .. tag .. "=" .. value }, paths, action)
end

local function strip(paths, gps_only)
	local title = gps_only and "Strip GPS metadata?" or "Strip ALL metadata?"
	local body = gps_only
			and string.format("Remove GPS tags from %d file(s)? This cannot be undone.", #paths)
		or string.format(
			"Remove ALL metadata from %d file(s)?\nEXIF/XMP/IPTC data is unrecoverable after this.",
			#paths
		)
	local ok = ya.confirm({
		pos = { "center", w = 70, h = 8 },
		title = title,
		body = body,
	})
	if not ok then
		return
	end
	local tag_arg = gps_only and "-gps:all=" or "-all="
	run_exiftool({ "-overwrite_original", tag_arg }, paths, gps_only and "GPS stripped" or "All metadata stripped")
end

local function entry_inner(self, job)
	local mode = job and job.args and job.args[1]
	ya.emit("escape", { visual = true })
	ya.sleep(0.1)
	local paths = get_targets()
	if #paths == 0 then
		notify("No file selected or hovered", "warn")
		return
	end
	if mode ~= "view" then
		local ok_paths, refused = partition_writable(paths)
		if #refused > 0 then
			local names = {}
			for _, r in ipairs(refused) do
				names[#names + 1] = r:match("([^/]+)$") or r
			end
			notify("Refusing to write metadata into unknown/unwritable type(s): "
				.. table.concat(names, ", ")
				.. "\nRename to the correct extension first if the content is a known format.",
				"error", 10)
		end
		paths = ok_paths
		if #paths == 0 then
			return
		end
	end
	if not have_exiftool() then
		return
	end
	if mode == "view" then
		view(paths)
	elseif mode == "edit" then
		edit(paths)
	elseif mode == "strip-gps" then
		strip(paths, true)
	elseif mode == "strip-all" then
		strip(paths, false)
	else
		notify("Unknown mode: " .. tostring(mode), "error")
	end
end


local function entry(self, job)
	local ok, err = pcall(entry_inner, self, job)
	if not ok then
		ya.notify({ title = "Metadata", content = "Metadata plugin error: " .. tostring(err), timeout = 15, level = "error" })
	end
end

return { entry = entry, _logic = { writable_ext = writable_ext, partition_writable = partition_writable } }
