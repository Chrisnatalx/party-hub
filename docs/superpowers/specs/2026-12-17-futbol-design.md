# Fútbol: diseño (juego 2 de Party Hub)

Fecha: 2026-12-17
Estado: implementado (etapa A), 2026-12-18
Reemplaza la sección 4b del diseño de la plataforma (`2026-12-17-party-hub-design.md`).

## 1. Objetivo

Un fútbol "tipo FIFA a menor escala" para jugar en la tele con los celulares como joystick. Tiene pases, tiros con carga, sprint, quites, barridas, saques y faltas. Nombre y estética son propios: no se copia ningún juego existente.

- Cada persona maneja **un futbolista fijo**. La **IA completa** los equipos y ataja en los dos arcos.
- Sirve para **1 a 8 personas**.
- Tiene que seguir siendo jugable con **100–300 ms de retraso de video**. Por eso hay conducción "pegajosa", pase con ayuda y tiro dirigido al arco.

Etapas:
- **Etapa A (este diseño):** muñecos hechos con código.
- **Etapa B (otro diseño, después):** personajes 3D con animaciones reales (packs CC0, por ejemplo Quaternius o Kenney; licencia y descarga pendientes de verificar), reemplazando solo `footballer_model.gd`.

## 2. Cambios en la plataforma

Son compatibles con el Arena.

| Cambio | Detalle |
|---|---|
| Protocolo: segundo botón | `input` pasa a ser `{x, y, a, b}`. `b` se valida igual que `a` (bool; si falta o es inválido, `false`). Arena lo ignora. |
| Contrato `PartyGame` | `on_input` recibe `{x, y, a, b}`. Se actualiza el comentario del contrato. |
| Celular: layout `joystick_2buttons` | Joystick a la izquierda y dos botones grandes a la derecha (A abajo-izquierda, B arriba-derecha, separados para no tocar los dos). El layout `joystick_button` sigue igual. `app.js` elige el layout por `layout.name`. |
| Mensaje nuevo PC → celular | `{"t":"labels","a":"Pase","b":"Tiro"}` cambia el texto de los botones. Si no llega, los botones dicen "A" y "B". |
| Mensaje nuevo PC → celular | `{"t":"team","color":"#rrggbb","name":"Rojo"}`: el celular muestra el color del equipo de fondo en la barra superior del pad. |
| Lobby en la tele | Teclas **1** = Arena y **2** = Fútbol, además de Enter (último juego elegido; al inicio, Arena). La ayuda en pantalla lo indica. |
| Registro | `main.gd` registra `"futbol"`, `"Fútbol"`. |

## 3. Arquitectura del juego (`games/futbol/`)

| Archivo | Responsabilidad | Testeable sin física |
|---|---|---|
| `teams.gd` (`FutbolTeams`) | Reparte humanos de forma pareja entre 2 equipos. Cada equipo tiene 1 arquero IA y 4 de campo; la IA completa. Asigna números y roles a la IA (defensor, medio, delantero). | Sí |
| `futbol_rules.gd` (`FutbolRules`) | Reloj (4 min reales mostrados como 0'–90'), goles, gol de oro, decisión de saques (lateral, córner, arco, falta) y equipo que saca, y resultado final. | Sí |
| `field.gd` (`FutbolField`) | Construye la cancha (pasto, líneas, arcos con postes y red) y responde consultas geométricas: ¿salió?, ¿por dónde?, ¿fue gol?, punto de reanudación. | Consultas sí |
| `ball.gd` (`FutbolBall`) | `RigidBody3D` con CCD (detección continua). Posesión: si un jugador la tiene, la pelota va pegada adelante suyo (no simula física mientras tanto). Guarda el último que la tocó y su equipo. | Parcial |
| `footballer.gd` (`Footballer`) | `CharacterBody3D`. Recibe input `{x, y, a, b}`. Movimiento, sprint con energía, pase, tiro con carga, quite, barrida, estados (normal, barriendo, caído, sacando). | Parcial |
| `footballer_model.gd` | Muñeco visual: cápsula, cabeza, camiseta del color del equipo, número, aro en el piso (color del jugador humano; gris si está desconectado). Interfaz: `set_team_color`, `set_ring(color o null)`, `set_label(text)`, `play(anim)` con `idle/run/kick/slide/fall`. | No (visual) |
| `pass_logic.gd` (`PassLogic`) | Elige el destinatario del pase y calcula la dirección del tiro. Funciones puras. | Sí |
| `ai_brain.gd` (`AiBrain`) | Dado un estado de la cancha (snapshot de posiciones), devuelve el input `{x, y, a, b}` de un futbolista de la IA según su rol. Funciones puras sobre el snapshot. | Sí |
| `futbol.gd` | Extiende `PartyGame`. Arma la escena y maneja las fases (saque inicial, juego, gol, reanudación, final), la cámara, el HUD y los mensajes a los celulares. | Integración |

