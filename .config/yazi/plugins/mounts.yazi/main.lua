-- mounts.yazi -- mount/unmount/browse GVFS locations (SMB, NFS, SFTP,
-- MTP, encrypted drives, ...) from inside Yazi, wrapping `gio mount`.
-- Written in-house; replaces the deprecated upstream gvfs.yazi.
--
-- Keys (keymap.toml, b prefix): b m mount+jump, b u unmount,
-- b U eject/force, b a/e/r add/edit/remove saved URI,
-- b j jump to mounted, b b jump back, b d discover network services.
--
-- Passwords: `gio mount` runs with the UI hidden and inherited stdio,
-- so its username/password/domain prompts appear in the terminal and
-- GVFS/gnome-keyring offers to remember them. This plugin never sees,
-- passes, or logs a password. Saved URIs live in
-- ~/.config/yazi/mounts.private (mode 0600, NOT in dotfiles) and must
-- never contain a password -- validation rejects user:pass@ URIs.
-- Requires: gio + gvfs backends (gvfs-smb, gvfs-nfs, gvfs-mtp, ...),
-- avahi-browse for b d discovery.

local M = {}

local SCHEMES = {
	smb = true, nfs = true, sftp = true, ssh = true, ftp = true,
	ftps = true, dav = true, davs = true, webdav = true, mtp = true,
	afp = true, gphoto2 = true, afc = true,
}

local PICKER_KEYS = "123456789abcdefghijklmnopqrstuvwxyz"

local function trim(s)
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
M.trim = trim

-- Validate a mount URI. Returns true, or nil + error message.
function M.validate_uri(uri)
	if type(uri) ~= "string" then
		return nil, "not a string"
	end
	uri = trim(uri)
	if uri == "" then
		return nil, "empty URI"
	end
	if uri:find("%s") or uri:find("%c") then
		return nil, "URI contains whitespace/control characters"
	end
	local scheme, rest = uri:match("^([%a][%w+.-]*)://(.+)$")
	if not scheme then
		return nil, "missing scheme:// (e.g. smb://server/share)"
	end
	if not SCHEMES[scheme:lower()] then
		return nil, "unsupported scheme: " .. scheme
	end
	local authority = rest:match("^([^/]*)")
	if not authority or authority == "" then
		return nil, "missing host in URI"
	end
	local userinfo, host = authority:match("^(.*)@(.*)$")
	if userinfo then
		if userinfo:find(":", 1, true) then
			return nil, "URI contains a password (user:pass@) -- remove it, gio/keyring will prompt"
		end
		if userinfo == "" then
			return nil, "empty user in URI"
		end
	else
		host = authority
	end
	if not host or host == "" then
		return nil, "missing host in URI"
	end
	return true
end

