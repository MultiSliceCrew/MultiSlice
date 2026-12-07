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
      const index = waiters.findIndex((waiter) => waiter.type === message.t);
      if (index >= 0) waiters.splice(index, 1)[0].resolve(message);
      else queue.push(message);
    });
    socket.addEventListener('error', reject);
    socket.addEventListener('open', () => resolve({
      send: (message) => socket.send(JSON.stringify(message)),
      expect: (type) => new Promise((done, fail) => {
        const found = queue.findIndex((message) => message.t === type);
        if (found >= 0) return done(queue.splice(found, 1)[0]);
        const timer = setTimeout(() => fail(new Error(`Timed out waiting for ${type}`)), 5000);
        waiters.push({ type, resolve: (message) => { clearTimeout(timer); done(message); } });
      }),
      close: () => socket.close()
    }));
  });
}

async function hello(port, name) {
  const client = await connect(port);
  client.send({ t: 'hello', name, game: 'multislice', protocol: baseConfig.protocolVersion });
  client.welcome = await client.expect('welcome');
  return client;
}

async function main() {
  const server = createOnlineServer({ ...baseConfig, port: 0, host: '127.0.0.1', discoveryPort: 0, accountsFile: '', upstashUrl: '', goDelayMs: 10 }, () => {});
  const { port } = await server.listen(0, '127.0.0.1');

  const a = await hello(port, 'Breno');
  a.send({ t: 'ms_register', name: 'x', password: 'secret1' });
  assert.strictEqual((await a.expect('error')).code, 'account_name');
  a.send({ t: 'ms_register', name: 'Breno', password: '123' });
  assert.strictEqual((await a.expect('error')).code, 'account_password');
  a.send({ t: 'ms_register', name: 'Breno', password: 'secret1' });
  const created = await a.expect('ms_account');
  assert.strictEqual(created.account.name, 'Breno');
  assert.ok(created.token.length > 20);

  const b = await hello(port, 'Breno');
  assert.notStrictEqual(b.welcome.name.toLowerCase(), 'breno');
  b.send({ t: 'ms_register', name: 'breno', password: 'another' });
  assert.strictEqual((await b.expect('error')).code, 'account_taken');
  b.send({ t: 'ms_login', name: 'Breno', password: 'wrong!' });
  assert.strictEqual((await b.expect('error')).code, 'account_login');

  b.send({ t: 'players' });
  const list = await b.expect('players');
  assert.strictEqual(list.players.find((player) => player.id === a.welcome.id).account, true);
  assert.strictEqual(list.players.find((player) => player.id === b.welcome.id).account, false);

  a.close();
  await new Promise((done) => setTimeout(done, 100));
  const c = await hello(port, 'Phone');
  c.send({ t: 'ms_login', token: created.token });
  const resumed = await c.expect('ms_account');
  assert.strictEqual(resumed.account.name, 'Breno');
  assert.strictEqual((await c.expect('renamed')).name, 'Breno');

  c.send({ t: 'create', name: 'Solo', maxPlayers: 2 });
  await c.expect('joined');
  c.send({ t: 'ms_select_song', song: 'bopeebo', title: 'Bopeebo', difficulty: 'normal', variation: 'default' });
  c.send({ t: 'ms_start' });
  const start = await c.expect('ms_start');
  c.send({ t: 'ms_loaded', matchId: start.matchId });
  await c.expect('ms_go');
  c.send({ t: 'ms_finish', score: 12345, accuracy: 98.5, misses: 0 });
  await c.expect('ms_results');
  const stats = await c.expect('ms_stats');
  assert.strictEqual(stats.account.matches, 1);
  assert.strictEqual(stats.account.bestScore, 12345);

  c.send({ t: 'ms_profile', name: 'breno' });
  assert.strictEqual((await c.expect('ms_profile')).profile.matches, 1);

  c.send({ t: 'ms_logout' });
  await c.expect('ms_logged_out');
  assert.notStrictEqual((await c.expect('renamed')).name.toLowerCase(), 'breno');

  b.close();
  c.close();
  await server.close();
  console.log('Accounts test passed');
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
