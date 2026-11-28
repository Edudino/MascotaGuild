-- Regenera BiS.lua y BisAlt.lua a partir de los datos del addon OneForAll - Forever (GPL-3.0, smoergi).
-- Uso (desde la raiz del repositorio, con texlua o lua5.1):
--   texlua tools/bis/generar.lua <carpeta OneForAll> [version de OneForAll]
--   p. ej.  texlua tools/bis/generar.lua /tmp/ofa/OneForAll 6.3.0
-- La carpeta es la de dentro del zip de CurseForge (la que tiene Data/BisLists.lua). Mantiene la cabecera de los dos
-- ficheros (cambia solo el numero de version de OneForAll si se da) y reescribe el resto. Despues: pasar las pruebas
-- y comparar con git diff. Este directorio no va en el paquete (.pkgmeta).
local ofa, ver = arg[1], arg[2]
assert(ofa, "uso: texlua tools/bis/generar.lua <carpeta OneForAll> [version]")
if not ofa:match("/$") then ofa = ofa .. "/" end
OFA = ofa
local here = (arg[0]:match("^(.*)/[^/]*$") or ".") .. "/"

local function run(script)
  local out = {}
  local realPrint = print
  print = function(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end out[#out + 1] = table.concat(t, "\t") end
  local ok, err = pcall(dofile, here .. script)
  print = realPrint
  assert(ok, err)
  return table.concat(out, "\n")
end

local function rewrite(file, mark, body)
  local fh = assert(io.open(file, "rb")); local s = fh:read("*a"); fh:close()
  local i = assert(s:find(mark, 1, true), "no encuentro " .. mark .. " en " .. file)
  local head = s:sub(1, i + #mark - 1)
  if ver then head = head:gsub("OneForAll %- Forever[%d%. ]*%(smoergi", "OneForAll - Forever " .. ver .. " (smoergi") end
  local new = head .. "\n\n" .. body:gsub("%s+$", "") .. "\n"
  fh = assert(io.open(file, "wb")); fh:write(new); fh:close()
  io.stderr:write(file .. ": " .. #new .. " bytes\n")
end

rewrite("BiS.lua", "ns.BIS_BASE = ns.BIS_BASE or {}", run("base.lua"))
rewrite("BisAlt.lua", "ns.BIS_SRC = ns.BIS_SRC or {}", run("alt.lua"))
