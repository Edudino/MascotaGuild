-- 02_red_y_bloqueos (sacado de run.lua en la 1.60.0)
print("== 12. Interfaz y comandos ==")
ok, err = pcall(function()
  for _, tab in ipairs({ "inicio", "aventuras", "armario", "votos", "ranking", "historia", "jugar", "fichas", "perfil", "ayuda" }) do
    ana.ns.UI.OpenTab(tab)
    beto.ns.UI.OpenTab(tab)
  end
  ana.ns.UI.Tooltip(ana.env.UIParent)
  H.Slash(ana, "huella"); H.Slash(ana, "ayuda"); H.Slash(ana, "debug"); H.Slash(ana, "sync")
  H.Slash(ana, "mostrar"); H.Slash(ana, "mostrar"); H.Slash(ana, "")
  H.Slash(beto, "frase ¡Viva Los Pacos!")
  H.Slash(caro, "frase no debería")
  ana.ns.VoteCosmetic("parche")
  ana.ns.Pet(); ana.ns.Pet()
  H.Settle(30)
end)
check(ok, "todas las pestañas y comandos funcionan sin errores " .. tostring(err or ""))
check(#S(ana).phrases == 1, "solo los oficiales añaden frases")

print("== 13. Combate: no envía mensajes ==")
ana.combat = true
before = ana.sent or 0
quests(ana, 3); ana.ns.Flush()
H.Settle(10)
local during = (ana.sent or 0) - before
ana.combat = false
H.Settle(10)
check(during == 0, "Ana no envía nada en combate (" .. during .. " mensajes)")
check(allEqual(H.Hashes({ ana, beto, caro, eva })), "tras el combate se sincroniza")

print("== 14. Bloqueo de mensajes de Midnight (código 11) ==")
ana.lockdown = true
quests(ana, 4); ana.ns.Flush()
H.Settle(30)
local bh = H.Hashes({ ana, beto })
check(bh[1] ~= bh[2], "durante el bloqueo los demás aún no lo ven")
ana.lockdown = false
H.Settle(30)
check(allEqual(H.Hashes({ ana, beto, caro, eva })), "al terminar el bloqueo se envía lo pendiente sin perder nada")

print("== 14b. Bloqueo largo: la cola no se queda atascada ==")
local _ = (function()
  ana.lockdown = true
  quests(ana, 4); ana.ns.Flush()
  H.Settle(700) -- el juego rechaza todo muchos minutos: se descartan los atascados (a los 5 min)
  ana.lockdown = false
  H.Settle(200)
  check(ana.ns.Comm.Idle(), "tras un bloqueo largo la cola vuelve a quedar libre")
  check(allEqual(H.Hashes({ ana, beto, caro, eva })), "y lo descartado se recupera por la sincronizacion")
end)()

local _ = (function()
  local okM, errM = pcall(function() H.Slash(ana, "modelos") end)
  check(okM, "/mascota modelos no falla " .. tostring(errM or ""))
  local okE, errE = pcall(function() H.Slash(ana, "huella") end)
  check(okE, "/mascota huella no falla " .. tostring(errE or ""))
  local okE2, errE2 = pcall(function() H.Slash(ana, "huella ana") end)
  check(okE2, "/mascota huella <nombre> no falla " .. tostring(errE2 or ""))
  local okE3, errE3 = pcall(function() H.Slash(ana, "huella ana 1 5") end)
  check(okE3, "/mascota huella <nombre> desde hasta no falla " .. tostring(errE3 or ""))
end)()

