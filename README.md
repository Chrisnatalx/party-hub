# Party Hub

Juegos para la tele con los celulares como joystick. La PC corre el juego (Godot) y los celulares se conectan por WiFi escaneando un QR. No hay que instalar nada en los celulares.

## Qué necesitás
- **Godot 4.8** (versión estándar, no la .NET): https://godotengine.org/download. Es gratis (licencia MIT).
- Una PC con placa de video capaz de 3D (el Arena es 3D). Cualquier PC con Windows o Mac de los últimos ~10 años alcanza.
- PC y celulares en **el mismo WiFi**. Algunas redes de invitados bloquean la conexión entre dispositivos; si no conecta, probá con la red principal.

## Cómo jugar (ejecutable, sin Godot)
1. Bajá de la carpeta `dist/` el archivo de tu sistema: `PartyHub-windows.zip` (Windows) o `PartyHub-macos.zip` (Mac). En GitHub: abrí el archivo y tocá **Download raw file**. Descomprimilo.
2. Abrilo con doble clic. Arranca **en pantalla completa** en la pantalla donde se abre (F11 o Alt+Enter alterna con ventana).
   - **Windows**: como el .exe no está firmado, SmartScreen puede decir "Windows protegió su PC": tocá **Más información > Ejecutar de todas formas**. Después aparece el aviso del Firewall: marcá **Redes privadas** y aceptá.
   - **Mac**: como la app no está notarizada por Apple, la primera vez hacé **clic derecho > Abrir > Abrir** (si no aparece la opción: Configuración del Sistema > Privacidad y seguridad > **Abrir igualmente**). Aceptá "permitir conexiones entrantes".
3. Si querés que salga en la tele, abrilo **con la tele ya conectada** y con la ventana en la tele, o apretá F11 dos veces después de moverla.
4. Desde acá, seguí desde el paso 4 de abajo.

## Cómo jugar (desde el editor de Godot, para desarrollo)
1. Abrí Godot, tocá **Import** y elegí el archivo `project.godot` de esta carpeta.
2. Apretá **F5** (o el botón ▶). La primera vez:
   - **Windows**: va a aparecer un aviso del Firewall. Marcá **Redes privadas** y aceptá.
   - **Mac**: aceptá "permitir conexiones entrantes".
   - Si el juego aparece **dentro del editor** (en la pestaña "Game") en vez de en una ventana aparte: en esa pestaña desactivá la opción de incrustar el juego (suele llamarse **"Embed Game on Next Play"**), o en Editor > Editor Settings > Run > Window Placement poné **Game Embed Mode** en **Disabled**, y apretá **F5** de nuevo. Así se puede pasar a la tele y poner en pantalla completa.
   - Al abrir se ve la presentación de Pantomik (unos 6 segundos). Cualquier tecla o clic la saltea; los celulares ya se pueden conectar mientras tanto.
3. Pasá la ventana a la tele (por HDMI o con la proyección inalámbrica) y apretá **F11** (o **Alt+Enter**) para pantalla completa.
4. Cada invitado escanea el QR con la cámara del celular y escribe su nombre.
5. El primero en entrar (★) elige el juego desde su celular. También se puede elegir y arrancar desde la PC con el teclado.

| Tecla en la PC | Acción |
|---|---|
| 1 | Elegir Arena |
| 2 | Elegir Fútbol |
| 3 | Elegir Carreras |
| 4 | Elegir Bosque encantado |
| 5 | Elegir La magia dormida |
| 6 | Elegir Bosque de cine (prueba de imagen) |
| G | En Carreras, Bosque y La magia dormida: cambiar la calidad gráfica (Alta, Media, Baja) |
| F | En Carreras, Bosque y La magia dormida: mostrar u ocultar los FPS |
| Enter | Empezar el último juego elegido, con 1/2/3/4/5 o desde el celular del anfitrión (al abrir, Arena) |
| Esc | Pausa: seguir, empezar de nuevo, volver al inicio o salir del programa. En el inicio, salir. También se pausa con el botón **❚❚** del celular (cualquiera que esté jugando) |
| Tab | Probar otra dirección IP (si el QR no conecta) |
| F11 o Alt+Enter | Pantalla completa (entrar y salir) |

1, 2, 3 y 4 se pueden apretar en cualquier momento, también durante una partida: cuentan para la próxima. Las del teclado numérico andan solo con Bloq Num activado.

