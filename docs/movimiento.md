# Movimiento

Guía para llevar a SwiftUI lo que se ve en el [prototipo animado](https://claude.ai/artifact/PZtC8MUiHd6DFpJn3fZNbZ). El código del prototipo está en `diseno/prototipo/`.

El prototipo calcula sus muelles con la misma fórmula y los mismos parámetros que `.spring(response:dampingFraction:)`, así que estos valores se copian tal cual.

## Muelles

| Nombre | `response` | `dampingFraction` | Para qué |
|---|---|---|---|
| `vivo` | 0,32 | 0,78 | Casillas, selección, controles, números que cambian |
| `suave` | 0,44 | 0,86 | Filas, fichas, cambio de sección, cierres |
| `amplio` | 0,56 | 0,88 | Superficies grandes: calendario, notas, entrada, paneles |
| `sereno` | 0,50 | 1,00 | Trazos, sin rebote |

La opacidad no usa muelle: de 110 a 260 ms con salida suave.

## Reglas

1. **Todo sale de algún sitio.** Una ficha crece desde el elemento pulsado y vuelve a él.
2. **La dirección significa algo.** Bajar en la barra lateral trae el contenido desde abajo; el día siguiente entra por la derecha.
3. **Lo que ya estaba no parpadea.** Se desliza a su nuevo sitio; solo aparece lo nuevo.
4. **Los cierres son más cortos que las aperturas.**
5. **El escalonado es breve:** de 11 a 32 ms entre elementos.
6. **Con «Reducir movimiento»** solo queda un fundido de 140 ms.

## Transiciones

| Momento | Qué ocurre | En SwiftUI |
|---|---|---|
| Entrar | El botón se contrae; la tarjeta pasa a ser el panel, la barra negra del logo se convierte en «Ahora» y el punto azul, en el día de hoy | `matchedGeometryEffect` |
| Cambio de sección | La selección se desliza y el contenido entra en esa dirección | Las secciones siguen vivas y se mueven con `offset` y `opacity`: nada se crea al cambiar |
| Barra de crear | Se contrae en un botón fuera de Hoy y Recordatorios | `BarraComando`: el marco se anima |
| Crear o buscar | La barra crece hasta ser el panel; lo creado vuela a su sitio | `ComandoCapa`; cada fila dice dónde está con `nace` |
| Completar | La casilla se llena y el texto se tacha de izquierda a derecha | `Casilla`: trazo animado con `trim`; `tachado`: una línea que crece |
| Contadores y títulos | El texto antiguo sale y el nuevo entra | `Rueda`, propio |
| Cambiar de día en Hoy | La marca negra se desliza por la semana; el día entra por el lado al que vas. Con dos dedos sobre los días, un toque del trackpad por cada uno | `offset` y `.transition`; `NSHapticFeedbackManager` |
| Planificar | «Ahora» se pliega y cada tarjeta se convierte en su bloque de la rejilla de horas; al cerrar, hace el camino inverso | La misma `FilaVista` en las dos: cambian su sitio, su alto y su forma |
| Soltar a lápiz | La ficha vuela al hueco y queda con trazo discontinuo; sobre otra tarea, forman un bloque | `DragGesture`; el vuelo es una ficha aparte, en `VuelosVista` |
| Aceptar el plan | El trazo se vuelve sólido, cada pieza late una vez y vuelve la línea del día | `gota`, con `keyframeAnimator` |
| Concentración | El bloque crece hasta ocupar la ventana y, al salir, vuelve a su sitio | `matchedGeometryEffect` con recorte |
| Muesca | Se ensancha al empezar y se abre al pasar el puntero | Ventana propia (`NSPanel`); por probar |
| Añadir desde otra app | El panel aparece sobre lo que haya y, al guardar, se recoge en el icono de la barra de menús | `Flotante`, un `NSPanel` transparente que ocupa la pantalla; el destino sale de la ventana del icono |
| Día, Semana y Mes | Los mismos días y eventos cambian de forma | Un solo lienzo: cada pieza calcula su sitio en cada vista |
| Pasar de semana o de mes | La hoja entera se corre | `GeometryEffect` sobre la hoja; mover cada evento por separado iba a tirones |
| Desplazar la semana | Los días siguen a los dedos y se posan en el más cercano, con un toque por día | Muelle propio con `CADisplayLink`; `NSHapticFeedbackManager` |
| Ficha de un evento | Crece desde el evento y vuelve a él | Marco animado desde la posición del evento |
| Año | El mes se encoge hasta su sitio entre los doce; al pulsar un mes, crece desde ahí | `scaleEffect` y `offset`; cada mes se dibuja en un `Canvas` |
| Pintar un periodo | El color sigue al puntero día a día, con las fechas al lado | `DragGesture` |
| Arrastrar un evento | Se eleva y un hueco marca dónde caerá, cada 15 minutos | `DragGesture` |
| Por lista o por fecha | Las filas se reagrupan | Cada fila conoce su sitio y se mueve con `offset`; solo existen las que se ven, y los textos no se funden (`contentTransition(.identity)`) |
| Nueva lista | Se abre un hueco en la barra lateral con nombre y color; al guardar, el hueco pasa a ser la lista | `Doblez`, un `Layout` que ocupa solo parte de su altura |
| Abrir una nota | La tarjeta se expande hasta ser la página | `matchedGeometryEffect` con recorte |
| Tablero y tabla | Las fichas se convierten en filas | `Layout` propio |
| Tema | El nuevo tema se abre en círculo desde el cursor | Máscara circular; por probar |
| Barra de menús | El panel nace del icono, y sus filas llegan una a una | `NSStatusItem` y `Flotante`: `MenuBarExtra` no deja animar la apertura |

## Lo que cambiará en Xcode

- El cristal del prototipo es una imitación. El real lo dibuja macOS y reacciona a lo que tiene debajo.
- La correspondencia con SwiftUI es una propuesta: cada una se confirma al construir su pantalla.
