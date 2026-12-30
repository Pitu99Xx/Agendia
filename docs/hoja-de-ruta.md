# Agendia: hoja de ruta

App nativa de organización personal. Empieza en el Mac, une Calendario y Recordatorios de Apple en un solo lugar y está pensada para crecer: iPhone, Apple Watch y módulos propios, como consulta o quirófano.

**Regla de trabajo:** ninguna pantalla se programa sin un diseño que hayas aprobado antes.

## Principios

1. **Tus datos siguen siendo de Apple.** Eventos y recordatorios se leen y escriben donde ya están. Lo que cambies en Agendia aparece en el iPhone, y al revés. Si un día dejas Agendia, no pierdes nada de lo guardado en Calendario y Recordatorios.
2. **Lo que Apple no permite, lo añade Agendia.** Una capa propia guarda lo extra, enlazado al evento o recordatorio original.
3. **Todo es un módulo.** Calendario y Recordatorios son los dos primeros. Un módulo nuevo se añade sin rehacer los anteriores.
4. **Minimalismo.** Una acción principal por pantalla. El cristal se reserva para controles y navegación; el contenido va limpio debajo.
5. **La animación explica.** Cada movimiento muestra de dónde viene o adónde va algo, y respeta el ajuste «Reducir movimiento».

## Dirección visual, según tus referencias

| Referencia | Lo que tomamos | Lo que evitamos |
|---|---|---|
| **Orivo** (iPhone) | Blanco y negro casi puro; línea de tiempo única; tarjeta negra para lo que ocurre ahora, con el tiempo restante | Se queda corta para un Mac: una sola columna |
| **Woday** (Mac, iPad, iPhone) | Barra lateral, zona central y panel derecho plegable; resumen del día en una frase; pendientes de ayer; barra única para buscar o crear | Demasiadas secciones y etiquetas a la vista |
| **Nook** (iPhone, Mac) | Varios días en columnas con el calendario al lado; bloques que se estiran; ficha de edición sencilla; barra flotante | Color de fondo en todos los bloques |

**Propuesta de partida:** estructura de Woday con muchas menos secciones, la calma y la tarjeta «Ahora» de Orivo, y la forma de manejar los bloques de Nook. Un solo color de acento; los colores de tus calendarios aparecen solo como detalle pequeño.

Son referencias de estilo: Agendia tendrá identidad propia, no será una copia.

## Lo que conviene saber antes de empezar

### Cuenta de desarrollador

| Tema | Sin cuenta de pago |
|---|---|
| App en tu Mac | Sin caducidad de 7 días para lo que necesita la versión 1 |
| Calendario y Recordatorios | Funcionan; el Mac te pide permiso |
| iPhone y Apple Watch | Hay que reinstalar cada 7 días |
| Sincronización propia por iCloud (CloudKit) y notificaciones push | No disponibles |
| Avisos programados en el propio equipo | Funcionan |

Eventos y recordatorios se sincronizan igualmente, porque de eso se encarga Apple. La limitación solo afecta a los datos propios de Agendia, y se decide en la fase 6.

### Límites de Apple con Calendario y Recordatorios

Apple no abre todo a otras apps. Por eso sustituirlas al 100 % no es posible, aunque sí en el uso diario.

| Función | Situación | Propuesta |
|---|---|---|
| Crear, editar, repetir, avisos, ubicación, notas | Disponible | Completo en Agendia |
| Etiquetas y secciones de Recordatorios | No accesibles | Versión propia, visible solo en Agendia |
| Subtareas de Recordatorios | Sin acceso conocido | Versión propia, visible solo en Agendia |
| Invitar a personas a un evento | Se ven los invitados, no se añaden | Abrir ese evento en Calendario |
| Compartir listas o calendarios | No accesible | Se hace una vez en la app de Apple |

## Fases

### Fase 0 · Diseño (sin código)

- **0.1 Dirección visual:** la pantalla Hoy del Mac en tres versiones, en claro y oscuro. Eliges una o mezclas.
  - **A · Línea:** el día como línea de tiempo única, casi monocroma.
  - **B · Paneles:** barra lateral, día y calendario plegable.
  - **C · Columnas:** varios días en paralelo con el horario al lado.
