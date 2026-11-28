-- Prepara una version nueva: cambia el numero en Data.lua (ns.VERSION) y en MascotaGuild.toc (## Version) y anade la
-- entrada al principio de CHANGELOG.md (en ingles y en espanol, como las demas).
-- Uso, desde la raiz del repositorio:
--   texlua tools/nueva_version.lua 1.60.3 "Texto en ingles." "Texto en espanol."
-- (se pueden pasar varios pares de textos: ingles1 espanol1 ingles2 espanol2 ...). Despues: pasar las pruebas, commit y
-- push a main; GitHub publica en CurseForge cuando cambia el numero. Solo caracteres Latin-1 en los textos.
local ver = arg[1]
assert(ver and ver:match("^%d+%.%d+%.%d+$"), "uso: texlua tools/nueva_version.lua <x.y.z> \"ingles\" \"espanol\" [...]")
assert(arg[2] and arg[3], "faltan los textos del CHANGELOG (ingles y espanol)")

local function readAll(f) local h = assert(io.open(f, "rb")); local s = h:read("*a"); h:close(); return s end
local function writeAll(f, s) local h = assert(io.open(f, "wb")); h:write(s); h:close() end
local function replaceOnce(f, pat, rep)
  local s = readAll(f)
  local new, n = s:gsub(pat, rep, 1)
  assert(n == 1, "no encuentro el numero de version en " .. f)
  writeAll(f, new)
end

local old = readAll("Data.lua"):match('ns%.VERSION = "([%d%.]+)"')
assert(old, "no encuentro ns.VERSION en Data.lua")
assert(old ~= ver, "la version ya es " .. ver)
replaceOnce("Data.lua", 'ns%.VERSION = "[%d%.]+"', 'ns.VERSION = "' .. ver .. '"')
replaceOnce("MascotaGuild.toc", "## Version: [%d%.]+", "## Version: " .. ver)

local en, es = {}, {}
for i = 2, #arg, 2 do
  en[#en + 1] = "- " .. arg[i]
  if arg[i + 1] then es[#es + 1] = "- " .. arg[i + 1] end
end
local cl = readAll("CHANGELOG.md")
local head = "# Guild Helper\n\n"
assert(cl:sub(1, #head) == head, "CHANGELOG.md no empieza por '# Guild Helper'")
writeAll("CHANGELOG.md", head .. "## " .. ver .. "\n" .. table.concat(en, "\n") .. "\n" .. table.concat(es, "\n") .. "\n\n" .. cl:sub(#head + 1))
print(old .. " -> " .. ver .. " (Data.lua, MascotaGuild.toc, CHANGELOG.md)")
