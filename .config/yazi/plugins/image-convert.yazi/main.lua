-- image-convert.yazi -- convert images to another format via ImageMagick.
-- Keys (keymap.toml, C prefix): C p png, C j jpg, C w webp, C a avif,
-- C c custom extension (prompted).
--
-- Operates on selected files, else the hovered file. Any source format
-- magick can read is accepted (no extension whitelist); magick failures are
-- reported per file and never abort the batch. Destination is the same
-- directory with the extension swapped. Existing destinations are skipped,
-- never overwritten. Only the first frame/page is converted (input "[0]"),
-- so animated images and PDFs produce exactly one output file. Metadata is
-- preserved (no -strip). Requires: magick (Arch package imagemagick).

local M = {}

-- ---------- pure logic (unit-testable under plain lua) ----------

-- Split "/a/b/photo.jpg" -> "/a/b", "photo.jpg". No directory -> "", name.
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

-- Split "archive.tar.gz" -> "archive.tar", ".gz". Hidden files (".bashrc")
-- have no extension. Extension includes the dot, "" when absent.
function M.split_name(name)
	local stem, ext = name:match("^(.+)(%.[^%.]+)$")
	if stem and stem ~= "" then
		return stem, ext
	end
	return name, ""
end

-- Validate/normalize a target extension: trims space, drops one leading
-- dot, lowercases. Returns the extension, or nil when invalid.
function M.normalize_ext(s)
	if type(s) ~= "string" then
		return nil
	end
	s = s:match("^%s*(.-)%s*$"):gsub("^%.", ""):lower()
	if s:match("^[%w]+$") then
		return s
	end
	return nil
end

-- Destination path for converting src to ext: same dir, stem + "." + ext.
function M.dest_path(src, ext)
	local dir, name = M.split_path(src)
	local stem = M.split_name(name)
	if dir == "" then
		return stem .. "." .. ext
	end
	if dir == "/" then
		return "/" .. stem .. "." .. ext
	end
	return dir .. "/" .. stem .. "." .. ext
end

-- True when src already has the target extension (case-insensitive).
-- jpg and jpeg are different extensions here: photo.jpeg -> photo.jpg
-- is a real conversion, photo.jpg -> jpg is a skip.
function M.already_format(src, ext)
	local _, name = M.split_path(src)
	local _, src_ext = M.split_name(name)
	return src_ext:lower() == "." .. ext
end

-- Classify one target. exists_fn(path) -> boolean.
-- Returns action, dest: action is "convert", "skip-dir", "skip-already"
-- or "skip-exists". Call sequentially per file so a destination created
-- earlier in the batch makes later duplicates skip instead of overwrite.
function M.classify(src, ext, is_dir, exists_fn)
	if is_dir then
		return "skip-dir", nil
	end
	if M.already_format(src, ext) then
		return "skip-already", nil
	end
	local dest = M.dest_path(src, ext)
	if exists_fn(dest) then
		return "skip-exists", dest
	end
	return "convert", dest
end

