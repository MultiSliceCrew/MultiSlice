'use strict';

const { cleanId, cleanNumber, cleanText } = require('./util');

const LOBBY = 'lobby';
const PLAYING = 'playing';

class Room {
  constructor(code, name, host, maxPlayers) {
    this.code = code;
    this.name = name;
    this.maxPlayers = maxPlayers;
    this.state = LOBBY;
    this.hostId = host.id;
    this.players = new Map();
    this.song = null;
    this.createdAt = Date.now();
  }

  get isFull() {
    return this.players.size >= this.maxPlayers;
  }

  get isEmpty() {
    return this.players.size === 0;
  }

  add(client) {
    client.room = this;
    client.ready = false;
    this.resetPlayer(client);
    this.players.set(client.id, client);
    this.system(`${client.name} joined the room.`);
    this.broadcastState();
  }

  remove(client) {
    if (!this.players.delete(client.id)) return;
    client.room = null;
    client.ready = false;
    if (this.isEmpty) return;
    if (this.hostId === client.id) {
      const next = this.players.values().next().value;
      this.hostId = next.id;
      this.system(`${next.name} is now the host.`);
    }
    this.system(`${client.name} left the room.`);
    if (this.state === PLAYING) this.checkFinished();
    this.broadcastState();
  }

  resetPlayer(client) {
    client.score = 0;
    client.accuracy = 0;
    client.misses = 0;
    client.combo = 0;
    client.finished = false;
  }

  isHost(client) {
    return this.hostId === client.id;
  }

  setReady(client, ready) {
    if (this.state !== LOBBY) return;
    client.ready = Boolean(ready);
    this.broadcastState();
  }

  selectSong(client, data) {
    if (!this.isHost(client)) return client.error('Only the host can choose the song.');
    if (this.state !== LOBBY) return client.error('A match is already running.');
    const song = cleanId(data.song, 64);
    if (song.length === 0) return client.error('Invalid song.');
    this.song = {
      song,
      title: cleanText(data.title, 64, song),
      difficulty: cleanId(data.difficulty, 32) || 'normal',
      variation: cleanId(data.variation, 32) || 'default'
    };
    for (const player of this.players.values()) player.ready = false;
    this.system(`${client.name} picked ${this.song.title} (${this.song.difficulty}).`);
    this.broadcastState();
  }

  start(client) {
    if (!this.isHost(client)) return client.error('Only the host can start the match.');
    if (this.state !== LOBBY) return client.error('A match is already running.');
    if (this.song == null) return client.error('Pick a song first.');
    for (const player of this.players.values()) {
      if (player.id !== this.hostId && !player.ready) return client.error(`${player.name} is not ready.`);
    }
    this.state = PLAYING;
    for (const player of this.players.values()) this.resetPlayer(player);
    this.broadcast({ type: 'start', ...this.song });
    this.broadcastState();
  }

  updateScore(client, data, finished) {
    if (this.state !== PLAYING || client.finished) return;
    client.score = Math.round(cleanNumber(data.score, -1e9, 1e10));
    client.accuracy = cleanNumber(data.accuracy, 0, 100);
    client.misses = Math.round(cleanNumber(data.misses, 0, 1e6));
    client.combo = Math.round(cleanNumber(data.combo, 0, 1e6));
    if (finished) client.finished = true;
    this.broadcast({
      type: 'score',
      id: client.id,
      score: client.score,
      accuracy: client.accuracy,
      misses: client.misses,
      combo: client.combo,
      finished: client.finished
    });
    if (finished) this.checkFinished();
  }

  checkFinished() {
    for (const player of this.players.values()) {
      if (!player.finished) return;
    }
    const ranking = [...this.players.values()]
      .sort((a, b) => b.score - a.score)
      .map((player, index) => ({
        place: index + 1,
        id: player.id,
        name: player.name,
        score: player.score,
        accuracy: player.accuracy,
        misses: player.misses
      }));
    this.state = LOBBY;
    for (const player of this.players.values()) player.ready = false;
    this.broadcast({ type: 'results', ranking });
    if (ranking.length > 0) this.system(`${ranking[0].name} won with ${ranking[0].score} points!`);
    this.broadcastState();
  }

  chat(client, text) {
    const message = cleanText(text, 200);
    if (message.length === 0) return;
    this.broadcast({ type: 'chat', from: client.name, id: client.id, text: message, system: false });
  }

  system(text) {
    this.broadcast({ type: 'chat', from: 'Server', id: 0, text, system: true });
  }

  summary() {
    return {
      code: this.code,
      name: this.name,
      players: this.players.size,
      maxPlayers: this.maxPlayers,
      state: this.state,
      song: this.song ? this.song.title : null
    };
  }

  snapshot() {
    return {
      code: this.code,
      name: this.name,
      state: this.state,
      hostId: this.hostId,
      maxPlayers: this.maxPlayers,
      song: this.song,
      players: [...this.players.values()].map((player) => ({
        id: player.id,
        name: player.name,
        ready: player.ready,
        host: player.id === this.hostId,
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

module.exports = { Room, LOBBY, PLAYING };
