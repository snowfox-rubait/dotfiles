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
	{ on = "D", tag = "DateTimeOriginal", desc = "DateTimeOriginal (YYYY:MM:DD HH:MM:SS)" },
	{ on = "k", tag = "Keywords", desc = "Keywords" },
	{ on = "m", tag = "Comment", desc = "Comment" },
	{ on = "x", tag = nil, desc = "Custom tag name..." },
}

local function notify(content, level)
	ya.notify({ title = "Metadata", content = content, timeout = 6, level = level or "info" })
end

local get_targets = ya.sync(function()
	local tab, paths = cx.active, {}
	for _, u in pairs(tab.selected) do
		paths[#paths + 1] = tostring(u)
	end
	if #paths == 0 and tab.current.hovered then
		paths[1] = tostring(tab.current.hovered.url)
	end
	return paths
end)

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

local function view(paths)
	local hide = (ui and ui.hide) or ya.hide
	local permit = hide()
	local args = { "-c", 'exiftool "$@" | less -R', "metadata-view" }
	for _, p in ipairs(paths) do
		args[#args + 1] = p
	end
	local status, err = Command("sh")
		:arg(args)
		:stdin(Command.INHERIT)
		:stdout(Command.INHERIT)
		:stderr(Command.INHERIT)
		:status()
	permit:drop()
	if err or not status then
		notify("Failed to open metadata pager: " .. tostring(err), "error")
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

local function entry(self, job)
	local mode = job and job.args and job.args[1]
	ya.emit("escape", { visual = true })
	ya.sleep(0.1)
	local paths = get_targets()
	if #paths == 0 then
		notify("No file selected or hovered", "warn")
		return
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

return { entry = entry }
