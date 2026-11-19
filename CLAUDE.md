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
- Los registros de juego (G, CR, L, H, J, A, D, BS, TE, GM, BJ) llevan al final una semilla al azar "~numero" que pone ns.AddOwn; los resultados usan r.seed, nunca solo r.id.
- El crash y el blackjack mezclan la semilla con ns.C.CASINO_SALT y vueltas extra (mitigacion anti-trampas: que un script externo no rehaga la formula a ojo). No es un cierre real (el codigo es publico). Si cambias esa formula, sube ns.PROTO.
- La simulación (Sim.lua) no puede depender de datos locales (lista de la guild, nombres, hora local): las acciones de oficial (X, Z, U, GB, Y) llevan el rango al final con ns.RankTag() y se validan con byOfficer(r).
- Idiomas (es/en): los textos de la interfaz van con L("texto en español") y su traducción en Locale_en.lua (E["..."] = "..."). Los datos (nombres, frases, logros...) se traducen en Locale_data_en.lua; la simulación usa SD (copia en español de ns.SIM_DATA), nunca ns.X de los datos. Lo que escribe Sim.lua (actividad, álbum, diario) se queda en español y se traduce al mostrarlo con ns.TS y las reglas de Locale_sim_en.lua: si añades un texto nuevo en Sim, añade su regla. La prueba 67 avisa de restos en español.
- La Huida (juego de correr): registros RN troceados "RN;t;semilla;trozo;total;movimientos" porque un mensaje de addon no puede pasar de 255 bytes (Comm.Send descarta lo que se pase). Los movimientos van en deltas sin comas (la letra separa). El modo tiktok (auto) juega con Sim.RunBot y no manda registros (no da fichas). Si tocas el calculo del juego, sube ns.PROTO.
- La Huida usa texturas propias en art/*.tga (256/128, potencia de 2): player_run/jump/slide (de espaldas), chaser (Hogger de espaldas), floor, coin, barrier, pit (=fuego en el suelo, saltar), beam (=rayo de energia elevado, deslizarse; dibujado con BlendMode ADD), oshadow (sombra bajo el rayo). Se referencian sin extension (RTEX en UI.lua). art/ NO esta en el ignore de .pkgmeta (va en el paquete). Cambiar solo las imagenes no toca el calculo: no hace falta subir PROTO.
