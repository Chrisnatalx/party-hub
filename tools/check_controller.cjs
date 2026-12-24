// Abre la página del control como iPhone 13 (host) y Pixel 7, se une y arranca la partida.
// Requiere una instancia de Godot recién arrancada (godot --headless --path .): la sala debe estar vacía.
// Uso: node tools/check_controller.cjs   (GAME=arena por defecto, GAME=carreras prueba Derrape y Freno, GAME=futbol prueba los dos botones, labels y barra de equipo; capturas en SHOTS_DIR o en el directorio temporal del sistema, con futbol también futbol-pad-iphone.png y futbol-pad-pixel.png)
const { chromium, devices } = require('playwright');
const BASE = 'http://127.0.0.1:8080/';
const GAME = process.env.GAME || 'arena';
const GAME_NAME = { arena: 'Arena', futbol: 'Fútbol', carreras: 'Carreras', bosque: 'Bosque encantado', aventura: 'La magia dormida', cine: 'Bosque de cine' }[GAME];
if (!GAME_NAME) throw new Error('GAME debe ser arena, futbol, carreras, bosque, aventura o cine');
const OUT = process.env.SHOTS_DIR || require('os').tmpdir();

(async () => {
  const browser = await chromium.launch();
  const ctxA = await browser.newContext({ ...devices['iPhone 13'] });
  const ctxB = await browser.newContext({ ...devices['Pixel 7'] });
  const a = await ctxA.newPage();
  const b = await ctxB.newPage();
  const errors = [];
  for (const pg of [a, b]) {
    pg.on('pageerror', (e) => errors.push(e.message));
    pg.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
  }
  for (const [page, name] of [[a, 'Ana'], [b, 'Beto']]) {
    await page.goto(BASE);
    await page.fill('#name', name);
    await page.click('#join-btn');
  }
  // Espera estado que viene del servidor (no solo la vista local)
  await a.waitForSelector('#host-controls:not([hidden])');
  await a.waitForFunction(() => document.querySelectorAll('#player-list li').length === 2);
  await b.waitForFunction(() => document.querySelectorAll('#player-list li').length === 2);
  console.log('  ok  iPhone es host y ve los juegos');
  if (await b.isVisible('#host-controls')) throw new Error('Pixel no debería ser host');
  console.log('  ok  Pixel no es host');
  await a.screenshot({ path: `${OUT}/ctrl-lobby-iphone.png` });
  await a.click(`#game-list button:has-text("${GAME_NAME}")`);
  await a.waitForSelector('#view-pad:not([hidden])');
  await b.waitForSelector('#view-pad:not([hidden])');
  console.log('  ok  ambos pasan al joystick');
  await a.setViewportSize({ width: 844, height: 390 });
  // Joystick (mitad izquierda) y botón A con eventos de puntero
  await a.mouse.move(200, 200); await a.mouse.down(); await a.mouse.move(250, 170, { steps: 5 });
  if (await a.isHidden('#stick-base')) throw new Error('el joystick no apareció');
  await a.mouse.up();
  if (await a.isVisible('#stick-base')) throw new Error('el joystick no se ocultó');
  await a.click('#btn-a');
  console.log('  ok  joystick y botón A responden');
  await a.waitForTimeout(300);

  // Un solo wrapper de WebSocket.send: guarda el último input y todos los inputs.
  await a.evaluate(() => {
    const orig = WebSocket.prototype.send;
    window.__inputs = [];
    WebSocket.prototype.send = function (data) {
      const m = JSON.parse(data);
      if (m.t === 'input') { window.__lastInput = m; window.__inputs.push(m); }
      return orig.call(this, data);
    };
  });

  // El layout depende del juego: Arena un botón, Fútbol dos.
  if (GAME === 'futbol') {
    if (!(await a.isVisible('#btn-b'))) throw new Error('#btn-b debería verse en futbol');
    if (!(await a.evaluate(() => document.body.classList.contains('two-buttons')))) throw new Error('falta body.two-buttons');
    const box = await a.locator('#btn-b').boundingBox();
    await a.mouse.move(box.x + box.width / 2, box.y + box.height / 2); await a.mouse.down();
    await a.waitForTimeout(100);
    await a.mouse.up();
    await a.waitForTimeout(100);
    const bs = (await a.evaluate(() => window.__inputs)).map((m) => m.b);
    if (!bs.includes(true) || bs[bs.length - 1] !== false) throw new Error('B no mandó true y luego false: ' + bs);
    console.log('  ok  futbol: B visible y manda b:true / b:false');
    await b.setViewportSize({ width: 915, height: 412 });
    // Pasado el saque inicial (2 s), los botones dicen qué hacen (en saques: "–").
    // Se leen textos y barra en la misma espera, por página: un saque entre dos
    // lecturas no puede volver a poner "–".
    for (const [pg, name] of [[a, 'iPhone'], [b, 'Pixel']]) {
      const handle = await pg.waitForFunction(() => {
        const PAIRS = [['Pase', 'Tiro'], ['Quitar', 'Barrida']];
        const bar = document.querySelector('#team-bar');
        const info = {
          a: document.querySelector('#btn-a').textContent,
          b: document.querySelector('#btn-b').textContent,
          barHidden: bar.hidden,
          barColor: getComputedStyle(bar).backgroundColor,
        };
        const ok = PAIRS.some(([x, y]) => info.a === x && info.b === y) && !info.barHidden && /^rgb\(/.test(info.barColor);
        return ok ? info : null;
      }, null, { timeout: 8000 }).catch(async () => {
        const now = await pg.evaluate(() => ({ a: document.querySelector('#btn-a').textContent, b: document.querySelector('#btn-b').textContent, bar: document.querySelector('#team-bar').hidden }));
        throw new Error(`${name}: labels o barra de equipo inesperados: ${JSON.stringify(now)}`);
      });
      const info = await handle.jsonValue();
      const boxA = await pg.locator('#btn-a').boundingBox();
      const boxB = await pg.locator('#btn-b').boundingBox();
      const overlap = boxA.x < boxB.x + boxB.width && boxB.x < boxA.x + boxA.width && boxA.y < boxB.y + boxB.height && boxB.y < boxA.y + boxA.height;
      if (overlap || !(boxA.x < boxB.x && boxA.y > boxB.y)) throw new Error(`${name}: A tiene que ir abajo a la izquierda de B sin tocarse: A=${JSON.stringify(boxA)} B=${JSON.stringify(boxB)}`);
      console.log(`  ok  futbol ${name}: botones "${info.a}" / "${info.b}", barra ${info.barColor}, A abajo-izquierda de B`);
    }
    await a.screenshot({ path: `${OUT}/futbol-pad-iphone.png` });
    await b.screenshot({ path: `${OUT}/futbol-pad-pixel.png` });
  } else if (GAME === 'bosque') {
    // Primero se elige personaje con A; cuando eligieron las dos personas empieza el juego.
    await a.waitForFunction(() => document.querySelector('#btn-a').textContent === 'Elegir', null, { timeout: 5000 });
    for (const p of [a, b]) await p.dispatchEvent('#btn-a', 'pointerdown', { pointerId: 9, isPrimary: true, bubbles: true });
    await a.waitForTimeout(300);
    for (const p of [a, b]) await p.dispatchEvent('#btn-a', 'pointerup', { pointerId: 9, isPrimary: true, bubbles: true });
    await a.waitForFunction(() => document.querySelector('#btn-a').textContent === 'Esquivar' && document.querySelector('#btn-b').textContent === 'Poder' && !document.querySelector('#team-bar').hidden, null, { timeout: 8000 });
    await a.screenshot({ path: `${OUT}/bosque-pad-iphone.png` });
    console.log('  ok  bosque: Elegir -> Esquivar / Poder y barra con el color de la persona');
  } else if (GAME === 'aventura') {
    await a.waitForFunction(() => document.querySelector('#btn-a').textContent === 'Elegir', null, { timeout: 5000 });
    const press = async (pages) => {
      for (const p of pages) await p.dispatchEvent('#btn-a', 'pointerdown', { pointerId: 9, isPrimary: true, bubbles: true });
      await a.waitForTimeout(300);
      for (const p of pages) await p.dispatchEvent('#btn-a', 'pointerup', { pointerId: 9, isPrimary: true, bubbles: true });
    };
    await a.waitForTimeout(1000);
    await press([a]);  // el capítulo
    await a.waitForFunction(() => document.querySelector('#btn-b').textContent === 'Cambiar', null, { timeout: 5000 });
    await a.waitForTimeout(400);
    await press([a, b]);
    await a.waitForFunction(() => document.querySelector('#btn-a').textContent === 'Saltear', null, { timeout: 9000 });
    await a.waitForTimeout(1800);
    await press([a]);
    await a.waitForFunction(() => document.querySelector('#btn-a').textContent === 'Saltar' && document.querySelector('#btn-b').textContent === 'Magia' && !document.querySelector('#team-bar').hidden, null, { timeout: 9000 });
    await a.screenshot({ path: `${OUT}/aventura-pad-iphone.png` });
    console.log('  ok  aventura: Elegir -> Saltear -> Saltar / Magia y barra con el color de la persona');
  } else if (GAME === 'cine') {
    await a.waitForFunction(() => document.querySelector('#btn-b').textContent === 'Cambiar', null, { timeout: 5000 });
    await a.waitForTimeout(1000);
    for (const p of [a, b]) await p.dispatchEvent('#btn-a', 'pointerdown', { pointerId: 9, isPrimary: true, bubbles: true });
    await a.waitForTimeout(300);
    for (const p of [a, b]) await p.dispatchEvent('#btn-a', 'pointerup', { pointerId: 9, isPrimary: true, bubbles: true });
    await a.waitForFunction(() => document.querySelector('#btn-a').textContent === 'Saltar' && document.querySelector('#btn-b').textContent === 'Magia' && !document.querySelector('#team-bar').hidden, null, { timeout: 9000 });
    await a.screenshot({ path: `${OUT}/cine-pad-iphone.png` });
    console.log('  ok  cine: elegir -> Saltar / Magia y barra con el color de la persona');
  } else if (GAME === 'carreras') {
    // Primero se vota la pista con A.
    await a.waitForFunction(() => document.querySelector('#btn-a').textContent === 'Votar', null, { timeout: 5000 });
    for (const p of [a, b]) await p.dispatchEvent('#btn-a', 'pointerdown', { pointerId: 9, isPrimary: true, bubbles: true });
    await a.waitForTimeout(300);
    for (const p of [a, b]) await p.dispatchEvent('#btn-a', 'pointerup', { pointerId: 9, isPrimary: true, bubbles: true });
    await a.waitForFunction(() => document.querySelector('#btn-a').textContent === 'Derrape' && document.querySelector('#btn-b').textContent === 'Freno' && !document.querySelector('#team-bar').hidden, null, { timeout: 12000 });
    await a.screenshot({ path: `${OUT}/carreras-pad-iphone.png` });
    console.log('  ok  carreras: botones Derrape / Freno y barra con el color del kart');
  } else {
    if (await a.isVisible('#btn-b')) throw new Error('#btn-b debería estar oculto en arena');
    if (await a.evaluate(() => document.body.classList.contains('two-buttons'))) throw new Error('body.two-buttons no va en arena');
    console.log('  ok  arena: B oculto');
  }

  // Pausa desde el celular: congela, tapa el joystick en todos y vuelve.
  await b.setViewportSize({ width: 915, height: 412 });
  await a.click('#btn-pause');
  for (const p of [a, b]) await p.waitForSelector('#pause:not([hidden])');
  await a.waitForTimeout(400);
  await a.screenshot({ path: `${OUT}/${GAME}-pausa-iphone.png` });
  await b.click('#pause [data-do=leave]');
  await b.waitForSelector('#pause .sure');
  await b.click('#pause [data-do=resume]');
  for (const p of [a, b]) await p.waitForSelector('#pause', { state: 'hidden' });
  console.log('  ok  pausa: se abre y se cierra en los dos celulares, y salir pide confirmación');

  // Al ocultarse la página (bloqueo, cambio de app) manda input en cero.
  const sockets = [];
  const sent = [];
  // Los sockets que abra la página desde ahora (reconexiones)
  a.on('websocket', (w) => { sockets.push(w); w.on('framesent', (f) => sent.push(f.payload)); });
  const setVisibility = (state, eventName) => a.evaluate(([st, ev]) => {
    Object.defineProperty(document, 'visibilityState', { configurable: true, get: () => st });
    Object.defineProperty(document, 'hidden', { configurable: true, get: () => st === 'hidden' });
    (ev === 'pagehide' ? window : document).dispatchEvent(new Event(ev));
  }, [state, eventName]);
  const lastInput = () => a.evaluate(() => window.__lastInput);
  for (const ev of ['visibilitychange', 'pagehide']) {
    await a.mouse.move(200, 200); await a.mouse.down(); await a.mouse.move(250, 170, { steps: 5 });
    await a.waitForTimeout(100);
    const held = await lastInput();
    if (!held || (held.x === 0 && held.y === 0)) throw new Error('el joystick no mandó input antes de ocultar');
    await setVisibility('hidden', ev);
    const after = await lastInput();
    if (after.x !== 0 || after.y !== 0 || after.a !== false || after.b !== false) throw new Error(`${ev}: no mandó input en cero: ` + JSON.stringify(after));
    await a.mouse.up();
  }
  console.log('  ok  al ocultarse manda input en cero (visibilitychange y pagehide)');

  // Al volver: con el socket vivo y mensajes recientes no reconecta...
  await setVisibility('visible', 'visibilitychange');
  await a.waitForTimeout(500);
  if (sockets.length !== 0) throw new Error('reconectó sin necesidad');
  // ...pero si hace más de 8 s que no llega nada (socket zombi) reconecta en el acto.
  await setVisibility('hidden', 'visibilitychange');
  await a.evaluate(() => { lastMsgAt = Date.now() - 9000; });
  await setVisibility('visible', 'visibilitychange');
  await a.waitForSelector('#view-pad:not([hidden])');
  await a.waitForTimeout(1500);
  if (sockets.length !== 1) throw new Error(`esperaba 1 reconexión, hubo ${sockets.length}`);
  if (!sent.some((p) => JSON.parse(p).t === 'join')) throw new Error('la reconexión no mandó join');
  console.log('  ok  al volver con socket zombi reconecta una sola vez');
  if (GAME !== 'arena') {
    // El layout nuevo resetea textos y barra; el juego los vuelve a mandar.
    await a.waitForFunction(() => !document.querySelector('#team-bar').hidden && document.querySelector('#btn-a').textContent !== 'A', null, { timeout: 5000 });
    console.log('  ok  ' + GAME + ': tras reconectar vuelven la barra de equipo y los textos');
  }

  if (errors.length) throw new Error('errores en la página: ' + errors.join(' | '));
  console.log('  ok  sin errores en la página');
  await a.screenshot({ path: `${OUT}/ctrl-pad-iphone.png` });
  await browser.close();
  console.log('\nTODO OK');
})().catch((e) => { console.error(e); process.exit(1); });
