# Guild Helper · Auditoría de estabilidad del 12 de diciembre de 2026

Base v1.80.1 (2e364c8). Pruebas en Lua 5.1 con la API de WoW simulada. La propuesta mantiene la versión y el protocolo 55. No se ha publicado.

## Fallos reproducidos y correcciones locales

| Situación | Antes | Con el parche |
|---|---|---|
| Dos oficiales eligen 1.79.7 y 1.80.1 el mismo segundo | Tras 10 minutos, uno seguía viendo 1.79.7 y dos veían 1.80.1 | A igualdad de fecha se conserva la más alta. Una orden posterior permite bajarla o quitarla. Los clientes anteriores conservan su regla antigua. |
| Dos emisores usan el mismo identificador de tirada | El temporizador de la primera podía cerrar la segunda | Se comprueba la identidad de la tirada y el emisor del cierre. |
| Datos guardados con esquema 1 y tipos incorrectos | Cinco escenarios fallaron al iniciar o abrir la interfaz. Otro aceptó escala 10 | Los seis abren. Los campos estructurales inválidos se apartan en damagedFields o damagedRoot y se reinician los ajustes visuales inválidos. Esto no reconstruye registros perdidos ni valida cada registro interno. |

La batería original dio 1.496 comprobaciones normales y 1.495 de estrés. Con 11 comprobaciones nuevas pasaron 1.507 y 1.506 respectivamente, sin fallos. El transporte RAID opcional se probó aparte. No se ejecutó luacheck en esta propuesta.

## Pruebas complementarias

| Script en tests | Resultado observado |
|---|---|
| twoYears.lua | 1.000 personajes, un cliente activo, 730 días, 730.000 reservas procesadas. Quedaron dos semanas de reservas. Estado serializado de 1.247.400 bytes el día 300 y 1.257.461 el 730. Es el estado de la simulación, no el tamaño del archivo de WoW. |
| raid40.lua | 40 clientes, cuatro tandas de diez desconexiones, 12 % de pérdida configurada. Coincidieron los 40 estados y se vieron las 1.600 combinaciones de cliente y reserva. 3.934 mensajes al final, máximo 220 bytes. |
| raidChannel.lua | Se añadió al simulador el envío RAID opcional entre clientes. Sin pérdidas se abrieron y cerraron 39 de 39 ventanas. Con 12 % de pérdida y cinco tiradas se abrieron 194 de 195 y 190 recibieron cierre a tiempo. Ninguna quedó abierta tras 100 s. Se fuerza la condición de grupo de hermandad. |
| mixThree.lua | 12 clientes con código real de 1.79.7, 1.80.0 y 1.80.1. Tres desconectados mientras los otros nueve reservaban. Todos vieron las nueve reservas al volver y tras actualizar. El caso no garantiza compatibilidad de copias completas. |
| checks181.lua | Diez salidas y reingresos con reserva oculta y recuperada. Rangos 0 y 1 pudieron bloquear reservas, 2 y 3 no. La reserva 999 se perdió en el cierre antes de transmitir y volvió la 110 guardada. |
| handover.lua | Empate a 88 ordenado por nombre. Un segundo dado de 100 se marcó como repetido y no cambió el resultado. El antiguo maestro no pudo entregar al perder el rol. Tras entrega y pérdida del rango, el nuevo líder registró manualmente el +1. El cargo transmitido se recuperó al reiniciar. El no transmitido se perdió. |
| weekCasino.lua | Siete días, 200 personajes, 10.080 apuestas entre dados y tragaperras. Sin saldos negativos. El estado final por lotes coincidió con el incremental. La batería general también cubre otros juegos. |
| race181.lua | Reproduce las decisiones simultáneas. En 18 archivos se revisaron 1.264 claves literales únicas. No faltaron entradas inglesas entre las que tenían tres letras consecutivas. No cubre textos dinámicos, calidad lingüística ni recortes. |

## Pendientes por impacto

1. **Reparto de botín.** Antes de cambiar de maestro, confirmar lo entregado. Si el relevo ya ha ocurrido, consultar el historial y registrar solo lo que falte. No repetir Dar. Proponer un aviso de entrega sin confirmar y un acuse de recepción para los cargos. El cierre abrupto puede perder acciones locales sin guardar ni transmitir.
2. **Avisos de tirada.** Evaluar un reenvío breve con el mismo identificador y hora original. Mantener el cierre y la deduplicación. Probar pérdidas en ráfagas y cambios de líder con dos clientes reales.
3. **Casino.** Sin eventos, bote ni bonificaciones, los dados devuelven 83,33 % de media. Las tragaperras pagan 72,22 % con una ficha y 93,06 % con dos. Hay 90 parejas entre 216 combinaciones y los triples suman 66. La pareja de una ficha paga una por redondeo. La estadística de suerte usa 1,5 y sobreestima la expectativa en apuestas impares. La interfaz tampoco aclara que tres calaveras normalmente pagan cero. Conviene corregir el cálculo y el texto en una revisión coordinada del protocolo. No se han cambiado premios ni saldos.
4. **Rendimiento y arquitectura.** Con consulta simulada de coste constante, actualizar 1.000 miembros costó 2,43 ms de media en 100 pasadas. El simulador original recorría todos los clientes por cada miembro y arrojaba 39,11 ms. No extrapolar a FPS. El evento de roster reconstruye las tablas completas antes de limitar el repintado. Medir ráfagas dentro de WoW antes de agrupar eventos para no retrasar cambios de permisos. Los dos paneles de botín duplican la presentación de Dar y Confirmar. Conviene compartir esa lógica.
5. **Interfaz.** El máximo de ventana de 1.400 × 1.000 a escala 1,6 puede superar el espacio disponible. Validar en 1.366 × 768 y 1.920 × 1.080 con varias escalas, en combate y con los demás addons. La simulación no dibuja ni verifica solapamientos, acciones protegidas o rendimiento real.

## Repetición

Desde tests, ejecutar lua5.1 run.lua .. y repetir con SLICE_STRESS=1. Para las simulaciones ejecutar lua5.1 seguido del nombre de cada script y .. como argumento. Para mixThree.lua definir OLD_797 y PREVIOUS_ADDON con las rutas absolutas a las carpetas de v1.79.7 y v1.80.0. PREVIOUS_ADDON también activa la compatibilidad real en el caso 149. Los tiempos y recuentos de red pueden variar. Los scripts adicionales imprimen mediciones y no sustituyen las aserciones de la batería estándar.
