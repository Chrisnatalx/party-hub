# Ajustes tras la primera prueba: Arena y Fútbol

Fecha: 2026-12-19. Estado: aprobado en conversación.

## Contexto (lo que reportó el usuario)

La primera prueba fue con 3 o más jugadores, en la tele.

- **Arena:** "patina como hielo". La bolita agarra mucha velocidad y cuesta frenarla o doblar.
- **Fútbol, gráficos:**
  - los jugadores se ven chicos y lejos;
  - los muñecos son feos;
  - la cancha y el ambiente son pobres;
  - cuesta seguir el juego (quién tiene la pelota, a quién controlo, nombres encimados).
- **Fútbol, jugabilidad:**
  - paso al lado de la pelota y no la toma;
  - la IA me la saca enseguida;
  - no llego nunca;
  - la IA no me pasa la pelota.

## 1. Arena: control por velocidad objetivo

- **Hoy:** `apply_central_force(dir * 14)` con `linear_damp` 0,5. La velocidad límite es muy alta y casi no hay frenado.
- **Cambio:** el joystick define una velocidad objetivo en el plano, `dir * MAX_SPEED`. Cada frame se aplica una fuerza proporcional a `(objetivo − velocidad actual)` horizontal, con tope `MAX_ACCEL`. Al soltar el joystick, la bolita frena; al doblar, dobla.
- **Se mantienen:** el dash (impulso) y los choques. Durante un tiempo corto después de un dash o de un choque fuerte (`KNOCK_TIME`), el control pierde autoridad. Así el empujón se nota y sigue siendo gracioso.
- **Números iniciales:** se ajustan midiendo.
  - `MAX_SPEED` ≈ 6 m/s.
  - `MAX_ACCEL` ≈ 25 m/s². Desde 6 m/s, la bolita frena en unos 0,25 s.
  - `KNOCK_TIME` ≈ 0,35 s.
- **Tests:**
  - soltar el joystick frena por debajo de 0,5 m/s en menos de 0,6 s;
  - la velocidad nunca pasa `MAX_SPEED` + 0,5 m/s solo con el joystick;
  - un dash sigue desplazando más que caminar;
  - un choque a máxima velocidad todavía puede tirar a otro de la plataforma desde el borde.

## 2. Fútbol: jugabilidad

1. **Tomar la pelota:**
   - El radio de captura pasa de 0,8 m a 1,2 m.
   - **Imán:** si un humano está a menos de 2,5 m de una pelota suelta, lenta (< 8 m/s) y por delante suyo (±70° de su `facing` o de su dirección de movimiento), la pelota recibe una fuerza suave hacia él.
2. **Protección al recibir:** un humano que toma la pelota no puede ser despojado durante 0,8 s.
3. **Quite de la IA contra humanos:**
   - el radio de quite efectivo de la IA baja de 1,2 m a 0,9 m;
   - el ángulo baja de ±60° a ±45°.

   Los quites entre humanos no cambian.
4. **Velocidad:** los jugadores de campo de la IA corren al 88 % de la velocidad humana, tanto la normal como el sprint. El arquero no cambia.
5. **Pedir el pase con A:**
   - Si un compañero IA tiene la pelota, el botón A del humano se llama "Pedí".
   - Al apretarlo, la IA le pasa a ese humano en ≤ 0,3 s, si la distancia está en el rango de pase (≤ 25 m). Si está fuera de rango, la IA avanza hacia él y le pasa apenas puede.
   - El label vuelve a "Quitar" cuando la pelota no la tiene un compañero IA.
6. **Preferencia por humanos:** el bonus de la IA para pasarle a un humano sube de +6 a +12. Además se aplica aunque el humano esté marcado a 2 m o más (hoy exige 3 m libre).

Todo tiene un test que discrimina. La simulación IA contra IA tiene que seguir dando partidos de 2 a 7 goles.

## 3. Fútbol: gráficos

1. **Cámara:**
   - más cerca y más baja: altura ≈ 14 m, distancia ≈ 15 m, FOV ≈ 45°;
   - sigue la pelota en X y también un poco en Z;
   - con encuadre dinámico: se aleja si los humanos están dispersos;
   - el objetivo es que un jugador mida unos 90–120 px de alto a 1080p.
2. **Legibilidad:**
   - flecha o chevron grande del color del jugador sobre cada humano;
   - aro más grueso;
   - el que tiene la pelota lleva un aro blanco brillante extra;
   - los nombres se ocultan si se pisan con otro (prioriza el que tiene la pelota y los más cercanos a la pelota);
   - indicador en el borde de la pantalla para un humano fuera de cuadro.
3. **Cancha y ambiente** (todo por código, sin assets):
   - pasto con franjas de corte;
   - círculo central, áreas y punto penal;
   - tribunas con público hecho de bloques con colores al azar;
   - carteles publicitarios alrededor;
   - cielo con gradiente;
   - luz principal con sombras y luz ambiente.
