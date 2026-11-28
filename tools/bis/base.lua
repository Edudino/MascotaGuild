local FLT = {}
assert(loadfile(OFA .. "Data/BisLists.lua"))("x", FLT)
local B = FLT.BIS_LISTS
-- orden de ns.SPEC_NAMES -> nombre de la fuente
local order = {
  "WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID" }
local specs = {
  WARRIOR = { "Arms","Fury","Protection" },
  PALADIN = { "Holy","Protection","Retribution","Shockadin" },
  HUNTER  = { "Beast Mastery","Marksmanship","Survival","Survival Melee" },
  ROGUE   = { "Assassination","Combat","Subtlety" },
  PRIEST  = { "Discipline","Holy","Shadow" },
  SHAMAN  = { "Elemental","Enhancement","Restoration" },
  MAGE    = { "Arcane","Fire","Frost" },
  WARLOCK = { "Affliction","Demonology","Destruction" },
  DRUID   = { "Balance","Feral DPS","Restoration","Feral Tank" },
}
local slotnum = { head=1, neck=2, shoulder=3, back=15, chest=5, wrist=9, hands=10, waist=6, legs=7, feet=8,
  finger1=11, finger2=12, trinket1=13, trinket2=14, weapon=16, offhand=17, ranged=18 }
local gear = { 1,2,3,15,5,9,10,6,7,8,11,12,13,14,16,17,18 }
local rev = {} for k,v in pairs(slotnum) do rev[v]=k end
local out, n, miss = {}, 0, {}
for _, cls in ipairs(order) do
  out[#out+1] = "ns.BIS_BASE." .. cls .. " = {"
  for i, sname in ipairs(specs[cls]) do
    local t = assert(B[cls][sname] and B[cls][sname].preraid, cls .. sname)
    local parts = {}
    for _, sl in ipairs(gear) do
      local list = t[rev[sl]]
      local pick
      if list then for _, id in ipairs(list) do if id < 0 then pick = -id break end end end
      if pick then parts[#parts+1] = "[" .. sl .. "]=" .. pick; n = n + 1
      else miss[#miss+1] = cls .. "/" .. sname .. "/" .. rev[sl] end
    end
    out[#out+1] = "  [" .. i .. "] = { " .. table.concat(parts, ", ") .. " },  -- " .. sname
  end
  out[#out+1] = "}"
end
io.stderr:write("items: ", n, "\nsin pick: ", table.concat(miss, ", "), "\n")
print(table.concat(out, "\n"))
