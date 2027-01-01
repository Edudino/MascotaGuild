-- Pruebas de Guild Helper: simulador de varios jugadores (harness.lua) y casos en tests/casos/, por temas.
-- Uso: cd tests && texlua run.lua ..   (o lua5.1).  SLICE_STRESS=1 para la prueba de estres.
-- Los casos se ejecutan en orden (cada fichero sigue con el mundo que deja el anterior) y comparten las variables
-- globales de este entorno (H, check, los personajes ana, beto... y los ayudantes como quests o allEqual). Lo que es de
-- un solo fichero va con local.
local CASES = {
  "00_base", "01_mascota", "02_red_y_bloqueos", "03_juegos", "04_cuentas_y_juegos", "05_calendario_y_guild",
  "06_juegos_y_huida", "07_versiones_y_oficiales", "08_bis_y_rendimiento", "09_sincronizacion",
  "10_trinkets_bis_y_limpieza", "11_transiciones", "12_estabilidad", "13_relevo", "14_listas", "15_botin40", "16_banda", "17_odyn", "18_espacio_tiradas",
  "19_confirmacion_botin", "20_reservas", "21_banda", "22_rendimiento", "23_composicion", "24_combate", "25_presupuesto", "26_sync", "27_doble_sr", "28_colores", "29_anuncio", "30_materiales", "31_carga_botin", "32_solo_guild", "33_aviso_sonoro", "34_mi_dia", "35_equipo_dia", "36_blackjack", "37_revision", "38_encantamientos", "39_consumibles", "40_interfaz", "41_odyn_ventanas", "42_geometria", "43_sacrificio", "99_final",
}
local env = setmetatable({}, { __index = _G })
for _, name in ipairs(CASES) do
  local path = "casos/" .. name .. ".lua"
  local chunk, err
  if setfenv then
    chunk, err = loadfile(path)
    if chunk then setfenv(chunk, env) end
  else
    chunk, err = loadfile(path, "t", env)
  end
  if not chunk then error(err) end
  local t0 = os.clock()
  local ok, e = xpcall(chunk, debug.traceback)
  if os.getenv("TIEMPOS") then io.stderr:write(string.format("%-28s %6.1f s\n", name, os.clock() - t0)) end
  if not ok then print("ERROR en " .. path .. ": " .. tostring(e)); os.exit(2) end
end

