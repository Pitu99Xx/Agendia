# Agendia: hoja de ruta

App nativa de organización personal. Empieza en el Mac, une Calendario y Recordatorios de Apple en un solo lugar y está pensada para crecer: iPhone, Apple Watch y módulos propios para cualquier otro ámbito.

**Regla de trabajo:** ninguna pantalla se programa sin un diseño que hayas aprobado antes.

## Principios

1. **Tus datos siguen en su sitio.** Eventos y recordatorios se leen y escriben en las cuentas que ya tienes en el Mac, sean de Google o de iCloud. Lo que cambies en Agendia aparece en el iPhone, y al revés. Si un día dejas Agendia, no pierdes nada de lo guardado en Calendario y Recordatorios.
2. **Lo que Apple no permite, lo añade Agendia.** Una capa propia guarda lo extra, enlazado al evento o recordatorio original.
3. **Nada depende de un solo equipo.** Todo se guarda en la nube; el Mac solo conserva una copia para trabajar sin conexión.
4. **Todo es un módulo.** Calendario y Recordatorios son los dos primeros. Un módulo nuevo se añade sin rehacer los anteriores.
5. **Minimalismo.** Una acción principal por pantalla. El cristal se reserva para controles y navegación; el contenido va limpio debajo.
6. **La animación explica.** Cada movimiento muestra de dónde viene o adónde va algo, y respeta el ajuste «Reducir movimiento».

## Dirección visual, según tus referencias

