#!/usr/bin/env python3
"""Rehace BisT1.lua (BiS de banda) desde las listas "t1" de wowtbc.gg.

Entrada: JSON {slug: {hueco: [elegido, alternativas...], "11p"/"13p": elegido del primer anillo/abalorio,
"12"/"14": elegido del segundo}}. Se saca en el navegador de
https://wowtbc.gg/page-data/warcraftforever/bis-list/<slug>/page-data.json (result.pageContext.bisList.t1):
por hueco el elegido (alternative=false) y luego las alternativas, hasta 10; anillos (11) y abalorios (13) juntan
los dos huecos (elegidos primero) hasta 12; mano izquierda (17) de offHandOptions si gear no la trae.
Uso: python3 tools/bis/t1.py tools/bis/t1_wowtbc.json DD/MM/AAAA
"""
import json, sys
SPECS = [("WARRIOR", ["arms-warrior", "fury-warrior", "protection-warrior"]),
         ("PALADIN", ["holy-paladin", "protection-paladin", "retribution-paladin", "shockadin-paladin"]),
         ("HUNTER", ["beast-mastery-hunter", "marksmanship-hunter", "survival-hunter", "survival-melee-hunter"]),
         ("ROGUE", ["assassination-rogue", "combat-rogue", "subtlety-rogue"]),
         ("PRIEST", ["discipline-priest", "holy-priest", "shadow-priest"]),
         ("SHAMAN", ["elemental-shaman", "enhancement-shaman", "restoration-shaman"]),
         ("MAGE", ["arcane-mage", "fire-mage", "frost-mage"]),
         ("WARLOCK", ["affliction-warlock", "demonology-warlock", "destruction-warlock"]),
         ("DRUID", ["balance-druid", "feral-dps-druid", "restoration-druid", "feral-tank-druid"])]
ORDER = [1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18]
data = json.load(open(sys.argv[1], encoding="utf-8"))
fecha = sys.argv[2] if len(sys.argv) > 2 else "?"
out = ["-- Guild Helper - BiS de banda (fase 1: Hyjal, Barrow Deeps y Onyxia) por clase y spec, con el mismo formato que",
       "-- BiS.lua (ns.BIS_T1 = un objeto por hueco) y BisAlt.lua (ns.BIS_T1_ALT = el elegido y hasta 9 alternativas;",
       "-- anillos en el 11 y abalorios en el 13, los dos elegidos primero). Spec 4 = variante (Shockadin, Supervivencia",
       "-- cuerpo a cuerpo, Feral tanque). Origen: listas \"T1\" de wowtbc.gg para WoW Forever (bis-list/<spec>, apartado t1),",
       "-- tomadas el %s. Generado con tools/bis/t1.py desde tools/bis/t1_wowtbc.json: no editar a mano." % fecha,
       "-- En Guild > BiS se elige entre esta lista (\"BiS\") y la pre-raid (\"Pre-BiS\", BiS.lua).",
       "local ADDON, ns = ...", "ns.BIS_T1 = ns.BIS_T1 or {}", "ns.BIS_T1_ALT = ns.BIS_T1_ALT or {}", ""]
def pick(d, s):
    if s == 11: return d.get("11p")
    if s == 13: return d.get("13p")
    v = d.get(str(s))
    return v[0] if isinstance(v, list) else v
for cls, slugs in SPECS:
    out.append("ns.BIS_T1.%s = {" % cls)
    for i, sl in enumerate(slugs, 1):
        d = data[sl]
        parts = ["[%d]=%d" % (s, pick(d, s)) for s in ORDER if pick(d, s)]
        out.append("  [%d] = { %s }," % (i, ", ".join(parts)))
    out.append("}")
for cls, slugs in SPECS:
    out.append("ns.BIS_T1_ALT.%s = {" % cls)
    for i, sl in enumerate(slugs, 1):
        d = data[sl]
        parts = ["[%d]={%s}" % (s, ",".join(map(str, d[str(s)]))) for s in ORDER
                 if s not in (12, 14) and isinstance(d.get(str(s)), list)]
        out.append("  [%d] = { %s }," % (i, ", ".join(parts)))
    out.append("}")
open("BisT1.lua", "w", encoding="utf-8").write("\n".join(out) + "\n")
print("BisT1.lua:", sum(len(s) for _, s in SPECS), "specs")
