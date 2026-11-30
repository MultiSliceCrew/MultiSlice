'use strict';

const net = require('net');
const dgram = require('dgram');
const http = require('http');
const { Client } = require('./client');
const { Session } = require('./session');
const { Room } = require('./room');
const { randomCode, randomToken, cleanText, cleanId, cleanNumber } = require('./util');

const DISCOVERY_REQUEST = 'MULTISLICE_DISCOVER';

class OnlineServer {
  constructor(config, log = console.log) {
    this.config = config;
    this.log = log;
    this.clients = new Map();
    this.sessions = new Map();
    this.tokens = new Map();
    this.rooms = new Map();
    this.nextClientId = 1;
    this.nextSessionId = 1;
    this.startedAt = Date.now();
    this.matchesPlayed = 0;
    this.server = net.createServer((socket) => this.accept(socket));
    this.discovery = null;
    this.status = null;
    this.heartbeat = null;
  }

  async listen() {
    const address = await new Promise((resolve, reject) => {
      this.server.once('error', reject);
      this.server.listen(this.config.port, this.config.host, () => {
        this.server.off('error', reject);
        resolve(this.server.address());
      });
    });
    this.heartbeat = setInterval(() => this.tick(), this.config.heartbeatMs);
    if (this.config.discoveryPort > 0) this.startDiscovery(address.port);
    if (this.config.statusPort > 0) this.startStatus();
    return address;
  }

  startDiscovery(port) {
    const socket = dgram.createSocket({ type: 'udp4', reuseAddr: true });
    socket.on('error', (error) => {
      this.log(`[!] discovery disabled: ${error.message}`);
      socket.close();
      this.discovery = null;
    });
    socket.on('message', (message, remote) => {
      if (message.toString('utf8').trim() !== DISCOVERY_REQUEST) return;
      const reply = Buffer.from(JSON.stringify({ type: 'multislice', ...this.info(), port }));
      socket.send(reply, remote.port, remote.address);
    });
    socket.bind(this.config.discoveryPort, this.config.host);
    this.discovery = socket;
  }

  startStatus() {
    this.status = http.createServer((request, response) => {
      response.setHeader('Content-Type', 'application/json');
      response.setHeader('Access-Control-Allow-Origin', '*');
      if (request.url === '/rooms') {
        response.end(JSON.stringify(this.publicRooms()));
        return;
      }
      response.end(JSON.stringify(this.info()));
    });
    this.status.on('error', (error) => this.log(`[!] status page disabled: ${error.message}`));
    this.status.listen(this.config.statusPort, this.config.host);
  }

  info() {
    return {
      name: this.config.serverName,
      version: this.config.version,
      protocol: this.config.protocolVersion,
      motd: this.config.motd,
      players: [...this.sessions.values()].filter((session) => session.connected).length,
      maxPlayers: this.config.maxClients,
      rooms: this.rooms.size,
      matches: this.matchesPlayed,
      uptime: Math.round((Date.now() - this.startedAt) / 1000)
    };
  }

  close() {
    clearInterval(this.heartbeat);
    for (const room of this.rooms.values()) room.clearLoadTimer();
    for (const client of [...this.clients.values()]) client.close();
    if (this.discovery) this.discovery.close();
    if (this.status) this.status.close();
    return new Promise((resolve) => this.server.close(() => resolve()));
  }

  accept(socket) {
    if (this.clients.size >= this.config.maxClients) {
      socket.end(JSON.stringify({ type: 'error', code: 'full', message: 'Server is full.' }) + '\n');
      return;
    }
    const client = new Client(this.nextClientId++, socket, this.config, (c, m) => this.handle(c, m), (c) => this.drop(c));
    this.clients.set(client.id, client);
  }

  drop(client) {
    if (!this.clients.delete(client.id)) return;
    const session = client.session;
    if (!session || session.client !== client) return;
    session.client = null;
    session.disconnectedAt = Date.now();
    this.log(`[~] ${session.name} disconnected`);
    if (session.room) {
      session.ready = false;
      session.room.system(`${session.name} lost connection, waiting for them to come back...`);
      if (session.room.state === 'loading') session.room.checkLoaded();
      if (session.room.state === 'playing') session.room.checkFinished();
      session.room.broadcastState();
    }
  }

  forget(session, reason) {
    this.sessions.delete(session.id);
    this.tokens.delete(session.token);
    this.leaveRoom(session, reason);
    this.log(`[-] ${session.name} (${reason})`);
  }

