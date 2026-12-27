// ProfileModel.js - Chromium Profile detection and config helpers

function parseProfilesFromLocalState(rawJson) {
  try {
    var data = JSON.parse(rawJson || "{}");
    var infoCache = (data && data.profile && data.profile.info_cache) ? data.profile.info_cache : {};
    var keys = Object.keys(infoCache);
    if (keys.length === 0) {
      return [{
        index: 1,
        dir: "Default",
        name: "Default Profile",
        userName: "",
        initial: "D",
        isDefault: true
      }];
    }
    var result = [];
    for (var i = 0; i < keys.length; i++) {
      var dir = keys[i];
      var info = infoCache[dir] || {};
      var name = info.name || dir;
      var trimmed = String(name).trim();
      var initial = trimmed.length > 0 ? trimmed.charAt(0).toUpperCase() : "P";
      var userName = info.user_name || info.hosted_domain || "";
      result.push({
        index: i + 1,
        dir: dir,
        name: name,
        userName: userName,
        initial: initial,
        isDefault: dir === "Default"
      });
    }
    return result;
  } catch (e) {
    return [{
      index: 1,
      dir: "Default",
      name: "Default Profile",
      userName: "",
      initial: "D",
      isDefault: true
    }];
  }
}

function parseSavedProfiles(confText) {
  var mappings = {};
  var lines = String(confText || "").split("\n");
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim();
    if (line.length === 0 || line.indexOf("|") === -1) continue;
    var parts = line.split("|");
    var url = parts[0].trim();
    var dir = parts.slice(1).join("|").trim();
    if (url && dir) mappings[url] = dir;
  }
  return mappings;
}

function updateMapping(confText, url, profileDir) {
  var lines = String(confText || "").split("\n");
  var filtered = [];
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim();
    if (line.length === 0) continue;
    if (line.indexOf(url + "|") === 0) continue;
    filtered.push(line);
  }
  filtered.push(url + "|" + profileDir);
  return filtered.join("\n") + "\n";
}

function removeMapping(confText, url) {
  var lines = String(confText || "").split("\n");
  var filtered = [];
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].trim();
    if (line.length === 0) continue;
    if (line.indexOf(url + "|") === 0) continue;
    filtered.push(line);
  }
  return filtered.join("\n") + "\n";
}

function cleanAppName(name, url) {
  if (name && name.trim().length > 0) return name.trim();
  try {
    var match = String(url || "").match(/^https?:\/\/([^/?#]+)/i);
    if (match && match[1]) return match[1];
  } catch(e) {}
  return "Web App";
}