## Juegos
- **Arena**: empujá a los demás fuera de la plataforma. Joystick para moverte y **A** para embestir. Gana el primero en llegar a 3 rondas. La bolita frena cuando soltás el stick, tiene una velocidad máxima y, después de embestir o de recibir un golpe, pierde el control un instante (el empujón se nota).
- **Fútbol**: de 1 a 8 personas, repartidas en Rojo y Azul. Cada una maneja un futbolista; la IA completa los equipos (4 de campo y arquero por lado) y ataja en los dos arcos. El celular muestra el color de tu equipo y el texto de los botones cambia según la situación.

  | Botón | Con pelota | Sin pelota |
  |---|---|---|
  | Joystick | Mover (empujado a fondo, sprint con energía) | Igual |
  | **A** | **Pase** con ayuda al compañero más alineado con el joystick | **Quitar** (amague corto; si el rival con pelota está cerca y al frente, se la sacás). Si un compañero de la IA tiene la pelota, o va un pase entre compañeros de la IA (y hasta 0,4 s después), el botón dice **Pedí**: apretarlo le pide el pase a la IA |
  | **B** | **Tiro**: mantené para cargar y soltá. El joystick elige el lado del arco; con la carga al máximo sale alto y con error | **Barrida**: te deslizás y quedás caído un momento. Si tocás al rival sin tocar la pelota, es falta |

  Para ubicarte en la tele: cada humano lleva un chevron del color de su celular sobre la cabeza y su nombre en pantalla (en 2D, sin pisarse entre sí). Si un humano queda fuera de cuadro, aparece una marca en el borde de la pantalla que indica por dónde está.

  Reglas: la pelota que sale da lateral, córner o saque de arco según quién la tocó último; las faltas dan tiro libre. En cada saque el juego se congela, y si quien debe sacar no lo hace en unos segundos, saca la IA. El reloj dura 4 minutos reales mostrados como 90'; si hay empate, **gol de oro**. Si alguien se desconecta, la IA toma su futbolista y lo devuelve al reconectar.

- **Carreras** (demo gráfica): 5 vueltas. Antes de largar se vota la pista con el celular (20 s; joystick para elegir, **A** vota, **B** cambia; si hay empate, se sortea): Pueblo navideño, Fábrica de juguetes, Montaña y cueva de hielo, Mundo de golosinas o Playa navideña. Pantalla dividida para 1 a 4 personas; la PC completa hasta 6 karts. Si son más de 4, los demás esperan y corren primero la próxima.

  | Control | Qué hace |
  |---|---|
  | Joystick a los costados | Doblar (acelera solo) |
  | **A** (Derrape) | Mantenelo mientras doblás: se llena la barra. Al soltar, turbo: corto si está celeste, largo si está naranja |
  | **B** (Freno) | Frenar |

  Arranca en calidad **Alta** y baja sola si no llega a 48 FPS. Todavía no tiene poderes ni elección de personaje.

- **La magia dormida**: aventura en equipo, de 1 a 8, por capítulos. El mundo quedó gris porque se apagaron sus seis cristales; cada cosa que logran le devuelve el color. Todos comparten la cámara: quien se aleja o se queda sin corazones vuelve en una burbuja. Al empezar se elige capítulo o se continúa lo guardado. **Capítulo 1, El Valle Dormido**: despertar el prado, prender los faroles del bosque, repetir la canción del árbol, bucear por perlas, cruzar en tortuga, alimentar dragones, volar y vencer al guardián de piedra. **Capítulo 2, Arrecife de Luna**: bajo el mar, despertar los corales, rescatar pececitos entre anguilas, girar las ruedas de la ciudad hundida, abrir almejas, cruzar la fosa con la medusa farol, montar mantas y vencer al pulpo de coral. **Capítulo 3, Dunas de Cristal**: en el desierto al atardecer, armar un reloj de sol enterrado, alcanzar barriletes con chorros de arena, llevar la luz de espejo en espejo, prender las losas del templo, cruzar la tormenta, bajar las dunas en tabla y vencer al escorpión de vidrio: vencerlo pide usar su propio rayo. En los tres capítulos hay acertijos o puzzles de coordinación que cambian según cuántos juegan. Faltan tres.
- **Bosque de cine** (prueba, de 1 a 4): el bosque de los faroles de La magia dormida con otra imagen: árboles, rocas, suelo y plantas escaneados de la realidad, pelo y lana en los personajes y cámara de cerca. Dura unos minutos y guarda lo suyo aparte.

  | Control | Caminando | En el agua | En el dragón |
  |---|---|---|---|
  | Joystick | Moverte | Nadar | Volar |
  | **A** | Saltar; mantenido, planear | Subir | Pirueta |
  | **B** | Magia | Bucear | Fuego |

  Guarda solo al terminar cada misión (en la PC, para todo el grupo): otro día se elige **Continuar**, aunque jueguen otras personas. Volver al inicio desde la pausa no borra lo guardado. F muestra los FPS y G cambia la calidad (Ultra, Alta, Media, Baja); si la PC no llega baja sola, y recuerda la última.

