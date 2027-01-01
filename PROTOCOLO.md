# Protocolo entre addons de Guild Helper

Todo viaja como mensajes de addon con el prefijo `MascotaGuild` por el canal `GUILD` o por susurro (`WHISPER`).
Cada mensaje es texto separado por `;` y **no puede pasar de 255 bytes** (`Comm.Send` descarta lo que se pase).
El juego deja unos **1 mensaje por segundo** por la guild; por susurro, unos 5 por segundo (`Comm.lua`, tokens).

Los mensajes los entienden todas las versiones salvo donde se indica. **Regla:** las versiones viejas ignoran los tipos
que no conocen y los campos de más al final; todo lo nuevo tiene que seguir funcionando con ellas (prueba 99,
`cl.oldProto` en `tests/harness.lua`). Cambiar el formato de un mensaje que ya existe obliga a subir `ns.PROTO`
(`Data.lua`), y eso separa a quien no actualice: mejor añadir un tipo nuevo o un campo al final.

## Mensajes

| Tipo | Canal | Formato | Para qué | Desde |
|---|---|---|---|---|
| `R` | GUILD / susurro | `R;autor;seq;registro` | Un registro (ver abajo). Lo manda su autor al hacerlo o alguien que lo reenvía. | siempre |
| `B` | GUILD / susurro | `B;autor;seq=registro,seq=registro...` | Varios registros del mismo autor juntos. Los registros con comas van sueltos como `R`. | siempre |
| `X` | GUILD / susurro | `X;dia;autor;a-b,c,...` | Al atender `K`: registros que cuento como recibidos pero cuyo texto ya no tengo (anteriores a la copia compactada `dia`). Quien tenga la misma copia los apunta como saltados y deja de esperarlos. | 1.79.3 |
| `L` | RAID / PARTY (prefijo `MascotaGuildL` desde 1.79.7, y tambien el de siempre) | `L;r;objeto;segundos;token;banda;hora[;2;grupo;reservas]` / `L;e;token` | Tirada de botin del maestro despojador: abre / cierra la tarjeta para tirar. Desde 1.91.0, el 2 activa el mejor de dos dados con doble SR. El maestro adjunta la huella de los GUID ordenados y un dígito 0, 1 o 2 por jugador. Si el grupo difiere, se consultan las reservas locales. Sin el 2 se mantiene la prioridad antigua. Los dados proceden del chat del sistema. El prefijo propio evita el limite de envio que gasta la sincronizacion; se ignora el repetido (token) y si llega tarde sale con el tiempo que queda. | 1.76 (hora y prefijo: 1.79.7) |
| `C` | RAID / PARTY / WHISPER (prefijo `MascotaGuildL`) | `C;q;token` / `C;a;token;guid;frasco;comida;elixires;elixires_que_tocan;aceite;pociones;sin_encantar;durabilidad[;otros;elixires_en_bolsas;perfil;lectura;detalle;parcial;encantos]` (otros = ids de frascos o elixires puestos que no son los de su lista, 1.86.2; frasco `o` = lleva otro) | Repaso de la banda (RaidCheck.lua): un oficial pregunta y cada uno contesta con lo suyo (frasco/comida/aceite: `1` puesto, `b` en la mochila, `0` no, `-` no le toca). Desde 2.2.6, el campo parcial conserva los dos indicadores de lectura y añade tres bits opcionales (poción obligatoria ausente, otro consumible ausente, otro consumible sin usar). No es registro. El aviso individual `C;w;token;guidDestino` solo se acepta por WHISPER si el GUID es el propio y lo envía un oficial del grupo. Se ignoran los avisos colectivos antiguos. | 1.86.0 |
| `S` | GUILD | `S;proto;ver;dia;n;hash;guid;nombre;lo;hi;huella;autor=seq,...` | Resumen completo: quién soy, mi copia compactada (día, nº, hash), hasta dónde tengo de cada autor (en trozos `lo..hi` de 2-3 autores por mensaje) y la huella de mi mascota (`hora:registros:hash`). | siempre |
| `D` | GUILD | `D;proto;ver;guid;nombre;dia;n;hash;huella-registros;huella-mascota` | Resumen corto de 1 mensaje. Si la huella de registros coincide con la mía, no hace falta nada más; si no, cada uno manda su `S`. Solo se usa cuando todos los conectados tienen la 1.55.0 o más nueva. | 1.55.0 |
| `Q` | susurro (o GUILD si los susurros fallan) | `Q;dia[;guid][;z]` | Pide mi copia compactada (snapshot) de ese día. Con `z` (4.º campo) la quiere comprimida. | siempre (`z` 1.55.0) |
| `P` | susurro / GUILD | `P;dia;i;n;hash;trozo` | Trozo `i` de `n` de una copia compactada sin comprimir. | siempre |
| `Y` | susurro | `Y;turno` | Desde 1.90.2 se negocia con `K;dia;;yo;z;turno;anterior`. Tras encolar los Z de 600 registros, el ayudante confirma la tanda. Solo se adelanta la siguiente petición con progreso real y turno y emisor coincidentes. Si se pierde Y se recupera por tiempo. Los S privados entre clientes iguales pueden omitir metadatos y rangos, conservando el GUID y las secuencias en sus campos habituales. | 1.90.2 |
| `K` | susurro (o GUILD con el guid del ayudante) | `K;dia[;guid;yo][;z]` | Pide una puesta al día: todos los registros desde la copia del día `dia` (solo los que me faltan si el otro tiene mi `S`). Con `z` (5.º campo) la quiere comprimida. | siempre (`z` 1.55.0) |
| `N` | susurro | `N;autor;desde;hasta[;z]` | Pide un trozo pequeño (máx. 60) que me falta de un autor. Con `z`, comprimido. | 1.53.2 (`z` 1.55.0) |
| `Z` | susurro | `Z;id;i;n;trozo` | Trozo de un paquete comprimido con LibDeflate (`Bundle.lua`). `id` = `r<num>` (registros) o `s<num>.<dia>.<hash>` (copia compactada). Solo se manda a quien lo pidió con `z`. | 1.55.0 |
| `V` | GUILD | `V;version;hora;guid-oficial` | Versión mínima fijada por un oficial (`MinVer.lua`); `0` la quita. Se valida que el guid sea de un oficial y cuenta la de hora mayor. | 1.55.0 |

