#!/usr/bin/env python3
"""Genera PrepEnch.lua (encantamientos recomendados por clase y spec para Guild > Preparacion) con las listas de BiS
de WoW Forever de wowtbc.gg (listas "pre-raid" y "t1" de cada spec, apartado enchants): ns.PREP_ENCH (pre-raid) y
ns.PREP_ENCH_T1 (banda; se usa cuando la lista de BiS elegida es la de banda).

Uso (desde la raiz del repositorio):
  python3 tools/prep/encantamientos.py                 baja los datos de wowtbc.gg
  python3 tools/prep/encantamientos.py --json f.json   usa un fichero ya bajado: {"names": {id: nombre}, "out": {spec: {hueco: id}}, "t1": {...}}
Los ids de wowtbc.gg son hechizos de encantamiento (sirven para el nombre en tu idioma, el icono y el tooltip).
"""
import json
import sys
import urllib.request

SPECS = {
    "WARRIOR": ["arms-warrior", "fury-warrior", "protection-warrior"],
    "PALADIN": ["holy-paladin", "protection-paladin", "retribution-paladin", "shockadin-paladin"],
    "HUNTER": ["beast-mastery-hunter", "marksmanship-hunter", "survival-hunter", "survival-melee-hunter"],
    "ROGUE": ["assassination-rogue", "combat-rogue", "subtlety-rogue"],
    "PRIEST": ["discipline-priest", "holy-priest", "shadow-priest"],
    "SHAMAN": ["elemental-shaman", "enhancement-shaman", "restoration-shaman"],
    "MAGE": ["arcane-mage", "fire-mage", "frost-mage"],
    "WARLOCK": ["affliction-warlock", "demonology-warlock", "destruction-warlock"],
    "DRUID": ["balance-druid", "feral-dps-druid", "restoration-druid", "feral-tank-druid"],
}
SLOTS = ["head", "neck", "shoulder", "back", "chest", "wrist", "hands", "legs", "feet", "weapon", "offhand", "ranged"]
# mismo nombre, distinto hechizo (uno por estadistica): se distinguen en la clave
VARIANT = {15397: " (Strength)", 15400: " (Stamina)", 15402: " (Agility)", 15404: " (Intellect)", 15406: " (Spirit)"}
URL = "https://wowtbc.gg/page-data/warcraftforever/bis-list/{}/page-data.json"


def download():
    names, out, t1 = {}, {}, {}
    for specs in SPECS.values():
        for s in specs:
            req = urllib.request.Request(URL.format(s), headers={"User-Agent": "Mozilla/5.0 (GuildHelper prep)"})
            data = json.load(urllib.request.urlopen(req, timeout=30))
            bl = data["result"]["pageContext"]["bisList"]
            for phase, dest in (("pre-raid", out), ("t1", t1)):
                ench = (bl.get(phase) or {}).get("enchants", {})
                dest[s] = {}
                for k, v in ench.items():
                    dest[s][k.replace(" ", "")] = v["id"]
                    names[str(v["id"])] = v["name"]
    return {"names": names, "out": out, "t1": t1}


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    if len(sys.argv) > 2 and sys.argv[1] == "--json":
        d = json.load(open(sys.argv[2], encoding="utf-8"))
    else:
        d = download()
    names, out = d["names"], d["out"]
    keyOf = lambda i: names[str(i)] + VARIANT.get(int(i), "")
    lines = [
        "-- Guild Helper - encantamientos recomendados por clase y spec para Guild > Preparacion.",
        "-- GENERADO por tools/prep/encantamientos.py con las listas de BiS de WoW Forever de wowtbc.gg (pre-raid y banda de",
        "-- cada spec): no se edita a mano. Los nombres van en ingles como los da la fuente (el juego pone el de tu idioma);",
        "-- s = hechizo del encantamiento (nombre, icono y tooltip).",
        "local _, ns = ...",
        "",
        "ns.PREP_ENCH = {",
    ]
    used = {}
    for cls, specs in SPECS.items():
        lines.append("  " + cls + " = {")
        for s in specs:
            e = out.get(s, {})
            parts = []
            for k in SLOTS:
                if k in e:
                    key = keyOf(e[k])
                    used[key] = int(e[k])
                    parts.append(k + " = " + lua_str(key))
            lines.append("    { " + ", ".join(parts) + " }, -- " + s)
        lines.append("  },")
    lines.append("}")
    if d.get("t1"):
        lines.append("")
        lines.append("-- banda (fase 1)")
        lines.append("ns.PREP_ENCH_T1 = {")
        for cls, specs in SPECS.items():
            lines.append("  " + cls + " = {")
            for s in specs:
                e = d["t1"].get(s, {}) or out.get(s, {})
                parts = []
                for k in SLOTS:
                    if k in e:
                        key = keyOf(e[k])
                        used[key] = int(e[k])
                        parts.append(k + " = " + lua_str(key))
                lines.append("    { " + ", ".join(parts) + " }, -- " + s)
            lines.append("  },")
        lines.append("}")
    lines.append("")
    from pathlib import Path
    effects = json.loads(Path(__file__).with_name("effects.json").read_text())
    lines.append("-- effect = ID del enlace de objeto, enchantsData de WoW Forever.")
    lines.append("ns.PREP_ENCH_IDS = {")
    for key in sorted(used):
        effect = effects.get(str(used[key]))
        extra = ", effect = " + str(effect) if effect else ""
        lines.append("  [" + lua_str(key) + "] = { s = " + str(used[key]) + extra + " },")
    lines.append("}")
    open("PrepEnch.lua", "w", encoding="utf-8").write("\n".join(lines) + "\n")
    print("PrepEnch.lua: %d specs, %d encantamientos distintos" % (sum(len(v) for v in SPECS.values()), len(used)))


if __name__ == "__main__":
    main()
