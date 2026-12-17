// Abre la página del control como iPhone 13 (host) y Pixel 7, se une y arranca la partida.
// Requiere una instancia de Godot recién arrancada (godot --headless --path .): la sala debe estar vacía.
// Uso: node tools/check_controller.cjs   (capturas en SHOTS_DIR o en el directorio temporal del sistema)
const { chromium, devices } = require('playwright');
const BASE = 'http://127.0.0.1:8080/';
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
  await a.click('#game-list button');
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
  if (errors.length) throw new Error('errores en la página: ' + errors.join(' | '));
  console.log('  ok  sin errores en la página');
  await a.screenshot({ path: `${OUT}/ctrl-pad-iphone.png` });
  await browser.close();
  console.log('\nTODO OK');
})().catch((e) => { console.error(e); process.exit(1); });