### Paquetes comprimidos (`Z`)
El contenido es una serie de piezas `<longitud>:<texto>`; cada pieza se comprime por separado (como mucho 4 KB sin
comprimir) con `LibDeflate:CompressDeflate` + `EncodeForWoWAddonChannel`. En los de registros, cada pieza descomprimida es
una serie de `<longitud>:<id>=<registro>`. Un paquete a medias se olvida a los 2 minutos (quien pidió vuelve a pedir).

## Registros

Un registro es `tipo;hora;...` y su identificador es `autor#seq` (autor = GUID del personaje; seq = número correlativo
de ese autor). La simulación (`Sim.lua`) los aplica en orden y **tiene que ser determinista**: todos calculan la misma
mascota con los mismos registros (prueba 107 para los `pairs()`). Tipos que entiende `Sim.Parse`:

`A B BA BJ BK BL BS BV C CA CL CO CR D E EE EQ EV F G GB GD GM H HC I J K L M N O PA PF LA LS LX PZ RC RL RN RO RX SK SR TE TJ U V W WD WG X Y Z ZQ`

- Los de juego (`G CR L H J A D BS TE GM BJ`) llevan al final una semilla `~numero` (`ns.AddOwn`).
- `EE;t;e.s.b,e,0,...` (1.86.4+, protocolo 58): encantamiento, sufijo aleatorio y primer bonus de cada hueco del equipo, en el mismo orden que `EQ` (el `EQ` no se toca para no romper a las versiones viejas). Sirve para el tooltip de la ficha.
- `RX;t;guid;rol;main;clase;nivel;rN` (1.75+): un oficial apunta, cambia o quita (rol `-`) del roster a otro personaje.
- Mensaje `L` (1.77+, por RAID/PARTY, no es registro): `L;r;objeto;segundos;token;banda` el maestro despojador empieza una tirada (a todos les sale la ventanita para tirar) y `L;e;token` se acabó. Las versiones viejas lo ignoran.
- Botín de banda (1.76+, Botin.lua): `LS;t;inst;nombre;id,id...` botín visto en una banda; `SR;t;inst;semana;id;id` reservas (0 = hueco libre; la semana es Sim.LootWeek, miércoles 04:00 UTC); `SK;t;inst;semana;1|0;rN` bloquear reservas; `LA;t;inst;id;guid;sr|ms|os|de;rN` adjudicar (ms suma +1); `LX;t;idRegistroLA;rN` deshacer; `PZ;t;inst;rN` reinicia solo esa banda desde 2.2.3 (sin inst es el reinicio histórico global). Los ajustes antiguos sin instancia se conservan sin asignar. Actualizar a todos los oficiales antes de repartir. `PA;t;guid;cambio;inst;rN` (1.86, protocolo 57) un oficial suma o quita +1 a alguien (no baja de cero).
- Las acciones de oficial (`X Z U GB Y RX SK LA LX PZ PA SC`) llevan el rango al final (`ns.RankTag`) y se validan con `byOfficer`.
- `SC;t;generación;nacimiento;rN` (protocolo 59) sacrifica la mascota de la hermandad. Requiere rango 0 o 1 y una mascota que haya salido del huevo. La generación y el instante de nacimiento deben coincidir al aplicar el registro. Si dos oficiales confirman a la vez, solo el primer registro en el orden de simulación tiene efecto.
- `RN` (La Huida) va troceado: `RN;t;semilla;trozo;total;movimientos`.
- Un registro que una versión no entiende **no se descarta**: se guarda en `g.unk`, se reenvía a quien lo pida y se
  vuelve a leer al actualizar (`ns.RetryUnknown`).

