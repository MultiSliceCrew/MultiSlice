'use strict';

const { cleanId, cleanNumber, cleanText } = require('./util');
const { hashPassword } = require('./network');
const { AccountError, publicAccount } = require('./accounts');

const LOBBY = 'lobby';
const LOADING = 'loading';
const PLAYING = 'playing';

function info(client) {
  if (!client.ext.ms) client.ext.ms = { ready: false, hasSong: true, loaded: false, score: 0, accuracy: 0, misses: 0, combo: 0, finished: false };
  return client.ext.ms;
}

function resetScore(client) {
  const player = info(client);
  player.score = 0;
  player.accuracy = 0;
  player.misses = 0;
  player.combo = 0;
  player.finished = false;
}

function connected(client) {
  return !client.away && client.socket !== null;
}

class MultiSlice {
  constructor(config, log, accounts = null) {
    this.config = config;
    this.accounts = accounts;
    this.log = log;
    this.server = null;
    this.matchesPlayed = 0;
  }

  attach(server) {
    this.server = server;
    const handlers = {
      ms_ready: (client, room, message) => this.setReady(client, room, message.ready),
      ms_song_status: (client, room, message) => this.setSongStatus(client, room, message),
      ms_select_song: (client, room, message) => this.selectSong(client, room, message),
      ms_settings: (client, room, message) => this.updateSettings(client, room, message),
      ms_start: (client, room) => this.start(client, room),
      ms_loaded: (client, room, message) => this.markLoaded(client, room, message.matchId),
      ms_score: (client, room, message) => this.updateScore(client, room, message, false),
      ms_finish: (client, room, message) => this.updateScore(client, room, message, true)
    };
    if (this.accounts) this.attachAccounts(server);
    for (const type of Object.keys(handlers)) {
      const handler = handlers[type];
      server.on(type, (client, message) => {
        const room = client.room;
        if (!room) return client.error('no_room', 'You are not in a room.', message.r);
        handler(client, room, message);
      });
    }
  }

  attachAccounts(server) {
    const accounts = this.accounts;
    const run = (client, message, work) => {
      if (!accounts.allow(client)) return client.error('account_slow', 'Too many tries, wait a minute.', message.r);
      work().catch((error) => {
        if (error instanceof AccountError) client.error(error.code, error.message, message.r);
        else {
          this.log(`[a] ${error.message}`);
          client.error('account_unavailable', 'Accounts are not available right now.', message.r);
        }
      });
    };
    const signIn = (client, message, result) => {
      if (client.socket === null) return;
      client.ext.account = result.account.name.toLowerCase();
      client.ext.accountToken = result.token;
      client.ext.accountStats = publicAccount(result.account);
      server.setName(client, result.account.name, true);
      client.send({ t: 'ms_account', r: message.r, account: client.ext.accountStats, token: result.token });
      if (client.room) this.sync(client.room);
    };
    server.on('ms_register', (client, message) => run(client, message, async () => signIn(client, message, await accounts.register(message.name, message.password))));
    server.on('ms_login', (client, message) => run(client, message, async () => {
      const result = typeof message.token === 'string' ? await accounts.resume(message.token) : await accounts.login(message.name, message.password);
      signIn(client, message, result);
    }));
    server.on('ms_logout', (client, message) => {
      const token = client.ext.accountToken;
      const name = client.ext.accountStats ? client.ext.accountStats.name : client.name;
      client.ext.account = null;
      client.ext.accountToken = null;
      client.ext.accountStats = null;
      accounts.logout(token).catch(() => {});
      server.setName(client, name, false);
      client.send({ t: 'ms_logged_out', r: message.r });
      if (client.room) this.sync(client.room);
    });
    server.on('ms_password', (client, message) => run(client, message, async () => {
      if (!client.ext.account) throw new AccountError('account_none', 'Log in first.');
      await accounts.changePassword(client.ext.account, message.old, message.password);
      client.send({ t: 'ms_password_ok', r: message.r });
    }));
    server.on('ms_profile', (client, message) => {
      const name = cleanText(message.name, 24, client.ext.account || '');
      accounts.profile(name).then((profile) => {
        client.send({ t: 'ms_profile', r: message.r, name, profile });
      }).catch(() => client.error('account_unavailable', 'Accounts are not available right now.', message.r));
    });
  }

