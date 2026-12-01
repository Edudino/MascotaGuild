-- Resumen (en markdown) de lo que cambia en las listas de BiS al regenerarlas con una version nueva de OneForAll.
-- Uso (desde la raiz del repositorio, despues de tools/bis/generar.lua):
--   texlua tools/bis/resumen.lua <carpeta OneForAll> <BiS.lua anterior> <BisAlt.lua anterior>
-- Compara los ficheros anteriores con los actuales del repositorio y saca los nombres de los objetos de los datos de
-- OneForAll. Lo usa el workflow bis-oneforall.yml para el texto de la propuesta de cambio. Funciona con lua5.1.
local ofa, oldBase, oldAlt = arg[1], arg[2], arg[3]
assert(ofa and oldBase and oldAlt, "uso: texlua tools/bis/resumen.lua <carpeta OneForAll> <BiS.lua anterior> <BisAlt.lua anterior>")
if not ofa:match("/$") then ofa = ofa .. "/" end

local function loadNs(file)
  local ns = {}
  local f = assert(loadfile(file))
  f("MascotaGuild", ns)
  return ns
end

-- nombres de los objetos: todo lo que haya en los datos de OneForAll con la forma 123, n="Nombre" o {123,"Nombre"
local names = {}
do
  local fh = io.popen('find "' .. ofa .. 'Data" -name "*.lua"')
  for path in fh:lines() do
    local f = io.open(path, "rb")
    if f then
      local s = f:read("*a"); f:close()
      for id, n in s:gmatch('(%d+), *n *= *"([^"]+)"') do names[tonumber(id)] = names[tonumber(id)] or n end
      for id, n in s:gmatch('{ *(%d+), *"([^"]+)"') do names[tonumber(id)] = names[tonumber(id)] or n end
    end
  end
  fh:close()
end
local function item(id)
  if not id then return "(nada)" end
  return (names[id] and (names[id] .. " ") or "") .. "(" .. id .. ")"
end

local CLASS = { WARRIOR = "Guerrero", PALADIN = "Paladin", HUNTER = "Cazador", ROGUE = "Picaro", PRIEST = "Sacerdote",
  SHAMAN = "Chaman", MAGE = "Mago", WARLOCK = "Brujo", DRUID = "Druida" }
local ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local SPEC = {
  WARRIOR = { "Armas", "Furia", "Proteccion" }, PALADIN = { "Sagrado", "Proteccion", "Reprension", "Shockadin" },
  HUNTER = { "Bestias", "Punteria", "Supervivencia", "Supervivencia cuerpo a cuerpo" },
  ROGUE = { "Asesinato", "Combate", "Sutileza" }, PRIEST = { "Disciplina", "Sagrado", "Sombras" },
  SHAMAN = { "Elemental", "Mejora", "Restauracion" }, MAGE = { "Arcano", "Fuego", "Escarcha" },
  WARLOCK = { "Afliccion", "Demonologia", "Destruccion" },
  DRUID = { "Equilibrio", "Feral", "Restauracion", "Feral tanque" },
}
local SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
local SLOT = { [1] = "Cabeza", [2] = "Cuello", [3] = "Hombros", [15] = "Espalda", [5] = "Pecho", [9] = "Munecas",
  [10] = "Manos", [6] = "Cintura", [7] = "Piernas", [8] = "Pies", [11] = "Anillo 1", [12] = "Anillo 2",
  [13] = "Abalorio 1", [14] = "Abalorio 2", [16] = "Mano derecha", [17] = "Mano izquierda", [18] = "Distancia" }

local A, B = loadNs(oldBase).BIS_BASE, loadNs("BiS.lua").BIS_BASE
local AA, BA = loadNs(oldAlt).BIS_ALT or {}, loadNs("BisAlt.lua").BIS_ALT or {}

local out, nBase, nAlt = {}, 0, 0
local altSpecs = {}
for _, c in ipairs(ORDER) do
  for s = 1, #SPEC[c] do
    local a, b = (A[c] or {})[s] or {}, (B[c] or {})[s] or {}
    for _, sl in ipairs(SLOTS) do
      if a[sl] ~= b[sl] then
        nBase = nBase + 1
        out[#out + 1] = "- **" .. CLASS[c] .. " " .. SPEC[c][s] .. "**, " .. SLOT[sl] .. ": " .. item(a[sl]) .. " -> " .. item(b[sl])
      end
      local x, y = ((AA[c] or {})[s] or {})[sl] or {}, ((BA[c] or {})[s] or {})[sl] or {}
      if table.concat(x, ",") ~= table.concat(y, ",") then
        nAlt = nAlt + 1
        local key = CLASS[c] .. " " .. SPEC[c][s]
        if not altSpecs[key] then altSpecs[key] = 0; altSpecs[#altSpecs + 1] = key end
        altSpecs[key] = altSpecs[key] + 1
      end
    end
  end
end

-- de donde sale cada objeto (Guild > BiS, el aviso al entrar en mazmorra)
local SA, SB = loadNs(oldAlt).BIS_SRC or {}, loadNs("BisAlt.lua").BIS_SRC or {}
local src = {}
do
  local ids = {}
  for id in pairs(SA) do ids[id] = true end
  for id in pairs(SB) do ids[id] = true end
  local list = {}
  for id in pairs(ids) do if SA[id] ~= SB[id] then list[#list + 1] = id end end
  table.sort(list)
  local function show(v) return v and (string.gsub(string.gsub(v, "^%a|", ""), "|", ", ")) or "(sin origen)" end
  for _, id in ipairs(list) do src[#src + 1] = "- " .. item(id) .. ": " .. show(SA[id]) .. " -> " .. show(SB[id]) end
end

print("### Objeto BiS de cada hueco")
if nBase == 0 then print("Sin cambios.") else print(table.concat(out, "\n")) end
print("")
print("### Alternativas (Guild > BiS)")
if nAlt == 0 then print("Sin cambios.")
else
  local parts = {}
  for _, k in ipairs(altSpecs) do parts[#parts + 1] = k .. " (" .. altSpecs[k] .. ")" end
  print(nAlt .. " huecos con alternativas cambiadas: " .. table.concat(parts, ", ") .. ".")
end
print("")
print("### De donde sale cada objeto")
if #src == 0 then print("Sin cambios.")
elseif #src > 40 then print(#src .. " objetos cambian de origen (los primeros 40):\n" .. table.concat(src, "\n", 1, 40))
else print(table.concat(src, "\n")) end
io.stderr:write("cambios: " .. nBase .. " BiS, " .. nAlt .. " alternativas, " .. #src .. " origenes\n")
