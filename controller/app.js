// Control del celular: se conecta por WebSocket a la PC (mismo host, puerto 8081),
// muestra la vista que corresponde y manda joystick + botón. Sin dependencias.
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
const input = { x: 0, y: 0, a: false };
let lastSent = 0;
let sendTimer = null;
let lastMsgAt = Date.now(); // último mensaje recibido de la PC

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
  btnPointer = null;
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
      btnPointer = null;
      flush(); // el servidor recibe x=0,y=0,a=false (sin input viejo tras reconectar)
      $('pad-msg').textContent = '';
      show('pad');
      break;
    case 'state':
      $('pad-msg').textContent = msg.text || '';
      if (msg.vibrate && navigator.vibrate) navigator.vibrate(200);
      break;
    case 'result':
      resultUntil = Date.now() + 4000;
      $('result-text').textContent = msg.place === 1 ? '¡Ganaste! 🏆' : `Puesto ${msg.place} de ${msg.of}`;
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
  $('host-controls').hidden = !msg.host;
  $('waiting-text').hidden = msg.host;
  const list = $('game-list');
  list.replaceChildren();
  for (const g of msg.games) {
    const b = document.createElement('button');
    b.textContent = g.name;
    b.addEventListener('click', () => send({ t: 'start', game: g.id }));
    list.appendChild(b);
  }
  const players = $('player-list');
  players.replaceChildren();
  for (const p of msg.players) {
    const li = document.createElement('li');
    li.textContent = p.name;
    li.style.background = p.color;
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
  sendTimer = null;
  lastSent = Date.now();
  send({ t: 'input', x: +input.x.toFixed(2), y: +input.y.toFixed(2), a: input.a });
}
function resetInput() {
  input.x = 0; input.y = 0; input.a = false;
  $('stick-base').hidden = true;
  $('btn-a').classList.remove('down');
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
  moveStick(e);
});
padLeft.addEventListener('pointermove', (e) => { if (e.pointerId === stick.id) moveStick(e); });
const endStick = (e) => {
  if (e.pointerId !== stick.id) return;
  stick.id = null; input.x = 0; input.y = 0;
  $('stick-base').hidden = true;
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

// --- Botón A ---
const btn = $('btn-a');
let btnPointer = null;
const press = (down) => (e) => {
  e.preventDefault();
  if (down) { if (btnPointer !== null) return; btnPointer = e.pointerId; }
  else { if (e.pointerId !== btnPointer) return; btnPointer = null; }
  input.a = down;
  btn.classList.toggle('down', down);
  queueSend();
};
btn.addEventListener('pointerdown', press(true));
btn.addEventListener('pointerup', press(false));
btn.addEventListener('pointercancel', press(false));
btn.addEventListener('pointerleave', press(false));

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
