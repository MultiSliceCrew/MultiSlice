'use strict';

const assert = require('assert');
const { createOnlineServer } = require('../src/server');
const baseConfig = require('../src/config');

function connect(port) {
  return new Promise((resolve, reject) => {
    const socket = new WebSocket(`ws://127.0.0.1:${port}/`);
    const queue = [];
    const waiters = [];
    socket.addEventListener('message', (event) => {
      const message = JSON.parse(event.data);
      const index = waiters.findIndex((waiter) => waiter.type === message.t && waiter.test(message));
      if (index >= 0) waiters.splice(index, 1)[0].resolve(message);
      else queue.push(message);
    });
    socket.addEventListener('error', reject);
    socket.addEventListener('open', () => resolve({
      socket,
      send: (message) => socket.send(JSON.stringify(message)),
      expect: (type, test = () => true) => new Promise((done, fail) => {
        const found = queue.findIndex((message) => message.t === type && test(message));
        if (found >= 0) return done(queue.splice(found, 1)[0]);
        const timer = setTimeout(() => fail(new Error(`Timed out waiting for ${type}`)), 3000);
        waiters.push({ type, test, resolve: (message) => { clearTimeout(timer); done(message); } });
      }),
      drain: (type) => { for (let i = queue.length - 1; i >= 0; i--) if (queue[i].t === type) queue.splice(i, 1); },
      close: () => socket.close()
    }));
  });
}

async function hello(port, name, extra = {}) {
  const client = await connect(port);
  client.send({ t: 'hello', name, game: 'multislice', protocol: baseConfig.protocolVersion, ...extra });
  client.welcome = await client.expect('welcome');
  return client;
}

async function main() {
  const server = createOnlineServer({ ...baseConfig, port: 0, host: '127.0.0.1', discoveryPort: 0, accountsFile: '', graceMs: 400, loadTimeoutMs: 600, goDelayMs: 10 }, () => {});
  const { port } = await server.listen(0, '127.0.0.1');

  const old = await connect(port);
  old.send({ t: 'hello', name: 'Old', protocol: 2 });
  assert.strictEqual((await old.expect('error')).code, 'protocol');

  let a = await hello(port, 'Breno');
  const b = await hello(port, 'Breno');
  const c = await hello(port, 'Guest');
  assert.strictEqual(a.welcome.name, 'Breno');
  assert.strictEqual(b.welcome.name, 'Breno2');
  assert.ok(a.welcome.session.length > 10);

  a.send({ t: 'create', name: 'Versus', maxPlayers: 2, password: 'pw', autoStart: false });
  const joined = await a.expect('joined');
  const code = joined.room.id;
  let state = await a.expect('ms_room');
  assert.strictEqual(state.room.code, code);
  assert.strictEqual(state.room.maxPlayers, 2);
  assert.strictEqual(state.room.locked, true);

  b.send({ t: 'join', id: code, password: 'no' });
  assert.strictEqual((await b.expect('error')).code, 'bad_password');
  b.send({ t: 'join', id: code, password: 'pw' });
  await b.expect('joined');

  c.send({ t: 'list' });
  const listed = (await c.expect('rooms')).rooms.find((room) => room.id === code);
  assert.strictEqual(listed.players, 2);
  assert.strictEqual(listed.meta.state, 'lobby');
  assert.strictEqual(listed.host, 'Breno');

  c.send({ t: 'join', id: code, password: 'pw', spectate: true });
  await c.expect('joined');
  state = await c.expect('ms_room');
  assert.strictEqual(state.room.spectators.length, 1);

  a.send({ t: 'chat', text: '/who' });
  assert.ok((await a.expect('chat', (m) => m.system && m.text.includes('(host)'))).text.includes('Guest (watching)'));

  b.send({ t: 'ms_select_song', song: 'bopeebo' });
  assert.strictEqual((await b.expect('error')).code, 'not_host');
  a.send({ t: 'ms_select_song', song: 'bopeebo', title: 'Bopeebo', difficulty: 'hard', variation: 'default' });
  await a.expect('ms_room', (m) => m.room.song && m.room.song.song === 'bopeebo');

  a.send({ t: 'ms_start' });
  assert.strictEqual((await a.expect('error')).code, 'not_ready');
  b.send({ t: 'ms_ready', ready: true });
  await a.expect('ms_room', (m) => m.room.players.find((p) => p.id === b.welcome.id).ready);
  a.send({ t: 'ms_start' });
  const start = await b.expect('ms_start');
  assert.strictEqual(start.song, 'bopeebo');

  c.drain('ms_room');
  a.send({ t: 'ms_loaded', matchId: start.matchId });
  b.send({ t: 'ms_loaded', matchId: start.matchId });
  const go = await b.expect('ms_go');
  assert.strictEqual(go.matchId, start.matchId);

  b.send({ t: 'ms_score', score: 500, accuracy: 90, misses: 2, combo: 10 });
  assert.strictEqual((await c.expect('ms_score')).score, 500);

  b.close();
  await a.expect('peer_away');
  const back = await hello(port, 'x', { session: b.welcome.session });
  assert.strictEqual(back.welcome.resumed, true);
  await back.expect('joined', (m) => m.resumed);

  a.send({ t: 'ms_finish', score: 1000, accuracy: 95.5, misses: 1, combo: 50 });
  back.send({ t: 'ms_finish', score: 700, accuracy: 80, misses: 5, combo: 20 });
  const results = await c.expect('ms_results');
  assert.strictEqual(results.ranking[0].name, 'Breno');
  assert.strictEqual(results.ranking.length, 2);

  a.send({ t: 'kick', id: back.welcome.id });
  await back.expect('kicked');
  back.send({ t: 'join', id: code, password: 'pw' });
  assert.strictEqual((await back.expect('error')).code, 'refused');

  a.send({ t: 'bye' });
  await c.expect('ms_room', (m) => m.room.players.length === 0 && m.room.spectators.length === 1);

  for (const client of [back, c]) client.close();
  await server.close();
  console.log('Smoke test passed');
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