| Referencia | Lo que tomamos | Lo que evitamos |
|---|---|---|
| **Orivo** (iPhone) | Blanco y negro casi puro; línea de tiempo única; tarjeta negra para lo que ocurre ahora, con el tiempo restante | Se queda corta para un Mac: una sola columna |
| **Woday** (Mac, iPad, iPhone) | Barra lateral, zona central y panel derecho plegable; resumen del día en una frase; pendientes de ayer; barra única para buscar o crear | Demasiadas secciones y etiquetas a la vista |
| **Nook** (iPhone, Mac) | Varios días en columnas con el calendario al lado; bloques que se estiran; ficha de edición sencilla; barra flotante | Color de fondo en todos los bloques |
| **[Anchor](https://tryanchor.app/es/)** (Mac, iPhone) | Bloques de tiempo que contienen varias tareas; concentración en un bloque cada vez, sin marcar nada como atrasado; captura desde cualquier app con las palabras reconocidas resaltadas; la muesca del MacBook; número del día en grande | Paneles muy oscuros junto a otros blancos; fondo de color en cada bloque |
| **[Finalist](https://www.finalist.works)** (Mac, iPad, iPhone, Watch) | Planificar «a lápiz» y aceptar al final; día en mañana, tarde y noche con los huecos libres a la vista; año con periodos pintados; botón «Unirse»; tiempo discreto | Estética de periódico, etiquetas y decoración por todas partes; demasiadas secciones |

**Propuesta de partida:** estructura de Woday con muchas menos secciones, la calma y la tarjeta «Ahora» de Orivo, y la forma de manejar los bloques de Nook. Un solo color de acento; los colores de tus calendarios aparecen solo como detalle pequeño.

Son referencias de estilo: Agendia tendrá identidad propia, no será una copia.

## Lo que conviene saber antes de empezar

### Cuenta de desarrollador

| Tema | Sin cuenta de pago |
|---|---|
| App en tu Mac | Sin caducidad de 7 días para lo que necesita la versión 1 |
| Calendario y Recordatorios | Funcionan; el Mac te pide permiso |
| iPhone y Apple Watch | Hay que reinstalar cada 7 días |
| Iniciar sesión con Apple, almacenamiento propio en iCloud (CloudKit) y notificaciones push | No disponibles |
| Avisos programados en el propio equipo | Funcionan |

## Acceso y nube

**Acceso:** correo y contraseña, o Google. **Servicio:** Firebase (Authentication y Firestore), que cubre ambos, sincroniza entre equipos y ya conoces.

| Dato | Dónde vive |
|---|---|
| Eventos de Gmail y de la universidad | En tus cuentas de Google, a través del Mac |
| Eventos y recordatorios de iCloud | En iCloud, a través del Mac |
| Lo propio: notas, subtareas, temporizadores, rutinas, preferencias | En Firebase, accesible solo con tu usuario |

### Cuentas de calendario

**Todo pasa por el Mac.** Agendia usa las cuentas que ya tienes en Ajustes del Sistema (los Gmail, la universidad e iCloud), con un único permiso para Calendario y otro para Recordatorios. No hay que iniciar sesión en cada cuenta.

- **Se puede leer y escribir:** crear, editar, mover y borrar eventos y recordatorios. El Mac sincroniza los cambios con Google o iCloud. Los calendarios que alguien comparte contigo solo para verlos siguen siendo de solo lectura.
- **Lo que se pierde:** invitar a personas desde Agendia. Se verán los invitados, pero para añadirlos habrá que abrir el evento en Calendario o en Google.
- **Requisito:** cada equipo debe tener las cuentas añadidas en sus ajustes.
- **Si algún día se distribuye:** se añadirá la conexión directa con Google, una sesión por cuenta. Para que sea posible sin rehacer la app, el resto de Agendia no sabrá de dónde viene cada evento.

**Comprobado en el Mac:** sin el permiso «Keychain Sharing», la app guarda la sesión en el llavero normal y no lleva perfil, así que no caduca a los 7 días. Por eso Firebase se usa a través de su interfaz web (REST). La prueba se hizo sin equipo de Apple en la firma; si algún día se firma con el equipo gratuito, hay que repetirla.

### Límites de Apple con Calendario y Recordatorios

Apple no abre todo a otras apps. Por eso sustituirlas al 100 % no es posible, aunque sí en el uso diario.

| Función | Situación | Propuesta |
|---|---|---|
| Crear, editar, repetir, avisos, ubicación, notas | Disponible | Completo en Agendia |
| Etiquetas y secciones de Recordatorios | No accesibles | Versión propia, visible solo en Agendia |
| Subtareas de Recordatorios | Sin acceso conocido | Versión propia, visible solo en Agendia |
| Marcar un recordatorio como «Urgente», para que suene | Sin acceso público | «Que suene», propio: suena el Mac, no el iPhone |
| Aviso al llegar a un sitio o al salir de él | Disponible | Se elige en Agendia y avisa el iPhone |
| Invitar a personas a un evento | Se ven los invitados, no se añaden | Abrir ese evento en Calendario o en Google |
| Crear, renombrar, colorear y borrar listas | Disponible | Completo en Agendia |
| Agrupar listas en carpetas | No accesible | Versión propia, si se echa en falta |
| Compartir listas o calendarios | No accesible | Se hace una vez en la app de Apple |
| Fecha límite de Recordatorios, distinta de la fecha | Sin acceso documentado que hayamos encontrado | Probar en la fase 1; si no se puede, versión propia |

## Notas

Páginas al estilo de Notion que pueden ir sueltas o vinculadas a un evento o a un recordatorio.

- **Vínculo opcional y en los dos sentidos.** Desde el evento se abre su nota, y desde la nota se vuelve al evento. Una nota puede tener varios vínculos, y un evento, varias notas.
- **Eventos que se repiten:** eliges si la nota es de ese día o de toda la serie.
- **Si borras el evento, la nota se conserva** como nota suelta.
- **Se guardan en Firebase,** porque ni Calendario ni Recordatorios admiten este contenido. En esas apps no se verán.

| Función | Cuándo |
|---|---|
| Páginas y subpáginas, texto, encabezados, listas, tareas, citas, avisos, código, separadores | 5.1 |
| Menú «/» para insertar, arrastrar bloques, deshacer, búsqueda | 5.1 |
| Vínculos con eventos y recordatorios, y entre páginas | 5.1 |
| Tablas, plantillas, imágenes y archivos | 5.2 |
| Bases de datos con propiedades, filtros y orden | 5.3 |
| Vistas de tablero, tabla, lista y calendario | 5.3 |
| Relaciones entre bases, fórmulas, importar desde Notion | Después, si las echas en falta |
| Edición simultánea entre varias personas | Solo si algún día se distribuye |

**Imágenes y archivos: en una carpeta de iCloud Drive** que se elige una vez. Se guarda una copia de cada archivo; el texto sigue en Firebase. Al borrar una imagen, un archivo o una nota que los tenga, se pregunta si se borran también de la carpeta; si dices que sí, van a la Papelera. No se pregunta por los que usa otra nota. Se descartó Firebase para los archivos porque [exige su plan de pago por uso](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024), con tarjeta. Dibujado en la página «Fase 5» de los [bocetos](https://claude.ai/artifact/LYQzDEY82M3D1LXtLYRByD).

## Propuestas tras ver Anchor y Finalist

**Aprobadas las seis** y montadas en el [prototipo](https://claude.ai/artifact/PZtC8MUiHd6DFpJn3fZNbZ). Los dibujos siguen en la página «Propuestas» de los [bocetos](https://claude.ai/artifact/LYQzDEY82M3D1LXtLYRByD).

| Boceto | Qué añade | Fase |
|---|---|---|
| 1 · Hoy por partes | Mañana, tarde y noche; huecos libres; tiempo; «Unirse» en videollamadas. Integrada en la nueva pantalla Hoy | 4 |
| 2 · Planificar el día | Arrastrar lo pendiente a los huecos, a lápiz, y aceptar todo junto; bloques con varias tareas | 4 |
| 3 · Concentración | El bloque en curso a pantalla completa, con su cuenta atrás y sus tareas | 6 |
| 4 · Añadir desde cualquier app | La entrada rápida, con un atajo de teclado y sin abrir Agendia | 4 |
| 5 · En la muesca del MacBook | El bloque en curso siempre a la vista; se abre al pasar el puntero. Opcional y apagada de serie | 6 |
| 6 · Año con periodos | La vista de año que faltaba, con temporadas pintadas | 2 |

**Mejoras pequeñas, sin boceto:** posponer 15 minutos, 4 horas o a otro día; convertir un recordatorio en evento y al revés; copiar un evento a otro calendario; ocultar eventos repetidos en varias cuentas.

**Para mucho más adelante:** sacar tareas de una foto o de una captura, y que un asistente de IA proponga el plan del día, siempre con tu permiso.

**Descartado:** hábitos con rachas, resumen leído en voz alta, compartir el día como imagen, temas y maquetaciones a medida. Añaden pantallas y ajustes sin ayudar a organizarse mejor. El diario ya tiene sitio en Notas.

**Lo que conviene saber:**

- **Bloques y duraciones:** Recordatorios no guarda cuánto dura algo. Ese dato vive en Firebase. Al aceptar el plan, la hora sí se escribe en el recordatorio. Cada bloque se guarda como evento y se ve en Calendario; qué tareas contiene se guarda en Firebase. El evento lleva una marca en su campo de URL (`agendia://bloque/…`) para reconocerlo aunque cambie su identificador.
- **Calendario de los bloques:** se elige en la barra de abajo, al planificar. Si no se elige, van a uno llamado «Agendia», que se crea la primera vez que se acepta un bloque.
- **Notas o URL:** en un evento, una primera línea que sea solo un enlace se guarda en el campo URL del calendario, y el resto en las notas. En un recordatorio todo va a las notas, porque Recordatorios no enseña el campo URL de otras apps.
- **Repetidos:** dos eventos con el mismo nombre y las mismas horas en cuentas distintas se ven una vez; queda el que se puede cambiar. Dos iguales en la misma cuenta se ven los dos.
- **Tiempo:** el servicio de Apple exige la cuenta de pago. Se usa [Open-Meteo](https://open-meteo.com/en/terms): gratuito para uso no comercial, sin cuenta ni clave, hasta 10.000 consultas al día, y pide que se le cite. Agendia consulta una vez por hora y solo envía la posición redondeada a unos diez kilómetros. Si algún día la app se vende o lleva suscripción, habría que pagarlo o cambiarlo.
- **Muesca:** Apple no ofrece una forma oficial de usarla. Se hace con una ventana propia pegada a ella, así que se prueba antes de prometerla. Se enciende en Ajustes → Concentración; apagada, no ocupa la muesca (la puede usar otra app) y la cuenta atrás queda en la barra de menús.
- **Periodos del año:** se guardan en Firebase; no aparecen en Calendario.

## Propuestas tras ver Woday

**Pendientes de que las valores.** Dibujadas en la página «Propuestas 2» de los [bocetos](https://claude.ai/artifact/LYQzDEY82M3D1LXtLYRByD). Las tres primeras las has pedido tú.

| Boceto | Qué añade | Situación |
|---|---|---|
| 1 y 2 · Todo en el calendario | Recordatorios y fichas con fecha junto a los eventos; se completan, se mueven y se abren desde ahí. Se elige qué se ve | Pedida |
| 3 · Crear arrastrando | Al soltar se elige Evento o Recordatorio; con ⌥ sale ya como recordatorio | Pedida |
| 6 · Ajustes | Cuenta, General, Calendario, Recordatorios, Notas y Avisos. La concentración se añade en la fase 6 | Pedida |
| 4 · Días a la vista y «Por planificar» | De 2 a 7 días, con o sin fin de semana; lo atrasado y lo que no tiene fecha, al lado, para arrastrarlo | Propuesta |
| 5 · Agenda | Quinta vista del calendario: los próximos días en una lista, con todo junto | Propuesta |
| 7 · Añadir varias cosas a la vez | En la entrada rápida, cada línea es una cosa y se ve en qué hueco del día cae | Propuesta |
| 8 · Notas con icono y apartados que se pliegan | Un icono por página y un bloque que se abre y se cierra | Propuesta |

**Lo que conviene saber:** Recordatorios no guarda duraciones. Si arrastras dos horas, la hora de inicio va al recordatorio y la duración se queda en Agendia; en el iPhone se verá solo la hora.

## Fases

### Fase 0 · Diseño (sin código)

- **0.1 Dirección visual:** la pantalla Hoy del Mac en tres versiones, en claro y oscuro. Eliges una o mezclas.
  - **A · Línea:** el día como línea de tiempo única, casi monocroma.
  - **B · Paneles:** barra lateral, día y calendario plegable.
  - **C · Columnas:** varios días en paralelo con el horario al lado.
- **0.2 Bocetos:** inicio de sesión, Hoy, Día, Semana, Mes, Recordatorios, crear y editar, búsqueda, barra de menús, ajustes y notas (inicio, página, base de datos y evento con nota).
- **0.3 Prototipo animado:** las transiciones importantes, para probarlas con el ratón. Los valores están en [movimiento.md](movimiento.md).

**Se cierra cuando** apruebas pantallas y movimiento.

### Fase 1 · Cimientos

Prueba de Firebase con cuenta gratuita, prueba de lectura y escritura en tus cuentas a través del Mac (incluida la universidad), proyecto de Xcode, inicio de sesión, permisos, sistema de diseño (colores, tipografía, cristal, animaciones), navegación y lectura de tus calendarios y listas reales.

**Se cierra cuando** entras con tu usuario en tu Mac y ves tu día de verdad. La app aún solo muestra; editar llega en las fases 2 y 3.

### Fase 2 · Calendario

Vistas de día, semana, mes y año; crear, mover y alargar arrastrando; repeticiones («solo este» o «este y los siguientes»); avisos, zonas horarias, calendarios y colores. En la vista de año, periodos pintados.

**Se cierra cuando** pasas una semana sin abrir Calendario, salvo para invitar a alguien a un evento.

### Fase 3 · Recordatorios

Crear, renombrar, cambiar de color y borrar listas (con «+» y clic derecho en la barra lateral); fechas, prioridad, repeticiones, avisos por hora y lugar, completados; subtareas, etiquetas y secciones propias; listas inteligentes. Se adelantan de la fase 4 la barra de crear y buscar y la entrada en lenguaje natural, dentro de la app.

**Se cierra cuando** pasas una semana sin abrir Recordatorios, salvo para compartir una lista.

### Fase 4 · Un solo lugar → Agendia 1.0

- Vista **Hoy**: a la izquierda, la fecha, «Ahora» y lo que no tiene hora; a la derecha, la semana y la línea del día por partes, con eventos y recordatorios.
- **Planificar el día:** arrastrar lo que no tiene hora a los huecos, a lápiz, y aceptar todo junto; bloques con varias tareas.
- Entrada rápida desde cualquier app; dentro de Agendia ya está hecha.
- Acceso desde la barra de menús y lo que falte en la búsqueda (notas).

**Se cierra cuando** Agendia es la única que tienes abierta.

### Fase 5 · Notas

La parte más grande después del calendario, por eso va en tres entregas:

- **5.1 Páginas:** editor por bloques, subpáginas, búsqueda y vínculos con eventos y recordatorios.
- **5.2 Contenido:** tablas, plantillas, imágenes y archivos. **Terminada en la 1.2.**
- **5.3 Bases de datos:** propiedades, filtros y vistas de tablero, tabla, lista y calendario. Cada ficha es una página de Notas con sus propiedades arriba. **Terminada en la 1.3.**

**Se cierra cuando** preparas una reunión real desde su evento sin abrir otra app de notas.

### Fase 5.4 · Calendario completo y Ajustes

Recordatorios y fichas en el calendario, crear recordatorios arrastrando y la sección de Ajustes, más lo que apruebes de las propuestas tras ver Woday. Va antes de la fase 6 porque la concentración necesita un sitio en Ajustes.

**Se cierra cuando** el calendario enseña todo lo que tiene fecha y cerrar sesión ya no es lo único que se puede ajustar.

### Fase 6 · Funciones propias

Concentración en un bloque, con muesca opcional; recordatorios con inicio y fin, temporizadores personalizados, rutinas, plantillas y lo que vayas echando en falta. Cada una pasa antes por un miniciclo de diseño.

### Fase 7 · iPhone

Misma base, interfaz rediseñada para el móvil. Aquí se decide entre reinstalar cada 7 días o pagar la cuenta. Los datos propios ya estarán en Firebase.

### Fase 8 · Apple Watch y widgets

Próximo evento, completar recordatorios y temporizadores desde la muñeca.

### Fase 9 · Nuevos ámbitos

Módulos para otras partes de tu vida, personales o profesionales. Muy a futuro; lo único que condiciona hoy es que la base sea modular.

## Base técnica

- **Swift y SwiftUI**, para compartir la mayor parte entre Mac, iPhone y Watch.
- **EventKit** para todos los calendarios y recordatorios, a través del Mac.
- **Firebase** para el acceso y la capa propia, con copia local para trabajar sin conexión.
- **macOS 26 o posterior**, el mínimo para Liquid Glass.

```
Agendia (app)
├── Núcleo        elementos comunes, fechas, búsqueda, avisos
├── Diseño        colores, cristal, animaciones, componentes
├── Datos         Mac (EventKit) + Firebase
└── Módulos       Calendario · Recordatorios · Notas · Temporizadores · …
```

Cada módulo declara sus pantallas, qué aporta a «Hoy», qué se puede buscar y qué acciones ofrece. El resto de la app no necesita conocerlo por dentro.

**Riesgo principal:** los identificadores de eventos y recordatorios pueden cambiar al sincronizar y romper el enlace con la capa propia, incluidas las notas vinculadas. Se resuelve y se prueba en la fase 1, antes de construir nada encima.

## Decisiones tomadas

- Diseño: estructura de paneles (B) con la tarjeta «Ahora» de A. Las columnas (C) se reservan para una vista de planificación.
- Equipo: MacBook Pro M4 con la última versión de macOS.
- Hoy: la distribución de la A (fecha, «Ahora» y «Sin hora» a la izquierda; semana y línea de tiempo con colores a la derecha) dentro de la estructura B, con las partes del día, los huecos libres y el tiempo. El calendario lateral de Hoy desaparece: lo sustituye la tira de la semana.
- Muesca: opcional y apagada de serie.
- Bloques: se guardan como eventos.
- Movimiento: aprobado. Fase 0 cerrada.
- Pantallas: aprobadas, incluidas las de notas.
- Logo: Línea.
- Calendarios: varias cuentas de Gmail, la de la universidad (Google) y algo en iCloud, todas a través del Mac. La conexión directa con Google se aplaza hasta que se quiera distribuir la app.
- Notas: páginas al estilo de Notion, vinculables o no a eventos y recordatorios, después de la versión 1.0.
- Recordatorios: sobre todo listas y fecha límite. El detalle se cierra en la fase 3.

## Pendiente

- **Fase 1, cerrada** (30 de diciembre de 2026). La app compila con Xcode 27.3, se entra con correo o con Google y Hoy enseña el día real, solo en lectura.
- **Fase 2, terminada** (31 de diciembre de 2026). Tres entregas probadas con los calendarios reales. La última: mes y año con periodos (guardados también en Firebase), ficha y selector de calendarios nuevos, calendarios agrupados por cuenta, desplazamiento lateral con el trackpad, vibraciones sutiles al pasar de día y barra lateral sin parpadeo. Tres detalles corregidos después, por volver a mirar: el icono, el sentido del desplazamiento en Hoy y el calendario en la ficha.
- **Fase 3, terminada.** Listas, etiquetas, secciones, listas inteligentes, subtareas, avisos por lugar y «Que suene», probados en el Mac.
- **Fase 4, versión 1.0, terminada.** Planificar el día, barra de menús, añadir desde cualquier app, «Unirse», «Notas o URL» en eventos y recordatorios, posponer, convertir, copiar y ocultar repetidos. La 1.0.1 añade el tiempo, los detalles al pulsar en Hoy y los lugares de Apple Maps.
- **Fase 5.1, versión 1.1, terminada.** Notas: páginas y subpáginas, menú «/», mover líneas, deshacer, buscar y vínculos con eventos y recordatorios. También trae el lugar en el calendario, ajustar el día y la hora con un clic al crear, y las listas de recordatorios por cuenta y con color.
- Lo que hay que probar en el Mac se acumula en [por-revisar.md](por-revisar.md).
- **Borrar recordatorios y listas:** desaparecen al momento, pero se borran de verdad seis segundos después, al irse el aviso. Así «Deshacer» los deja intactos, con lo que Apple no permite copiar.
- **Pruebas en las cuentas reales, superadas** (30 de diciembre de 2026). En Google, la universidad e iCloud se puede crear, mover, leer y borrar un evento; la marca de bloque se conserva y ni el identificador del Mac ni el del servidor cambian tras unos 25 segundos de sincronización. Crear, completar y borrar recordatorios funciona en iCloud.
- **Fecha de los recordatorios:** Recordatorios ofrece una sola fecha, y Agendia usa esa.
- **Firebase, comprobado con una cuenta real:** entrar, guardar, leer y borrar funcionan, y lo de otra persona está cerrado. Se puede entrar sin haber confirmado el correo; es a propósito.
- Poner «Agendia» como nombre en la pantalla de Google, que ahora muestra el número del proyecto. Se cambia en la consola, no en la app. Sin prisa.
- Cerrar el alta de cuentas nuevas en Firebase mientras la app sea de uso personal.
- La transformación completa de la entrada (la barra del logo que pasa a ser «Ahora») queda para el repaso final de movimiento; de momento es un fundido suave.
- Decidir en qué calendario se guardan los bloques.
- Sin dibujar todavía: el resto de pestañas de Ajustes. Se diseñan antes de programarlas.
