# Bosque de cine: prueba de imagen

**Para qué.** Saber si La magia dormida gana lo suficiente con un mundo realista y personajes de peluche como para pasar a eso los capítulos. Es una prueba: un solo bosque, de 1 a 4 jugadores, comparable en la misma tele con el capítulo 1.

**Qué es igual.** Las reglas: es la misión de los faroles de `AdventureSim`, sin cambios. Lo único que se toca de la aventura es `_chapters()` (qué capítulos hay) y `ValleyMap.furnish()` (sumar obstáculos y sacarlos al salir).

**Qué cambia.**
- `CineWorld`: suelo, rocas, troncos y plantas escaneados; árboles propios de 20 m con corteza y ramas escaneadas; contraluz, niebla con volumen y cielo fotografiado.
- `CineView`: cámara baja y de cerca (7 m con uno, hasta 26 m si se separan), pelo por capas y lana.
- El palito gira con la cámara: arriba en el celular es hacia el fondo de la pantalla.

**Rendimiento.** Pensado para una RTX 2060 a 1080 líneas; en una tele 4K se dibuja a 1080 y se agranda con FSR. Si baja de 48 FPS la calidad baja sola, como en los demás. **Los FPS reales no están medidos**: acá se dibuja sin placa de video.

**Qué se decide después.** Si convence, se pasan los capítulos 1 a 3 y los que faltan nacen así. Si no, se borra `games/cine/` y no queda rastro.