## Sincronización, en resumen

1. Cada 3 min: `D` si todos son 1.55.0+, si no `S` (y un `S` cada 15 min de todas formas).
2. Al ver que a otro le falta algo mío: se lo **empujo** por la guild (`B`/`R`), como mucho 3 veces por registro en 30 min,
   y solo si la cola de fondo tiene menos de 100 mensajes. Empuja primero el conectado de GUID menor que lo tiene; los
   demás esperan 6 s más cada uno (`Comm.PushRank`), y si oyen que otro ya lo mandó, no lo mandan.
3. Si me faltan menos de 40 registros y llevo 20 s así: pido con `N` a alguien que los tenga (versión 1.53.2+).
4. Si me faltan 40 o más: pido una puesta al día con `K` al que más tenga de lo que me falta (mejor si comprime).
5. Si mi copia compactada es más vieja que la de otro: la pido con `Q`.
6. Quien atiende `K`, `N` y `Q` tiene un tope total (`Comm.ServeOK`: cubo de 40 puntos que se rellena a 1 por segundo;
   `K` y `Q` cuestan 10, `N` 1), además de la pausa por jugador. Lo que no se atiende se vuelve a pedir.

Versión del protocolo actual: `ns.PROTO = 59` (Data.lua). Versión de los datos guardados: `ns.DB_SCHEMA` (Core.lua).

## Protocolo 55 (candidato 1.80.1)

El reinicio PZ reconoce el rango histórico en el tercer campo. Las adjudicaciones
conservan el identificador del último reinicio para deshacer en el mismo segundo.
Los registros PF y EQ completos tienen prioridad sobre un prefijo truncado en una coma.
Los cambios se aplican al reconstruir registros, sin reescribir copias ya compactadas.

Las colas locales se separan por hermandad y personaje. Las entradas antiguas que
carecen de autor se conservan en g.unassigned. El líder puede ratificar una mínima
ya aceptada si el oficial original pierde el rango. Se conserva la fecha original.

Con maestro despojador, Dar intenta la entrega. Confirmar registra la adjudicación
y el +1 si corresponde. Comprobar la entrega en el juego antes de confirmar.
Cancelar descarta la adjudicación pendiente y no revierte un objeto ya entregado.

Durante la transición de 1.80.0 (54) a 1.80.1 (55) se recuperan registros recientes
por rangos acotados de hasta 60 elementos. El puente usa los registros individuales
y no negocia la adopción de copias compactadas de otro protocolo. Para recuperar
historial ya compactado hace falta que un miembro con datos completos se actualice.
Las reglas nuevas de +1 se aplican al reconstruir con la versión nueva.

El saludo entre clientes iguales usa la huella corta. La discrepancia sigue
activando el intercambio de resúmenes completos. Se conservan en la simulación
las reservas y bloqueos de la semana actual y la anterior. La limpieza se ejecuta
al cambiar el día y no afecta a las adjudicaciones.

## 1.80.2 (56)

- L;r y L;e se repiten al segundo y a los 2,5 s por el prefijo de botin. La apertura conserva el instante original.
- L;p;token;guidGanador;tipo;clave describe una entrega pendiente en la tirada observada. Es informativo. El nuevo maestro debe ser oficial, verificar la entrega y pulsar dos veces. Sin aviso recibido, consultar el historial antes de intervenir.
- LA admite una clave opcional GUID:inicio:token antes del rango. Las ultimas 600 claves se conservan incluso al deshacer. Los clientes anteriores no deduplican confirmaciones de dos maestros distintos. Actualizar a ambos antes de usar el relevo.
- Los registros LA se envian de inmediato y se vuelven a poner en cola a los tres segundos con el mismo id. Sin copia en otro cliente ni guardado local, un cierre abrupto puede perder el reparto.
- La estadistica de suerte incluye el redondeo de parejas. Los pagos no cambian. Las copias completas requieren protocolo 56. Se mantiene la recuperacion limitada de registros recientes con 1.80.0 y 1.80.1.

### Encantamientos del repaso de banda

El campo 19 de la respuesta C;a es opcional. Empieza por B (base) o C (personal) y contiene un carácter por posición en PREP_ENCH_ORDER. Y indica el efecto recomendado, O otro efecto, M ningún efecto, U lectura incompleta y - un hueco que no se evalúa. El campo 11 solo suma M. Si falta el desglose, el total de clientes anteriores se muestra como un dato por revisar porque puede incluir efectos distintos. La respuesta completa sigue limitada a 240 bytes.
