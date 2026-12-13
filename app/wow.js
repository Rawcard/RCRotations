// WoW folder handling for RCRotations Workshop: find the game versions in a
// WoW install and write the companion addon RCRotations_MyRotations, which
// RCRotations reads at login (see Sim.Workshop in SimImport.lua).
"use strict";
const fs = require("fs");
const path = require("path");

const ADDON = "RCRotations_MyRotations";
const FLAVOR_RE = /^_[a-z0-9_]+_$/;
const LABELS = {
  _classic_: "MoP Classic",
  _classic_era_: "Classic Era",
  _anniversary_: "Anniversary",
  _classic_ptr_: "Classic PTR",
  _retail_: "Retail",
  _ptr_: "Retail PTR",
  _beta_: "Beta",
};
const DEFAULT_INTERFACE = "11508, 11509, 20505, 20506, 30405, 40402, 50504, 16001";

function isDir(p) {
  try { return fs.statSync(p).isDirectory(); } catch (e) { return false; }
}

// Accept the WoW folder itself, a version folder (_classic_) or an AddOns
// folder, and return the WoW folder.
// A game folder with Interface\AddOns right inside it (WoW Forever and other
// single-version installs) is its own "version", written as ".".
const ROOT_FLAVOR = ".";
const hasAddons = (dir) => isDir(path.join(dir, "Interface", "AddOns"));

function normalizeRoot(p) {
  if (!p) return null;
  const chain = [];
  let cur = path.resolve(p);
  for (let i = 0; i < 4; i++) {
    chain.push(cur);
    const parent = path.dirname(cur);
    if (parent === cur) break;
    cur = parent;
  }
  // A WoW folder with version folders (_classic_, _retail_...) wins; otherwise
  // the first folder with Interface\AddOns right inside it (WoW Forever).
  return chain.find((d) => listFlavorDirs(d).length) || chain.find(hasAddons) || null;
}

function listFlavorDirs(root) {
  let names = [];
  try { names = fs.readdirSync(root); } catch (e) { return []; }
  return names.filter((n) => FLAVOR_RE.test(n)
    && (isDir(path.join(root, n, "Interface", "AddOns")) || isDir(path.join(root, n, "WTF"))));
}

function detectFlavors(root) {
  const list = listFlavorDirs(root).map((dir) => ({
    dir,
    label: LABELS[dir] || dir.replace(/_/g, " ").trim(),
    hasAddon: isDir(path.join(root, dir, "Interface", "AddOns", "RCRotations")),
  }));
  if (hasAddons(root)) {
    list.push({ dir: ROOT_FLAVOR, label: path.basename(root) || "This game", hasAddon: isDir(path.join(root, "Interface", "AddOns", "RCRotations")) });
  }
  return list;
}

// Look for WoW installs without asking: each base folder and the folders right
// inside it whose names look like a WoW install (World of Warcraft, WoW
// Forever...). Installs with RCRotations come first. Returns WoW folder paths.
const LOOKS_LIKE_WOW = /warcraft|\bwow|forever|camelot/i;
function findInstalls(bases) {
  const seen = new Set(), found = [];
  const consider = (dir) => {
    const root = normalizeRoot(dir);
    if (!root || seen.has(root)) return;
    seen.add(root);
    const flavors = detectFlavors(root);
    if (flavors.length) found.push({ root, hasAddon: flavors.some((f) => f.hasAddon) });
  };
  for (const base of bases || []) {
    if (!isDir(base)) continue;
    let names = [];
    try { names = fs.readdirSync(base); } catch (e) { continue; }
    for (const n of names) {
      if (!LOOKS_LIKE_WOW.test(n)) continue;
      const dir = path.join(base, n);
      if (!isDir(dir)) continue;
      consider(dir);
      // a launcher folder with the game one level down (WoW Forever\Game...)
      let inner = [];
      try { inner = fs.readdirSync(dir); } catch (e) { inner = []; }
      for (const m of inner) {
        const sub = path.join(dir, m);
        if (isDir(path.join(sub, "Interface", "AddOns"))) consider(sub);
      }
    }
  }
  found.sort((a, b) => (b.hasAddon ? 1 : 0) - (a.hasAddon ? 1 : 0));
  return found.map((f) => f.root);
}

