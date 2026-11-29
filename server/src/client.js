'use strict';

class Client {
  constructor(id, socket, config, onMessage, onClose) {
    this.id = id;
    this.socket = socket;
    this.config = config;
    this.name = `Player${id}`;
    this.address = socket.remoteAddress;
    this.room = null;
    this.ready = false;
    this.welcomed = false;
    this.score = 0;
    this.accuracy = 0;
    this.misses = 0;
    this.combo = 0;
    this.finished = false;
    this.buffer = '';
    this.closed = false;
    this.lastSeen = Date.now();
    this.windowStart = Date.now();
    this.windowCount = 0;
    this.onMessage = onMessage;
    this.onClose = onClose;

    socket.setEncoding('utf8');
    socket.setNoDelay(true);
    socket.on('data', (chunk) => this.receive(chunk));
    socket.on('error', () => this.close());
    socket.on('close', () => this.close());
  }

  receive(chunk) {
    this.lastSeen = Date.now();
    this.buffer += chunk;
    if (this.buffer.length > this.config.maxLineLength * 4) {
      this.error('Message too long.');
      return this.close();
    }
    let newline;
    while ((newline = this.buffer.indexOf('\n')) >= 0) {
      const line = this.buffer.slice(0, newline).trim();
      this.buffer = this.buffer.slice(newline + 1);
      if (line.length === 0) continue;
      if (line.length > this.config.maxLineLength) {
        this.error('Message too long.');
        continue;
      }
      if (!this.allowMessage()) {
        this.error('Slow down!');
        continue;
      }
      let message;
      try {
        message = JSON.parse(line);
      } catch (e) {
        this.error('Invalid JSON.');
        continue;
      }
      if (message == null || typeof message !== 'object' || typeof message.type !== 'string') {
        this.error('Invalid message.');
        continue;
      }
      this.onMessage(this, message);
      if (this.closed) return;
    }
  }

  allowMessage() {
    const now = Date.now();
    if (now - this.windowStart >= 1000) {
      this.windowStart = now;
      this.windowCount = 0;
    }
    this.windowCount++;
    return this.windowCount <= this.config.maxMessagesPerSecond;
  }

  send(message) {
    if (this.closed) return;
    this.socket.write(JSON.stringify(message) + '\n');
  }

  error(text) {
    this.send({ type: 'error', message: text });
  }

  close() {
    if (this.closed) return;
    this.closed = true;
    this.socket.destroy();
    this.onClose(this);
  }
}

module.exports = { Client };
