local R = OFA
local FLT = { DUNGEON_REGISTRY = {}, PROFESSION_RECIPES = {} }
local function load(p) local f = assert(loadfile(R .. p)); f("OneForAll", FLT) end
load("Data/BisLists.lua")
local fh = io.popen('ls "' .. R .. 'Data/Dungeons"'); local files = {}
for l in fh:lines() do files[#files+1] = l end fh:close()
for _, f in ipairs(files) do pcall(load, "Data/Dungeons/" .. f) end
for _, p in ipairs({"Alchemy","Tailoring","Blacksmithing","Leatherworking","Engineering","Enchanting","Cooking","FirstAid"}) do pcall(load, "Data/Professions/" .. p .. ".lua") end
pcall(load, "Data/QuestRewards.lua"); pcall(load, "Data/BoeItems.lua"); pcall(load, "Data/Armory.lua")

local PER_SLOT = 8
local order = { "WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID" }
local specs = {
  WARRIOR = { "Arms","Fury","Protection" }, PALADIN = { "Holy","Protection","Retribution","Shockadin" },
  HUNTER = { "Beast Mastery","Marksmanship","Survival","Survival Melee" }, ROGUE = { "Assassination","Combat","Subtlety" },
  PRIEST = { "Discipline","Holy","Shadow" }, SHAMAN = { "Elemental","Enhancement","Restoration" },
  MAGE = { "Arcane","Fire","Frost" }, WARLOCK = { "Affliction","Demonology","Destruction" },
  DRUID = { "Balance","Feral DPS","Restoration","Feral Tank" } }
-- hueco -> claves de la fuente (anillos y abalorios se juntan, como en OneForAll)
local SL = { { 1,{"head"} },{ 2,{"neck"} },{ 3,{"shoulder"} },{ 15,{"back"} },{ 5,{"chest"} },{ 9,{"wrist"} },{ 10,{"hands"} },
  { 6,{"waist"} },{ 7,{"legs"} },{ 8,{"feet"} },{ 11,{"finger1","finger2"} },{ 13,{"trinket1","trinket2"} },
  { 16,{"weapon"} },{ 17,{"offhand"} },{ 18,{"ranged"} } }

local used, lines = {}, {}
for _, cls in ipairs(order) do
  lines[#lines+1] = "ns.BIS_ALT." .. cls .. " = {"
  for i, sname in ipairs(specs[cls]) do
    local data = FLT.BIS_LISTS[cls][sname].preraid
    local parts = {}
    for _, sl in ipairs(SL) do
      local picks, alts, seen, out = {}, {}, {}, {}
      for _, k in ipairs(sl[2]) do
        for _, id in ipairs(data[k] or {}) do if id < 0 then picks[#picks+1] = -id else alts[#alts+1] = id end end
      end
      for _, t in ipairs({ picks, alts }) do
        for _, id in ipairs(t) do
          if not seen[id] and #out < PER_SLOT then seen[id] = true; out[#out+1] = id; used[id] = true end
        end
      end
      if #out > 0 then parts[#parts+1] = "[" .. sl[1] .. "]={" .. table.concat(out, ",") .. "}" end
    end
    lines[#lines+1] = "  [" .. i .. "] = { " .. table.concat(parts, ", ") .. " },  -- " .. sname
  end
  lines[#lines+1] = "}"
end

-- origen
local src = {}
local function set(id, v) if used[id] and not src[id] then src[id] = v end end
for dname, d in pairs(FLT.DUNGEON_REGISTRY) do
  for _, b in ipairs(d.bosses or {}) do for _, it in ipairs(b.loot or {}) do set(it[1], "D|" .. dname .. "|" .. (b.name or "")) end end
end
local PROF = { Alchemy="Alquimia", Tailoring="Costura", Blacksmithing="Herrería", Leatherworking="Peletería", Engineering="Ingeniería", Enchanting="Encantamiento", Cooking="Cocina", FirstAid="Primeros auxilios" }
for prof, list in pairs(FLT.PROFESSION_RECIPES) do for _, r in ipairs(list) do if r.i then set(r.i, "P|" .. (PROF[prof] or prof)) end end end
local qn = FLT.QUEST_REWARDS and FLT.QUEST_REWARDS.quests or {}
for line in ((FLT.QUEST_REWARDS and FLT.QUEST_REWARDS.items) or ""):gmatch("[^\n]+") do
  local id, _, q = line:match("^(%d+),(%d+),([^,]+),")
  if id then
    local first = tonumber((q:match("^(%d+)")))
    local nm = first and qn[first] and qn[first]:match("^([^|]*)") or ""
    set(tonumber(id), "Q|" .. nm)
  end
end
for _, st in ipairs(FLT.ARMORY_SETS or {}) do
  for _, it in ipairs(st.i or {}) do
    if it[1] then set(it[1], (st.g == "pvp" and "J|" or "S|") .. tostring(st.sub or st.n or "")) end
  end
end
local boe = {}
if FLT.BOE_ITEMS then for i = 1, #FLT.BOE_ITEMS, 2 do boe[FLT.BOE_ITEMS[i]] = true end end
for id in pairs(used) do if boe[id] and not src[id] then src[id] = "W" end end

local ids = {}
for id in pairs(used) do ids[#ids+1] = id end
table.sort(ids)
local n, known = 0, 0
local sl = {}
-- (los textos vienen de fuera: sin saltos de linea ni caracteres de control, y con \ y " escapados)
local function esc(s) return (s:gsub("%c", " "):gsub("\\", "\\\\"):gsub('"', '\\"')) end
for _, id in ipairs(ids) do
  n = n + 1
  local v = src[id]
  if v then
    known = known + 1
    assert(not v:find("[\128-\255]") or true)
    sl[#sl+1] = "[" .. id .. "]=\"" .. esc(v) .. "\""
  end
end
io.stderr:write("ids usados: ", n, "  con origen: ", known, "\n")
print(table.concat(lines, "\n"))
print("")
print("-- Origen de los objetos: D|mazmorra|jefe  Q|mision  P|oficio  J|JcJ|grupo  S|conjunto  W = drop de mundo (BoE)")
print("ns.BIS_SRC = {")
local buf = {}
for i, s in ipairs(sl) do
  buf[#buf+1] = s
  if #buf == 4 or i == #sl then print("  " .. table.concat(buf, ", ") .. ","); buf = {} end
end
print("}")