Principio clave: **la IA y los humanos manejan al futbolista con el mismo input**. `futbol.gd` decide, por futbolista, si el input viene del celular o de `AiBrain`. Un humano desconectado pasa a IA automáticamente.

## 4. Reglas y controles

### 4.1 Cancha y equipos
- Cancha de **40 × 26 m**, arcos de **5 m × 2 m**. La X es el largo de la cancha y la Z el ancho.
- Equipos **Rojo** (ataca hacia +X en el 1.er tiempo) y **Azul**. No hay cambio de lado (el partido es de 4 minutos).
- Cada equipo tiene un **arquero IA** y **4 de campo**. Los humanos se reparten parejo; si son impares, el equipo con un humano menos lleva una IA más.
- Con **1 humano**: juega en Rojo con 3 compañeros IA contra Azul entero de IA.
- El color de camiseta es del equipo. Cada humano tiene un aro con **su color de jugador** y su nombre encima.

### 4.2 Controles

| Control | Con pelota | Sin pelota |
|---|---|---|
| Joystick | Mover. Con magnitud > 0,9 y energía > 0 hay sprint. | Igual. |
| A | **Pase con ayuda**: al compañero mejor alineado con el joystick (cono de 45°, hasta 25 m). Va a ras del piso, con velocidad según la distancia. Sin candidato, pase hacia adelante. Sin joystick, al compañero más cercano hacia adelante. | **Quitar**: amague de 1,5 m en 0,25 s; si el poseedor rival está a ≤ 1,2 m y en el frente (±60°), le saca la pelota. Recarga de 1 s. **Pedí**: si un compañero IA tiene la pelota (o va un pase entre dos IA del equipo, y hasta 0,4 s después), A se llama "Pedí" y no quita: pide el pase (ver §9). |
| B | **Tiro**: mantener para cargar (0 a 1 en 1 s) y soltar. Va hacia el arco rival; el joystick elige el lado (palo izquierdo, centro o derecho) y el error crece si la carga es > 0,9 (sale alto). Velocidad de 14 a 26 m/s. | **Barrida**: se desliza 4 m en 0,5 s y queda caído 0,8 s. Si toca la pelota primero, la desvía o la gana. Si toca a un rival sin haber tocado la pelota, es **falta**. |

Labels en el celular: con pelota **Pase / Tiro**, sin pelota **Quitar / Barrida** (o **Pedí / Barrida** cuando la pelota la tiene un compañero IA), en un saque **Pase / Tiro** (solo el que saca), y en el resto de las fases "–".

### 4.3 Números iniciales (constantes ajustables)

| Constante | Valor |
|---|---|
| Velocidad normal / sprint | 6 / 9 m/s |
| Energía | 100. El sprint gasta 30/s y se recupera 15/s sin sprint. |
| Radio para tomar la pelota | 0,8 m (pelota a < 12 m/s y sin recarga de 0,3 s tras patear) |
| Pelota pegada | 0,7 m adelante del jugador |
| Velocidad del pase | 8 a 18 m/s según la distancia |
| Arquero: radio de atajada | 1,6 m alrededor suyo, con pelota a < 24 m/s; a más velocidad ataja con 50 % de probabilidad (semilla fija en tests) |

