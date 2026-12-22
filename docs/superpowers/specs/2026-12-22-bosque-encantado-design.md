# Bosque encantado: diseño

Supervivencia en equipo para 1 a 8 personas con una sola cámara.

## Lo que eligió la persona usuaria
- Zona segura que viaja: un círculo de luz cruza el bosque; afuera se pierde vida.
- Bosque encantado de noche: hongos que brillan, niebla, bichos tiernos y peligrosos.
- A quien cae lo reviven sus amigos; pierden si caen todos a la vez.
- Cada persona elige antes su personaje, que trae su arma; no se repiten.
- El arma dispara sola; A esquiva y B es el poder especial.
- Final: llegar y vencer al jefe, en unos 6 minutos.

## Lo que decidió quien lo programó (se puede cambiar)
- 3 paradas de 22 s con oleada; niveles de equipo automáticos con las luces que sueltan los bichos; corazones que curan.
- Con 1 o 2 personas cada una se levanta sola (2 y 1 veces): si no, una caída termina la partida.
- 30 s para elegir personaje; quien no elige recibe uno libre.
- Qué hace cada poder especial, y los puntos de la tabla individual.

## Piezas (`games/bosque/`)
| Archivo | Qué hace |
|---|---|
| `bosque_sim.gd` | Todas las reglas, sin dibujo. Avisa lo que pasa en `events`, que la vista consume y vacía |
| `bosque_models.gd` | Mallas de personajes, armas y bichos |
| `bosque_world.gd` | Suelo, árboles, hongos, pasto y la luz |
| `bosque_view.gd` | Dibuja el estado: un MultiMesh por tipo de bicho, chispas y marcas en buffers circulares, cámara |
| `bosque_hud.gd` | Camino, jefe, fichas, nombres, avisos y tabla final |
| `bosque_pick.gd` | Elección de personaje |
| `bosque.gd` | El `PartyGame`: elegir, cuenta, jugar, tabla, fin |

## Rendimiento
Tope de 420 bichos. Las reglas tardan menos de 1 ms por cuadro en promedio. La calidad arranca en Alta y baja sola con menos de 48 FPS. **Los FPS en una placa real no se midieron**: el entorno de desarrollo no tiene placa de video.
