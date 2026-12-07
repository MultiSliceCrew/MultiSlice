'use strict';

const crypto = require('crypto');

const NAME_PATTERN = /^[A-Za-z0-9_]{3,20}$/;
const TOKEN_SECONDS = 60 * 60 * 24 * 60;
const ATTEMPT_WINDOW_MS = 60000;
const MAX_ATTEMPTS = 8;

function scrypt(password, salt) {
  return new Promise((resolve, reject) => {
    crypto.scrypt(password, salt, 32, { N: 16384, r: 8, p: 1 }, (error, key) => (error ? reject(error) : resolve(key.toString('base64'))));
  });
}

function publicAccount(account) {
  return {
    name: account.name,
    created: account.created,
    matches: account.matches || 0,
    wins: account.wins || 0,
    bestScore: account.bestScore || 0,
    totalScore: account.totalScore || 0,
    bestAccuracy: account.bestAccuracy || 0
  };
}

class AccountError extends Error {
  constructor(code, message) {
    super(message);
    this.code = code;
  }
}

class Accounts {
  constructor(store, log = () => {}) {
    this.store = store;
    this.log = log;
    this.names = new Set();
    this.ready = this.loadNames();
  }

  async loadNames() {
    try {
      const names = await this.store.members('ms:accounts');
      for (const name of names || []) this.names.add(String(name).toLowerCase());
      this.log(`[a] ${this.names.size} accounts (${this.store.kind})`);
    } catch (error) {
      this.log(`[a] could not load account names: ${error.message}`);
    }
  }

  reserved(name) {
    return this.names.has(String(name).toLowerCase());
  }

  validName(name) {
    return typeof name === 'string' && NAME_PATTERN.test(name);
  }

  async read(key) {
    const raw = await this.store.get(`ms:account:${key}`);
    if (!raw) return null;
    try {
      return typeof raw === 'string' ? JSON.parse(raw) : raw;
    } catch (error) {
      return null;
    }
  }

  async write(account) {
    await this.store.set(`ms:account:${account.name.toLowerCase()}`, JSON.stringify(account));
  }

  async issueToken(key) {
    const token = crypto.randomBytes(24).toString('base64url');
    await this.store.set(`ms:token:${token}`, key, TOKEN_SECONDS);
    return token;
  }

  async register(name, password) {
    await this.ready;
    if (!this.validName(name)) throw new AccountError('account_name', 'Names use 3 to 20 letters, numbers or _.');
    if (typeof password !== 'string' || password.length < 6 || password.length > 64) throw new AccountError('account_password', 'Passwords need 6 to 64 characters.');
    const key = name.toLowerCase();
    const salt = crypto.randomBytes(16).toString('base64');
    const account = { name, salt, hash: await scrypt(password, salt), created: Date.now(), lastLogin: Date.now(), matches: 0, wins: 0, bestScore: 0, totalScore: 0, bestAccuracy: 0 };
    if (!(await this.store.setNew(`ms:account:${key}`, JSON.stringify(account)))) throw new AccountError('account_taken', 'That name already has an account.');
    await this.store.addToSet('ms:accounts', key);
    this.names.add(key);
    this.log(`[a] ${name} created an account`);
    return { account, token: await this.issueToken(key) };
  }

  async login(name, password) {
    await this.ready;
    const key = typeof name === 'string' ? name.toLowerCase() : '';
    const account = key.length > 0 ? await this.read(key) : null;
    if (!account || typeof password !== 'string') throw new AccountError('account_login', 'Wrong name or password.');
    const hash = Buffer.from(await scrypt(password, account.salt));
    const stored = Buffer.from(account.hash);
    if (hash.length !== stored.length || !crypto.timingSafeEqual(hash, stored)) throw new AccountError('account_login', 'Wrong name or password.');
    account.lastLogin = Date.now();
    await this.write(account);
    return { account, token: await this.issueToken(key) };
  }

  async resume(token) {
    await this.ready;
    if (typeof token !== 'string' || token.length < 10 || token.length > 80) throw new AccountError('account_expired', 'Please log in again.');
    const key = await this.store.get(`ms:token:${token}`);
    const account = key ? await this.read(String(key)) : null;
    if (!account) throw new AccountError('account_expired', 'Please log in again.');
    account.lastLogin = Date.now();
    await this.write(account);
    return { account, token };
  }

  async logout(token) {
    if (typeof token === 'string' && token.length > 0) await this.store.del(`ms:token:${token}`);
  }

  async changePassword(name, oldPassword, newPassword) {
    if (typeof newPassword !== 'string' || newPassword.length < 6 || newPassword.length > 64) throw new AccountError('account_password', 'Passwords need 6 to 64 characters.');
    const { account } = await this.login(name, oldPassword);
    account.salt = crypto.randomBytes(16).toString('base64');
    account.hash = await scrypt(newPassword, account.salt);
    await this.write(account);
    return account;
  }

  async profile(name) {
    const account = await this.read(String(name).toLowerCase());
    return account ? publicAccount(account) : null;
  }

  async recordMatch(name, result) {
    const account = await this.read(name.toLowerCase());
    if (!account) return null;
    account.matches = (account.matches || 0) + 1;
    if (result.won) account.wins = (account.wins || 0) + 1;
    account.totalScore = (account.totalScore || 0) + Math.max(0, result.score);
    account.bestScore = Math.max(account.bestScore || 0, result.score);
    account.bestAccuracy = Math.max(account.bestAccuracy || 0, result.accuracy);
    await this.write(account);
    return publicAccount(account);
  }

  allow(client) {
    const now = Date.now();
    const state = client.ext.accountAttempts || (client.ext.accountAttempts = { start: now, count: 0 });
    if (now - state.start > ATTEMPT_WINDOW_MS) {
      state.start = now;
      state.count = 0;
    }
    state.count++;
    return state.count <= MAX_ATTEMPTS;
  }
}

module.exports = { Accounts, AccountError, publicAccount };
