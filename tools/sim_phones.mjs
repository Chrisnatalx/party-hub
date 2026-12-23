// Simula 9 celulares contra el juego corriendo (godot --headless --path .).
// Uso: [GAME=arena|futbol|carreras|bosque|aventura|cine] node tools/sim_phones.mjs [host]   (Node 22+, sin dependencias)
// Necesita una instancia de Godot recién arrancada: la sala debe estar vacía (lobby, sin partida).
const host = process.argv[2] ?? '127.0.0.1';
const URL = `ws://${host}:8081`;
const GAME = process.env.GAME || 'arena';
const LAYOUT = { arena: 'joystick_button', futbol: 'joystick_2buttons', carreras: 'joystick_2buttons', bosque: 'joystick_2buttons', aventura: 'joystick_2buttons', cine: 'joystick_2buttons' }[GAME];
if (!LAYOUT) throw new Error('GAME debe ser arena, futbol, carreras, bosque, aventura o cine');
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

check(hostLobby.games.some((g) => g.id === GAME), `el lobby ofrece "${GAME}" (${hostLobby.games.map((g) => g.id).join(', ')})`);
phones[1].send({ t: 'start', game: GAME });
await sleep(400);
check(!phones[1].msgs.some((m) => m.t === 'layout'), 'un no-host no puede arrancar');

phones[0].send({ t: 'start', game: GAME });
const layouts = await Promise.all(phones.map((p) => p.waitFor('layout')));
check(layouts.every((l) => l.name === LAYOUT), `los 8 reciben layout ${LAYOUT}`);

// Fútbol: después del layout cada humano recibe su equipo y los textos de los botones.
async function checkTeamAndLabels(p) {
  const team = await p.waitFor('team');
  const labels = await p.waitFor('labels');
  if (!/^#[0-9a-f]{6}$/i.test(team.color) || !team.name) throw new Error(`${p.name}: team inválido ${JSON.stringify(team)}`);
  if (typeof labels.a !== 'string' || typeof labels.b !== 'string') throw new Error(`${p.name}: labels inválidos ${JSON.stringify(labels)}`);
  return team;
}
if (GAME === 'futbol') {
  const teams = await Promise.all(phones.map(checkTeamAndLabels));
  const names = teams.map((t) => t.name);
  check(names.filter((n) => n === 'Rojo').length === 4 && names.filter((n) => n === 'Azul').length === 4, `cada humano recibe team (4 Rojo y 4 Azul: ${names.join(', ')}) y labels`);
}
// Todos aprietan A: votar la pista o elegir personaje (cada quien arranca parado en uno distinto).
async function pickWithA(label) {
  const first = await Promise.all(phones.map((p) => p.waitFor('labels')));
  check(first.every((l) => l.a === label), `los 8 celulares muestran "${label}"`);
  for (const a of [true, false]) {
    for (const p of phones) p.send({ t: 'input', x: 0, y: 0, a, b: false });
    await sleep(120);
  }
}
if (GAME === 'bosque') {
  await pickWithA('Elegir');
  const labels = await Promise.all(phones.map((p) => p.waitFor('labels', 9000)));
  check(labels.every((l) => l.a === 'Esquivar' && l.b === 'Poder'), 'los 8 entran al bosque con Esquivar / Poder');
}
if (GAME === 'aventura') {
  // Primero el capítulo (o continuar), después el personaje: los dos con A.
  await sleep(1000);
  await pickWithA('Elegir');
  await sleep(600);
  await pickWithA('Elegir');
  let labels = await Promise.all(phones.map((p) => p.waitFor('labels', 9000)));
  check(labels.every((l) => l.a === 'Saltear'), 'los 8 ven la presentación, que se puede saltear');
  await sleep(1800);
  for (const a of [true, false]) { phones[0].send({ t: 'input', x: 0, y: 0, a, b: false }); await sleep(120); }
  labels = await Promise.all(phones.map((p) => p.waitFor('labels', 9000)));
  check(labels.every((l) => ['Saltar', 'Subir'].includes(l.a) && l.b === 'Magia'), 'los 8 entran al capítulo con sus botones');
}
if (GAME === 'cine') {
  // Prueba para cuatro: eligen personaje, entran, y los otros cuatro celulares dicen que miran.
  let labels = await Promise.all(phones.map((p) => p.waitFor('labels', 9000)));
  check(labels.filter((l) => l.a === 'Mirás').length === 4, 'juegan 4 y los otros 4 miran');
  const four = phones.slice(0, 4);
  await sleep(1000);
  for (const a of [true, false]) { for (const p of four) p.send({ t: 'input', x: 0, y: 0, a, b: false }); await sleep(150); }
  labels = await Promise.all(four.map((p) => p.waitFor('labels', 9000)));
  check(labels.every((l) => l.a === 'Saltar' && l.b === 'Magia'), 'los 4 entran al bosque con sus botones');
}
if (GAME === 'carreras') {
  // Votan la pista; después corren 4 y los otros 4 miran, y su celular lo dice.
  await pickWithA('Votar');
  const labels = await Promise.all(phones.map((p) => p.waitFor('labels', 9000)));
  check(labels.filter((l) => l.a === 'Derrape' && l.b === 'Freno').length === 4 && labels.filter((l) => l.a === 'Corrés').length === 4, '4 corren y 4 esperan la próxima');
}

for (let k = 0; k < 30; k++) {
  for (const p of phones) p.send({ t: 'input', x: Math.random() * 2 - 1, y: Math.random() * 2 - 1, a: k % 10 === 0, b: k % 10 === 5 });
  await sleep(33);
}
check(true, '30 rondas de input (con a y b) de 8 celulares sin errores');

const token3 = welcomes[2].token;
phones[2].ws.close();
await sleep(300);
const again = await phone('Jugador3', token3);
const w3 = await again.waitFor('welcome');
check(w3.id === welcomes[2].id, 'reconexión con token conserva el slot');
const relayout = await again.waitFor('layout');
check(relayout.name === LAYOUT, 'el reconectado vuelve al control del juego');
if (GAME === 'futbol') {
  await checkTeamAndLabels(again);
  check(true, 'el reconectado vuelve a recibir team y labels');
}

for (const p of [...phones, ninth, again]) p.ws.close();
console.log('\nTODO OK');
process.exit(0);