  tick() {
    const now = Date.now();
    for (const client of [...this.clients.values()]) {
      if (now - client.lastSeen > this.config.timeoutMs) {
        client.error('Timed out.', 'timeout');
        client.close();
        continue;
      }
      client.pingSentAt = now;
      client.send({ type: 'ping', t: now });
    }
    for (const session of [...this.sessions.values()]) {
      if (!session.connected && now - session.disconnectedAt > this.config.graceMs) this.forget(session, 'timeout');
    }
  }

  handle(client, message) {
    const session = client.session;
    if (session == null) {
      if (message.type === 'hello') return this.hello(client, message);
      if (message.type === 'ping') return client.send({ type: 'pong', t: message.t ?? 0 });
      if (message.type === 'server_info') return client.send({ type: 'server_info', ...this.info() });
      if (message.type === 'pong') return;
      return client.error('Say hello first.', 'hello');
    }
    switch (message.type) {
      case 'ping':
        return client.send({ type: 'pong', t: message.t ?? 0 });
      case 'pong':
        if (client.pingSentAt > 0) {
          session.ping = Date.now() - client.pingSentAt;
          client.pingSentAt = 0;
        }
        return;
      case 'server_info':
        return client.send({ type: 'server_info', ...this.info() });
      case 'list_rooms':
        return this.sendRooms(session);
      case 'create_room':
        return this.createRoom(session, message);
      case 'join_room':
        return this.joinRoom(session, message);
      case 'quick_join':
        return this.quickJoin(session);
      case 'leave_room':
        this.leaveRoom(session, 'left');
        session.send({ type: 'left', reason: 'left' });
        return this.sendRooms(session);
      case 'set_name':
        return this.setName(session, message.name);
      case 'bye':
        return this.forget(session, 'quit');
    }
    const room = session.room;
    if (room == null) return session.error('You are not in a room.', 'no_room');
    switch (message.type) {
      case 'chat':
        if (typeof message.text === 'string' && message.text.startsWith('/')) return this.command(session, room, message.text);
        return room.chat(session, message.text);
      case 'ready':
        return room.setReady(session, message.ready);
      case 'song_status':
        return room.setSongStatus(session, message);
      case 'select_song':
        return room.selectSong(session, message);
      case 'room_settings':
        return room.updateSettings(session, message);
      case 'kick':
        return room.kick(session, message.id);
      case 'transfer_host':
        return room.transferHost(session, message.id);
      case 'start':
        return room.start(session);
      case 'loaded':
        return room.markLoaded(session, message.matchId);
      case 'score':
        return room.updateScore(session, message, false);
      case 'finish': {
        const before = room.state;
        room.updateScore(session, message, true);
        if (before === 'playing' && room.state === 'lobby') this.matchesPlayed++;
        return;
      }
      default:
        return session.error(`Unknown message type: ${message.type}`, 'unknown');
    }
  }

  command(session, room, text) {
    const [command, ...rest] = text.slice(1).trim().split(/\s+/);
    const argument = rest.join(' ');
    const find = () => [...room.players.values()].find((player) => player.name.toLowerCase() === argument.toLowerCase());
    switch ((command || '').toLowerCase()) {
      case 'help':
        return session.send({ type: 'chat', from: 'Server', id: 0, system: true, time: Date.now(), text: 'Commands: /who, /ping, /kick <name>, /host <name>, /lock <password>, /unlock, /private, /public, /autostart, /max <players>' });
      case 'who':
        return session.send({ type: 'chat', from: 'Server', id: 0, system: true, time: Date.now(), text: [...room.players.values()].map((p) => `${p.name}${p.id === room.hostId ? ' (host)' : ''}${p.connected ? '' : ' (away)'}`).join(', ') });
      case 'ping':
        return session.send({ type: 'chat', from: 'Server', id: 0, system: true, time: Date.now(), text: `Your ping: ${session.ping} ms` });
      case 'kick': {
        const target = find();
        return target ? room.kick(session, target.id) : session.error(`Nobody called ${argument} here.`);
      }
      case 'host': {
        const target = find();
        return target ? room.transferHost(session, target.id) : session.error(`Nobody called ${argument} here.`);
      }
      case 'lock':
        return room.updateSettings(session, { password: argument });
      case 'unlock':
        return room.updateSettings(session, { password: '' });
      case 'private':
        return room.updateSettings(session, { private: true });
      case 'public':
        return room.updateSettings(session, { private: false });
      case 'autostart':
        return room.updateSettings(session, { autoStart: !room.autoStart });
      case 'max':
        return room.updateSettings(session, { maxPlayers: Number(argument) });
      default:
        return session.error('Unknown command, try /help.');
    }
  }

