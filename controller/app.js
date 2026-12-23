// Control del celular: se conecta por WebSocket a la PC (mismo host, puerto 8081),
// muestra la vista que corresponde y manda joystick + botones A y B. Sin dependencias.
'use strict';
const WS_PORT = 8081;
const STICK_RADIUS = 60; // px de recorrido máximo del joystick
const SEND_EVERY_MS = 33; // ~30 mensajes por segundo como máximo
const STALE_MS = 8000; // la PC contesta el ping de cada 5 s; más de 8 s sin nada = socket zombi
const VIEWS = ['join', 'waiting', 'pad', 'result', 'full', 'wait-next'];
const $ = (id) => document.getElementById(id);

let ws = null;
let retryMs = 500;
let lastLobby = null;
let resultUntil = 0;
let resultTimer = null;
let reconnectTimer = null;
let failures = 0;
let fullTimer = null;
const input = { x: 0, y: 0, a: false, b: false };
let lastSent = 0;
let sendTimer = null;
let lastMsgAt = Date.now(); // último mensaje recibido de la PC

// Texto del resultado. En juegos por equipos (team) place 1 = ganó el equipo.
// Sin team: puesto individual; un place mayor que of no se muestra como "Puesto 2 de 1".
function resultText(msg) {
  if (msg.team) return msg.place === 1 ? '¡Ganó tu equipo!' : 'Perdió tu equipo';
  if (msg.place === 1) return '¡Ganaste!';
  if (msg.place > msg.of) return 'Perdiste';
  return `Puesto ${msg.place} de ${msg.of}`;
}

// Dibujos de los botones (trazos de 24x24). Lo que no esté acá muestra sólo el texto.
const ICONS = {
  up: 'M12 20V5M5 11l7-7 7 7', down: 'M12 4v15M5 13l7 7 7-7', check: 'M4 13l5 5L20 6', swap: 'M4 8h13l-4-4M20 16H7l4 4',
  magic: 'M12 2l2.6 7.4L22 12l-7.4 2.6L12 22l-2.6-7.4L2 12l7.4-2.6z', fire: 'M12 22c-5 0-7-3-7-7 0-5 5-6 5-13 4 2 9 7 9 13 0 4-2 7-7 7zM12 22c-2 0-3-2-3-3 0-2 2-3 3-5 1 2 3 3 3 5 0 1-1 3-3 3z',
  spin: 'M20 12a8 8 0 1 1-2.6-5.9M20 3v4h-4', hand: 'M7 12V6a1.6 1.6 0 0 1 3 0v4-6a1.6 1.6 0 0 1 3 0v6-5a1.6 1.6 0 0 1 3 0v6-3a1.6 1.6 0 0 1 3 0v7c0 4-3 6-6 6-4 0-5-2-9-8 1-2 2-1 3 0z',
  push: 'M3 12h12M10 6l6 6-6 6M20 4v16', skip: 'M5 5l8 7-8 7zM18 5v14', wind: 'M3 9h11a3 3 0 1 0-3-3M3 14h15a3 3 0 1 1-3 3M3 19h6',
  bubble: 'M9 20a6 6 0 1 1 0-12 6 6 0 0 1 0 12zM17 10a3.5 3.5 0 1 1 0-7 3.5 3.5 0 0 1 0 7z', bell: 'M6 17V11a6 6 0 0 1 12 0v6l2 2H4zM10 21h4',
  cut: 'M20 4L8 16M20 20L8 8M6 21a3 3 0 1 1 0-6 3 3 0 0 1 0 6zM6 9a3 3 0 1 1 0-6 3 3 0 0 1 0 6z', brush: 'M20 3L10 13M10 13c-4 0-4 5-7 7 5 1 10 0 10-4z',
  ball: 'M12 21a9 9 0 1 1 0-18 9 9 0 0 1 0 18zM12 8l4 3-1.5 4.5h-5L8 11z', brake: 'M8 3h8l5 5v8l-5 5H8l-5-5V8zM8 12h8', drift: 'M4 20c9 0 4-9 12-9h4M16 7l4 4-4 4', foot: 'M3 18h18M5 18l3-9 5 5 7 1v3',
};
const ICON_OF = { Saltar: 'up', Subir: 'up', Rebotar: 'up', Bucear: 'down', Elegir: 'check', Votar: 'check', Cambiar: 'swap', Saltear: 'skip', Seguir: 'skip',
  Magia: 'magic', Poder: 'magic', Chispa: 'magic', Despertar: 'magic', Devolver: 'magic', Fuego: 'fire', Prender: 'fire', 'Tirar fuego': 'fire', Pirueta: 'spin', Girar: 'spin', Agarrar: 'hand', Soltar: 'hand',
  Desenterrar: 'hand', Escarbar: 'hand', Empujar: 'push', Mover: 'push', Soplar: 'wind', Aullar: 'wind', Esquivar: 'wind', Burbujas: 'bubble', Tocar: 'bell', Cortar: 'cut', Pintar: 'brush',
  Sacudirse: 'spin', Romper: 'push', 'Romper el hielo': 'push', Pase: 'ball', Tiro: 'ball', Quitar: 'foot', Barrida: 'foot', Freno: 'brake', Derrape: 'drift' };

