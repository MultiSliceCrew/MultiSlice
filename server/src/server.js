'use strict';

const net = require('net');
const { Client } = require('./client');
const { Room } = require('./room');
const { randomCode, cleanText, cleanId } = require('./util');

class OnlineServer {
  constructor(config, log = console.log) {
    this.config = config;
    this.log = log;
    this.clients = new Map();
    this.rooms = new Map();
    this.nextId = 1;
    this.server = net.createServer((socket) => this.accept(socket));
    this.heartbeat = null;
  }

  listen() {
    return new Promise((resolve, reject) => {
      this.server.once('error', reject);
      this.server.listen(this.config.port, this.config.host, () => {
        this.server.off('error', reject);
        this.heartbeat = setInterval(() => this.checkTimeouts(), this.config.heartbeatMs);
        resolve(this.server.address());
      });
    });
  }

  close() {
    clearInterval(this.heartbeat);
    for (const client of [...this.clients.values()]) client.close();
    return new Promise((resolve) => this.server.close(() => resolve()));
  }

  accept(socket) {
    if (this.clients.size >= this.config.maxClients) {
      socket.end(JSON.stringify({ type: 'error', message: 'Server is full.' }) + '\n');
      return;
    }
    const client = new Client(this.nextId++, socket, this.config, (c, m) => this.handle(c, m), (c) => this.drop(c));
    this.clients.set(client.id, client);
    this.log(`[+] client ${client.id} from ${client.address}`);
  }

  drop(client) {
    if (!this.clients.delete(client.id)) return;
    this.leaveRoom(client);
    this.log(`[-] client ${client.id} (${client.name})`);
  }

  checkTimeouts() {
    const now = Date.now();
    for (const client of [...this.clients.values()]) {
      if (now - client.lastSeen > this.config.timeoutMs) {
        client.error('Timed out.');
        client.close();
      } else {
        client.send({ type: 'ping', t: now });
      }
    }
  }

  handle(client, message) {
    if (!client.welcomed && message.type !== 'hello' && message.type !== 'ping' && message.type !== 'pong') {
      return client.error('Say hello first.');
    }
    switch (message.type) {
      case 'hello':
        return this.hello(client, message);
      case 'ping':
        return client.send({ type: 'pong', t: message.t ?? 0 });
      case 'pong':
        return;
      case 'list_rooms':
        return this.sendRooms(client);
      case 'create_room':
        return this.createRoom(client, message);
      case 'join_room':
        return this.joinRoom(client, message);
      case 'leave_room':
        this.leaveRoom(client);
        client.send({ type: 'left' });
        return this.sendRooms(client);
      case 'set_name':
        return this.setName(client, message.name);
    }
    const room = client.room;
    if (room == null) return client.error('You are not in a room.');
    switch (message.type) {
      case 'chat':
        return room.chat(client, message.text);
      case 'ready':
        return room.setReady(client, message.ready);
      case 'select_song':
        return room.selectSong(client, message);
      case 'start':
        return room.start(client);
      case 'score':
        return room.updateScore(client, message, false);
      case 'finish':
        return room.updateScore(client, message, true);
      default:
        return client.error(`Unknown message type: ${message.type}`);
    }
  }

  hello(client, message) {
    if (message.protocol !== this.config.protocolVersion) {
      client.error(`Protocol mismatch: the server uses version ${this.config.protocolVersion}.`);
      return client.close();
    }
    client.welcomed = true;
    client.name = this.uniqueName(cleanText(message.name, 20, client.name), client);
    client.send({
      type: 'welcome',
      id: client.id,
      name: client.name,
      motd: this.config.motd,
      maxPlayers: this.config.maxPlayersPerRoom
    });
    this.sendRooms(client);
    this.log(`[=] client ${client.id} is ${client.name}`);
  }

  setName(client, name) {
    client.name = this.uniqueName(cleanText(name, 20, client.name), client);
    client.send({ type: 'welcome', id: client.id, name: client.name, motd: this.config.motd, maxPlayers: this.config.maxPlayersPerRoom });
    if (client.room) client.room.broadcastState();
  }

  uniqueName(name, owner) {
    const taken = new Set([...this.clients.values()].filter((c) => c !== owner && c.welcomed).map((c) => c.name.toLowerCase()));
    if (!taken.has(name.toLowerCase())) return name;
    for (let i = 2; i < 1000; i++) {
      const candidate = `${name.slice(0, 16)}${i}`;
      if (!taken.has(candidate.toLowerCase())) return candidate;
    }
    return `${name.slice(0, 12)}${owner.id}`;
  }

  sendRooms(client) {
    const rooms = [...this.rooms.values()].map((room) => room.summary());
    client.send({ type: 'rooms', rooms });
  }

  createRoom(client, message) {
    if (this.rooms.size >= this.config.maxRooms) return client.error('Too many rooms, try again later.');
    this.leaveRoom(client);
    const code = randomCode(5, new Set(this.rooms.keys()));
    const room = new Room(code, cleanText(message.name, 32, `${client.name}'s room`), client, this.config.maxPlayersPerRoom);
    this.rooms.set(code, room);
    room.add(client);
    this.log(`[r] ${client.name} created room ${code}`);
  }

  joinRoom(client, message) {
    const code = cleanId(message.code, 8).toUpperCase();
    const room = this.rooms.get(code);
    if (room == null) return client.error(`Room ${code} does not exist.`);
    if (room === client.room) return room.broadcastState();
    if (room.isFull) return client.error('That room is full.');
    if (room.state !== 'lobby') return client.error('That room is in a match, wait for it to end.');
    this.leaveRoom(client);
    room.add(client);
  }

  leaveRoom(client) {
    const room = client.room;
    if (room == null) return;
    room.remove(client);
    if (room.isEmpty) {
      this.rooms.delete(room.code);
      this.log(`[r] room ${room.code} closed`);
    }
  }
}

module.exports = { OnlineServer };
