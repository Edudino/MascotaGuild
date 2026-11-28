-- 00_base (sacado de run.lua en la 1.60.0)
package.path = "./?.lua;" .. package.path
H = dofile("harness.lua")
math.randomseed(42)

passed, failed = 0, 0
function check(cond, msg)
  if cond then passed = passed + 1; print("  ok   " .. msg)
  else failed = failed + 1; print("  FAIL " .. msg) end
end
function allEqual(t)
  for i = 2, #t do if t[i] ~= t[1] then return false end end
  return true
end
function S(cl) cl.ns.Recompute(); return cl.ns.S end
function K(cl) return cl.ns.MyKey() end -- jugador (cuenta)
function ns_ach_xp(st) -- XP que han dado los logros a esta generacion
  local n = 0
  for _, e in ipairs(st.album) do
    if e.k == "ach" and e.g == st.gen then n = n + tonumber(string.match(e.x, "%+(%d+) XP")) end
  end
  return n
end
function lastChat(cl, pat)
  for i = #cl.chat, 1, -1 do if string.find(cl.chat[i], pat, 1, true) then return true end end
  return false
end
function quests(cl, n) for _ = 1, n do H.Fire(cl, "QUEST_TURNED_IN", 1, 100, 0) end end
function fish(cl, n) cl.fishing = true; for _ = 1, n do H.Fire(cl, "LOOT_OPENED") end; cl.fishing = false end
function flushAll(list) for _, cl in ipairs(list) do cl.ns.Flush() end end

print("== 0. Archivo .toc ==")
do
  local f = io.open(arg[1] .. "/MascotaGuild.toc"); local toc = f and f:read("*a") or ""; if f then f:close() end
  check(string.find(toc, "## Interface: 16001", 1, true) ~= nil, "el .toc tiene la versión de interfaz de Forever")
  local all = true
  for _, fn in ipairs({ "Data.lua", "Core.lua", "Sim.lua", "Comm.lua", "Events.lua", "UI.lua", "Commands.lua" }) do
    if not string.find(toc, fn, 1, true) then all = false end
  end
  check(all and string.find(toc, "SavedVariables: MascotaGuildDB", 1, true), "el .toc lista todos los archivos y los datos guardados")
end

print("== 0b. Lectura de registros ==")
do
  local probe = {}
  for _, f in ipairs({ "Data.lua", "Core.lua" }) do
    local chunk = loadfile(arg[1] .. "/" .. f)
    if setfenv then setfenv(chunk, setmetatable({ UnitFullName = function() end }, { __index = _G })) end
    chunk("MascotaGuild", probe)
  end
  local okAll = true
  for _, kind in ipairs({ "C", "D", "N", "I", "M", "O", "G", "H", "J", "L", "Z", "U", "CR", "CO" }) do
    if probe.RecTime(kind .. ";1796000000;x") ~= 1796000000 then okAll = false; print("     falla con " .. kind) end
  end
  check(okAll, "se lee la hora de todos los tipos de registro (también los de 2 letras: CR, CO)")
end

-- las pruebas antiguas hacen cientos de misiones de golpe: sin topes por hora (se prueban al final)
REAL_CAPS = { q = 40, l = 8, fi = 300, z = 40, b = 40, g = 6 }
H.SetCaps({ q = 1e9, l = 1e9, fi = 1e9, z = 1e9, b = 1e9, g = 1e9 })
ana = H.Client("Ana Ruiz", 0)    -- jefa de guild
beto = H.Client("Beto Gil", 1)  -- oficial
caro = H.Client("Caro Paz", 3)
dani = H.Client("Dani Sol", 3)
eva = H.Client("Eva Luz", 3)
fran = H.Client("Fran Mar", 3, "Fran Mar-Forever EU") -- la lista de la guild escribe su reino distinto

