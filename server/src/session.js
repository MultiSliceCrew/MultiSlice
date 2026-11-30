'use strict';

class Session {
  constructor(id, token, name) {
    this.id = id;
    this.token = token;
    this.name = name;
    this.client = null;
    this.room = null;
    this.ready = false;
    this.hasSong = true;
    this.loaded = false;
    this.ping = -1;
    this.disconnectedAt = 0;
    this.joinedAt = Date.now();
    this.resetScore();
  }

  get connected() {
    return this.client != null && !this.client.closed;
  }

  resetScore() {
    this.score = 0;
    this.accuracy = 0;
    this.misses = 0;
    this.combo = 0;
    this.finished = false;
  }

  send(message) {
    if (this.client) this.client.send(message);
  }

  error(text, code) {
    if (this.client) this.client.error(text, code);
  }
}

module.exports = { Session };
