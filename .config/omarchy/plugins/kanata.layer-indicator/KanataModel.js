// KanataModel.js - Formatters and mappings for Kanata layer states

function formatLayerLabel(rawLayer) {
  var layer = String(rawLayer || "").trim().toLowerCase();

  switch (layer) {
    case "base":
    case "main":
    case "default":
      return "BASE";
    case "r1":
      return "R1";
    case "r1s":
      return "R1 ⇧";
    case "r2":
      return "R2";
    case "r2s":
      return "R2 ⇧";
    case "r3":
      return "R3";
    case "next_sc":
      return "R2 ❖^";
    case "next_ss":
      return "R2 ❖⇧";
    case "next_sas":
      return "R2 ❖⌥⇧";
    default:
      if (!layer) return "BASE";
      return layer.toUpperCase();
  }
}

function formatTooltip(layer, connected) {
  if (!connected) {
    return "Kanata: Disconnected (TCP 5829)\nRun: kanata -c ~/.config/kanata/kanata.kbd -p 5829";
  }

  var label = formatLayerLabel(layer);
  var desc = "";

  switch (layer) {
    case "base":
      desc = "Standard QWERTY layout";
      break;
    case "r1":
      desc = "R1: Numbers & Symbols (RAlt held/toggled)";
      break;
    case "r1s":
      desc = "R1 Shifted: Numbers & Utility symbols";
      break;
    case "r2":
      desc = "R2: WM Navigation & Shortcuts (Super tapped)";
      break;
    case "r2s":
      desc = "R2 Shifted: Home / End / PgUp / PgDn";
      break;
    case "r3":
      desc = "R3: Direct Bracket & Math symbols (RAlt+Space)";
      break;
    case "next_sc":
      desc = "Armed Super+Ctrl modifier for next key";
      break;
    case "next_ss":
      desc = "Armed Super+Shift modifier for next key";
      break;
    case "next_sas":
      desc = "Armed Super+Alt+Shift modifier for next key";
      break;
    default:
      desc = "Layer: " + layer;
      break;
  }

  return "Kanata Layer: " + label + "\n" + desc;
}