function setLabel(key, text) {
  const el = $('btn-' + key);
  const base = text.replace(/[¡!]/g, '').replace(/ de a 2$/, '');
  const span = document.createElement('span');
  span.textContent = text;
  el.replaceChildren(span);
  const icon = ICONS[ICON_OF[base]];
  if (icon) el.insertAdjacentHTML('afterbegin', `<svg viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="${icon}"/></svg>`);
  el.classList.toggle('letter', text.length === 1 && !/[—–]/.test(text));
  el.classList.toggle('long', text.length > 9);
  el.classList.toggle('idle', /^[—–]$/.test(text)); // ahora no hace nada
}

function setPaused(on) {
  if (on) { releaseAll(); vibrate(20); }
  sure(null);
  $('pause').hidden = !on;
}

const vibrate = (ms) => { if (navigator.vibrate) navigator.vibrate(ms); };

function show(view) {
  for (const v of VIEWS) $('view-' + v).hidden = v !== view;
  document.body.classList.toggle('pad-mode', view === 'pad');
}

function setStatus(text) {
  $('status').textContent = text;
  $('status').hidden = !text;
}

function connect() {
  reconnectTimer = null;
  ws = new WebSocket(`ws://${location.hostname}:${WS_PORT}`);
  ws.onopen = () => {
    lastMsgAt = Date.now();
    retryMs = 500;
    failures = 0;
    setStatus('');
    const name = localStorage.getItem('ph_name');
    if (name) join(name); else show('join');
  };
  ws.onmessage = (e) => { lastMsgAt = Date.now(); handle(JSON.parse(e.data)); };
  ws.onclose = () => {
    failures++;
    setStatus(failures >= 3
      ? 'No conecta. ¿Mismo WiFi? En la PC: permití Godot en el firewall (redes privadas).'
      : 'Reconectando…');
    scheduleReconnect();
  };
}

function scheduleReconnect() {
  if (reconnectTimer) return;
  reconnectTimer = setTimeout(connect, retryMs);
  retryMs = Math.min(retryMs * 2, 5000);
}

// Al ocultarse (bloqueo, otra app) suelta el joystick y el botón: la bolita no sigue sola.
function releaseAll() {
  resetInput();
  stick.id = null;
  btnPointer.a = null;
  btnPointer.b = null;
  flush();
}

// Al volver a la app (iOS/Android suspenden el socket) reconecta sin esperar el backoff
// si el socket no está abierto o hace rato que no llega nada (quedó zombi).
document.addEventListener('visibilitychange', () => {
  if (document.visibilityState !== 'visible') { releaseAll(); return; }
  if (ws && ws.readyState === WebSocket.OPEN && Date.now() - lastMsgAt <= STALE_MS) return;
  if (ws) {
    // Sin handlers: el cierre del socket viejo no agenda otra reconexión.
    ws.onopen = ws.onmessage = ws.onclose = null;
    ws.close();
    ws = null;
  }
  if (reconnectTimer) { clearTimeout(reconnectTimer); reconnectTimer = null; }
  retryMs = 500;
  connect();
});
window.addEventListener('pagehide', releaseAll);

function send(msg) {
  if (ws && ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify(msg));
}