  nameAllowed(name, client) {
    if (!this.accounts || !this.accounts.reserved(name)) return undefined;
    return client.ext.account === String(name).toLowerCase();
  }

  playerInfo(client) {
    const room = client.room;
    const stats = client.ext.accountStats;
    return {
      account: Boolean(client.ext.account),
      wins: stats ? stats.wins : 0,
      matches: stats ? stats.matches : 0,
      state: room ? this.ms(room).state : 'menu'
    };
  }

  recordResults(players, ranking) {
    if (!this.accounts) return;
    const versus = ranking.length > 1;
    for (const client of players) {
      if (!client.ext.account) continue;
      const entry = ranking.find((item) => item.id === client.id);
      if (!entry) continue;
      this.accounts.recordMatch(client.ext.account, { won: versus && entry.place === 1, score: entry.score, accuracy: entry.accuracy }).then((stats) => {
        if (!stats) return;
        client.ext.accountStats = stats;
        client.send({ t: 'ms_stats', account: stats });
      }).catch((error) => this.log(`[a] ${error.message}`));
    }
  }

  ms(room) {
    if (!room.ext.ms) room.ext.ms = { state: LOBBY, song: null, autoStart: false, matchId: 0, loadTimer: null, banned: new Set() };
    return room.ext.ms;
  }

  players(room) {
    return [...room.players.values()].filter((client) => !client.spectator);
  }

  roomCreate(room, owner, options) {
    const data = this.ms(room);
    data.autoStart = options.autoStart === true;
    room.name = cleanText(options.name, 32, `${owner.name}'s room`);
    room.maxPlayers = Math.round(cleanNumber(options.maxPlayers ?? this.config.maxPlayersPerRoom, 2, this.config.maxPlayersLimit));
    this.publish(room);
    this.log(`[r] ${owner.name} created room ${room.id}`);
  }

  roomClose(room) {
    this.clearLoadTimer(room);
    this.log(`[r] room ${room.id} closed`);
  }

  welcome(client) {
    this.log(`[+] ${client.name} joined`);
  }

  resume(client) {
    this.log(`[+] ${client.name} resumed`);
  }

  disconnect(client, reason) {
    this.log(`[-] ${client.name} (${reason})`);
  }

  canJoin(client, room, message) {
    const data = this.ms(room);
    if (data.banned.has(client.session)) return 'You were removed from this room.';
    if (data.state !== LOBBY && message.spectate !== true) return { code: 'join', message: 'That room is in a match, wait for it to end.' };
    return undefined;
  }

  join(client, room) {
    const player = info(client);
    player.ready = false;
    player.loaded = false;
    player.hasSong = true;
    resetScore(client);
    room.system(`${client.name} ${client.spectator ? 'is watching' : 'joined the room'}.`);
    this.sync(room);
  }

  leave(client, room, reason) {
    info(client).ready = false;
    if (room.players.size === 0) return;
    if (reason === 'switched' || reason === 'queued') reason = 'left';
    const verb = reason === 'kicked' ? 'was removed from' : reason === 'timeout' ? 'lost connection to' : 'left';
    room.system(`${client.name} ${verb} the room.`);
    this.checkProgress(room);
    this.sync(room);
  }

  away(client, room) {
    info(client).ready = false;
    room.system(`${client.name} lost connection, waiting for them to come back...`);
    this.checkProgress(room);
    this.sync(room);
  }

  back(client, room) {
    room.system(`${client.name} is back.`);
    this.sync(room);
  }

