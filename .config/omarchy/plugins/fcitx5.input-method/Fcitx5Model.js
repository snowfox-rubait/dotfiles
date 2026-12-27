// Fcitx5Model.js - Model and parsing helpers for Fcitx5 Quickshell bar widget

function parseCurrentIM(raw) {
  try {
    var obj = JSON.parse(raw || "{}");
    var data = obj.data;
    if (!Array.isArray(data) || data.length < 2) return null;
    return {
      uniqueName: String(data[0] || ""),
      name: String(data[1] || ""),
      nativeName: String(data[2] || ""),
      icon: String(data[3] || ""),
      label: String(data[4] || ""),
      languageCode: String(data[5] || ""),
      subMode: String(data[6] || "")
    };
  } catch (e) {
    return null;
  }
}

function parseGroupIMs(raw) {
  try {
    var obj = JSON.parse(raw || "{}");
    var data = obj.data;
    if (!Array.isArray(data) || data.length < 5) return [];
    var list = data[4];
    if (!Array.isArray(list)) return [];
    var result = [];
    for (var i = 0; i < list.length; i++) {
      var item = list[i];
      if (Array.isArray(item) && item.length >= 2) {
        result.push({
          uniqueName: String(item[0] || ""),
          name: String(item[1] || ""),
          nativeName: String(item[2] || ""),
          icon: String(item[3] || ""),
          label: String(item[4] || ""),
          languageCode: String(item[5] || ""),
          subMode: String(item[6] || "")
        });
      }
    }
    return result;
  } catch (e) {
    return [];
  }
}

function formatShortLabel(uniqueName, name, label, lang) {
  uniqueName = String(uniqueName || "").trim();
  name = String(name || "").trim();
  label = String(label || "").trim();
  lang = String(lang || "").trim();

  if (!uniqueName && !name) return "IM";

  // Specific Bengali input methods (Bijoy, Avro, Unijoy, Probhat)
  if (/bijoy/i.test(uniqueName) || /bijoy/i.test(name)) return "Bijoy";
  if (/avro/i.test(uniqueName) || /avro/i.test(name)) return "Avro";
  if (/unijoy/i.test(uniqueName) || /unijoy/i.test(name)) return "Unijoy";
  if (/probhat/i.test(uniqueName) || /probhat/i.test(name)) return "Probhat";

  // Common East Asian and international IMEs
  if (/mozc/i.test(uniqueName)) return "Mozc";
  if (/pinyin/i.test(uniqueName)) return "Pinyin";
  if (/rime/i.test(uniqueName)) return "Rime";
  if (/anthy/i.test(uniqueName)) return "Anthy";
  if (/hangul/i.test(uniqueName)) return "Hangul";
  if (/chewing/i.test(uniqueName)) return "Chewing";
  if (/bopomofo/i.test(uniqueName)) return "Bopomofo";
  if (/unikey/i.test(uniqueName)) return "UniKey";
  if (/bamboo/i.test(uniqueName)) return "Bamboo";

  // Explicit label from fcitx5 if short and ASCII
  if (label && label.length <= 4 && !/[^\x00-\x7F]/.test(label)) {
    return label.toUpperCase();
  }

  // Keyboard layouts (keyboard-us -> EN, keyboard-gb -> GB, keyboard-de -> DE)
  if (uniqueName.startsWith("keyboard-")) {
    var layout = uniqueName.replace("keyboard-", "").toUpperCase();
    if (layout === "US" || layout === "GB") return "EN";
    return layout;
  }

  // m17n prefix: m17n_<lang>_<variant>
  if (uniqueName.startsWith("m17n_")) {
    var parts = uniqueName.split("_");
    if (parts.length >= 3) {
      var variant = parts.slice(2).join(" ");
      variant = variant.replace(/-phonetic/i, "").replace(/Unicode/i, "");
      return variant.charAt(0).toUpperCase() + variant.slice(1);
    }
  }

  // Short language code fallback
  if (lang && lang.length <= 3 && !/[^\x00-\x7F]/.test(lang)) {
    return lang.toUpperCase();
  }

  // Friendly name cleanup
  if (name) {
    var cleaned = name.replace(/\(M17N\)|\(IBus\)|\(Fcitx\)|Keyboard\s*-\s*/gi, "").trim();
    var firstWord = cleaned.split(/[\s-_]+/)[0];
    if (firstWord.length <= 8) {
      return firstWord.charAt(0).toUpperCase() + firstWord.slice(1);
    }
  }

  return uniqueName.slice(0, 6);
}

function findNextIM(currentUniqueName, list) {
  if (!Array.isArray(list) || list.length === 0) return "";
  var idx = -1;
  for (var i = 0; i < list.length; i++) {
    if (list[i].uniqueName === currentUniqueName) {
      idx = i;
      break;
    }
  }
  var nextIdx = (idx + 1) % list.length;
  return list[nextIdx].uniqueName;
}

function findPrevIM(currentUniqueName, list) {
  if (!Array.isArray(list) || list.length === 0) return "";
  var idx = -1;
  for (var i = 0; i < list.length; i++) {
    if (list[i].uniqueName === currentUniqueName) {
      idx = i;
      break;
    }
  }
  var prevIdx = idx <= 0 ? list.length - 1 : idx - 1;
  return list[prevIdx].uniqueName;
}

function formatTooltip(uniqueName, name, label, langCode, nextUniqueName, list) {
  var display = name || uniqueName || "Fcitx5 Input Method";
  var nextName = "";
  if (nextUniqueName && Array.isArray(list)) {
    for (var i = 0; i < list.length; i++) {
      if (list[i].uniqueName === nextUniqueName) {
        nextName = list[i].name || list[i].uniqueName;
        break;
      }
    }
  }
  var tip = display;
  if (nextName) {
    tip += "\nClick: Switch to " + nextName;
  }
  tip += "\nRight click: Configure fcitx5";
  return tip;
}
