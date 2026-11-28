-- luacheck (revision automatica del codigo; se pasa en GitHub, de momento solo avisa)
std = "lua51"
max_line_length = false
exclude_files = { "libs/**", "tests/**", "tools/**" }
-- la API de WoW son cientos de globales: no se avisa de leerlas (113). Si de crearlas o cambiarlas sin querer.
ignore = {
  "113",        -- leer una global (API de WoW)
  "212",        -- argumento sin usar (los manejadores de eventos reciben mas de los que usan)
  "213",        -- variable de bucle sin usar
  "542",        -- rama vacia
  -- aceptado por estilo (revisado en la 1.60.0): reutilizar nombres cortos (c, n, rows...) dentro de una funcion,
  -- variables que se inicializan antes de un if que siempre las asigna, y el "primer elemento" con un bucle y break
  "411", "421", "422", "431", "311", "512",
  "211/ADDON",  -- local ADDON, ns = ... (lo da WoW a cada fichero)
  "143/table",  -- table.unpack como respaldo de unpack (Lua 5.1 no lo tiene; las pruebas tambien corren en 5.3)
}
globals = { "MascotaGuildDB", "MascotaGuildCharDB", "SlashCmdList", "SLASH_MASCOTAGUILD1", "SLASH_MASCOTAGUILD2",
  "SLASH_MASCOTAGUILD3", "SLASH_MASCOTAGUILD4", "UISpecialFrames" }
