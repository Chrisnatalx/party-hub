// Simula 9 celulares contra el juego corriendo (godot --headless --path .).
// Uso: node tools/sim_phones.mjs [host]   (Node 22+, sin dependencias)
// Necesita una instancia de Godot recién arrancada: la sala debe estar vacía (lobby, sin partida).
const host = process.argv[2] ?? '127.0.0.1';
const URL = `ws://${host}:8081`;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function phone(name, token = '') {
  return new Promise((resolve, reject) => {
    const ws = new WebSocket(URL);
    const p = { name, ws, msgs: [], send: (m) => ws.send(JSON.stringify(m)) };
    p.waitFor = async (t, ms = 3000) => {
      const start = Date.now();
      while (Date.now() - start < ms) {
        const i = p.msgs.findIndex((m) => m.t === t);
        if (i >= 0) return p.msgs.splice(i, 1)[0];
        await sleep(20);
      }
      throw new Error(`${name}: no llegó "${t}" en ${ms} ms. Recibido: ${JSON.stringify(p.msgs)}`);
    };
    ws.onmessage = (e) => p.msgs.push(JSON.parse(e.data));
    ws.onopen = () => { p.send({ t: 'join', name, token }); resolve(p); };
    ws.onerror = () => reject(new Error(`${name}: no pude conectar a ${URL}`));
  });
}

function check(cond, msg) {
  if (!cond) throw new Error('FALLÓ: ' + msg);
  console.log('  ok  ' + msg);
}

const phones = [];
for (let i = 1; i <= 8; i++) phones.push(await phone(`Jugador${i}`));
const welcomes = await Promise.all(phones.map((p) => p.waitFor('welcome')));
check(new Set(welcomes.map((w) => w.id)).size === 8, '8 jugadores con id distinto');

const ninth = await phone('Noveno');
await ninth.waitFor('full');
check(true, 'el 9.º recibe "full"');

await sleep(300);
const hostLobby = phones[0].msgs.filter((m) => m.t === 'lobby').at(-1);
const otherLobby = phones[1].msgs.filter((m) => m.t === 'lobby').at(-1);
check(hostLobby.host === true && otherLobby.host === false, 'el primero es host y el segundo no');

phones[1].send({ t: 'start', game: hostLobby.games[0].id });
await sleep(400);
check(!phones[1].msgs.some((m) => m.t === 'layout'), 'un no-host no puede arrancar');

phones[0].send({ t: 'start', game: hostLobby.games[0].id });
const layouts = await Promise.all(phones.map((p) => p.waitFor('layout')));
check(layouts.every((l) => l.name === 'joystick_button'), 'los 8 reciben layout joystick_button');

for (let k = 0; k < 30; k++) {
  for (const p of phones) p.send({ t: 'input', x: Math.random() * 2 - 1, y: Math.random() * 2 - 1, a: k % 10 === 0 });
  await sleep(33);
}
check(true, '30 rondas de input de 8 celulares sin errores');

const token3 = welcomes[2].token;
phones[2].ws.close();
await sleep(300);
const again = await phone('Jugador3', token3);
const w3 = await again.waitFor('welcome');
check(w3.id === welcomes[2].id, 'reconexión con token conserva el slot');
await again.waitFor('layout');
check(true, 'el reconectado vuelve al control del juego');

for (const p of [...phones, ninth, again]) p.ws.close();
console.log('\nTODO OK');
process.exit(0);
