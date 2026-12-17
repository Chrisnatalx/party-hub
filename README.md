# Party Hub

Juegos para la tele con los celulares como joystick. La PC corre el juego (Godot) y los celulares se conectan por WiFi escaneando un QR. No hay que instalar nada en los celulares.

## Qué necesitás
- **Godot 4.8** (versión estándar, no la .NET): https://godotengine.org/download. Es gratis (licencia MIT).
- Una PC con placa de video capaz de 3D (el Arena es 3D). Cualquier PC con Windows o Mac de los últimos ~10 años alcanza.
- PC y celulares en **el mismo WiFi**. Algunas redes de invitados bloquean la conexión entre dispositivos; si no conecta, probá con la red principal.

## Cómo jugar
1. Abrí Godot, tocá **Import** y elegí el archivo `project.godot` de esta carpeta.
2. Apretá **F5** (o el botón ▶). La primera vez:
   - **Windows**: va a aparecer un aviso del Firewall. Marcá **Redes privadas** y aceptá.
   - **Mac**: aceptá "permitir conexiones entrantes".
3. Pasá la ventana a la tele (por HDMI o con la proyección inalámbrica) y apretá **F11** (o **Alt+Enter**) para pantalla completa.
4. Cada invitado escanea el QR con la cámara del celular y escribe su nombre.
5. El primero en entrar (★) elige el juego desde su celular. También se puede arrancar con **Enter** en la PC.

| Tecla en la PC | Acción |
|---|---|
| Enter | Empezar Arena |
| Esc | Cortar la partida y volver al lobby |
| Tab | Probar otra dirección IP (si el QR no conecta) |
| F11 o Alt+Enter | Pantalla completa (entrar y salir) |

## Juegos
- **Arena**: empujá a los demás fuera de la plataforma. Joystick para moverte y **A** para embestir. Gana el primero en llegar a 3 rondas.

## Checklist de la primera prueba en casa
- [ ] El QR abre la página en un **iPhone**.
- [ ] El QR abre la página en un **Android**.
- [ ] El joystick mueve la bolita correcta y el botón A embiste.
- [ ] Bloqueo el celular 10 s, lo desbloqueo y vuelvo a mi bolita.
- [ ] Con la tele por HDMI el juego se siente bien.
- [ ] Con proyección inalámbrica el juego se siente bien (anotar si el retraso molesta).
- [ ] El rendimiento en la PC es fluido con 8 bolitas.

## Para desarrollo
```bash
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd
```
Integración (con el juego corriendo en otra terminal con `godot --headless --path .`):
```bash
node tools/sim_phones.mjs
node tools/check_controller.cjs
```

## Licencias
- Código del proyecto: del autor.
- `addons/kenyoni/qr_code`: MIT, © Iceflower S (ver `addons/kenyoni/qr_code/LICENSE.md`).
