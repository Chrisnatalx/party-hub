# Ajustes de Arena y Fútbol: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Arena deja de patinar. En el Fútbol es fácil tomar la pelota, la IA pasa a los humanos (y se le puede pedir con A) y los gráficos se ven y se siguen bien en la tele.

**Spec:** `docs/superpowers/specs/2026-12-19-ajustes-arena-futbol-design.md` (leerla entera antes de empezar).

**Convenciones:** las mismas que `docs/superpowers/plans/2026-12-17-futbol.md`, sección "Convenciones".
- **Herramientas:** `godot` está en `/tmp/claude-0/s/959188292020/bin`; capturas con xvfb.
- **Tests:** runner estricto (hoy 255 ok, 0 fallaron).
- **Proceso:** TDD.
- **Idioma:** código y commits en español, con las líneas finales de siempre.
- **Rama:** `feat/ajustes-prueba`.

Este plan es más corto que el anterior. Cada task da los comportamientos y los tests exactos que tienen que existir. Los números de la spec son puntos de partida: se ajustan midiendo y el ajuste se reporta.

---

### Task A: Arena con control por velocidad objetivo

**Files:**
- Modify: `games/arena/arena.gd`.
- Test: `tests/unit/test_arena.gd`.

- [ ] **Paso 1, tests que fallan.** Agregar a `test_arena.gd`, con física real y las bolitas creadas como hoy:
  - `test_soltar_el_joystick_frena`: input (1,0) durante 1 s, después (0,0). En menos de 0,6 s la velocidad horizontal es < 0,5 m/s.
  - `test_velocidad_maxima_con_joystick`: input (1,0) durante 2 s. La velocidad horizontal nunca supera `MAX_SPEED + 0.5`.
  - `test_doblar_responde`: a velocidad máxima hacia +X, input (0,1). En 0,4 s la componente Z de la velocidad es > 0,6·`MAX_SPEED`.
  - `test_dash_sigue_empujando_mas_que_caminar`: el desplazamiento en 0,5 s con dash es mayor que sin dash.
  - `test_choque_puede_tirar_del_borde`: B quieto a 1 m del borde y A embistiendo con dash desde 4 m. B termina por debajo de `FALL_Y` antes de 3 s.
- [ ] **Paso 2, correrlos.** Verlos fallar.
- [ ] **Paso 3, implementar.**
  - Constantes: `MAX_SPEED`, `MAX_ACCEL` y `KNOCK_TIME`.
  - Por bolita: `knock_until`, que se fija en un dash propio y cuando recibe un impulso grande. Para detectar el impulso, usar `body_entered` con `contact_monitor`, o comparar la velocidad entre frames: un salto mayor a 3 m/s que no vino del propio control.
  - Control:
    - `desired = Vector3(dir.x, 0, dir.y) * MAX_SPEED`;
    - `err = desired − v_horizontal`;
    - `force = err * mass / dt`, acotada a `MAX_ACCEL * mass`;
    - durante `KNOCK_TIME` la autoridad se multiplica por 0,15.
  - `linear_damp` puede bajar, porque el frenado ahora lo hace el control.
- [ ] **Paso 4, tests verdes.** Correr la suite completa.
- [ ] **Paso 5, captura opcional.** No hace falta. Commit: `fix: Arena sin efecto hielo (control por velocidad objetivo)`.

### Task B: Fútbol, jugabilidad

**Files:**
- Modify: `games/futbol/futbol.gd`, `games/futbol/ai_brain.gd`, `games/futbol/footballer.gd`, `games/futbol/ball.gd`.
- Test: `tests/unit/test_futbol_game.gd`, `tests/unit/test_futbol_ai.gd`, `tests/unit/test_futbol_footballer.gd`.

Comportamientos de la spec, sección 2, cada uno con su test que discrimina, escrito antes del código:

1. **Captura:** `TAKE_RADIUS` 1,2. Test: un humano a 1,1 m de la pelota suelta y quieta la toma.
2. **Imán:** solo para humanos, con pelota suelta, a menos de 2,5 m, a menos de 8 m/s y por delante (±70° de facing o de la dirección del stick).
   - Test 1: un humano a 2 m caminando hacia una pelota que pasa a 1,5 m de costado la toma.
   - Test 2: sin imán, la misma situación no la toma (verificarlo antes del cambio).
   - Test 3: una IA en la misma situación no la toma por imán.
3. **Protección:** un humano que acaba de tomar la pelota no la pierde por quite durante `HUMAN_SHIELD_TIME` (0,8 s). Test: un rival IA pegado que quita a los 0,3 s falla y a los 1,0 s puede robar.
4. **Quite de la IA contra humanos:** distancia 0,9 y ángulo ±45°. Test: IA a 1,1 m de frente a un humano no roba; contra una IA a la misma distancia sí.
5. **Velocidad de la IA:** sus jugadores de campo corren al 88 %, el arquero al 100 %. Se aplica con un multiplicador en `Footballer` (`speed_mult`), fijado por `futbol.gd` según `is_ai()`. Se actualiza al desconectarse o reconectarse un humano. Test con dos futbolistas.
6. **Pedir el pase:**
   - **Label:** A dice "Pedí" cuando un compañero IA tiene la pelota.
   - **Efecto:** apretar A en ese contexto genera la intención `{"kind":"call"}`. `futbol.gd` marca `pass_request = {slot del humano, t}` en el equipo y lo pasa en el snapshot.
   - **IA poseedora:** si hay un pedido de hace ≤ 1,5 s, pasa a ese humano si está a ≤ 25 m y respetando `FIRST_TOUCH`. Si está más lejos, conduce hacia él.
   - Test de AI: un snapshot con `pass_request` hace que pase a ese slot aunque haya otro mejor.
   - Test de juego: el humano aprieta A y en ≤ 0,5 s su compañero IA le pasa.
   - Test de labels: "Pedí" aparece y desaparece.
   - El spec 4.2 del Fútbol se actualiza en la Task D.