  host(room, previous, next) {
    const client = room.players.get(next);
    if (client) room.system(`${client.name} is now the host.`);
    this.sync(room);
  }

  kick(room, host, target) {
    this.ms(room).banned.add(target.session);
  }

  playerData(client) {
    if (client.room) this.sync(client.room);
  }

  chat(client, room, text) {
    if (!text.startsWith('/')) return undefined;
    this.command(client, room, text);
    return true;
  }

  reply(client, text) {
    client.send({ t: 'chat', from: 0, name: this.config.serverName, system: true, time: Date.now(), text });
  }

  command(client, room, text) {
    const [command, ...rest] = text.slice(1).trim().split(/\s+/);
    const argument = rest.join(' ');
    const data = this.ms(room);
    const find = () => [...room.players.values()].find((player) => player.name.toLowerCase() === argument.toLowerCase());
    const asHost = (action) => room.host === client.id ? action() : client.error('not_host', 'Only the host can do that.');
    switch ((command || '').toLowerCase()) {
      case 'help':
        return this.reply(client, 'Commands: /who, /ping, /kick <name>, /host <name>, /lock <password>, /unlock, /private, /public, /autostart, /max <players>, /watch, /play');
      case 'who':
        return this.reply(client, [...room.players.values()].map((p) => `${p.name}${p.id === room.host ? ' (host)' : ''}${p.spectator ? ' (watching)' : ''}${p.away ? ' (away)' : ''}`).join(', '));
      case 'ping':
        return this.reply(client, `Your ping: ${client.ping} ms`);
      case 'kick': {
        const target = find();
        if (!target || target === client) return client.error('no_player', `Nobody called ${argument} here.`);
        return asHost(() => {
          this.kick(room, client, target);
          this.server.leaveRoom(target, 'kicked');
          target.send({ t: 'kicked', reason: '', room: room.id });
        });
      }
      case 'host': {
        const target = find();
        if (!target) return client.error('no_player', `Nobody called ${argument} here.`);
        return asHost(() => this.server.setHost(room, target.id));
      }
      case 'lock':
        return this.updateSettings(client, room, { password: argument });
      case 'unlock':
        return this.updateSettings(client, room, { password: '' });
      case 'private':
        return this.updateSettings(client, room, { private: true });
      case 'public':
        return this.updateSettings(client, room, { private: false });
      case 'autostart':
        return this.updateSettings(client, room, { autoStart: !data.autoStart });
      case 'max':
        return this.updateSettings(client, room, { maxPlayers: Number(argument) });
      case 'watch':
      case 'play':
        return this.setSpectator(client, room, command.toLowerCase() === 'watch');
      default:
        return client.error('unknown', 'Unknown command, try /help.');
    }
  }

  setSpectator(client, room, value) {
    if (this.ms(room).state !== LOBBY) return client.error('busy', 'Wait for the match to end.');
    if (value === client.spectator) return;
    if (!value && this.players(room).length >= room.maxPlayers) return client.error('room_full', 'The room is full.');
    client.spectator = value;
    info(client).ready = false;
    if (value && room.host === client.id) this.server.setHost(room, this.server.pickHost(room));
    room.system(`${client.name} is ${value ? 'watching' : 'playing'} now.`);
    this.sync(room);
  }

  isHost(client, room) {
    if (room.host === client.id) return true;
    client.error('not_host', 'Only the host can do that.');
    return false;
  }

  updateSettings(client, room, settings) {
    if (!this.isHost(client, room)) return;
    const data = this.ms(room);
    if (typeof settings.name === 'string') room.name = cleanText(settings.name, 32, room.name);
    if (typeof settings.password === 'string') {
      const password = cleanText(settings.password, 32, '');
      room.password = password.length > 0 ? hashPassword(password) : null;
    }
    if (settings.private !== undefined) room.private = Boolean(settings.private);
    if (settings.autoStart !== undefined) data.autoStart = Boolean(settings.autoStart);
    if (settings.maxPlayers !== undefined) {
      const wanted = Math.round(cleanNumber(settings.maxPlayers, 2, this.config.maxPlayersLimit));
      room.maxPlayers = Math.max(wanted, this.players(room).length);
    }
    room.system('The room settings changed.');
    this.publish(room);
    this.sync(room);
    if (data.autoStart && this.everyoneReady(room)) this.beginMatch(room);
  }