### 4.4 Reanudaciones
- **Lateral**: la pelota sale por un costado. Saca el equipo que **no** la tocó último, desde el punto de salida.
- **Saque de arco**: la pelota sale por el fondo y la tocó último el atacante. Saca el arquero desde el área chica.
- **Córner**: la pelota sale por el fondo y la tocó último un defensor. Saca el atacante, desde la esquina más cercana.
- **Falta**: tiro libre en el lugar de la falta para el equipo que la recibió. El que hizo la falta queda caído 1 s más.
- **Cómo se saca**:
  - Se congela el juego.
  - El jugador del equipo que saca más cercano (humano si hay uno a ≤ 10 m; si no, la IA) se ubica en la pelota.
  - Los rivales quedan a ≥ 4 m.
  - El que saca usa A (pase) o B (tiro; en córner y falta va al arco).
  - Si no saca en 5 s, saca la IA por él.
- **Gol**: festejo de 3 s ("¡GOL de Nombre!") y saque del medio para el equipo que lo recibió.
- **Pelota trabada**: si nadie la toca en 8 s, el árbitro la deja caer en el punto válido más cercano.

### 4.5 Reloj y final
- 4 minutos reales, mostrados como 0' a 90' arriba en el centro, con el marcador.
- El reloj **se detiene** durante festejos y mientras se prepara un saque (no durante el saque mismo).
- Si al llegar a 90' están empatados, sigue con **"GOL DE ORO"**: el primero que convierte gana.
- Al final, 4 s de pantalla de resultado y `finished` con los humanos ordenados: los del equipo ganador en place 1 y los del perdedor en place 2.

### 4.6 IA
- **Arquero**: sobre la línea, sigue la Z de la pelota (limitado al ancho del arco). Ataja según 4.3. Con la pelota, la pasa al compañero más libre en 1 s.
- **De campo**: posición base por rol (defensor, medio, delantero) desplazada según dónde esté la pelota.
  - Pelota suelta: va el de la IA más cercano del equipo, **salvo que haya un humano del mismo equipo más cerca**.
  - Con la pelota:
    - tira si está a ≤ 14 m del arco rival con ángulo razonable;
    - si un rival está a ≤ 3 m, pasa, **con preferencia a compañeros humanos libres**;
    - si no, avanza hacia el arco.
  - Defendiendo: el más cercano presiona al poseedor (quita cuando puede, nunca barre por atrás) y el resto vuelve a su posición base.

### 4.7 Cámara y HUD
- La cámara está al costado (+Z), en altura y mirando la cancha. Sigue la X de la pelota con suavizado y siempre muestra el ancho completo.
- En pantalla, el joystick arriba es -Z (hacia el fondo de la cancha), consistente con el Arena.
- **HUD**:
  - marcador `ROJO 1 – 0 AZUL` y reloj arriba;
  - mensajes grandes centrados ("¡GOL!", "Córner", "Lateral", "Falta", "GOL DE ORO", "Final");
  - una barra de energía chica bajo el aro de cada humano.

## 5. Manejo de errores

| Caso | Comportamiento |
|---|---|
| Humano se desconecta en el partido | La IA toma su futbolista y el aro se pone gris. |
| Humano se reconecta | Recupera su futbolista; se reenvían el layout, el equipo y los labels. |
| Se une con el partido en curso | `wait_next` (comportamiento de la plataforma). |
| El que debe sacar no saca | La IA saca a los 5 s. |
| Pelota trabada | Se deja caer a los 8 s (4.4). |
| Tiro muy fuerte contra el arco | CCD en la pelota; un test con el tiro máximo verifica que no atraviesa postes ni red. |
| Pelota fuera de la cancha por un error físico (debajo del piso, muy lejos) | Se trata como trabada: se deja caer en el punto válido más cercano. |