- **Bosque encantado**: supervivencia en equipo, de 1 a 8. Un círculo de luz cruza el bosque y hay que moverse con él: afuera se pierde vida. Vienen cada vez más bichos, la luz frena en 3 oleadas y al final espera el **Rey Tronco**. Una partida entera dura unos 6 minutos.

  | Control | Qué hace |
  |---|---|
  | Joystick | Moverte (el arma ataca sola al bicho más cercano) |
  | **A** (Esquivar) | Salto rápido; durante el salto no te pegan |
  | **B** (Poder) | Ataque especial, cuando la barra de abajo está llena |

  Al empezar cada persona elige un personaje, y no se repiten: Zorro (farol de fuego), Búho (cetro de hielo), Ardilla (ametralladora de nueces), Erizo (rayo saltarín), Oso (martillo sísmico), Conejo (luna bumerán), Sapo (bombas de esporas) y Ciervo (hojas que giran). Quien no elige en 30 s recibe uno libre.

  Si alguien cae, un amigo lo levanta quedándose al lado casi 3 segundos. Pierden si caen todos a la vez. Jugando de a uno te levantás sin ayuda 2 veces, y de a dos, 1 vez cada persona. Las luces verdes que sueltan los bichos suben el nivel de todo el equipo y los corazones curan. Si alguien se desconecta, la PC maneja su personaje hasta que vuelva.

## La tele (imagen)
- **Lo más estable es el cable HDMI.** La proyección inalámbrica (Win+K / Miracast, AirPlay, Smart View) puede cortarse sola; eso no lo controla el juego. Si se corta, el juego sigue corriendo: volvé a conectar la proyección y apretá F11 dos veces si quedó en ventana.
- Si usás inalámbrico: PC enchufada, sin ahorro de energía, y la PC cerca del router.

## Si el celular no conecta (Windows)
1. **Probá primero desde la misma PC**: abrí el navegador y entrá a la dirección que muestra la tele (por ejemplo `http://192.168.0.10:8080`). Si ahí tampoco abre, el problema es de la PC, no del WiFi.
2. **Red "Pública"**: Windows bloquea más las redes públicas. En Configuración > Red e Internet > WiFi > (propiedades de tu red), elegí **Red privada**. Otra opción es permitir Godot también en redes públicas (paso 3).
3. **Cerraste el aviso del Firewall sin aceptar**: Seguridad de Windows > Firewall y protección de red > **Permitir una aplicación a través del firewall** > Cambiar la configuración > buscá **Godot** y marcá **Privada**. Volvé a abrir el juego.
4. **El QR muestra una IP que no es la de tu WiFi** (pasa si tenés VirtualBox, VMware o una VPN instalados): apretá **Tab** en la PC hasta que aparezca la IP de tu red (casi siempre empieza con `192.168.`).

## Cómo agregar un juego
Cada juego es un script que extiende `PartyGame` (`core/party_game.gd`). Ahí está documentado el contrato: qué recibe (`start`, `on_input`, desconexiones), qué tiene que emitir al terminar (`finished`) y qué arma por su cuenta (cámara, luces, HUD). El ejemplo completo es el Arena (`games/arena/arena.gd`, con sus reglas en `arena_rules.gd`).

Para que aparezca en el lobby, se registra en `main.gd`:
```gdscript
const MiJuego := preload("res://games/mi_juego/mi_juego.gd")
...
session.register_game("mi_juego", "Mi juego", func() -> PartyGame: return MiJuego.new())
```