// Where WoW usually is on Windows: every drive's root, Program Files, Games,
// and your own folder.
function windowsBases(home) {
  const out = [];
  for (const d of "CDEFGHIJ") {
    const r = d + ":\\";
    out.push(r, r + "Program Files (x86)", r + "Program Files", r + "Games", r + "Program Files (x86)\\Games", r + "Program Files\\Games");
  }
  if (home) out.push(home, path.join(home, "Games"), path.join(home, "Desktop"), path.join(home, "Documents"));
  return out;
}

// Lua long string that can't be closed by the content.
function luaLong(s) {
  let n = 0;
  while (s.includes("]" + "=".repeat(n) + "]")) n++;
  const eq = "=".repeat(n);
  return "[" + eq + "[" + s + "]" + eq + "]";
}

function luaString(s) {
  return '"' + String(s)
    .replace(/[\x00-\x08\x0b-\x1f\x7f]/g, "")
    .replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\n/g, "\\n").replace(/\r/g, "") + '"';
}

const TOKENS = new Set(["DEATHKNIGHT", "DRUID", "HUNTER", "MAGE", "MONK", "PALADIN", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR"]);

function validEntry(e) {
  return e && TOKENS.has(e.token) && Number.isInteger(e.specIndex) && e.specIndex >= 0 && e.specIndex <= 4
    && typeof e.name === "string" && e.name.trim() && e.rotation && Array.isArray(e.rotation.priorityList);
}

function buildLua(entries) {
  const lines = [
    "-- Written by RCRotations Workshop. Change these rotations in the app; edits here are overwritten.",
    "RCRotations_MyRotations = {",
  ];
  for (const e of entries.filter(validEntry)) {
    const json = JSON.stringify(Object.assign({ type: "TypeAPL" }, e.rotation));
    lines.push("\t{ class = " + luaString(e.token) + ", spec = " + e.specIndex + ", name = " + luaString(e.name.trim().slice(0, 40)) + ", json = " + luaLong(json) + " },");
  }
  lines.push("}");
  return lines.join("\n") + "\n";
}

function interfaceFor(root, flavor) {
  try {
    const toc = fs.readFileSync(path.join(root, flavor, "Interface", "AddOns", "RCRotations", "RCRotations.toc"), "utf8");
    const m = toc.match(/^## Interface:\s*(.+)$/m);
    if (m) return m[1].trim();
  } catch (e) { /* fall through */ }
  return DEFAULT_INTERFACE;
}

function buildToc(iface) {
  return [
    "## Interface: " + iface,
    "## Title: RCRotations - My Rotations",
    "## Notes: Rotations saved from the RCRotations Workshop app.",
    "## Author: RCRotations Workshop",
    "## Dependencies: RCRotations",
    "",
    "MyRotations.lua",
    "",
  ].join("\n");
}

// Write the companion addon into each chosen version folder. Returns
// [{ flavor, ok, path | error }].
function writeCompanion(root, flavors, entries) {
  const results = [];
  for (const flavor of flavors) {
    if (flavor !== ROOT_FLAVOR && !FLAVOR_RE.test(flavor)) {
      results.push({ flavor, ok: false, error: "Not a WoW version folder" });
      continue;
    }
    const addons = path.join(root, flavor, "Interface", "AddOns");
    const dir = path.join(addons, ADDON);
    try {
      if (!isDir(addons)) throw new Error("No Interface\\AddOns folder in " + flavor);
      fs.mkdirSync(dir, { recursive: true });
      fs.writeFileSync(path.join(dir, ADDON + ".toc"), buildToc(interfaceFor(root, flavor)), "utf8");
      fs.writeFileSync(path.join(dir, "MyRotations.lua"), buildLua(entries), "utf8");
      results.push({ flavor, ok: true, path: dir });
    } catch (err) {
      results.push({ flavor, ok: false, error: err.message });
    }
  }
  return results;
}

module.exports = { ADDON, normalizeRoot, detectFlavors, findInstalls, windowsBases, buildLua, buildToc, luaLong, luaString, writeCompanion, validEntry };