7. **Preferencia por humanos en el pase:** bonus +12. "Libre" pasa a ser no tener rival a menos de 2 m. Ajustar los tests existentes de `test_futbol_ai.gd`, sin debilitar su intención, y agregar uno nuevo.

**Verificación:**
- Suite completa en verde.
- La simulación IA contra IA (`/tmp/claude-0/s/959188292020/scratchpad/sim.gd -- 4 420 <seed>`, semillas 1 y 2) sigue dando 2–7 goles y saques. Como en esa simulación no hay humanos, solo cambia el 88 %.
- Además, una simulación con 3 humanos "bot" (scratch) que persiguen la pelota y aprietan A cerca de ella. Reportar cuántas veces toma la pelota cada humano y cuántos pases recibe por minuto, antes y después.

Commits: `feat: Fútbol más fácil de tomar la pelota y pedir el pase`.

### Task C: Fútbol, gráficos (cámara, legibilidad y ambiente)

**Files:**
- Modify: `games/futbol/futbol_hud.gd`, `games/futbol/field.gd`, `games/futbol/footballer_model.gd`.
- Create: `games/futbol/stadium.gd`.

Sección 3, puntos 1 a 3 de la spec:

1. **Cámara:**
   - Pura y testeable: `FutbolHud.camera_target(ball: Vector3, humans: Array[Vector3]) -> Transform3D`, o separar posición y mira.
   - Tests: con humanos juntos la distancia es la mínima; con humanos dispersos es mayor; X siempre acotada a la cancha.
2. **Legibilidad:**
   - chevron sobre cada humano (`MeshInstance3D` con prisma o cono invertido, color del jugador, con un pequeño rebote);
   - aro más grueso, y aro blanco extra en el poseedor;
   - nombres que no se pisan: función pura `visible_names(screen_rects: Array, priority: Array) -> Array[bool]`, con test; el render proyecta con `camera.unproject_position`;
   - indicador en el borde para humanos fuera de cuadro.
3. **Cancha y ambiente:** sin assets.
   - pasto a franjas (`StandardMaterial3D` con textura generada por código o franjas de mallas);
   - círculo central, áreas y punto penal (meshes);
   - tribunas en `stadium.gd` (gradas escalonadas y público de cajitas con `MultiMeshInstance3D`, colores al azar con semilla fija);
   - carteles;
   - `WorldEnvironment` con cielo `ProceduralSkyMaterial`, luz principal con sombras y algo de ambient y glow suave si no cuesta rendimiento.

**Rendimiento:**
- Medir los FPS con xvfb y opengl3 con 10 futbolistas. Es solo indicativo: no es la PC del usuario.
- Reportar el conteo de draw calls si es posible (`RenderingServer.get_rendering_info`).

**Verificación visual obligatoria:** con `tools/futbol_screenshots.gd` (ya existe), sacar saque, juego, gol, córner y final, más un plano con 8 humanos amontonados. MIRARLAS y comprobar:
- un jugador mide unos 90–120 px de alto;
- se ve claro dónde está cada humano;
- los nombres no se pisan;
- el HUD es legible;
- el ambiente se ve vivo.

Commits: `feat: Fútbol con cámara cercana, indicadores y estadio`.

### Task D: Fútbol, muñecos 3D (depende del pack que suba el usuario)

**Bloqueada hasta que exista** `assets/third_party/<pack>/` con LICENSE CC0.

1. Verificar la licencia y el formato. Godot 4.8 importa GLB/GLTF y FBX.
2. Crear `games/futbol/footballer_model_3d.gd` con la misma interfaz pública que `FootballerModel`:
   - color de la remera por equipo;
   - aro y número (Label3D en la espalda si se puede);
   - `play()` mapeado a las animaciones del pack;
   - `head_height()`: altura de la coronilla del modelo (m). El HUD la usa para poner el chevron y el nombre encima y para proyectar cabeza y cuerpo;
   - `show_name(on)`: el HUD llama `show_name(false)` y dibuja el nombre en 2D (`futbol_overlay.gd`, sin pisarse). El modelo no debe volver a mostrar su nombre después, ni con `set_label` ni al reconectar.
   - El chevron y el aro blanco del poseedor los pone el HUD (`futbol_hud.gd`), no el modelo.
3. `Footballer` elige el modelo 3D si el recurso existe, y si no el de código.
4. **Fallback mientras tanto:** mejorar el muñeco por código (proporciones, pelo, botines y balanceo de brazos y piernas). Hecho en la Task C.

### Task E: Documentación

- README: el control del Arena, el botón "Pedí" en el Fútbol y el checklist.
- Spec del Fútbol: 4.2 con "Pedí" y sección de desviaciones.
- Spec de ajustes: números finales medidos.
