# Importar del simulador en Guild Helper

El addon acepta **un solo texto JSON** (desde la 1.69.0). Se pega en cualquiera de estos sitios:
- Guild > BiS > Importar
- Guild > Preparación > Importar
- el comando `/mascota importar`

El texto puede traer cualquiera de las partes de abajo, y se importa lo que venga. Con **Copiar** se obtiene lo que tienes ahora en el mismo formato: sirve para editarlo a mano o para pasarlo al simulador.

## Campos generales

| Campo | Qué es |
|---|---|
| `class` | Opcional. `"mage"`, `"warrior"`… Si no es la clase del personaje, no se importa nada. |
| `spec` | Opcional. Número del addon (1-4) o nombre de WoWSims. Si falta, va a la spec que estés viendo o la que llevas. |
| `player` | Opcional. Si los campos vienen dentro de `"player": {...}` (como en WoWSims), también se leen. |

Números de spec del addon:

| Clase | 1 | 2 | 3 | 4 |
|---|---|---|---|---|
| Guerrero | Armas | Furia | Protección | |
| Paladín | Sagrado | Protección | Reprensión | Shockadin |
| Cazador | Bestias | Puntería | Supervivencia | Supervivencia cuerpo a cuerpo |
| Pícaro | Asesinato | Combate | Sutileza | |
| Sacerdote | Disciplina | Sagrado | Sombras | |
| Chamán | Elemental | Mejora | Restauración | |
| Mago | Arcano | Fuego | Escarcha | |
| Brujo | Aflicción | Demonología | Destrucción | |
| Druida | Equilibrio | Feral | Restauración | Feral tanque |

Nombres de WoWSims que también valen:
- **Guerrero:** `arms`, `fury`, `protection`.
- **Paladín:** `holy`, `protection`, `retribution`, `shockadin`.
- **Cazador:** `beast_mastery`, `marksman`, `survival`, `survival_melee`.
- **Pícaro:** `assassination`, `combat`, `subtlety`.
- **Sacerdote:** `discipline`, `holy`, `shadow`.
- **Chamán:** `elemental`, `enhancement`, `restoration`.
- **Mago:** `arcane`, `fire`, `frost`.
- **Brujo:** `affliction`, `demonology`, `destruction`.
- **Druida:** `balance`, `feral`, `restoration`, `feral_tank`/`guardian`.

## BiS personalizado

Hay dos formas, y se pueden juntar.

**1. Equipo en el orden de WoWSims** (`gear` o `equipment`). Son 17 huecos con `{"id":…,"enchant":…}`, o `{}` si el hueco va vacío:

```json
{"class":"mage","spec":3,"gear":{"items":[
  {"id":16914,"enchant":2588}, {"id":18814}, {"id":16917}, {"id":19378}, {"id":16916}, {"id":16918}, {"id":16913},
  {"id":19136}, {"id":16915}, {"id":19131}, {"id":19403}, {"id":19147}, {"id":19379}, {"id":18820},
  {"id":19356,"enchant":2504}, {}, {"id":19367}]}}
```

El orden de los 17 huecos es: cabeza, cuello, hombros, espalda, pecho, muñecas, manos, cintura, piernas, pies, anillo 1, anillo 2, abalorio 1, abalorio 2, mano derecha, mano izquierda y distancia.

Si los objetos traen `enchant`, esos encantamientos también pasan a Preparación.

**2. Mapa `bis` por hueco.** El primer objeto es tu BiS. Los demás son **alternativas**: salen arriba del todo, en "De tu simulador", al elegir ese hueco en Guild > BiS.

```json
{"spec":"frost","bis":{"head":16914,"neck":[18814,19885],"finger1":19403,"trinket1":[19379,18820],"mainhand":19356}}
```

Nombres de hueco: `head`, `neck`, `shoulder`, `back`, `chest`, `wrist`, `hands`, `waist`, `legs`, `feet`, `finger1`, `finger2`, `trinket1`, `trinket2`, `mainhand`, `offhand` y `ranged`.

El BiS se guarda como siempre (registros BL), así que lo ve toda la guild. Las alternativas, los consumibles y los encantamientos se guardan solo en tu personaje.

## Consumibles (Guild > Preparación)

**Lista propia** (`consumables`). Cada fila es una cosa que hay que llevar. Si una fila tiene varios ids, vale cualquiera de ellos:

```json
{"consumables":[
  {"kind":"flask","ids":[13512],"label":"Frasco de supremo poder"},
  {"kind":"elixir","ids":[13454]},
  {"kind":"food","ids":[13931,13935]},
  {"kind":"oil","ids":[20749]},
  {"kind":"potion","ids":[13444],"optional":true}]}
```

| `kind` | Cómo se comprueba que está puesto |
|---|---|
| `flask`, `elixir`, `other` | El buff del objeto está activo. |
| `food` | Tienes el buff "Bien alimentado". |
| `oil` | El arma lleva un encantamiento temporal. |
| `potion` | No se comprueba el buff: solo si lo llevas en la mochila. |

En todos los tipos se cuenta también cuántas unidades llevas en la mochila. `optional: true` marca la fila como opcional.

**ConsumesSpec de WoWSims** (`consumables` o `consumes`, como objeto). Se convierte solo:
- `flaskId` pasa a frasco.
- `elixirIds` pasa a un elixir cada uno.
- `foodId` pasa a comida.
- `mhImbueId` y `ohImbueId` pasan a piedra o aceite.
- `offensivePotId`, `resourcePotId`, `defensivePotId` y `potions` pasan a pociones opcionales.
- `conjuredId` y `extraIds` pasan a otros consumibles opcionales.

## Encantamientos (Guild > Preparación)

```json
{"enchants":{"head":2588,"wrist":{"enchant":1886,"name":"Brazales - Resistencia superior"},"back":{"enchant":1889,"spell":20015}}}
```

- **Claves:** `head`, `neck`, `back`, `chest`, `wrist`, `hands`, `legs`, `feet`, `weapon` y `offhand`. También valen los nombres de hueco de arriba.
- **Valor:** el número del encantamiento, o un objeto con estos campos:
  - `enchant`: el id de efecto. Es el mismo número que va en el enlace del objeto (`item:ID:ENCHANT`) y en el `enchant` de WoWSims.
  - `item`: el kit o arcano.
  - `spell`: el hechizo, para el tooltip.
  - `name`: el nombre a mostrar.
- **Comprobación:** con `enchant`, el addon comprueba que llevas **ese** encantamiento. Si llevas otro, sale "lleva otro encantamiento".

## A mano, dentro del juego

**Guild > BiS:**
- "Elegir" el hueco y poner el objeto con Mayús+clic en él o escribiendo su número.
- "Llevo" pone como BiS lo que tienes puesto en ese hueco.
- "Base" vuelve a la lista del addon.

**Guild > Preparación:**
- **Cada consumible:** "Cambiar" (elige la fila y pones el objeto en la caja de arriba), "Opcional"/"Imprescindible" y "Quitar". Con nada elegido, la caja **añade** un consumible.
- **Cada encantamiento:** "Cambiar" (número de encantamiento, o Mayús+clic en el kit o arcano), "Llevo" (el que tienes puesto) y "Quitar".
- **"Recomendada"** vuelve a la lista del addon.