function join(name) {
  send({ t: 'join', name, token: localStorage.getItem('ph_token') || '' });
}

function handle(msg) {
  switch (msg.t) {
    case 'welcome':
      localStorage.setItem('ph_token', msg.token);
      document.documentElement.style.setProperty('--me', msg.color);
      $('me-name').textContent = msg.name;
      $('pad-name').textContent = msg.name;
      break;
    case 'full':
      show('full');
      if (!fullTimer) fullTimer = setInterval(() => {
        if ($('view-full').hidden) { clearInterval(fullTimer); fullTimer = null; return; }
        const n = localStorage.getItem('ph_name');
        if (n) join(n);
      }, 5000);
      break;
    case 'wait_next': show('wait-next'); break;
    case 'lobby':
      lastLobby = msg;
      if (Date.now() >= resultUntil) renderLobby();
      break;
    case 'layout':
      clearTimeout(resultTimer);
      resultUntil = 0;
      resetInput();
      stick.id = null;
      btnPointer.a = null;
      btnPointer.b = null;
      flush(); // el servidor recibe x=0,y=0,a=false,b=false (sin input viejo tras reconectar)
      const two = msg.name === 'joystick_2buttons';
      document.body.classList.toggle('two-buttons', two);
      $('btn-b').hidden = !two;
      setLabel('a', 'A');
      setLabel('b', 'B');
      document.documentElement.dataset.game = msg.game || '';
      $('pad-role').textContent = '';
      setPaused(false);
      $('team-bar').hidden = true;
      $('pad-msg').textContent = '';
      show('pad');
      break;
    case 'labels':
      if (typeof msg.a === 'string') setLabel('a', msg.a);
      if (typeof msg.b === 'string') setLabel('b', msg.b);
      break;
    case 'team':
      if (typeof msg.color !== 'string') break;
      $('team-bar').style.background = msg.color;
      $('team-bar').style.color = msg.color;
      $('team-bar').hidden = false;
      $('pad-role').textContent = typeof msg.name === 'string' ? msg.name : '';
      break;
    case 'pause': setPaused(msg.on === true); break;
    case 'state':
      $('pad-msg').textContent = msg.text || '';
      if (msg.vibrate) vibrate(200);
      break;
    case 'result':
      resultUntil = Date.now() + 4000;
      $('result-text').textContent = resultText(msg);
      $('medal').textContent = msg.team ? (msg.place === 1 ? '🏆' : '💪') : (['🥇', '🥈', '🥉'][msg.place - 1] || '🎮');
      $('medal').style.setProperty('--m', (msg.team && msg.place > 1) ? '#8088a8' : (['#ffc83d', '#c6d2e6', '#e0935a'][msg.place - 1] || '#8088a8'));
      show('result');
      clearTimeout(resultTimer);
      resultTimer = setTimeout(() => {
        if (lastLobby && !$('view-result').hidden) renderLobby();
      }, 4000);
      break;
  }
}

function renderLobby() {
  const msg = lastLobby;
  show('waiting');
  document.documentElement.dataset.game = '';
  $('host-controls').hidden = !msg.host;
  $('waiting-text').hidden = msg.host;
  const list = $('game-list');
  list.replaceChildren();
  for (const g of msg.games) {
    const b = document.createElement('button');
    const name = document.createElement('span');
    name.textContent = g.name;
    b.appendChild(name);
    b.style.backgroundImage = `url("art/${encodeURIComponent(g.id)}.webp")`;
    b.addEventListener('click', () => send({ t: 'start', game: g.id }));
    list.appendChild(b);
  }
  const players = $('player-list');
  players.replaceChildren();
  for (const p of msg.players) {
    const li = document.createElement('li');
    li.textContent = p.name;
    li.style.setProperty('--c', p.color);
    if (!p.connected) li.className = 'off';
    players.appendChild(li);
  }
}

// --- Envío de input con límite de frecuencia ---
function queueSend() {
  const wait = SEND_EVERY_MS - (Date.now() - lastSent);
  if (wait <= 0) flush();
  else if (!sendTimer) sendTimer = setTimeout(flush, wait);
}
function flush() {
  clearTimeout(sendTimer);
  sendTimer = null;
  lastSent = Date.now();
  send({ t: 'input', x: +input.x.toFixed(2), y: +input.y.toFixed(2), a: input.a, b: input.b });
}
function resetInput() {
  input.x = 0; input.y = 0; input.a = false; input.b = false;
  $('stick-base').hidden = true;
  $('pad-left').classList.remove('on');
  $('btn-a').classList.remove('down');
  $('btn-b').classList.remove('down');
}

