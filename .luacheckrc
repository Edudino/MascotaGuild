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
}
globals = { "MascotaGuildDB", "MascotaGuildCharDB", "SlashCmdList", "SLASH_MASCOTAGUILD1", "SLASH_MASCOTAGUILD2",
  "SLASH_MASCOTAGUILD3", "SLASH_MASCOTAGUILD4", "UISpecialFrames" }