4. **Muñecos:**
   - `FootballerModel` sigue siendo la interfaz: `set_team_color`, `set_ring`, `set_label`, `play(anim)`, etc.
   - Se agrega una implementación con modelo 3D animado (CC0: Quaternius o Kenney) que el usuario baja y sube al repo en `assets/third_party/<pack>/` con su LICENSE.
   - La camiseta toma el color del equipo, tiñendo el material de la remera o, si el modelo no la separa, usando un material override.
   - Animaciones mapeadas: idle, run, kick (si no hay, se simula con la de correr), y fall/slide si existen.
   - Si el pack no está, se usa un muñeco por código mejorado:
     - mejores proporciones, pelo y botines;
     - brazos y piernas que balancean al correr.

## Fuera de alcance

- Sonido.
- Cambiar las reglas.
- Nuevos modos.

## Supuestos pendientes de confirmar

- La IA presiona aunque haya un compañero humano más cerca (sigue igual).
- Los números de la sección 2 son puntos de partida; se ajustan con la prueba del usuario.

## Valores finales medidos y desvíos

Estado de cada dato: **medido** (salió de una corrida), **decidido** (se fijó en el código) o **pendiente** (espera al usuario).

### Arena
- Valores finales (decididos): `MAX_SPEED` 6, `MAX_ACCEL` 25, `KNOCK_TIME` 0,35 s, `KNOCK_AUTHORITY` 0,15, `KNOCK_JUMP` 3 m/s, `linear_damp` de 0,5 a 0,1.
- Medido: frena en 0,27 s (se desliza 0,8 m), llega al 90 % de la velocidad en 0,28 s y dobla 90° en 0,25 s.
- Un dash desde quieto con el stick suelto no hace nada (no hay dirección). Ya era así antes del ajuste.

### Fútbol, jugabilidad (decididos, salvo lo marcado)
- `TAKE_RADIUS` 1,2 m, también para la IA.
- Imán: 10 m/s², radio 2,5 m, pelota a menos de 8 m/s, ±70°; ignora el pase del propio pateador durante 1 s. Medido: todo pase baja de 8 m/s casi enseguida, así que el imán actúa en casi todos los pases cerca de un humano.
- Protección de 0,8 s contra quites (humano o IA), no contra barridas. **Pendiente:** si debe cubrir también las barridas.
- Quite de la IA contra humanos a 0,9 m. **Pendiente:** el ángulo ±45° hoy NO tiene efecto, porque el que quita se gira hacia el poseedor antes de la comprobación. El ±60° anterior tampoco tenía efecto. Falta decidir qué significa el ángulo.
- Velocidad de la IA de campo 0,88; arquero 1,0.
- "Pedí":
  - el pedido vive 1,5 s;
  - pase si la distancia es ≤ 25 m; si no, conduce hacia el humano;
  - le gana al tiro;
  - el arquero solo pasa con línea libre y sin rival a menos de 6 m;
  - gana el último pedido;
  - gracia de 0,4 s del label.
- Gracia de primer toque en los quites IA contra IA.
- Bonus por humano libre 12; libre = sin rival a menos de 2 m.

### Medido: IA contra IA, semillas 1 a 9
- Goles por partido: 4,3 antes, 5,6 después; una semilla llega a 8.
- Porcentaje de goles del equipo que saca del medio: 67 % antes, 44 % después.

### Medido: simulación con 3 bots humanos (150 ms de latencia)
- Posesiones por minuto: de unas 3–9 a unas 7–12.
- Pelota perdida antes de 1 s: de cerca del 84 % a cerca del 35–45 %.
- Pases recibidos por minuto por un humano solo en su equipo: de 0–0,8 a 3,4–5,8.
- El segundo humano de un equipo de 2 humanos sigue recibiendo solo 0,5–1,0 por minuto. **Abierto.**

### Gráficos
- Cámara a 12,5 m de alto (la spec decía ≈ 14), 15 m atrás, FOV 45, zoom máximo 1,25, encuadre por frustum.
- Medido: jugadores de 93–111 px de alto al saque y de 69–90 px con la cámara alejada al máximo.
- `FootballerModel` expone `head_height()` y `show_name()`; el HUD dibuja los nombres.
- **FPS no medidos en hardware real.** Con render por CPU aquí: unos 6 FPS, ~420 draw calls y ~100 mil primitivas.

### Pendientes
- Qué significa el ángulo de quite de la IA.
- Alcance de la protección (¿incluye barridas?).
- Supuestos de comportamiento sin confirmar con el usuario (**pendiente**):
  1. La protección de 0,8 s cubre también los quites de humanos rivales (no las barridas).
  2. "Pedí" le gana al tiro: la IA pasa aunque tenga tiro libre.
  3. El arquero IA atiende el pedido solo sin rival a menos de 6 m y con la línea libre.
  4. Si el humano está a más de 25 m, la IA conduce hacia él aunque sea hacia atrás.
  5. Si dos humanos piden a la vez, gana el último pedido.
- Modelo 3D CC0 (Task D): bloqueado hasta que el usuario baje un pack a `assets/third_party/`.
- El público no reacciona a los goles.