## 6. Pruebas

- **Unitarias (lógica pura)**:
  - `FutbolTeams`: reparto de 1 a 8 humanos, IA de relleno, roles y números.
  - `FutbolRules`: decisión de cada saque, reloj, pausa del reloj, gol de oro, resultado.
  - `PassLogic`: destinatario según joystick y casos sin candidato.
  - `AiBrain`: decisiones de arquero y de campo en estados armados a mano.
  - Protocolo: `b`.
- **Física sin pantalla**:
  - un tiro al arco suma un gol;
  - una pelota que sale por el costado da lateral al equipo correcto;
  - por el fondo, córner o saque de arco según quién la tocó;
  - una barrida que toca solo al rival es falta;
  - la posesión mantiene la pelota pegada;
  - el quite funciona;
  - el tiro máximo no atraviesa el arco.
- **Partido IA contra IA acelerado** (`Engine.time_scale` alto): termina, hay al menos un gol, no hay errores y la pelota no se pierde.
- **Integración**:
  - `sim_phones.mjs` con Fútbol: 8 celulares, layout `joystick_2buttons`, labels, reconexión;
  - `check_controller.cjs`: el layout de dos botones se dibuja y manda `a` y `b`.
- **Capturas reales** (xvfb): saque inicial, jugada, gol, córner y pantalla final con 8 jugadores. Se revisan antes de entregar.

## 7. Fuera de alcance

- Personajes 3D con animaciones (etapa B).
- Sonido.
- Penales, offside y tarjetas.
- Repeticiones.
- Elección de equipo por cada persona.
- Niveles de dificultad.
- Cambio de jugador.
- Cambio de lado.

## 8. Supuestos abiertos

- Los números de 4.3 son un punto de partida: se calibran jugando.
- Que la conducción pegajosa más el pase con ayuda alcancen para que se sienta bien con 200 ms de retraso es una hipótesis. Se confirma en la prueba en casa.
- El rendimiento con 10 futbolistas y física se estima sobrado para una PC actual, pero no está medido en la PC del usuario.

## 9. Desviaciones de la implementación

Lo que quedó distinto del diseño (verificado contra el código en `games/futbol/` y `main.gd`).

**Arquitectura**
- **La IA produce intenciones, no input crudo.** `AiBrain.decide` devuelve `{move, sprint, intent}` con `intent` = pase, tiro, despeje o quite; `Footballer.read_input` traduce el input de un humano a las mismas intenciones (pase, tiro, quite, barrida) y `futbol.gd` las ejecuta. La sección 3 decía "el mismo input" para humanos y IA.
- **Hook `on_controller_ready`** en `PartyGame`: `futbol.gd` manda ahí `team` y `labels` (y en la reconexión, después de `on_player_reconnected`).
- **El input se procesa por mensaje**, no el último del frame: `on_input` llama a `read_input` con cada mensaje y encola las intenciones, así un toque corto (apretar y soltar entre dos frames) no se pierde.
- Archivos que no estaban en el diseño: `placement.gd` (ubicación de los jugadores en cada saque) y `futbol_hud.gd`.

**Reglas**
- **Gol:** solo cuenta si la pelota cruza entera la línea de fondo (con un margen de 0,3 m) entre los palos, por debajo del travesaño y sin estar hundida bajo el piso. Si no, es saque de arco o córner.
- **Último toque:** los rebotes contra el cuerpo de un futbolista (pelota suelta) cuentan como último toque.
- **Falta:** cae solo el que la comete (1,8 s en total: 0,8 s de caída más 1 s extra); la víctima no cae.
- **Saque:** el que saca queda congelado en su lugar hasta que ejecuta el saque.
- **Reloj:** corre durante el saque una vez pasado el segundo de preparación (`RESTART_SETUP` = 1 s); se detiene en festejos y durante esa preparación.
- **Quite:** el que pierde la pelota en un quite no puede quitar de nuevo durante 0,6 s.

