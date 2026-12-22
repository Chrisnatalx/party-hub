# Carreras navideñas: demo gráfica

## Decidido con la persona usuaria
- Pantalla dividida de hasta 4; más personas se turnan; la PC completa la carrera.
- Placa tipo NVIDIA RTX. Estilo "noche mágica": pueblo nevado, luces, aurora, hielo que refleja.
- Primero la demo gráfica; después poderes, elección de personaje y mejor IA.
- Juego original: personajes, karts y pista propios.

## Supuestos (sin confirmar)
- 3 vueltas (unos 80 s), 6 karts, los bots van un poco más lento que una persona y se le acomodan.
- Acelera solo; A derrapa, B frena.
- El personaje sale del orden en la grilla hasta que exista la elección.
- 25 s de espera después de que llega la primera persona.
- Baja de calidad automática por debajo de 48 FPS.

## Piezas (`games/carreras/`)
| Archivo | Qué hace |
|---|---|
| `race_track.gd` | Curva cerrada de la pista: posición, dirección, dónde está un kart |
| `kart_sim.gd` | Física arcade, derrape, turbo, choques y manejo de los bots; no usa la escena, se prueba solo |
| `mesh_kit.gd`, `race_props.gd`, `race_look.gd` | Modelos y materiales hechos por código |
| `race_world.gd` | Arma el mundo: terreno, pueblo, bosque, lago, túnel de luces, cielo y nevada |
| `kart_model.gd` | Kart y los cuatro personajes, partículas |
| `race_view.gd`, `race_hud.gd`, `race_board.gd` | Una pantalla de la división, sus datos y el mapa de 3 jugadores |
| `race_quality.gd` | Alta, Media y Baja |
| `carreras.gd` | El juego: etapas, puestos, turnos |

## Sin comprobar
Los FPS en una placa real. Acá se dibuja por software, que sirve para ver la imagen pero no para medir velocidad.
