'use strict';

const { cleanId, cleanNumber, cleanText, sameSecret } = require('./util');

const LOBBY = 'lobby';
const LOADING = 'loading';
const PLAYING = 'playing';

class Room {
  constructor(code, options, host, config) {
    this.code = code;
    this.config = config;
    this.name = options.name;
    this.password = options.password || '';
    this.isPrivate = Boolean(options.private);
    this.maxPlayers = options.maxPlayers;
    this.autoStart = Boolean(options.autoStart);
    this.state = LOBBY;
    this.hostId = host.id;
    this.players = new Map();
    this.banned = new Set();
    this.song = null;
    this.matchId = 0;
    this.loadTimer = null;
    this.createdAt = Date.now();
  }

  get isFull() {
    return this.players.size >= this.maxPlayers;
  }

  get isEmpty() {
    return this.players.size === 0;
  }

  get inMatch() {
    return this.state !== LOBBY;
  }

  get host() {
    return this.players.get(this.hostId) ?? null;
  }

  canJoin(session, password) {
    if (this.banned.has(session.token)) return 'You were removed from this room.';
    if (this.players.has(session.id)) return null;
    if (this.isFull) return 'That room is full.';
    if (this.inMatch) return 'That room is in a match, wait for it to end.';
    if (this.password.length > 0 && !sameSecret(this.password, password ?? '')) return 'Wrong room password.';
    return null;
  }

  add(session) {
    session.room = this;
    session.ready = false;
    session.loaded = false;
    session.hasSong = true;
    session.resetScore();
    this.players.set(session.id, session);
    this.system(`${session.name} joined the room.`);
    this.broadcastState();
  }

  remove(session, reason = 'left') {
    if (!this.players.delete(session.id)) return;
    session.room = null;
    session.ready = false;
    if (this.isEmpty) {
      this.clearLoadTimer();
      return;
    }
    if (this.hostId === session.id) this.pickHost();
    const verb = reason === 'kicked' ? 'was removed from' : reason === 'timeout' ? 'lost connection to' : 'left';
    this.system(`${session.name} ${verb} the room.`);
    if (this.state === LOADING) this.checkLoaded();
    if (this.state === PLAYING) this.checkFinished();
    this.broadcastState();
  }

  pickHost() {
    const candidates = [...this.players.values()];
    const next = candidates.find((player) => player.connected) ?? candidates[0];
    if (!next) return;
    this.hostId = next.id;
    this.system(`${next.name} is now the host.`);
  }

  isHost(session) {
    return this.hostId === session.id;
  }

  transferHost(session, targetId) {
    if (!this.isHost(session)) return session.error('Only the host can do that.', 'not_host');
    const target = this.players.get(Number(targetId));
    if (!target || target === session) return session.error('That player is not in this room.');
    this.hostId = target.id;
    this.system(`${target.name} is now the host.`);
    this.broadcastState();
  }

  kick(session, targetId) {
    if (!this.isHost(session)) return session.error('Only the host can do that.', 'not_host');
    const target = this.players.get(Number(targetId));
    if (!target || target === session) return session.error('That player is not in this room.');
    this.banned.add(target.token);
    target.send({ type: 'kicked', room: this.code });
    this.remove(target, 'kicked');
    target.send({ type: 'left', reason: 'kicked' });
  }

  updateSettings(session, data) {
    if (!this.isHost(session)) return session.error('Only the host can change the room.', 'not_host');
    if (typeof data.name === 'string') this.name = cleanText(data.name, 32, this.name);
    if (typeof data.password === 'string') this.password = cleanText(data.password, 32, '');
    if (data.private !== undefined) this.isPrivate = Boolean(data.private);
    if (data.autoStart !== undefined) this.autoStart = Boolean(data.autoStart);
    if (data.maxPlayers !== undefined) {
      const wanted = Math.round(cleanNumber(data.maxPlayers, 2, this.config.maxPlayersLimit));
      this.maxPlayers = Math.max(wanted, this.players.size);
    }
    this.system('The room settings changed.');
    this.broadcastState();
  }

  setReady(session, ready) {
    if (this.state !== LOBBY) return;
    session.ready = Boolean(ready);
    this.broadcastState();
    if (this.autoStart && this.everyoneReady()) this.beginMatch();
  }

  setSongStatus(session, data) {
    if (this.song == null || cleanId(data.song, 64) !== this.song.song) return;
    session.hasSong = Boolean(data.has);
    if (!session.hasSong) session.ready = false;
    this.broadcastState();
  }

  everyoneReady() {
    if (this.song == null || this.players.size === 0) return false;
    for (const player of this.players.values()) {
      if (!player.connected || !player.hasSong) return false;
      if (player.id !== this.hostId && !player.ready) return false;
    }
    return true;
  }

  selectSong(session, data) {
    if (!this.isHost(session)) return session.error('Only the host can choose the song.', 'not_host');
    if (this.state !== LOBBY) return session.error('A match is already running.');
    const song = cleanId(data.song, 64);
    if (song.length === 0) return session.error('Invalid song.');
    this.song = {
      song,
      title: cleanText(data.title, 64, song),
      difficulty: cleanId(data.difficulty, 32) || 'normal',
      variation: cleanId(data.variation, 32) || 'default'
    };
    for (const player of this.players.values()) {
      player.ready = false;
      player.hasSong = true;
    }
    this.system(`${session.name} picked ${this.song.title} (${this.song.difficulty}).`);
    this.broadcastState();
  }

