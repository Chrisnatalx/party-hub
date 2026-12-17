// Abre la página del control como iPhone 13 (host) y Pixel 7, se une y arranca la partida.
// Requiere el juego corriendo (godot --headless --path .). Uso: node tools/check_controller.cjs
const { chromium, devices } = require('playwright');
const BASE = 'http://127.0.0.1:8080/';
const OUT = process.env.SHOTS_DIR || '.';

(async () => {
  const browser = await chromium.launch();
  const ctxA = await browser.newContext({ ...devices['iPhone 13'] });
  const ctxB = await browser.newContext({ ...devices['Pixel 7'] });
  const a = await ctxA.newPage();
  const b = await ctxB.newPage();
  for (const [page, name] of [[a, 'Ana'], [b, 'Beto']]) {
    await page.goto(BASE);
    await page.fill('#name', name);
    await page.click('#join-btn');
    await page.waitForSelector('#view-waiting:not([hidden])');
  }
  await a.waitForSelector('#host-controls:not([hidden])');
  console.log('  ok  iPhone es host y ve los juegos');
  if (await b.isVisible('#host-controls')) throw new Error('Pixel no debería ser host');
  console.log('  ok  Pixel no es host');
  await a.screenshot({ path: `${OUT}/ctrl-lobby-iphone.png` });
  await a.click('#game-list button');
  await a.waitForSelector('#view-pad:not([hidden])');
  await b.waitForSelector('#view-pad:not([hidden])');
  console.log('  ok  ambos pasan al joystick');
  await a.setViewportSize({ width: 844, height: 390 });
  await a.screenshot({ path: `${OUT}/ctrl-pad-iphone.png` });
  await browser.close();
  console.log('\nTODO OK');
})().catch((e) => { console.error(e); process.exit(1); });
