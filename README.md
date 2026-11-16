# Mascota de Guild (Guild Pet) · WoW Forever

A shared guild pet that grows, evolves, goes on adventures and can die — fed by everything your guild does, with name votes, funerals and a weekly chip casino.

Addon de World of Warcraft: Forever para la guild **Sons of Odyn**. Instrucciones de uso en [LEEME.txt](LEEME.txt).

## Publicar una versión

Las versiones se publican solas en CurseForge (proyecto 1811149) al subir una etiqueta `vX.Y.Z`:

1. Sube `ns.VERSION` en `Data.lua` y `## Version` en `MascotaGuild.toc`. Si cambia el cálculo de la mascota o los mensajes, sube también `ns.PROTO`.
2. Añade la versión a `CHANGELOG.md`.
3. Pasa las pruebas: `cd tests && lua5.1 run.lua ..`
4. Commit y `git push origin main`.

GitHub Actions pasa las pruebas con Lua 5.1 y, si el `## Version` del .toc es nuevo, crea la etiqueta `vX.Y.Z`, empaqueta y sube a CurseForge con el secreto `CF_API_KEY`.