**Física y números**
- **La pelota sale rodando** al patear (giro acorde a la velocidad). Sin giro perdía de golpe parte de la velocidad por el roce con el piso y los pases largos no llegaban.
- **Amortiguación y velocidad del pase reajustadas:** `linear_damp` = 0,5; la velocidad del pase pasó de "8 a 18 m/s según la distancia" a `3 + 0,6·d` m/s, acotada a 8–18, para que llegue con 2–4 m/s.
- **La red absorbe la pelota** (rebote 1 con `absorbent`, contra 0,5 de la pelota) para que no vuelva a la cancha ni se hunda.
- **Números en el pecho y la espalda** de cada futbolista; el **nombre solo en los humanos** (la IA no lleva nombre ni barra de energía).

**Ajustes tras la primera prueba** (spec `2026-12-19-ajustes-arena-futbol-design.md`; valores en su sección final)
- **Radio de captura 1,2 m** (la tabla 4.3 dice 0,8 m), también para la IA.
- **Imán para humanos:** pelota suelta y lenta que se acerca a un humano por delante; no existía en el diseño.
- **Protección de 0,8 s** al recibir la pelota contra quites (humano o IA). No cubre las barridas (decisión pendiente del usuario).
- **Quite de la IA contra humanos a 0,9 m.** El ángulo ±45° hoy no tiene efecto (ver 4.2: el quite humano usa ±60°); pendiente.
- **IA de campo al 88 %** de la velocidad humana; arquero al 100 %.
- **"Pedí" (A):** la intención `call` y el campo `pass_request` del snapshot de la IA no estaban en el diseño. La IA le pasa al que pidió (hasta 25 m) o conduce hacia él; el pedido le gana al tiro. El arquero solo pasa con línea libre.
- **Primer toque en quites IA contra IA:** no se roba una pelota recién recibida (`FIRST_TOUCH`), para bajar la inflación de goles.
- **Bonus de pase a humano libre +12** (libre = sin rival a menos de 2 m).
- **Cámara y legibilidad:** cámara cercana (12,5 m de alto, 15 m atrás, FOV 45) con encuadre por frustum, chevron, nombres 2D y marcas de borde (4.7 queda desactualizado). Cancha con franjas y estadio visual sin colisiones. `FootballerModel` suma `head_height()` y `show_name()`.

**IA (ajustes de balance)**
- Primer toque de 0,3 s antes de pasar presionado.
- Presión: un rival a ≤ 1,5 m en cualquier dirección, o a ≤ 3 m adelante (hacia el arco rival).
- Sprint al conducir si no hay rivales adelante a menos de 5 m.
- Al elegir pase, pesa el avance hacia el arco rival (0,35 por metro) y penaliza el pase hacia atrás.
- Tira solo con línea libre (ningún rival a menos de 1 m de la línea de tiro) y un ángulo de la boca del arco de al menos 12°, desde ≤ 14 m. La carga del tiro varía al azar entre 0,6 y 0,85 y a veces apunta al palo cercano.
- El arquero con un rival a ≤ 6 m despeja por arriba hacia una banda en vez de pasar; si no, retiene la pelota 1 s antes de pasar.
- Defendiendo, presiona la IA más cercana al poseedor aunque haya un humano del mismo equipo más cerca (el humano "presiona por su cuenta"; **supuesto sin confirmar con el usuario**, el diseño 4.6 decía lo contrario para la pelota suelta, que sí respeta).

## 10. Pendientes abiertos tras la implementación

- Los saques de arco son raros (observado en las pruebas; no hay un conteo medido).
- Los nombres se pisan cuando los futbolistas están amontonados.
- En un lateral cercano a la cámara, el que saca tapa la pelota.
- Motor de física 3D medido y fijado: las pruebas corrieron con Godot Physics, y `project.godot` lo fija (`[physics] 3d/physics_engine="GodotPhysics3D"`) para que el comportamiento medido (rodado, red, CCD) sea el mismo en la PC del usuario.
