#!/usr/bin/env python3
"""WoW Forever class data from the WoWSims Forever repo (its spell data is
generated from Forever's own game files), so RCRotations never has to guess
from Classic again.

  git clone --depth 1 https://github.com/wowsims/forever /tmp/wsf
  python3 tools/forever_class_data.py /tmp/wsf

Writes
  tools/fixtures/forever_class_data.json  every class's abilities (level each
      rank is trained, cooldown, talent or trained) and talent trees
  docs/FOREVER_CLASS_DATA.md              the same, to read
  ForeverData.lua                         cooldowns by spell name, for the addon
      (Forever hides cooldowns in combat; this is the fallback)

Talent levels: the first talent point comes at level 10 and one more each
level, and a talent row needs 5 points per row above it, so a talent in row
R (0 = top) can be taken from level 10 + 5 * R at the earliest.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLASSES = ["warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid"]
PASSIVE = 0x40  # SPELL_ATTR0_PASSIVE



# Cooldown changes from Blizzard's hotfix notes, ahead of the game files the WoWSims repo has.
HOTFIX_COOLDOWNS = {
    "Volley": 30,  # December 4, 2026: Volley now has a 30 sec cooldown
    "Lightning Mastery": 120,  # December 4, 2026: 3 min -> 2 min
}

def load_spells(wsf):
    text = open(os.path.join(wsf, "sim/core/spelldata/spells_auto_gen.go"), encoding="utf-8").read()
    spells = {}
    for m in re.finditer(r'\n\t\{ID: (\d+), Name: "((?:[^"\\]|\\.)*)"(?:, Rank: "([^"]*)")?([^\n]*)', text):
        sid, name, rank, rest = int(m.group(1)), m.group(2), m.group(3) or "", m.group(4)

        def f(key):
            mm = re.search(r"\b" + key + r": (\d+)", rest)
            return int(mm.group(1)) if mm else None
        attr0 = re.search(r"Attr: \[17\]uint32\{0: (0x[0-9a-f]+|\d+)", rest)
        a0 = int(attr0.group(1), 0) if attr0 else 0
        spells[sid] = {
            "id": sid, "name": name.replace('\\"', '"'), "rank": rank, "level": f("SpellLevel"),
            "cooldown": max(f("CooldownMs") or 0, f("CategoryCooldownMs") or 0) / 1000.0,
            "duration": (f("DurationMs") or 0) / 1000.0,
            "charges": f("ProcCharges") or 0,
            "passive": bool(a0 & PASSIVE),
        }
    # what a spell's aura lands on: "self" (Lightning Shield, Battle Shout) or
    # "enemy" (Faerie Fire, Rend, Thunder Clap), from its first apply-aura effect
    ENEMY = {6, 15, 16, 28, 53, 77, 87}
    for m in re.finditer(r"\{ID: \d+, SpellID: (\d+),(?: Index: \d+,)? Type: dbcenums\.(E_\w+)[^\n]*?"
                         r"Target: \[2\]dbcenums\.ImplicitTarget\{(\d+), (\d+)\}", text):
        sid, typ, a, b = int(m.group(1)), m.group(2), int(m.group(3)), int(m.group(4))
        sp = spells.get(sid)
        if not sp or "aura" in sp or "AURA" not in typ:
            continue
        sp["aura"] = "enemy" if (a in ENEMY or b in ENEMY) else "self"
    return spells


def load_class(wsf, cls, spells):
    text = open(os.path.join(wsf, "sim", cls, "spell_data_auto_gen.go"), encoding="utf-8").read()
    body = text[text.index("var spellData"):]
    out = {}
    for m in re.finditer(r"\n\t(\w+):\s+spelldata\.(Ranked|Talent)\(([^)]*)\)", body):
        key, kind, args = m.group(1), m.group(2), m.group(3)
        if re.search(r"(Triggered|Effect|Aura|Buff|Debuff|Proc|Dot|Tick)$", key):
            continue
        nums = [int(x) for x in re.findall(r"\d+", args)]
        ids = nums[:1] if kind == "Talent" else nums
        ranks = [spells[i] for i in ids if i in spells]
        if not ranks:
            continue
        name = ranks[0]["name"]
        levels = [r["level"] for r in ranks if r["level"] is not None]
        out[name] = {
            "key": key,
            "talent": kind == "Talent",
            "maxPoints": nums[1] if kind == "Talent" and len(nums) > 1 else None,
            "passive": all(r["passive"] for r in ranks),
            "level": min(levels) if levels else None,
            "cooldown": max(r["cooldown"] for r in ranks),
            "duration": max(r["duration"] for r in ranks),
            "charges": max(r["charges"] for r in ranks),
            "aura": next((r.get("aura") for r in ranks if r.get("aura")), None),
            "ranks": [{"id": r["id"], "rank": r["rank"], "level": r["level"]} for r in ranks],
        }
    return out


def load_trees(wsf, cls):
    trees = json.load(open(os.path.join(wsf, "ui/sim/talents/trees", cls + ".json"), encoding="utf-8"))
    out = []
    for tree in trees:
        for t in tree["talents"]:
            row = t["location"]["rowIdx"]
            out.append({"tree": tree["name"], "name": t["fancyName"], "row": row, "col": t["location"]["colIdx"],
                        "maxPoints": t["maxPoints"], "spellId": t.get("spellId"), "minLevel": 10 + 5 * row})
    return out


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    wsf = sys.argv[1]
    spells = load_spells(wsf)
    data = {}
    for cls in CLASSES:
        abilities = load_class(wsf, cls, spells)
        trees = load_trees(wsf, cls)
        by_name = {t["name"]: t for t in trees}
        for name, a in abilities.items():
            t = by_name.get(name)
            if t:
                # a talent (or a spell a talent teaches): earliest level is its row's
                a["talent"] = True
                a["tree"], a["row"] = t["tree"], t["row"]
                a["level"] = t["minLevel"]
        data[cls] = {"abilities": abilities, "talents": trees}

    with open(os.path.join(ROOT, "tools", "fixtures", "forever_class_data.json"), "w", encoding="utf-8") as fh:
        json.dump(data, fh, indent=1, sort_keys=True, ensure_ascii=False)

    # readable reference
    md = ["# WoW Forever class data",
          "",
          "Generated by `tools/forever_class_data.py` from the WoWSims Forever repo, whose spell data comes",
          "from WoW Forever's own game files. **Forever changed a lot from Classic** (Faerie Fire at 18,",
          "Shred at 20, new abilities and talents), so use this, not Classic lists.",
          "",
          "- *Level*: the level the first rank is trained. For talents: the earliest level the talent's row",
          "  can be reached (first point at 10, 5 points per row).",
          "- *Ranks*: the level each rank is trained.",
          "- *Cooldown*: from the game files (0 = none).",
          ""]
    for cls in CLASSES:
        md.append("## " + cls.capitalize())
        md.append("")
        md.append("### Trained abilities")
        md.append("")
        md.append("| Ability | Level | Ranks (level) | Cooldown |")
        md.append("|---|---|---|---|")
        ab = data[cls]["abilities"]
        rows = [(a["level"] or 0, n, a) for n, a in ab.items() if not a["talent"] and not a["passive"]]
        for lvl, n, a in sorted(rows):
            ranks = ", ".join(str(r["level"]) for r in a["ranks"] if r["level"] is not None)
            cd = ("%gs" % a["cooldown"]) if a["cooldown"] else "—"
            md.append("| %s | %s | %s | %s |" % (n, a["level"] if a["level"] is not None else "?", ranks, cd))
        md.append("")
        md.append("### Talents")
        md.append("")
        md.append("| Tree | Row | Talent | Points | Earliest level | Cooldown |")
        md.append("|---|---|---|---|---|---|")
        for t in sorted(data[cls]["talents"], key=lambda t: (t["tree"], t["row"], t["col"])):
            a = ab.get(t["name"])
            cd = ("%gs" % a["cooldown"]) if a and a["cooldown"] else "—"
            md.append("| %s | %d | %s | %d | %d | %s |" % (t["tree"], t["row"] + 1, t["name"], t["maxPoints"],
                                                          t["minLevel"], cd))
        md.append("")
    with open(os.path.join(ROOT, "docs", "FOREVER_CLASS_DATA.md"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(md))

    # addon fallback: cooldowns by name (only real cooldowns, not the GCD)
    cds = {}
    for cls in CLASSES:
        for n, a in data[cls]["abilities"].items():
            if a["cooldown"] and a["cooldown"] > 1.5 and not a["passive"]:
                cds[n] = max(cds.get(n, 0), a["cooldown"])
    # hotfixes the game files we read don't have yet (Blizzard's notes)
    for n, sec in HOTFIX_COOLDOWNS.items():
        cds[n] = sec
    lua = ["-- Generated by tools/forever_class_data.py from WoW Forever's game files",
           "-- (via the WoWSims Forever repo). Do not edit by hand.",
           "local addonName, ns = ...",
           "",
           "-- Cooldowns in seconds by spell name. Forever hides cooldowns in combat;",
           "-- the addon falls back to these when the game won't say.",
           "ns.FOREVER_COOLDOWNS = {"]
    for n in sorted(cds):
        lua.append('\t["%s"] = %g,' % (n.replace('"', '\\"'), cds[n]))
    lua.append("}")
    # how long your own buffs last (Forever hides them in combat: a buff you
    # cast counts as up for this long, not a guessed 30 seconds)
    durs = {}
    for cls in CLASSES:
        for n, a in data[cls]["abilities"].items():
            if a["duration"] >= 60 and not a["passive"]:
                durs[n] = max(durs.get(n, 0), a["duration"])
    lua.append("")
    lua.append("-- Buff durations in seconds by spell name (one minute or longer).")
    lua.append("-- (by name, and by every rank's spell ID for other-language clients)")
    lua.append("ns.FOREVER_DURATIONS = {")
    for n in sorted(durs):
        lua.append('\t["%s"] = %g,' % (n.replace('"', '\\"'), durs[n]))
    ids = {}
    for cls in CLASSES:
        for n, a in data[cls]["abilities"].items():
            if n in durs:
                for r in a["ranks"]:
                    ids[r["id"]] = durs[n]
    for i in sorted(ids):
        lua.append("\t[%d] = %g," % (i, ids[i]))
    lua.append("}")
    # how long your debuffs last on the target (Forever hides the target's
    # debuffs in combat: one you cast counts as up for this long)
    debs = {}
    for cls in CLASSES:
        for n, a in data[cls]["abilities"].items():
            if a.get("aura") == "enemy" and a["duration"] > 0 and not a["passive"]:
                debs[n] = max(debs.get(n, 0), a["duration"])
    lua.append("")
    lua.append("-- Debuff durations in seconds by spell name (yours, on the target).")
    lua.append("ns.FOREVER_DEBUFFS = {")
    for n in sorted(debs):
        lua.append('\t["%s"] = %g,' % (n.replace('"', '\\"'), debs[n]))
    ids = {}
    for cls in CLASSES:
        for n, a in data[cls]["abilities"].items():
            if n in debs:
                for r in a["ranks"]:
                    ids[r["id"]] = debs[n]
    for i in sorted(ids):
        lua.append("\t[%d] = %g," % (i, ids[i]))
    lua.append("}")
    # totems: which slot (1 fire, 2 earth, 3 water, 4 air) and how long they last
    slot_of = {}
    for n in ("Searing", "Magma", "Fire Nova", "Flametongue", "Frost Resistance"):
        slot_of[n] = 1
    for n in ("Strength of Earth", "Stoneskin", "Earthbind", "Tremor", "Stoneclaw"):
        slot_of[n] = 2
    for n in ("Healing Stream", "Mana Spring", "Mana Tide", "Poison Cleansing", "Disease Cleansing", "Fire Resistance"):
        slot_of[n] = 3
    for n in ("Windfury", "Grace of Air", "Grounding", "Nature Resistance", "Windwall", "Tranquil Air", "Sentry"):
        slot_of[n] = 4
    lua.append("")
    lua.append("-- Totems: { slot (1 fire, 2 earth, 3 water, 4 air), seconds }, by name and")
    lua.append("-- every rank's spell ID. Forever may hide your totems in combat.")
    lua.append("ns.FOREVER_TOTEMS = {")
    tids = {}
    for n, a in sorted(data["shaman"]["abilities"].items()):
        if not n.endswith(" Totem") or a["duration"] <= 1:
            continue
        slot = slot_of.get(n[:-6])
        if not slot:
            continue
        lua.append('\t["%s"] = { %d, %g },' % (n, slot, a["duration"]))
        for r in a["ranks"]:
            tids[r["id"]] = (slot, a["duration"])
    for i in sorted(tids):
        lua.append("\t[%d] = { %d, %g }," % (i, tids[i][0], tids[i][1]))
    lua.append("}")
    lua.append("")
    lua.append("-- On Forever, re-suggest a debuff when it really runs out (Rend 21 s, not 9)")
    lua.append("if ns.GAME == \"forever\" and ns.SPELL_HOLD then")
    lua.append("\tfor id in pairs(ns.SPELL_HOLD) do")
    lua.append("\t\tlocal real = ns.FOREVER_DEBUFFS[id]")
    lua.append("\t\tif real then")
    lua.append("\t\t\tns.SPELL_HOLD[id] = real")
    lua.append("\t\tend")
    lua.append("\tend")
    lua.append("end")
    with open(os.path.join(ROOT, "ForeverData.lua"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(lua) + "\n")
    print("classes:", len(data), "| cooldowns:", len(cds))


if __name__ == "__main__":
    main()