  setReady(client, room, ready) {
    const data = this.ms(room);
    if (data.state !== LOBBY || client.spectator) return;
    info(client).ready = Boolean(ready);
    this.sync(room);
    if (data.autoStart && this.everyoneReady(room)) this.beginMatch(room);
  }

  setSongStatus(client, room, message) {
    const data = this.ms(room);
    if (data.song == null || cleanId(message.song, 64) !== data.song.song) return;
    const player = info(client);
    player.hasSong = Boolean(message.has);
    if (!player.hasSong) player.ready = false;
    this.sync(room);
  }

  everyoneReady(room) {
    const data = this.ms(room);
    const players = this.players(room);
    if (data.song == null || players.length === 0) return false;
    for (const client of players) {
      const player = info(client);
      if (!connected(client) || !player.hasSong) return false;
      if (client.id !== room.host && !player.ready) return false;
    }
    return true;
  }

  selectSong(client, room, message) {
    if (!this.isHost(client, room)) return;
    const data = this.ms(room);
    if (data.state !== LOBBY) return client.error('busy', 'A match is already running.');
    const song = cleanId(message.song, 64);
    if (song.length === 0) return client.error('bad_song', 'Invalid song.');
    data.song = {
      song,
      title: cleanText(message.title, 64, song),
      difficulty: cleanId(message.difficulty, 32) || 'normal',
      variation: cleanId(message.variation, 32) || 'default'
    };
    for (const other of room.players.values()) {
      const player = info(other);
      player.ready = false;
      player.hasSong = true;
    }
    room.system(`${client.name} picked ${data.song.title} (${data.song.difficulty}).`);
    this.publish(room);
    this.sync(room);
  }

  start(client, room) {
    if (!this.isHost(client, room)) return;
    const data = this.ms(room);
    if (data.state !== LOBBY) return client.error('busy', 'A match is already running.');
    if (data.song == null) return client.error('no_song', 'Pick a song first.');
    for (const other of this.players(room)) {
      const player = info(other);
      if (!connected(other)) return client.error('away', `${other.name} is reconnecting, wait a moment.`);
      if (!player.hasSong) return client.error('missing_song', `${other.name} does not have this song.`);
      if (other.id !== room.host && !player.ready) return client.error('not_ready', `${other.name} is not ready.`);
    }
    this.beginMatch(room);
  }

  beginMatch(room) {
    const data = this.ms(room);
    data.state = LOADING;
    data.matchId++;
    room.started = true;
    for (const client of room.players.values()) {
      const player = info(client);
      resetScore(client);
      player.loaded = false;
    }
    room.broadcast({ t: 'ms_start', matchId: data.matchId, ...data.song });
    this.publish(room);
    this.sync(room);
    this.clearLoadTimer(room);
    data.loadTimer = setTimeout(() => this.forceGo(room), this.config.loadTimeoutMs);
    data.loadTimer.unref?.();
  }

  markLoaded(client, room, matchId) {
    const data = this.ms(room);
    if (data.state !== LOADING || Number(matchId) !== data.matchId) return;
    info(client).loaded = true;
    this.sync(room);
    this.checkLoaded(room);
  }

  checkLoaded(room) {
    if (this.ms(room).state !== LOADING) return;
    for (const client of this.players(room)) if (connected(client) && !info(client).loaded) return;
    this.go(room);
  }

  forceGo(room) {
    if (this.ms(room).state !== LOADING) return;
    for (const client of this.players(room)) {
      const player = info(client);
      if (!player.loaded) {
        player.finished = true;
        room.system(`${client.name} took too long to load.`);
      }
    }
    this.go(room);
  }