  start(session) {
    if (!this.isHost(session)) return session.error('Only the host can start the match.', 'not_host');
    if (this.state !== LOBBY) return session.error('A match is already running.');
    if (this.song == null) return session.error('Pick a song first.');
    for (const player of this.players.values()) {
      if (!player.connected) return session.error(`${player.name} is reconnecting, wait a moment.`);
      if (!player.hasSong) return session.error(`${player.name} does not have this song.`);
      if (player.id !== this.hostId && !player.ready) return session.error(`${player.name} is not ready.`);
    }
    this.beginMatch();
  }

  beginMatch() {
    this.state = LOADING;
    this.matchId++;
    for (const player of this.players.values()) {
      player.resetScore();
      player.loaded = false;
    }
    this.broadcast({ type: 'start', matchId: this.matchId, ...this.song });
    this.broadcastState();
    this.clearLoadTimer();
    this.loadTimer = setTimeout(() => this.forceGo(), this.config.loadTimeoutMs);
  }

  markLoaded(session, matchId) {
    if (this.state !== LOADING || Number(matchId) !== this.matchId) return;
    session.loaded = true;
    this.broadcastState();
    this.checkLoaded();
  }

  checkLoaded() {
    if (this.state !== LOADING) return;
    for (const player of this.players.values()) {
      if (player.connected && !player.loaded) return;
    }
    this.go();
  }

  forceGo() {
    if (this.state !== LOADING) return;
    for (const player of this.players.values()) {
      if (!player.loaded) {
        player.finished = true;
        this.system(`${player.name} took too long to load.`);
      }
    }
    this.go();
  }

  go() {
    this.clearLoadTimer();
    this.state = PLAYING;
    this.broadcast({ type: 'go', matchId: this.matchId, delay: this.config.goDelayMs });
    this.broadcastState();
    this.checkFinished();
  }

  clearLoadTimer() {
    if (this.loadTimer) clearTimeout(this.loadTimer);
    this.loadTimer = null;
  }

  updateScore(session, data, finished) {
    if (this.state !== PLAYING || session.finished) return;
    session.score = Math.round(cleanNumber(data.score, -1e9, 1e10));
    session.accuracy = Math.round(cleanNumber(data.accuracy, 0, 100) * 100) / 100;
    session.misses = Math.round(cleanNumber(data.misses, 0, 1e6));
    session.combo = Math.round(cleanNumber(data.combo, 0, 1e6));
    if (finished) session.finished = true;
    this.broadcast({
      type: 'score',
      id: session.id,
      score: session.score,
      accuracy: session.accuracy,
      misses: session.misses,
      combo: session.combo,
      finished: session.finished
    });
    if (finished) this.checkFinished();
  }

  checkFinished() {
    if (this.state !== PLAYING) return;
    for (const player of this.players.values()) {
      if (!player.finished && player.connected) return;
    }
    const ranking = [...this.players.values()]
      .sort((a, b) => b.score - a.score || b.accuracy - a.accuracy)
      .map((player, index) => ({
        place: index + 1,
        id: player.id,
        name: player.name,
        score: player.score,
        accuracy: player.accuracy,
        misses: player.misses
      }));
    this.state = LOBBY;
    for (const player of this.players.values()) {
      player.ready = false;
      player.loaded = false;
    }
    this.broadcast({ type: 'results', matchId: this.matchId, song: this.song, ranking });
    if (ranking.length > 0) this.system(`${ranking[0].name} won with ${ranking[0].score} points!`);
    this.broadcastState();
  }

  chat(session, text) {
    const message = cleanText(text, 200);
    if (message.length === 0) return;
    this.broadcast({ type: 'chat', from: session.name, id: session.id, text: message, system: false, time: Date.now() });
  }

  system(text) {
    this.broadcast({ type: 'chat', from: 'Server', id: 0, text, system: true, time: Date.now() });
  }

  summary() {
    return {
      code: this.code,
      name: this.name,
      players: this.players.size,
      maxPlayers: this.maxPlayers,
      state: this.state,
      locked: this.password.length > 0,
      song: this.song ? this.song.title : null,
      host: this.host ? this.host.name : null
    };
  }

  snapshot() {
    return {
      code: this.code,
      name: this.name,
      state: this.state,
      hostId: this.hostId,
      maxPlayers: this.maxPlayers,
      locked: this.password.length > 0,
      private: this.isPrivate,
      autoStart: this.autoStart,
      matchId: this.matchId,
      song: this.song,
      players: [...this.players.values()].map((player) => ({
        id: player.id,
        name: player.name,
        ready: player.ready,
        host: player.id === this.hostId,
        connected: player.connected,
        hasSong: player.hasSong,
        loaded: player.loaded,
        ping: player.ping,
        score: player.score,
        accuracy: player.accuracy,
        misses: player.misses,
        finished: player.finished
      }))
    };
  }

  broadcastState() {
    this.broadcast({ type: 'room', room: this.snapshot() });
  }

  broadcast(message) {
    for (const player of this.players.values()) player.send(message);
  }
}

module.exports = { Room, LOBBY, LOADING, PLAYING };
