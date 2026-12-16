#!/usr/bin/env python3
"""Genera BossTrinkets.lua a partir de los trinkets mas usados por jefe y spec en Warcraft Logs Forever.

Entrada: JSON con [ "Clase:Spec", "Jefe", id_trinket, % del top 100 en ese jefe, % medio en los demas jefes ].
Se saca de las tablas de rankings de forever.warcraftlogs.com (zona 3002 Hyjal, 3003 Barrow Deeps, 3001 Onyxia;
seccion "Trinkets" del top 100 de cada jefe y spec). Solo entran los que se usan >= 25 % y al menos 20 puntos mas
que en el resto de jefes, con >= 15 registros. Uso: python3 tools/trinkets/generar.py tools/trinkets/wcl_FECHA.json
"""
import json, sys, os
CLS = {"Druid": "DRUID", "Hunter": "HUNTER", "Mage": "MAGE", "Paladin": "PALADIN", "Priest": "PRIEST",
       "Rogue": "ROGUE", "Shaman": "SHAMAN", "Warlock": "WARLOCK", "Warrior": "WARRIOR"}
# spec de Warcraft Logs -> numero(s) de spec del addon (4 = variante: Feral tanque, Supervivencia cuerpo a cuerpo)
SPEC = {("Druid", "Balance"): [1], ("Druid", "Feral"): [2], ("Druid", "Guardian"): [4], ("Druid", "Restoration"): [3],
        ("Hunter", "BeastMastery"): [1], ("Hunter", "Marksmanship"): [2], ("Hunter", "Survival"): [3, 4],
        ("Mage", "Arcane"): [1], ("Mage", "Fire"): [2], ("Mage", "Frost"): [3],
        ("Paladin", "Holy"): [1], ("Paladin", "Protection"): [2], ("Paladin", "Retribution"): [3],
        ("Priest", "Discipline"): [1], ("Priest", "Holy"): [2], ("Priest", "Shadow"): [3],
        ("Rogue", "Assassination"): [1], ("Rogue", "Combat"): [2], ("Rogue", "Subtlety"): [3],
        ("Shaman", "Elemental"): [1], ("Shaman", "Enhancement"): [2], ("Shaman", "Restoration"): [3],
        ("Warlock", "Affliction"): [1], ("Warlock", "Demonology"): [2], ("Warlock", "Destruction"): [3],
        ("Warrior", "Arms"): [1], ("Warrior", "Fury"): [2], ("Warrior", "Protection"): [3]}
src = sys.argv[1]
rows = json.load(open(src, encoding="utf-8"))
data = {}
for cs, boss, item, pct, avg in rows:
    c, s = cs.split(":")
    for sp in SPEC[(c, s)]:
        data.setdefault(boss, {}).setdefault(CLS[c] + sp.__str__(), []).append((int(item), int(round(pct)), int(round(avg))))
out = ["-- Guild Helper - trinkets que mas se usan en cada jefe de banda (top 100 de Warcraft Logs Forever) frente al",
       "-- resto de jefes. Generado con tools/trinkets/generar.py desde " + os.path.basename(src) + ": no editar a mano.",
       "-- ns.BOSS_TR_LOGS[nombre del jefe en ingles][CLASE..spec] = { { objeto, % en este jefe, % en los demas }, ... }",
       "local _, ns = ...", "ns.BOSS_TR_LOGS = {"]
for boss in sorted(data):
    out.append('  ["%s"] = {' % boss.replace('"', '\\"'))
    for k in sorted(data[boss]):
        lst = sorted(data[boss][k], key=lambda t: -t[1])
        out.append("    %s = { %s }," % (k, ", ".join("{ %d, %d, %d }" % t for t in lst)))
    out.append("  },")
out.append("}")
open("BossTrinkets.lua", "w", encoding="utf-8").write("\n".join(out) + "\n")
print(len(rows), "filas,", len(data), "jefes")
