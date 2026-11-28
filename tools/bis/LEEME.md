# Generadores de BiS

`BiS.lua` (un objeto recomendado por hueco) y `BisAlt.lua` (alternativas y origen de cada objeto) se generan de los
datos del addon **OneForAll - Forever** (smoergi, GPL-3.0), que a su vez vienen de las listas pre-raid de wowtbc.gg.
No se editan a mano.

Para actualizarlos:

1. Bajar el zip de OneForAll de CurseForge y descomprimirlo (hace falta la carpeta `OneForAll` con `Data/BisLists.lua`).
2. Desde la raiz del repositorio: `texlua tools/bis/generar.lua <carpeta OneForAll> <version>`
   (por ejemplo `texlua tools/bis/generar.lua /tmp/ofa/OneForAll 6.3.0`).
3. Revisar con `git diff` y pasar las pruebas (`cd tests && texlua run.lua ..`).

- `base.lua`: lista base (el objeto marcado como BiS en cada hueco, por clase y spec).
- `alt.lua`: hasta 8 alternativas por hueco y el origen (mazmorra y jefe, mision, oficio, JcJ, conjunto, mundo).
- `generar.lua`: ejecuta los dos y reescribe los ficheros manteniendo su cabecera.

Con los datos de OneForAll 6.3.0 da exactamente los ficheros de la 1.59.0. Esta carpeta no va en el paquete de CurseForge.