// --- Joystick: aparece donde apoyás el dedo en la mitad izquierda ---
const stick = { id: null, ox: 0, oy: 0 };
const padLeft = $('pad-left');
padLeft.addEventListener('pointerdown', (e) => {
  if (stick.id !== null) return; // un segundo dedo no roba el joystick
  stick.id = e.pointerId; stick.ox = e.clientX; stick.oy = e.clientY;
  padLeft.setPointerCapture(e.pointerId);
  const r = padLeft.getBoundingClientRect();
  const base = $('stick-base');
  base.style.left = (e.clientX - r.left) + 'px';
  base.style.top = (e.clientY - r.top) + 'px';
  base.hidden = false;
  padLeft.classList.add('on');
  moveStick(e);
});
padLeft.addEventListener('pointermove', (e) => { if (e.pointerId === stick.id) moveStick(e); });
const endStick = (e) => {
  if (e.pointerId !== stick.id) return;
  stick.id = null; input.x = 0; input.y = 0;
  $('stick-base').hidden = true;
  padLeft.classList.remove('on');
  queueSend();
};
padLeft.addEventListener('pointerup', endStick);
padLeft.addEventListener('pointercancel', endStick);

function moveStick(e) {
  let dx = e.clientX - stick.ox, dy = e.clientY - stick.oy;
  const len = Math.hypot(dx, dy);
  if (len > STICK_RADIUS) { dx *= STICK_RADIUS / len; dy *= STICK_RADIUS / len; }
  $('stick-knob').style.transform = `translate(${dx}px, ${dy}px)`;
  input.x = dx / STICK_RADIUS; input.y = dy / STICK_RADIUS;
  queueSend();
}

// --- Botones A y B: cada uno sigue su propio dedo ---
const btnPointer = { a: null, b: null };
function bindButton(el, key) {
  const press = (down) => (e) => {
    e.preventDefault();
    if (down) { if (btnPointer[key] !== null) return; btnPointer[key] = e.pointerId; }
    else { if (e.pointerId !== btnPointer[key]) return; btnPointer[key] = null; }
    input[key] = down;
    el.classList.toggle('down', down);
    if (down) vibrate(8);
    flush(); // inmediato: un toque rápido no se pierde por el límite de frecuencia
  };
  el.addEventListener('pointerdown', press(true));
  el.addEventListener('pointerup', press(false));
  el.addEventListener('pointercancel', press(false));
  el.addEventListener('pointerleave', press(false));
}
bindButton($('btn-a'), 'a');
bindButton($('btn-b'), 'b');

// --- Pausa: lo que corta la partida pide un segundo toque ---
function sure(btn) {
  for (const b of document.querySelectorAll('#pause .ghost-btn')) {
    b.classList.toggle('sure', b === btn);
    if (!b.dataset.text) b.dataset.text = b.textContent;
    b.textContent = b === btn ? '¿Seguro? Tocá otra vez' : b.dataset.text;
  }
}
$('btn-pause').addEventListener('click', () => send({ t: 'pause' }));
for (const b of document.querySelectorAll('#pause button')) {
  b.addEventListener('click', () => {
    if (b.dataset.do !== 'resume' && !b.classList.contains('sure')) { sure(b); return; }
    send({ t: 'menu', do: b.dataset.do });
  });
}

// --- Unirse ---
$('join-form').addEventListener('submit', (e) => {
  e.preventDefault();
  const name = $('name').value.trim();
  if (!name) return;
  localStorage.setItem('ph_name', name);
  join(name);
  show('waiting');
});

// Evitar zoom y gestos del navegador (iOS ignora user-scalable)
document.addEventListener('gesturestart', (e) => e.preventDefault());
document.addEventListener('dblclick', (e) => e.preventDefault());

setInterval(() => send({ t: 'ping' }), 5000);
setStatus('Conectando…');
connect();
