# Notas para Claude

- Addon de WoW Forever (cliente moderno, Lua 5.1, interfaz 16001). Proyecto CurseForge 1811149.
- Antes de publicar: `cd tests && texlua run.lua ..` (o `lua5.1`) tiene que dar 0 fallos.
- Publicar = subir versión (Data.lua `ns.VERSION`, toc `## Version`, CHANGELOG.md), commit y push a main. El workflow `release.yml` crea la etiqueta y sube a CurseForge (desde la sesión no se pueden subir etiquetas).
- Subir `ns.PROTO` cuando cambie Sim.lua o el formato de mensajes: si no, clientes de versiones distintas calculan mascotas distintas.
- Nunca escribir un archivo con `open(f,'w').write(open(f).read()...)`: lo vacía (así se rompió el .toc en 1.3.2).
- Solo caracteres Latin-1 en los textos: la fuente de WoW no tiene →, ←, —, ✓ ni emojis.
- Todo lo que afecte al estado de la mascota tiene que ser determinista (sin pairs() sin ordenar, sin math.random) y usar ns.Rand / ns.Hash.
- Identidad = GUID del personaje (ns.Me()). Los nombres de Forever llevan espacio ("Nombre Apellido"): nunca identificar por nombre. Los nombres se publican con el registro I y se muestran con ns.Short(guid).
- Wowdle: la lista ns.WOWDLE_CODED (cifrada; ns.WordleEncode("PALABRA") da el texto a añadir) es SOLO para añadir al final (no reordenar ni borrar), o cambiarían las palabras de días pasados y futuros.
- Los registros de juego (G, CR, L, H, J, A, D, BS, TE) llevan al final una semilla al azar "~numero" que pone ns.AddOwn; los resultados usan r.seed, nunca solo r.id.
- La simulación (Sim.lua) no puede depender de datos locales (lista de la guild, nombres, hora local): las acciones de oficial (X, Z, U, GB, Y) llevan el rango al final con ns.RankTag() y se validan con byOfficer(r).
