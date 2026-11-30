'use strict';

const net = require('net');
const assert = require('assert');
const { OnlineServer } = require('../src/server');
const baseConfig = require('../src/config');

function connect(port) {
  const socket = net.connect(port, '127.0.0.1');
  socket.setEncoding('utf8');
  const queue = [];
  const waiters = [];
  let buffer = '';
  socket.on('data', (chunk) => {
    buffer += chunk;
    let index;
    while ((index = buffer.indexOf('\n')) >= 0) {
      const message = JSON.parse(buffer.slice(0, index));
      buffer = buffer.slice(index + 1);
      const waiter = waiters.findIndex((w) => w.type === message.type);
      if (waiter >= 0) waiters.splice(waiter, 1)[0].resolve(message);
      else queue.push(message);
    }
  });
  return {
    send: (message) => socket.write(JSON.stringify(message) + '\n'),
    expect: (type) => new Promise((resolve, reject) => {
      const found = queue.findIndex((m) => m.type === type);
      if (found >= 0) return resolve(queue.splice(found, 1)[0]);
      const timer = setTimeout(() => reject(new Error(`Timed out waiting for ${type}`)), 2000);
      waiters.push({ type, resolve: (m) => { clearTimeout(timer); resolve(m); } });
    }),
    drain: (type) => { for (let i = queue.length - 1; i >= 0; i--) if (queue[i].type === type) queue.splice(i, 1); },
    close: () => socket.destroy()
  };
}

async function main() {
  const server = new OnlineServer({ ...baseConfig, port: 0, host: '127.0.0.1', discoveryPort: 0, graceMs: 400, heartbeatMs: 100, loadTimeoutMs: 500, goDelayMs: 10 }, () => {});
  const address = await server.listen();
  const port = address.port;
  let a = connect(port);
  const b = connect(port);
  const c = connect(port);

  a.send({ type: 'hello', name: 'Breno', protocol: 2 });
  b.send({ type: 'hello', name: 'Breno', protocol: 2 });
  c.send({ type: 'hello', name: 'Guest', protocol: 2 });
  const welcomeA = await a.expect('welcome');
  const welcomeB = await b.expect('welcome');
  const welcomeC = await c.expect('welcome');
  assert.strictEqual(welcomeA.name, 'Breno');
  assert.strictEqual(welcomeB.name, 'Breno2');
  assert.ok(welcomeA.token.length > 10);

  const old = connect(port);
  old.send({ type: 'hello', name: 'Old', protocol: 1 });
  const mismatch = await old.expect('error');
  assert.strictEqual(mismatch.code, 'protocol');

  a.send({ type: 'create_room', name: 'Test', password: 'pw', maxPlayers: 3 });
  const created = await a.expect('room');
  const code = created.room.code;
  assert.strictEqual(created.room.locked, true);
  assert.strictEqual(created.room.maxPlayers, 3);

  b.send({ type: 'join_room', code, password: 'nope' });
  assert.strictEqual((await b.expect('error')).code, 'password');
  b.send({ type: 'join_room', code: code.toLowerCase(), password: 'pw' });
  assert.strictEqual((await b.expect('room')).room.players.length, 2);

  c.send({ type: 'join_room', code, password: 'pw' });
  await c.expect('room');
  a.drain('room');
  a.send({ type: 'kick', id: welcomeC.id });
  await c.expect('kicked');
  c.send({ type: 'join_room', code, password: 'pw' });
  assert.ok((await c.expect('error')).message.includes('removed'));

  a.send({ type: 'select_song', song: 'bopeebo', title: 'Bopeebo', difficulty: 'hard' });
  b.send({ type: 'song_status', song: 'bopeebo', has: false });
  await new Promise((r) => setTimeout(r, 50));
  a.drain('error');
  a.send({ type: 'start' });
  assert.ok((await a.expect('error')).message.includes('does not have'));
  b.send({ type: 'song_status', song: 'bopeebo', has: true });
  b.send({ type: 'ready', ready: true });
  await new Promise((r) => setTimeout(r, 50));
  a.send({ type: 'start' });
  const start = await a.expect('start');
  await b.expect('start');
  a.send({ type: 'loaded', matchId: start.matchId });
  b.send({ type: 'loaded', matchId: start.matchId });
  const go = await a.expect('go');
  assert.strictEqual(go.matchId, start.matchId);
  await b.expect('go');

  a.send({ type: 'score', score: 1000, accuracy: 95.5, misses: 1 });
  assert.strictEqual((await b.expect('score')).score, 1000);

  a.close();
  await new Promise((r) => setTimeout(r, 100));
  a = connect(port);
  a.send({ type: 'hello', name: 'whatever', protocol: 2, token: welcomeA.token });
  const resumed = await a.expect('welcome');
  assert.strictEqual(resumed.resumed, true);
  assert.strictEqual(resumed.id, welcomeA.id);
  const back = await a.expect('room');
  assert.strictEqual(back.room.code, code);

  a.send({ type: 'finish', score: 5000, accuracy: 97, misses: 2 });
  b.send({ type: 'finish', score: 7000, accuracy: 99, misses: 0 });
  const results = await a.expect('results');
  assert.strictEqual(results.ranking[0].name, 'Breno2');

  a.send({ type: 'chat', text: '/host Breno2' });
  await new Promise((r) => setTimeout(r, 50));
  assert.strictEqual(server.rooms.get(code).hostId, welcomeB.id);

  c.send({ type: 'quick_join' });
  const quick = await c.expect('room');
  assert.notStrictEqual(quick.room.code, code);

  b.close();
  await new Promise((r) => setTimeout(r, 700));
  assert.strictEqual(server.rooms.get(code).players.size, 1);
  assert.strictEqual(server.rooms.get(code).hostId, welcomeA.id);

  a.close();
  c.close();
  old.close();
  await new Promise((r) => setTimeout(r, 700));
  assert.strictEqual(server.rooms.size, 0);
  await server.close();
  console.log('All online server checks passed.');
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
