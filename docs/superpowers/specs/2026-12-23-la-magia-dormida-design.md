# La magia dormida: aventura por capítulos (juego 5)

## Lo que eligió quien pidió el juego
- Aventura con misiones: recorrer paisajes mágicos, bosques, nadar en lagunas y volar dragones.
- Una sola pantalla con cámara compartida para todo el grupo, y que también se pueda jugar de a uno.
- Historia: **devolverle la magia al mundo**. Cada paisaje perdió su cristal; se recupera con misiones, desafíos en equipo y un guardián.
- Unas 2 horas en total, en capítulos con guardado (6 paisajes de unos 20 minutos).
- Primero un capítulo completo para probar; con lo que digan se hacen los otros cinco.

## Lo que decidí yo (a confirmar jugando)
- Nombre: "La magia dormida"; capítulo 1, "El Valle Dormido".
- Los personajes son los ocho del Bosque encantado, sin armas: todos llevan la misma varita.
- El mundo arranca gris y el color avanza con cada cosa que se logra: el avance se ve en el paisaje.
- Nadie queda afuera: sin corazones, sin aire o demasiado lejos (20 m), se viaja 4 s en burbuja y se vuelve.
- En el vuelo los golpes no eliminan: corren al dragón y cuestan una estrella.
- El guardado es del grupo y vive en la PC; se escribe al terminar cada misión y se borra al terminar el capítulo.
- Si no queda ningún celular conectado, la aventura se pausa. Si se va uno, lo maneja la PC.

## Capítulo 1
| # | Misión | Qué se aprende |
|---|---|---|
| 1 | Despertar el prado: 14 luciérnagas | Caminar, saltar, planear, hongos que rebotan |
| 2 | Los faroles del bosque: llevar fuego a 6 faroles antes de que se apague | Llevar cosas, magia contra las sombras |
| 3 | La canción del árbol: repetir 4 canciones de 3 a 6 notas saltando sobre flores | Coordinarse |
| 4 | Perlas de luna: 12 perlas en el fondo | Nadar, bucear, cuidar el aire |
| 5 | La gran tortuga: subir todos y cruzar | Esperarse (15 s como máximo) |
| 6 | El nido de los dragones: 6 frutas | Combinar rebote, planeo y carga |
| 7 | ¡A volar!: 5,6 km de islas, cañón de cristal y tormenta (3 min 27 s) | Aros, pirueta y fuego |
| 8 | El guardián de piedra: 3 cristales | Esquivar, saltar ondas, atacar a tiempo |

## Piezas (`games/aventura/`)
- `valley_map.gd`: forma del terreno y posiciones. Lo usan las reglas y el dibujo.
- `adventure_sim.gd`: reglas puras, sin nodos; avisa lo que pasa en `events`. Incluye el piloto automático.
- `adventure_world.gd`: paisaje, luz, agua, cielo. `adventure_models.gd`: criaturas y objetos.
- `adventure_view.gd`: dibuja las reglas, efectos y cámara. `adventure_hud.gd`: carteles.
- `adventure_save.gd`, `adventure_menu.gd`: guardado y pantalla de continuar.
- `aventura.gd`: etapas y contrato con el lobby.
- `shaders/vida.gdshaderinc`: la ola de color, compartida por suelo, pasto, plantas y agua.

## Duración y rendimiento
- Con pilotos automáticos, que saben dónde está todo, el capítulo tarda 9 min 33 s de a uno y 7 min 10 s de a ocho. Los 20 minutos con gente son una estimación: hay que medirlos jugando.
- Hasta 1,7 millones de triángulos por cuadro en el bosque. Cuatro calidades (tecla G); arranca en Ultra, baja sola si no llega a 48 FPS y recuerda la última. Los FPS en una PC con placa de video no se midieron.

## Mejora gráfica (23/12)
- `adventure_look.gd`: hojas recortadas, pelo por capas, escamas, piedra tallada y ruido 3D. Todo por código, sin archivos de terceros.
- En todas las calidades: copas con hojas, relieve y musgo, agua que deforma el fondo, cristales con facetas, guardián nuevo.
- Sólo en Ultra: luz que rebota (SDFGI y SSIL), reflejos de objetos en el agua, nubes con volumen, pelo y fondo desenfocado.
- En el vuelo y con el guardián se apaga la luz que rebota: no hay suelo cerca y ahorra trabajo.