## Checklist de la primera prueba en casa
- [ ] El QR abre la página en un **iPhone**.
- [ ] El QR abre la página en un **Android**.
- [ ] El joystick mueve la bolita correcta y el botón A embiste.
- [ ] Bloqueo el celular 10 s, lo desbloqueo y vuelvo a mi bolita.
- [ ] Con la tele por HDMI el juego se siente bien.
- [ ] Con proyección inalámbrica el juego se siente bien (anotar si el retraso molesta).
- [ ] El rendimiento en la PC es fluido con 8 bolitas.
- [ ] Arena, ¿el frenado se siente demasiado brusco al soltar el stick?
- [ ] Arena, ¿la embestida tiene fuerza suficiente?

Con el Fútbol:
- [ ] ¿El pase con ayuda va a quien querés?
- [ ] ¿El tiro se siente controlable con el retraso de la tele?
- [ ] ¿La IA es demasiado fácil o demasiado difícil?
- [ ] ¿Se entiende quién es quién en la tele (colores, números, nombres)?
- [ ] ¿Hay suficientes saques de arco?
- [ ] El rendimiento en la PC es fluido con 8 humanos más la IA (los FPS no están medidos en la PC real).
- [ ] ¿Se puede tomar la pelota sin dar vueltas?
- [ ] ¿"Pedí" funciona: la IA te pasa cuando lo apretás?
- [ ] ¿El tamaño de la cámara está bien en la tele?

Con Carreras:
- [ ] Con **F**: ¿cuántos FPS da en Alta con 1 persona? ¿Y con 4? (no está medido en una placa real)
- [ ] ¿Se siente bien doblar y derrapar con el retraso de la tele?
- [ ] ¿Los bots son demasiado fáciles o difíciles?

## Para desarrollo
```bash
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd
```
Integración (con el juego corriendo en otra terminal con `godot --headless --path .`). Hace falta Node 22; `check_controller` usa Playwright, que se instala una sola vez y solo para desarrollo (para jugar no hace falta):
```bash
npm i -D playwright && npx playwright install chromium
```
```bash
node tools/sim_phones.mjs
node tools/check_controller.cjs
GAME=futbol node tools/sim_phones.mjs
GAME=futbol node tools/check_controller.cjs
GAME=carreras node tools/sim_phones.mjs
GAME=carreras node tools/check_controller.cjs
GAME=bosque node tools/sim_phones.mjs
GAME=bosque node tools/check_controller.cjs
GAME=aventura node tools/sim_phones.mjs
GAME=aventura node tools/check_controller.cjs
```
`GAME` es `arena` (por defecto), `futbol`, `carreras`, `bosque` o `aventura`. Si Playwright está instalado global y Node no lo encuentra, agregá `NODE_PATH=<carpeta global de node_modules>` antes del comando.

Capturas del Fútbol en la tele (necesita pantalla o `xvfb`; guarda lobby, saque, juego, gol, saque de banda/córner y final en la carpeta indicada):
```bash
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 -s res://tools/futbol_screenshots.gd -- /carpeta/de/salida
```

Capturas de Carreras (necesita Vulkan; sin placa anda con `mesa-vulkan-drivers`, lento). Después de la carpeta van la pista (`village`, `toys`, `ice`, `candy`, `beach`, o `voto` para la votación), cuántas personas y los segundos de carrera:
```bash
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --resolution 1280x720 --rendering-method forward_plus -s res://tools/carreras_screenshots.gd -- /carpeta/captura village 4 9
```

Fotos de Bosque (retratos de los 8 personajes y cartel del inicio), con el mismo comando y otro script:
```bash
xvfb-run -a -s "-screen 0 640x480x24" godot --path . --resolution 640x480 --rendering-method forward_plus -s res://tools/art.gd -- games/bosque/fotos bosque retratos
```

## Armar los ejecutables
Con las plantillas de exportación de Godot 4.8 instaladas (Editor > Manage Export Templates):
```bash
godot --headless --path . --export-release "Windows"
```
```bash
godot --headless --path . --export-release "macOS"
```
Salen en `build/` (ignorada por git). Los archivos del control del celular (`controller/`) se incluyen con el filtro de `export_presets.cfg`.

## Licencias
- Código del proyecto: del autor.
- `addons/kenyoni/qr_code`: MIT, © Iceflower S (ver `addons/kenyoni/qr_code/LICENSE.md`).
- `games/cine/tex`, `games/cine/mesh` y `games/cine/sky`: hechos a partir de materiales, modelos y un cielo de [Poly Haven](https://polyhaven.com), publicados como CC0 (dominio público). La lista está en `games/cine/CREDITOS.md`.