- **0.2 Bocetos:** Hoy, Día, Semana, Mes, Recordatorios, crear y editar, búsqueda, barra de menús y ajustes.
- **0.3 Prototipo animado:** las transiciones importantes, para probarlas con el ratón.

**Se cierra cuando** apruebas pantallas y movimiento.

### Fase 1 · Cimientos

Proyecto de Xcode, permisos, sistema de diseño (colores, tipografía, cristal, animaciones), navegación y lectura de tus calendarios y listas reales.

**Se cierra cuando** abres Agendia en tu Mac y ves tu día de verdad, solo en lectura.

### Fase 2 · Calendario

Vistas de día, semana, mes y año; crear, mover y alargar arrastrando; repeticiones («solo este» o «este y los siguientes»); avisos, zonas horarias, calendarios y colores.

**Se cierra cuando** pasas una semana sin abrir Calendario, salvo para invitar a alguien.

### Fase 3 · Recordatorios

Listas, fechas, prioridad, repeticiones, avisos por hora y lugar, completados; subtareas, etiquetas y secciones propias; listas inteligentes.

**Se cierra cuando** pasas una semana sin abrir Recordatorios, salvo para compartir una lista.

### Fase 4 · Un solo lugar → Agendia 1.0

- Vista **Hoy** con eventos y recordatorios en la misma línea de tiempo.
- Arrastrar un recordatorio al calendario para reservarle un hueco.
- Entrada rápida en lenguaje natural: «revisar informes mañana a las 17».
- Búsqueda global, atajos de teclado y acceso desde la barra de menús.

**Se cierra cuando** Agendia es la única que tienes abierta.

### Fase 5 · Funciones propias

Recordatorios con inicio y fin, temporizadores personalizados, rutinas, plantillas y lo que vayas echando en falta. Cada una pasa antes por un miniciclo de diseño.

### Fase 6 · iPhone

Misma base, interfaz rediseñada para el móvil. Aquí se decide entre reinstalar cada 7 días o pagar la cuenta, y cómo se sincronizan los datos propios.

### Fase 7 · Apple Watch y widgets

Próximo evento, completar recordatorios y temporizadores desde la muñeca.

### Fase 8 · Módulos profesionales

Consulta, quirófanos y otros. Es independiente de las fases 6 y 7: puede adelantarse si te resulta más útil.

**Datos de pacientes:** son datos de salud con protección especial (RGPD). Irían cifrados, separados del resto y nunca en títulos de eventos, que viajan por iCloud. Antes de guardar datos identificables hay que revisar la normativa de tu centro. Los primeros módulos pueden funcionar sin ellos: tiempos, listas de comprobación, huecos.

## Base técnica

- **Swift y SwiftUI**, para compartir la mayor parte entre Mac, iPhone y Watch.
- **EventKit** para Calendario y Recordatorios.
- **Base de datos local** (SwiftData) para la capa propia.
- **macOS 26 o posterior**, el mínimo para Liquid Glass.

```
Agendia (app)
├── Núcleo        elementos comunes, fechas, búsqueda, avisos
├── Diseño        colores, cristal, animaciones, componentes
├── Datos         conexión con Apple + capa propia
└── Módulos       Calendario · Recordatorios · Temporizadores · Consulta…
```

Cada módulo declara sus pantallas, qué aporta a «Hoy», qué se puede buscar y qué acciones ofrece. El resto de la app no necesita conocerlo por dentro.

**Riesgo principal:** los identificadores de Apple pueden cambiar al sincronizar y romper el enlace con la capa propia. Se resuelve y se prueba en la fase 1, antes de construir nada encima.

## Decisiones pendientes

1. Versión de macOS y modelo de Mac. Xcode 27 solo funciona en Mac con chip Apple; con un Mac Intel habría que usar Xcode 26.
2. Cuentas de calendario que usas (iCloud, Google, Exchange del hospital).
3. Funciones de Recordatorios que usas a diario, sobre todo etiquetas, secciones, subtareas y listas compartidas.
