'use strict';

const fs = require('fs');
const path = require('path');

class UpstashStore {
  constructor(url, token) {
    this.url = url.replace(/\/+$/, '');
    this.token = token;
    this.kind = 'upstash';
  }

  async command(...args) {
    const response = await fetch(this.url, {
      method: 'POST',
      headers: { Authorization: `Bearer ${this.token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(args.map((value) => (typeof value === 'number' ? String(value) : value))),
      signal: AbortSignal.timeout(8000)
    });
    const data = await response.json().catch(() => ({}));
    if (!response.ok || data.error) throw new Error(data.error || `Upstash error ${response.status}`);
    return data.result;
  }

  get(key) {
    return this.command('GET', key);
  }

  set(key, value, seconds = 0) {
    return seconds > 0 ? this.command('SET', key, value, 'EX', seconds) : this.command('SET', key, value);
  }

  async setNew(key, value) {
    return (await this.command('SET', key, value, 'NX')) === 'OK';
  }

  del(key) {
    return this.command('DEL', key);
  }

  addToSet(key, member) {
    return this.command('SADD', key, member);
  }

  members(key) {
    return this.command('SMEMBERS', key);
  }
}

class MemoryStore {
  constructor(file) {
    this.file = file;
    this.kind = file ? 'file' : 'memory';
    this.values = new Map();
    this.sets = new Map();
    this.expires = new Map();
    this.saveTimer = null;
    if (file && fs.existsSync(file)) {
      try {
        const data = JSON.parse(fs.readFileSync(file, 'utf8'));
        for (const [key, value] of Object.entries(data.values || {})) this.values.set(key, value);
        for (const [key, value] of Object.entries(data.sets || {})) this.sets.set(key, new Set(value));
        for (const [key, value] of Object.entries(data.expires || {})) this.expires.set(key, value);
      } catch (error) {
        console.error(`Could not read ${file}: ${error.message}`);
      }
    }
  }

  live(key) {
    const expires = this.expires.get(key);
    if (expires !== undefined && expires <= Date.now()) {
      this.values.delete(key);
      this.expires.delete(key);
    }
    return this.values.has(key);
  }

  async get(key) {
    return this.live(key) ? this.values.get(key) : null;
  }

  async set(key, value, seconds = 0) {
    this.values.set(key, value);
    if (seconds > 0) this.expires.set(key, Date.now() + seconds * 1000);
    else this.expires.delete(key);
    this.save();
    return 'OK';
  }

  async setNew(key, value) {
    if (this.live(key)) return false;
    await this.set(key, value);
    return true;
  }

  async del(key) {
    const had = this.values.delete(key);
    this.expires.delete(key);
    this.save();
    return had ? 1 : 0;
  }

  async addToSet(key, member) {
    if (!this.sets.has(key)) this.sets.set(key, new Set());
    this.sets.get(key).add(member);
    this.save();
    return 1;
  }

  async members(key) {
    return [...(this.sets.get(key) || [])];
  }

  save() {
    if (!this.file || this.saveTimer) return;
    this.saveTimer = setTimeout(() => {
      this.saveTimer = null;
      const data = {
        values: Object.fromEntries(this.values),
        sets: Object.fromEntries([...this.sets].map(([key, value]) => [key, [...value]])),
        expires: Object.fromEntries(this.expires)
      };
      fs.mkdirSync(path.dirname(path.resolve(this.file)), { recursive: true });
      const temp = `${this.file}.tmp`;
      fs.writeFileSync(temp, JSON.stringify(data));
      fs.renameSync(temp, this.file);
    }, 500);
    this.saveTimer.unref?.();
  }
}

function createStore(config) {
  if (config.upstashUrl && config.upstashToken) return new UpstashStore(config.upstashUrl, config.upstashToken);
  return new MemoryStore(config.accountsFile || null);
}

module.exports = { createStore, UpstashStore, MemoryStore };
