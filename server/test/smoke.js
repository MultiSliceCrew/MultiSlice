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
  const server = new OnlineServer({ ...baseConfig, port: 0, host: '127.0.0.1' }, () => {});
  const address = await server.listen();
  const a = connect(address.port);
  const b = connect(address.port);

  a.send({ type: 'hello', name: 'Breno', protocol: 1 });
  b.send({ type: 'hello', name: 'Breno', protocol: 1 });
  const welcomeA = await a.expect('welcome');
  const welcomeB = await b.expect('welcome');
  assert.strictEqual(welcomeA.name, 'Breno');
  assert.strictEqual(welcomeB.name, 'Breno2');

  a.send({ type: 'create_room', name: 'Test' });
  const created = await a.expect('room');
  const code = created.room.code;
  assert.strictEqual(created.room.hostId, welcomeA.id);

  b.send({ type: 'join_room', code: code.toLowerCase() });
  const joined = await b.expect('room');
  assert.strictEqual(joined.room.players.length, 2);

  a.drain('room');
  a.send({ type: 'select_song', song: 'bopeebo', title: 'Bopeebo', difficulty: 'hard' });
  await a.expect('room');
  a.send({ type: 'start' });
  const notReady = await a.expect('error');
  assert.ok(notReady.message.includes('not ready'));

  b.send({ type: 'ready', ready: true });
  b.send({ type: 'chat', text: 'bora!' });
  a.drain('chat');
  const chat = await a.expect('chat');
  assert.ok(chat.system || chat.text === 'bora!');

  await new Promise((r) => setTimeout(r, 50));
  a.send({ type: 'start' });
  const startA = await a.expect('start');
  const startB = await b.expect('start');
  assert.strictEqual(startA.song, 'bopeebo');
  assert.strictEqual(startB.difficulty, 'hard');

  a.send({ type: 'score', score: 1000, accuracy: 95.5, misses: 1 });
  const score = await b.expect('score');
  assert.strictEqual(score.score, 1000);

  a.send({ type: 'finish', score: 5000, accuracy: 97, misses: 2 });
  b.send({ type: 'finish', score: 7000, accuracy: 99, misses: 0 });
  const results = await a.expect('results');
  assert.strictEqual(results.ranking[0].name, 'Breno2');
  assert.strictEqual(results.ranking.length, 2);

  b.close();
  await new Promise((r) => setTimeout(r, 100));
  assert.strictEqual(server.rooms.get(code).players.size, 1);
  a.close();
  await new Promise((r) => setTimeout(r, 100));
  assert.strictEqual(server.rooms.size, 0);

  await server.close();
  console.log('All online server checks passed.');
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
