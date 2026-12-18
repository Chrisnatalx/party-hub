# Party Hub — Diseño (v1)

Fecha: 2026-12-17
Estado: aprobado en conversación, pendiente de revisión escrita

## 1. Objetivo

Plataforma para jugar en casa: el juego corre en una PC (Windows prioritario, macOS también), se ve en la tele (por HDMI o proyección inalámbrica) y hasta **8 jugadores** usan su **celular como joystick** desde el navegador, sin instalar nada (iPhone y Android).

La plataforma debe permitir agregar **múltiples juegos** sin tocar la capa de conexión. El primer juego es **Arena (sumo 3D)**. Luego vendrán Reflejos y Trivia (fuera de alcance de v1).

Requisitos no funcionales:
- **Gratis**: sin licencias pagas. Godot es licencia MIT.
- **Escalable**: juegos como módulos independientes con un contrato común.
- **Tolerante a ~100–300 ms de latencia de video** (proyección inalámbrica). La jugabilidad no debe depender de reflejos de milisegundos.

## 2. Decisiones de tecnología

| Decisión | Elección | Motivo |
|---|---|---|
| Motor | Godot 4 (última estable, se verifica al implementar) | Gratis (MIT), 3D nativo con GPU de la PC, exporta a Windows/macOS, se puede ejecutar headless para tests |
| Lenguaje | GDScript | Sin dependencias extra (C# requiere .NET SDK) |
| Control en celular | Página web (HTML/CSS/JS sin frameworks) servida por la propia PC | Sin instalación; una página HTTPS externa no puede conectarse a `ws://` local (contenido mixto bloqueado) |
| Transporte | HTTP en puerto **8080** + WebSocket en puerto **8081**, mensajes JSON | Más simple que multiplexar en un puerto |
| QR | Librería GDScript con licencia MIT si existe una confiable; si no, encoder propio | **Pendiente de verificar** |

## 3. Arquitectura

```
[Celulares] --WiFi--> [PC: Godot] --HDMI/proyección--> [Tele]
                       ├─ HttpServer   (8080): sirve /controller/*
                       ├─ WsServer     (8081): conexiones de jugadores
                       ├─ PlayerRegistry: hasta 8 jugadores
                       ├─ Lobby (escena)
                       ├─ GameManager: carga juegos que cumplen GameContract
                       └─ games/arena (escena)
```

### 3.1 Unidades

- **HttpServer** (autoload): `TCPServer` mínimo que responde GET a archivos estáticos del controlador (HTML, JS, CSS) con el MIME type correcto. 404 para el resto. Sin path traversal: solo una lista blanca de archivos.
- **WsServer** (autoload): acepta conexiones WebSocket, parsea JSON, valida mensajes y emite señales (`message_received(peer_id, msg)`, `peer_disconnected(peer_id)`). No conoce reglas de juego.
- **PlayerRegistry** (autoload): slots 1–8, cada jugador con `id`, `name` (máx. 12 caracteres, saneado), `color` (paleta fija de 8 colores distinguibles), `token` de reconexión, `connected`, `is_host`. Señales: `player_joined`, `player_left`, `player_reconnected`, `host_changed`.
- **NetInfo**: detecta las IPs locales privadas (192.168.x, 10.x, 172.16–31.x) y elige la más probable; se puede cambiar con una tecla.
- **Lobby** (escena): QR + URL, 8 slots visibles, selector de juego. Inicio por el host desde el celular o por teclado en la PC (Enter).
- **GameManager** (autoload): instancia la escena del juego elegido, le pasa los jugadores, enruta los inputs y vuelve al lobby al terminar.
- **GameContract** (clase base `PartyGame extends Node`):
  - `controller_layout() -> String` (`"joystick_button"`, `"buttons"`, `"choices"`)
  - `start(players: Array)`
  - `on_input(player_id, input: Dictionary)`
  - `on_player_disconnected(player_id)` / `on_player_reconnected(player_id)`
  - señal `finished(results: Array)` con el ranking
  - `send_to_player(player_id, msg)` / `broadcast(msg)` para el estado del controlador (por ejemplo "eliminado" o "ganaste")
- **Controller web** (`controller/index.html`, `app.js`, `style.css`): una sola página que cambia de vista según los mensajes del host: `join`, `waiting` (más el menú si es host), `layout:<nombre>`, `result`, `full`.

### 3.2 Protocolo (JSON sobre WebSocket)

Celular → PC:
- `{"t":"join","name":"Ana","token":"<opcional>"}`
- `{"t":"input","x":-0.7,"y":0.3,"a":true}`: joystick normalizado en [-1, 1] y botón A. Se envía al cambiar, con un máximo de ~30 por segundo.
- `{"t":"start","game":"arena"}`: solo lo acepta si viene del host.
- `{"t":"ping"}`

PC → celular:
- `{"t":"welcome","id":3,"token":"...","color":"#e63946","name":"Ana"}`. El rol de host viaja en el mensaje `lobby` (`host: true/false`), porque cambia cuando el host se va.
- `{"t":"full"}`, `{"t":"wait_next"}` (partida en curso)
- `{"t":"lobby","host":true,"games":[{"id":"arena","name":"Arena"}],"players":[{"id":1,"name":"Ana","color":"#e63946","connected":true}]}`
- `{"t":"layout","name":"joystick_button"}`
- `{"t":"state","text":"¡Eliminado!"}`
- `{"t":"result","place":2,"of":5}`
- `{"t":"pong"}`

Los mensajes inválidos o desconocidos se ignoran y se registran en el log. Nunca rompen el servidor.

## 4. Juego 1: Arena (sumo 3D)

- Plataforma circular flotando sobre el vacío. Bolitas `RigidBody3D`, una por jugador, del color del jugador, con su nombre encima (`Label3D`).
- El joystick aplica una fuerza horizontal (con inercia, tolerante a latencia).
- Botón A: **embiste**, un impulso fuerte en la dirección del joystick con 1,5 s de recarga.
- Caer por debajo de un límite en Y: eliminado.
- Gana la ronda el último en pie. Gana la partida el primero en llegar a **3 rondas**. Con 1 solo jugador se puede jugar en modo práctica (sin condición de victoria por eliminación).
- Cámara fija en diagonal desde arriba, que cubre toda la plataforma.
- Pantallas: cuenta regresiva 3-2-1, juego, marcador entre rondas, ganador y vuelta al lobby.
- Los valores numéricos (fuerza, masa, radio, recarga) van en constantes ajustables. Se calibran jugando.

## 4b. Juego 2: Fútbol (después de Arena)

> **Reemplazada** por `2026-12-17-futbol-design.md`. Lo que sigue es el boceto original y no se implementó así.

Se implementa cuando Arena esté probado en casa. Reutiliza el layout `joystick_button` y la física de bolitas.

- Equipos automáticos y balanceados (con 2 a 8 jugadores, de 1 contra 1 a 4 contra 4), con colores de equipo. El nombre se mantiene encima.
- Cancha rectangular con paredes invisibles, sin laterales ni saques: la pelota rebota. Un arco en cada extremo.
- Botón A: **patear**. Si la pelota está cerca, recibe un impulso en la dirección del joystick. Si no, es un pique corto. Recarga de 1 s.
- Gol: suma un punto, se muestra el festejo y todo vuelve a la posición inicial.
- Fin: el primero en llegar a **3 goles** o el que gane a los **3 minutos**. Si hay empate, gana el próximo gol.
- Con 1 solo jugador: modo práctica (patear al arco).

## 5. Experiencia en el celular

- Unirse: nombre más botón "Entrar". El token se guarda en `localStorage` para reconectar.
- Control `joystick_button`: joystick táctil a la izquierda y botón a la derecha. Si el celular está vertical, aparece un aviso para girarlo. Sin zoom ni desplazamiento (`touch-action: none`, meta viewport).
- Reconexión automática con espera creciente si se cae el WebSocket.
- Limitaciones conocidas:
  - Wake Lock no está disponible por ser `http` (requiere contexto seguro).
  - Sin vibración en iPhone (Safari no implementa la Vibration API). En Android se usa `navigator.vibrate` al ser eliminado.
  - Sin pantalla completa real en iPhone.

## 6. Manejo de errores

| Caso | Comportamiento |
|---|---|
| Celular se desconecta en partida | Su bolita queda sin input y el nombre se pone gris. El token permite reconectar al mismo slot |
| 9.º jugador | `full` |
| Se une con la partida en curso | `wait_next` y entra en la próxima partida |
| El host se va | El siguiente jugador conectado (menor slot) pasa a ser host |
| Varias interfaces de red | Se muestra la IP más probable y una tecla las recorre |
| Puerto ocupado | Mensaje claro en pantalla con el puerto en conflicto |
| JSON inválido | Se ignora y se registra en el log |

## 7. Pruebas

En el entorno de desarrollo (headless):
- Tests unitarios con un runner propio en GDScript (sin dependencias): PlayerRegistry (slots, host, reconexión, nombre saneado), validación del protocolo y reglas de Arena (eliminación, puntaje, fin de partida) desacopladas de la física cuando sea posible.
- Test de integración: Godot headless más un script que simula 8 celulares por WebSocket (join, input, desconexión, reconexión, noveno rechazado).
- La página del controlador se prueba con Playwright emulando iPhone y Pixel (carga, unirse, envío de input).

Pruebas manuales del usuario: gráficos 3D, rendimiento, celulares reales, tele y firewall de Windows y macOS.

## 8. Fuera de alcance (v1)

- Juegos Reflejos y Trivia (sí se dejan previstos sus layouts en el contrato). Fútbol se hace inmediatamente después de Arena (ver 4b).
- Ejecutable exportado con instalador. En v1 se corre desde el editor de Godot; exportar es un paso posterior.
- Juego por internet (solo red local).
- Sonido y música, más allá de lo mínimo si sobra tiempo.

## 9. Supuestos abiertos

- Todos los dispositivos están en la misma red WiFi, sin aislamiento de clientes. Algunos routers o redes de invitados bloquean la comunicación entre dispositivos.
- Falta verificar la librería de QR con licencia MIT.
- La versión exacta de Godot 4 se fija al implementar.
- El código se lleva a la PC del usuario mediante el repositorio privado de GitHub `party-hub`.

## 10. Desviaciones de la implementación

Lo que quedó distinto de este diseño al implementar Plataforma + Arena:

- **Sin autoloads.** HttpServer, WsServer, Session y LobbyView son nodos que crea `main.gd`.
- **Sin GameManager.** Su trabajo lo hacen `Session` (lobby, partida, enrutar inputs) y `main.gd` (agrega el juego al árbol y lo libera al terminar). El contrato se llama `PartyGame` (no GameContract).
- **PlayerRegistry no tiene señales** (ni `is_host`). Es un objeto de datos; `Session` emite `lobby_changed` cuando algo cambia y el host se consulta con `host_id()`.
- **El host se mantiene hasta que se desconecta.** Recién ahí pasa al menor slot conectado; alguien que entra o vuelve a un slot menor no se lo saca (la tabla de la sección 6 decía "el siguiente jugador conectado").
- **El mensaje `state` puede traer `vibrate: true`** para que el celular vibre (p. ej. al ser eliminado).
- **`PartyGame.broadcast(msg)`** manda un mensaje a todos los jugadores de la partida.
- **El celular solo dibuja el layout `joystick_button` por ahora.** Los otros layouts del contrato quedan para cuando lleguen los juegos que los usen.
- **Botón B** en el protocolo: `input` es `{x, y, a, b}` (`b` se valida igual que `a`); `on_input` del contrato lo recibe. Arena lo ignora.
- **Mensajes nuevos PC → celular:** `{"t":"labels","a":..,"b":..}` (texto de los botones; sin él dicen "A" y "B") y `{"t":"team","color":..,"name":..}` (color de equipo en la barra superior del pad).
- **Layout `joystick_2buttons`:** joystick a la izquierda y botones A y B a la derecha; el celular lo elige por `layout.name`. Ahora dibuja dos layouts: `joystick_button` y `joystick_2buttons`.
- **Hook `on_controller_ready(player_id)`** en `PartyGame`: la plataforma lo llama cuando el celular ya tiene su layout (al empezar y al reconectar); ahí el juego manda `labels` y `team`. Tiene que ser idempotente.
- **Selección de juego en la tele:** teclas **1** = Arena y **2** = Fútbol; Enter empieza el elegido (al abrir, Arena).
- **Sección 4b:** reemplazada por el diseño del Fútbol (`2026-12-17-futbol-design.md`).