  go(room) {
    const data = this.ms(room);
    this.clearLoadTimer(room);
    data.state = PLAYING;
    room.broadcast({ t: 'ms_go', matchId: data.matchId, delay: this.config.goDelayMs, at: Date.now() + this.config.goDelayMs });
    this.publish(room);
    this.sync(room);
    this.checkFinished(room);
  }

  clearLoadTimer(room) {
    const data = this.ms(room);
    if (data.loadTimer) clearTimeout(data.loadTimer);
    data.loadTimer = null;
  }

  checkProgress(room) {
    const state = this.ms(room).state;
    if (state === LOADING) this.checkLoaded(room);
    if (state === PLAYING) this.checkFinished(room);
  }

  updateScore(client, room, message, finished) {
    const data = this.ms(room);
    const player = info(client);
    if (data.state !== PLAYING || player.finished || client.spectator) return;
    player.score = Math.round(cleanNumber(message.score, -1e9, 1e10));
    player.accuracy = Math.round(cleanNumber(message.accuracy, 0, 100) * 100) / 100;
    player.misses = Math.round(cleanNumber(message.misses, 0, 1e6));
    player.combo = Math.round(cleanNumber(message.combo, 0, 1e6));
    if (finished) player.finished = true;
    room.broadcast({ t: 'ms_score', id: client.id, score: player.score, accuracy: player.accuracy, misses: player.misses, combo: player.combo, finished: player.finished });
    if (finished) this.checkFinished(room);
  }

  checkFinished(room) {
    const data = this.ms(room);
    if (data.state !== PLAYING) return;
    const players = this.players(room);
    for (const client of players) if (!info(client).finished && connected(client)) return;
    const ranking = players
      .sort((a, b) => info(b).score - info(a).score || info(b).accuracy - info(a).accuracy)
      .map((client, index) => ({ place: index + 1, id: client.id, name: client.name, score: info(client).score, accuracy: info(client).accuracy, misses: info(client).misses }));
    data.state = LOBBY;
    room.started = false;
    this.matchesPlayed++;
    for (const client of room.players.values()) {
      info(client).ready = false;
      info(client).loaded = false;
    }
    room.broadcast({ t: 'ms_results', matchId: data.matchId, song: data.song, ranking });
    this.recordResults(players, ranking);
    if (ranking.length > 0) room.system(`${ranking[0].name} won with ${ranking[0].score} points!`);
    this.publish(room);
    this.sync(room);
  }

  publish(room) {
    const data = this.ms(room);
    room.meta = Object.assign({}, room.meta, { state: data.state, song: data.song ? data.song.title : null, autoStart: data.autoStart });
  }

  snapshot(room) {
    const data = this.ms(room);
    const describe = (client) => {
      const player = info(client);
      return {
        id: client.id,
        name: client.name,
        account: Boolean(client.ext.account),
        ready: player.ready,
        host: client.id === room.host,
        connected: connected(client),
        spectator: client.spectator,
        hasSong: player.hasSong,
        loaded: player.loaded,
        ping: client.ping,
        score: player.score,
        accuracy: player.accuracy,
        misses: player.misses,
        finished: player.finished
      };
    };
    return {
      code: room.id,
      name: room.name,
      state: data.state,
      hostId: room.host,
      maxPlayers: room.maxPlayers,
      locked: room.password !== null,
      private: room.private,
      autoStart: data.autoStart,
      matchId: data.matchId,
      song: data.song,
      players: this.players(room).map(describe),
      spectators: [...room.players.values()].filter((client) => client.spectator).map(describe)
    };
  }

  sync(room) {
    if (room.players.size === 0) return;
    room.broadcast({ t: 'ms_room', room: this.snapshot(room) });
  }

  stats() {
    return { matches: this.matchesPlayed };
  }
}

module.exports = { MultiSlice, LOBBY, LOADING, PLAYING };