  hello(client, message) {
    if (message.protocol !== this.config.protocolVersion) {
      client.error(`Your game uses online protocol ${message.protocol}, this server uses ${this.config.protocolVersion}. Update the game or the server.`, 'protocol');
      return client.close();
    }
    const token = typeof message.token === 'string' ? message.token : '';
    let session = token.length > 0 ? this.tokens.get(token) : null;
    let resumed = false;
    if (session) {
      if (session.client && session.client !== client) {
        const old = session.client;
        session.client = null;
        old.session = null;
        old.close();
      }
      resumed = true;
    } else {
      const name = this.uniqueName(cleanText(message.name, 20, `Player${this.nextSessionId}`), null);
      session = new Session(this.nextSessionId++, randomToken(), name);
      this.sessions.set(session.id, session);
      this.tokens.set(session.token, session);
    }
    session.client = client;
    session.disconnectedAt = 0;
    client.session = session;
    client.send(this.welcome(session, resumed));
    if (resumed && session.room) {
      session.room.system(`${session.name} is back.`);
      session.room.broadcastState();
    } else {
      this.sendRooms(session);
    }
    this.log(`[+] ${session.name} ${resumed ? 'resumed' : 'joined'} from ${client.address}`);
  }

  welcome(session, resumed) {
    return {
      type: 'welcome',
      id: session.id,
      name: session.name,
      token: session.token,
      resumed,
      server: this.config.serverName,
      version: this.config.version,
      motd: this.config.motd,
      maxPlayers: this.config.maxPlayersPerRoom,
      maxPlayersLimit: this.config.maxPlayersLimit,
      graceMs: this.config.graceMs
    };
  }

  setName(session, name) {
    session.name = this.uniqueName(cleanText(name, 20, session.name), session);
    session.send(this.welcome(session, false));
    if (session.room) session.room.broadcastState();
  }

  uniqueName(name, owner) {
    const taken = new Set([...this.sessions.values()].filter((s) => s !== owner).map((s) => s.name.toLowerCase()));
    if (!taken.has(name.toLowerCase())) return name;
    for (let i = 2; i < 1000; i++) {
      const candidate = `${name.slice(0, 16)}${i}`;
      if (!taken.has(candidate.toLowerCase())) return candidate;
    }
    return `${name.slice(0, 12)}${this.nextSessionId}`;
  }

  publicRooms() {
    return [...this.rooms.values()].filter((room) => !room.isPrivate).map((room) => room.summary());
  }

  sendRooms(session) {
    session.send({ type: 'rooms', rooms: this.publicRooms(), online: this.info().players });
  }

  createRoom(session, message) {
    if (this.rooms.size >= this.config.maxRooms) return session.error('Too many rooms, try again later.', 'too_many_rooms');
    this.leaveRoom(session, 'left');
    const code = randomCode(5, new Set(this.rooms.keys()));
    const room = new Room(code, {
      name: cleanText(message.name, 32, `${session.name}'s room`),
      password: cleanText(message.password, 32, ''),
      private: message.private,
      autoStart: message.autoStart,
      maxPlayers: Math.round(cleanNumber(message.maxPlayers ?? this.config.maxPlayersPerRoom, 2, this.config.maxPlayersLimit))
    }, session, this.config);
    this.rooms.set(code, room);
    room.add(session);
    this.log(`[r] ${session.name} created room ${code}`);
  }

  joinRoom(session, message) {
    const code = cleanId(message.code, 8).toUpperCase();
    const room = this.rooms.get(code);
    if (room == null) return session.error(`Room ${code} does not exist.`, 'no_room');
    if (room === session.room) return room.broadcastState();
    const problem = room.canJoin(session, message.password);
    if (problem) return session.error(problem, problem.includes('password') ? 'password' : 'join');
    this.leaveRoom(session, 'left');
    room.add(session);
  }

  quickJoin(session) {
    const open = [...this.rooms.values()]
      .filter((room) => !room.isPrivate && room.password.length === 0 && room.canJoin(session, '') == null)
      .sort((a, b) => b.players.size - a.players.size);
    if (open.length > 0) return this.joinRoom(session, { code: open[0].code });
    return this.createRoom(session, { name: `${session.name}'s room` });
  }

  leaveRoom(session, reason) {
    const room = session.room;
    if (room == null) return;
    room.remove(session, reason);
    if (room.isEmpty) {
      room.clearLoadTimer();
      this.rooms.delete(room.code);
      this.log(`[r] room ${room.code} closed`);
    }
  }
}

module.exports = { OnlineServer, DISCOVERY_REQUEST };
