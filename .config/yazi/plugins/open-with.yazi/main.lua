-- open-with.yazi -- "Open With" via the real GTK AppChooserDialog.
-- Key (keymap.toml): O. Native Yazi picker stays on <A-O>.
--
-- Spawns appchooser.py (PyGObject + Gtk4, in this plugin directory)
-- detached with the selected files, else the hovered file. The dialog
-- lists applications from the system mimeapps registry -- the same data
-- behind `gio mime` and Folio's Open With dialog -- so defaults set here
-- apply system-wide. No Folio (or any file manager) dependency.
-- Requires: python-gobject, gtk4.

local function notify(content, level)
	ya.notify({ title = "Open with", content = content, timeout = 6, level = level or "info" })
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

-- Directory containing this main.lua (plugin dir, symlink-resolved by Yazi
-- or not -- either way appchooser.py sits next to it).
local function plugin_dir()
	local src = debug.getinfo(1, "S").source:gsub("^@", "")
	return src:match("^(.*)/[^/]+$") or "."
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
	table.sort(paths)

	local script = plugin_dir() .. "/appchooser.py"
	local child, err = Command("python3"):arg(script):arg(paths):spawn()
	if not child then
		notify("Failed to start app chooser: " .. tostring(err), "error")
		return
	end
	-- Detached: dialog runs independently, Yazi stays usable. The script
	-- reports its own failures via a GTK alert dialog.
end

local function entry(self, job)
	local ok, err = pcall(entry_inner, self, job)
	if not ok then
		notify("open-with failed: " .. tostring(err), "error")
	end
end

return { entry = entry }