-- Argument list for: magick <args...>
-- "[0]" pins the first frame/page. JPEG targets flatten alpha onto white
-- (otherwise transparency turns black) and get -quality 90, as do
-- webp/avif. PNG and custom formats get no quality flag.
function M.magick_args(src, dest, ext)
	local args = { src .. "[0]" }
	if ext == "jpg" or ext == "jpeg" then
		args[#args + 1] = "-background"
		args[#args + 1] = "white"
		args[#args + 1] = "-flatten"
	end
	if ext == "jpg" or ext == "jpeg" or ext == "webp" or ext == "avif" then
		args[#args + 1] = "-quality"
		args[#args + 1] = "90"
	end
	args[#args + 1] = dest
	return args
end


-- Parse "magick -list format" output into a set of writable format names
-- (lowercase). Lines look like: "      PNG* PNG       rw-   description".
-- Mode field containing "w" means magick can write it. Unknown extensions
-- (e.g. "haw") are NOT in this set: magick would silently write the source
-- format under the new name, which is exactly what we must refuse.
function M.parse_writable_formats(text)
	local set = {}
	for line in (text or ""):gmatch("[^\n]+") do
		local name, mode = line:match("^%s*(%S+)%s+%S+%s+([rwx%+%-]+)%s")
		if name and mode and mode:find("w", 1, true) then
			set[name:gsub("%*$", ""):lower()] = true
		end
	end
	return set
end

-- Expected "magick identify -format %m" output for a target extension.
local IDENTIFY_ALIAS = {
	jpg = "JPEG", jpeg = "JPEG", tif = "TIFF", tiff = "TIFF",
	ico = "ICO", icon = "ICO",
}
function M.expected_format(ext)
	return IDENTIFY_ALIAS[ext] or ext:upper()
end

function M.format_matches(ext, identify_out)
	local got = (identify_out or ""):match("^%s*(%S+)")
	return got ~= nil and got:upper() == M.expected_format(ext)
end

-- ---------- Yazi glue ----------

local function notify(content, level, timeout)
	ya.notify({ title = "Image convert", content = content, timeout = timeout or 6, level = level or "info" })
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

local function exists(path)
	local cha = fs.cha(Url(path))
	return cha ~= nil
end

local function first_line(s)
	s = (s or ""):match("^%s*(.-)%s*$")
	local line = s:match("^([^\n]*)") or ""
	if #line > 200 then
		line = line:sub(1, 200) .. "..."
	end
	return line
end

local function entry_inner(self, job)
	local mode = job and job.args and job.args[1]
	local ext
	if mode == "custom" then
		local input = prompt("Convert to extension (e.g. tif, bmp, jxl):")
		if input == nil then
			return
		end
		ext = M.normalize_ext(input)
		if not ext then
			notify("Invalid extension: " .. input, "error")
			return
		end
	else
		ext = M.normalize_ext(mode)
		if not ext then
			notify("Unknown format: " .. tostring(mode), "error")
			return
		end
	end

	-- Refuse extensions magick cannot actually write: it would silently
	-- copy the source format under the new name (e.g. PNG bytes in .haw).
	local list_out = Command("magick"):arg({ "-list", "format" }):output()
	local writable = list_out and M.parse_writable_formats(list_out.stdout) or {}
	if not writable[ext] then
		notify(
			"Magick cannot write ." .. ext .. " (unknown format).\n"
				.. "Nothing converted. Try e.g. png, jpg, webp, avif, tif, bmp, jxl.",
			"error", 10)
		return
	end

	-- Flush any visual-mode range into the selection before reading it.
	ya.emit("escape", { visual = true })
	ya.sleep(0.1)
	local paths = get_targets()
	if #paths == 0 then
		notify("No file selected or hovered", "warn")
		return
	end
	table.sort(paths)

	local converted, failures = 0, {}
	local skipped = { exists = 0, already = 0, dir = 0 }
	for _, src in ipairs(paths) do
		local cha = fs.cha(Url(src))
		local action, dest = M.classify(src, ext, cha ~= nil and cha.is_dir or false, exists)
		if action == "skip-dir" then
			skipped.dir = skipped.dir + 1
		elseif action == "skip-already" then
			skipped.already = skipped.already + 1
		elseif action == "skip-exists" then
			skipped.exists = skipped.exists + 1
		else
			local output, err = Command("magick"):arg(M.magick_args(src, dest, ext)):output()
			local _, name = M.split_path(src)
			if err or not output then
				failures[#failures + 1] = name .. ": failed to run magick: " .. tostring(err)
			elseif not output.status.success then
				local msg = first_line(output.stderr ~= "" and output.stderr or output.stdout)
				failures[#failures + 1] = name .. ": " .. (msg ~= "" and msg or "magick failed")
			elseif not exists(dest) then
				failures[#failures + 1] = name .. ": magick reported success but produced no output"
			else
				-- Prove it really converted: identify the output format.
				local id_out = Command("magick")
					:arg({ "identify", "-format", "%m", dest .. "[0]" }):output()
				if id_out and M.format_matches(ext, id_out.stdout) then
					converted = converted + 1
				else
					failures[#failures + 1] = name .. ": output is not really "
						.. M.expected_format(ext) .. " (identify: "
						.. first_line(id_out and id_out.stdout or "?") .. "), removed"
					Command("rm"):arg({ "--", dest }):output()
				end
			end
		end
	end

	local skip_total = skipped.exists + skipped.already + skipped.dir
	local parts = { string.format("Converted %d file(s) to .%s (%s verified)", converted, ext, M.expected_format(ext)) }
	if skip_total > 0 then
		local reasons = {}
		if skipped.exists > 0 then
			reasons[#reasons + 1] = skipped.exists .. " destination exists"
		end
		if skipped.already > 0 then
			reasons[#reasons + 1] = skipped.already .. " already ." .. ext
		end
		if skipped.dir > 0 then
			reasons[#reasons + 1] = skipped.dir .. " directories"
		end
		parts[#parts + 1] = string.format("Skipped %d (%s)", skip_total, table.concat(reasons, ", "))
	end
	if #failures > 0 then
		parts[#parts + 1] = string.format("Failed %d:", #failures)
		for i = 1, math.min(#failures, 3) do
			parts[#parts + 1] = "  " .. failures[i]
		end
		if #failures > 3 then
			parts[#parts + 1] = string.format("  ...and %d more", #failures - 3)
		end
	end
	local level = #failures > 0 and "error" or (converted == 0 and "warn" or "info")
	notify(table.concat(parts, "\n"), level, #failures > 0 and 10 or 6)
end


local function entry(self, job)
	local ok, err = pcall(entry_inner, self, job)
	if not ok then
		ya.notify({ title = "Image convert", content = "Image convert plugin error: " .. tostring(err), timeout = 15, level = "error" })
	end
end

return { entry = entry, _logic = M }