-- Parse mounts.private content: one URI per line, # comments, blanks ok.
function M.parse_saved(text)
	local uris = {}
	for line in (text or ""):gmatch("[^\n]*") do
		local t = trim(line)
		if t ~= "" and t:sub(1, 1) ~= "#" then
			uris[#uris + 1] = t
		end
	end
	return uris
end

function M.serialize_saved(uris)
	local lines = {
		"# Saved GVFS mount URIs for mounts.yazi -- one per line.",
		"# NEVER put a password in a URI here; gio/gnome-keyring prompts.",
		"# This file is local-only (mode 0600), not tracked in dotfiles.",
	}
	for _, u in ipairs(uris) do
		lines[#lines + 1] = u
	end
	return table.concat(lines, "\n") .. "\n"
end

local function pct_decode(s)
	return (s:gsub("%%(%x%x)", function(h)
		return string.char(tonumber(h, 16))
	end))
end

function M.file_uri_to_path(uri)
	if type(uri) ~= "string" then
		return nil
	end
	local path = uri:match("^file://[^/]*(/.*)$") or uri:match("^file:(/.*)$")
	if not path then
		return nil
	end
	return pct_decode(path)
end

-- Parse `gio mount -li` output into { drives, volumes, mounts }.
-- Tolerant of missing fields and of standalone Volume/Mount blocks
-- (network mounts appear without a parent drive/volume).
function M.parse_gio(text)
	local drives, volumes, mounts = {}, {}, {}
	local cur_drive, cur_volume, cur_mount = nil, nil, nil

	local function current()
		return cur_mount or cur_volume or cur_drive
	end

	for raw in (text or ""):gmatch("[^\n]*") do
		local line = raw:gsub("\r$", "")
		local indent, kind, name = line:match("^(%s*)(Drive)%(%d+%):%s*(.+)$")
		if not kind then
			indent, kind, name = line:match("^(%s*)(Volume)%(%d+%):%s*(.+)$")
		end
		if kind == "Volume" and indent == "" then
			cur_drive = nil -- standalone volume, no parent drive
		end
		if not kind then
			local mindent, mname, loc = line:match("^(%s*)Mount%(%d+%):%s*(.-)%s*%->%s*(%S+)%s*$")
			if mname then
				if mindent == "" then
					cur_drive, cur_volume = nil, nil -- standalone (network) mount
				end
				kind, name = "Mount", mname
				cur_mount = { name = trim(mname), default_location = loc }
				cur_mount.location = M.file_uri_to_path(loc)
				if cur_volume then
					cur_volume.mount = cur_mount
					cur_mount.volume = cur_volume
				end
				mounts[#mounts + 1] = cur_mount
			end
		end
		if kind == "Drive" then
			cur_drive = { name = trim(name), volumes = {} }
			cur_volume, cur_mount = nil, nil
			drives[#drives + 1] = cur_drive
		elseif kind == "Volume" then
			cur_volume = { name = trim(name) }
			cur_mount = nil
			if cur_drive then
				cur_volume.drive = cur_drive
				cur_drive.volumes[#cur_drive.volumes + 1] = cur_volume
			end
			volumes[#volumes + 1] = cur_volume
		elseif kind == nil then
			local t = trim(line)
			local obj = current()
			if obj and t ~= "" then
				local k, v = t:match("^([%w_%-]+)=(.*)$")
				if k then
					if k == "default_location" or k == "activation_root" then
						obj[k] = v
						if k == "default_location" and not obj.location then
							obj.location = M.file_uri_to_path(v)
						end
					elseif k == "can_mount" or k == "can_eject" or k == "can_unmount"
						or k == "is_removable" or k == "should_automount" then
						obj[k] = (v == "1")
					elseif k == "uuid" then
						obj.uuid = obj.uuid or v
					end
				else
					local ik, iv = t:match("^([%w_%-]+):%s*'(.*)'$")
					if ik == "unix-device" then
						obj.device = iv
					elseif ik == "uuid" then
						obj.uuid = iv
					elseif ik == "label" then
						obj.label = iv
					elseif ik == "class" then
						obj.class = iv
					end
				end
			end
		end
	end
	return { drives = drives, volumes = volumes, mounts = mounts }
end

-- Assign picker keys; returns cands, truncated(boolean).
function M.picker_cands(items)
	local cands, truncated = {}, false
	for i, item in ipairs(items) do
		if i > #PICKER_KEYS then
			truncated = true
			break
		end
		local desc = item.label or tostring(item)
		if #desc > 72 then
			desc = desc:sub(1, 69) .. "..."
		end
		cands[#cands + 1] = { on = PICKER_KEYS:sub(i, i), desc = desc }
	end
	return cands, truncated
end

-- Items for the mount picker: mountable volumes, saved URIs,
-- already-mounted locations (jump instead of re-mount).
function M.mount_items(parsed, saved)
	local items = {}
	for _, v in ipairs(parsed.volumes) do
		if v.mount then
			items[#items + 1] = {
				kind = "mounted",
				label = "[mounted] " .. v.name .. " -> " .. (v.mount.location or "?"),
				location = v.mount.location,
			}
		elseif v.can_mount then
			items[#items + 1] = {
				kind = "volume",
				label = "[device] " .. v.name .. (v.device and (" (" .. v.device .. ")") or ""),
				device = v.device,
				uuid = v.uuid,
				name = v.name,
			}
		end
	end
	for _, m in ipairs(parsed.mounts) do
		if not m.volume then
			items[#items + 1] = {
				kind = "mounted",
				label = "[mounted] " .. m.name .. " -> " .. (m.location or m.default_location or "?"),
				location = m.location,
				uri = m.default_location,
			}
		end
	end
	for _, uri in ipairs(saved) do
		items[#items + 1] = { kind = "uri", label = "[saved] " .. uri, uri = uri }
	end
	return items
end

function M.unmount_items(parsed)
	local items = {}
	for _, m in ipairs(parsed.mounts) do
		if m.can_unmount ~= false then
			items[#items + 1] = {
				kind = "mount",
				label = m.name .. " -> " .. (m.location or m.default_location or "?"),
				location = m.location,
				uri = m.default_location,
				can_eject = m.can_eject,
			}
		end
	end
	return items
end

function M.eject_items(parsed)
	local items = {}
	for _, m in ipairs(parsed.mounts) do
		if m.can_eject then
			items[#items + 1] = {
				kind = "mount",
				label = "[mount] " .. m.name,
				location = m.location,
				uri = m.default_location,
			}
		end
	end
	for _, v in ipairs(parsed.volumes) do
		if v.can_eject and not v.mount then
			items[#items + 1] = {
				kind = "volume",
				label = "[volume] " .. v.name,
				device = v.device,
				uuid = v.uuid,
			}
		end
	end
	for _, d in ipairs(parsed.drives) do
		if d.can_eject then
			items[#items + 1] = {
				kind = "drive",
				label = "[drive] " .. d.name,
				device = d.device,
			}
		end
	end
	return items
end

function M.jump_items(parsed)
	local items = {}
	for _, m in ipairs(parsed.mounts) do
		if m.location then
			items[#items + 1] = {
				kind = "mounted",
				label = m.name .. " -> " .. m.location,
				location = m.location,
			}
		end
	end
	return items
end

local AVAHI_SCHEMES = {
	["_smb._tcp"] = "smb",
	["_nfs._tcp"] = "nfs",
	["_webdav._tcp"] = "dav",
	["_webdavs._tcp"] = "davs",
}

-- Parse `avahi-browse -t -r -p` parsable output:
-- =;iface;proto;name;type;domain;hostname;address;port;txt
function M.parse_avahi(text)
	local services, seen = {}, {}
	for line in (text or ""):gmatch("[^\n]*") do
		local f = {}
		for part in (line .. ";"):gmatch("([^;]*);") do
			f[#f + 1] = part
		end
		if f[1] == "=" and f[4] and f[5] and f[7] then
			local scheme = AVAHI_SCHEMES[f[5]]
			if scheme then
				local host = f[7]:gsub("%.$", "")
				local port = tonumber(f[9])
				local uri = scheme .. "://" .. host
				if port and port ~= 0
					and not ((scheme == "smb" and port == 445)
						or (scheme == "nfs" and port == 2049)
						or (scheme == "dav" and port == 80)
						or (scheme == "davs" and port == 443)) then
					uri = uri .. ":" .. port
				end
				uri = uri .. "/"
				if not seen[uri] then
					seen[uri] = true
					services[#services + 1] = {
						name = f[4],
						type = f[5],
						host = host,
						port = port,
						uri = uri,
						label = string.format("[%s] %s (%s)", scheme, f[4], uri),
					}
				end
			end
		end
	end
	return services
end

-- ---------------------------------------------------------------- runtime

local prev_cwd = nil -- resets on Yazi restart; acceptable, see README

local function notify(content, level, timeout)
	ya.notify({ title = "Mounts", content = content, timeout = timeout or 6, level = level or "info" })
end

local get_cwd = ya.sync(function()
	return tostring(cx.active.current.cwd)
end)

local function prompt(title, value)
	local v, event = ya.input({
		pos = { "top-center", y = 3, w = 70 },
		title = title,
		value = value or "",
	})
	if event ~= 1 then
		return nil
	end
	return v
end

local function saved_path()
	return (os.getenv("HOME") or "~") .. "/.config/yazi/mounts.private"
end

local function read_saved()
	local fh = io.open(saved_path(), "r")
	if not fh then
		return {}
	end
	local text = fh:read("*a")
	fh:close()
	return M.parse_saved(text)
end

local function write_saved(uris)
	local path = saved_path()
	local fh, err = io.open(path, "w")
	if not fh then
		notify("Cannot write " .. path .. ": " .. tostring(err), "error")
		return false
	end
	fh:write(M.serialize_saved(uris))
	fh:close()
	Command("chmod"):arg({ "600", path }):output()
	return true
end

local function gio_list()
	local output, err = Command("gio"):arg({ "mount", "-li" }):output()
	if err or not output then
		notify("Failed to run gio: " .. tostring(err), "error")
		return nil
	end
	if not output.status.success then
		notify("gio mount -li failed:\n" .. (output.stderr ~= "" and output.stderr or output.stdout), "error")
		return nil
	end
	return M.parse_gio(output.stdout)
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

-- Run gio in the terminal so credential/unlock prompts work.
-- Returns true on exit status 0.
local function gio_terminal(args)
	local quoted = { "gio" }
	for _, a in ipairs(args) do
		quoted[#quoted + 1] = ya.quote(a)
	end
	local ok = run_terminal_shell(table.concat(quoted, " "), "mounts")
	return ok
end

local function pick(items, empty_msg)
	if #items == 0 then
		notify(empty_msg, "warn")
		return nil
	end
	local cands, truncated = M.picker_cands(items)
	if truncated then
		notify(string.format("Showing first %d of %d entries", #cands, #items), "warn")
	end
	local idx = ya.which({ cands = cands })
	if not idx then
		return nil
	end
	return items[idx]
end

local function jump_to(path)
	if not path then
		notify("No mountpoint path known", "warn")
		return
	end
	prev_cwd = get_cwd()
	ya.emit("cd", { Url(path) })
	notify("Jumped to " .. path .. " (b b jumps back)")
end

local function locations_set(parsed)
	local set = {}
	for _, m in ipairs(parsed.mounts) do
		if m.location then
			set[m.location] = true
		end
	end
	return set
end

-- After a successful mount: re-list, jump to the new mountpoint.
local function jump_after_mount(before, label)
	local parsed = gio_list()
	if not parsed then
		notify("Mounted " .. label .. " (could not re-list to jump)")
		return
	end
	local fresh = {}
	for _, m in ipairs(parsed.mounts) do
		if m.location and not before[m.location] then
			fresh[#fresh + 1] = m
		end
	end
	if #fresh == 1 then
		jump_to(fresh[1].location)
	elseif #fresh > 1 then
		local items = {}
		for _, m in ipairs(fresh) do
			items[#items + 1] = { label = m.name .. " -> " .. m.location, location = m.location }
		end
		local item = pick(items, "Mounted, but no mountpoint found")
		if item then
			jump_to(item.location)
		end
	else
		notify("Mounted " .. label .. " (already mounted or no new mountpoint; try b j)")
	end
end

local function mount_item(item, parsed)
	if item.kind == "mounted" then
		jump_to(item.location)
		return
	end
	local before = locations_set(parsed)
	local ok, label
	if item.kind == "volume" then
		local id = item.device or item.uuid
		if not id then
			notify("No device/uuid for volume " .. tostring(item.name), "error")
			return
		end
		label = item.name
		ok = gio_terminal({ "mount", "-d", id })
	elseif item.kind == "uri" then
		label = item.uri
		ok = gio_terminal({ "mount", item.uri })
	else
		notify("Unknown mount item kind: " .. tostring(item.kind), "error")
		return
	end
	if not ok then
		notify("Mount failed: " .. label .. " (gio error shown in terminal)", "error", 10)
		return
	end
	jump_after_mount(before, label)
end

local function do_mount()
	local parsed = gio_list()
	if not parsed then
		return
	end
	local items = M.mount_items(parsed, read_saved())
	local item = pick(items, "Nothing to mount (no mountable volumes, no saved URIs -- b a adds one, b d discovers)")
	if item then
		mount_item(item, parsed)
	end
end

local function do_unmount()
	local parsed = gio_list()
	if not parsed then
		return
	end
	local item = pick(M.unmount_items(parsed), "Nothing mounted to unmount")
	if not item then
		return
	end
	local target = item.location or item.uri
	if gio_terminal({ "mount", "-u", target }) then
		notify("Unmounted " .. item.label)
	else
		notify("Unmount failed: " .. item.label .. " (busy? try b U force eject)", "error", 10)
	end
end

local function do_eject()
	local parsed = gio_list()
	if not parsed then
		return
	end
	local item = pick(M.eject_items(parsed), "Nothing ejectable")
	if not item then
		return
	end
	local ok = ya.confirm({
		pos = { "center", w = 70, h = 8 },
		title = "Eject / force-unmount?",
		body = item.label .. "\nForce ignores outstanding file operations. Unsaved writes may be lost.",
	})
	if not ok then
		return
	end
	local args
	if item.kind == "mount" then
		args = { "mount", "-e", "-f", item.location or item.uri }
	else
		args = { "mount", "-e", "-f", "-d", item.device or item.uuid }
	end
	if gio_terminal(args) then
		notify("Ejected " .. item.label)
	else
		notify("Eject failed: " .. item.label, "error", 10)
	end
end

local function do_add()
	local uri = prompt("Add saved mount URI (no password! e.g. smb://user@server/share):")
	if uri == nil then
		return
	end
	uri = trim(uri)
	local valid, err = M.validate_uri(uri)
	if not valid then
		notify("Invalid URI: " .. err, "error", 10)
		return
	end
	local saved = read_saved()
	for _, u in ipairs(saved) do
		if u == uri then
			notify("Already saved: " .. uri, "warn")
			return
		end
	end
	saved[#saved + 1] = uri
	if write_saved(saved) then
		notify("Saved " .. uri .. " (b m mounts it)")
	end
end

local function saved_items(saved)
	local items = {}
	for i, uri in ipairs(saved) do
		items[#items + 1] = { label = uri, uri = uri, index = i }
	end
	return items
end

local function do_edit()
	local saved = read_saved()
	local item = pick(saved_items(saved), "No saved URIs (b a adds one)")
	if not item then
		return
	end
	local uri = prompt("Edit saved mount URI (no password!):", item.uri)
	if uri == nil then
		return
	end
	uri = trim(uri)
	local valid, err = M.validate_uri(uri)
	if not valid then
		notify("Invalid URI: " .. err, "error", 10)
		return
	end
	saved[item.index] = uri
	if write_saved(saved) then
		notify("Updated saved URI: " .. uri)
	end
end

local function do_remove()
	local saved = read_saved()
	local item = pick(saved_items(saved), "No saved URIs (b a adds one)")
	if not item then
		return
	end
	local ok = ya.confirm({
		pos = { "center", w = 70, h = 8 },
		title = "Remove saved URI?",
		body = item.uri,
	})
	if not ok then
		return
	end
	table.remove(saved, item.index)
	if write_saved(saved) then
		notify("Removed " .. item.uri)
	end
end

local function do_jump()
	local parsed = gio_list()
	if not parsed then
		return
	end
	local item = pick(M.jump_items(parsed), "Nothing mounted to jump to (b m mounts)")
	if item then
		jump_to(item.location)
	end
end

local function do_back()
	if not prev_cwd then
		notify("No previous location remembered (resets on Yazi restart)", "warn")
		return
	end
	local target = prev_cwd
	prev_cwd = get_cwd()
	ya.emit("cd", { Url(target) })
	notify("Back to " .. target)
end

local function do_discover()
	local types = { "_smb._tcp", "_nfs._tcp", "_webdav._tcp", "_webdavs._tcp" }
	local chunks = {}
	for _, t in ipairs(types) do
		local output = Command("timeout"):arg({ "3", "avahi-browse", "-t", "-r", "-p", t }):output()
		if output and output.stdout then
			chunks[#chunks + 1] = output.stdout
		end
	end
	local services = M.parse_avahi(table.concat(chunks, "\n"))
	if #services == 0 then
		notify("No SMB/NFS/WebDAV services discovered on the LAN (avahi)", "warn", 10)
		return
	end
	local svc = pick(services, "No services discovered")
	if not svc then
		return
	end
	local action = ya.which({
		cands = {
			{ on = "m", desc = "Mount now: " .. svc.uri },
			{ on = "a", desc = "Add as saved URI: " .. svc.uri },
		},
	})
	if action == 1 then
		local parsed = gio_list()
		if parsed then
			mount_item({ kind = "uri", uri = svc.uri, label = svc.label }, parsed)
		end
	elseif action == 2 then
		local saved = read_saved()
		for _, u in ipairs(saved) do
			if u == svc.uri then
				notify("Already saved: " .. svc.uri, "warn")
				return
			end
		end
		saved[#saved + 1] = svc.uri
		if write_saved(saved) then
			notify("Saved " .. svc.uri .. " (edit it with b e to add user/share)")
		end
	end
end

local function entry_inner(self, job)
	local mode = job and job.args and job.args[1]
	if mode == "mount" then
		do_mount()
	elseif mode == "unmount" then
		do_unmount()
	elseif mode == "eject" then
		do_eject()
	elseif mode == "add" then
		do_add()
	elseif mode == "edit" then
		do_edit()
	elseif mode == "remove" then
		do_remove()
	elseif mode == "jump" then
		do_jump()
	elseif mode == "back" then
		do_back()
	elseif mode == "discover" then
		do_discover()
	else
		notify("Unknown mode: " .. tostring(mode), "error")
	end
end


local function entry(self, job)
	local ok, err = pcall(entry_inner, self, job)
	if not ok then
		ya.notify({ title = "Mounts", content = "Mounts plugin error: " .. tostring(err), timeout = 15, level = "error" })
	end
end

return { entry = entry, _logic = M }
