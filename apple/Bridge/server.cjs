'use strict';
const crypto = require('node:crypto');
const https = require('node:https');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const {execFile, execFileSync} = require('node:child_process');
const {promisify} = require('node:util');
const {controller} = require('../../pc/session.cjs');
const {uuid} = require('../../pc/reader.cjs');
const {Codex, Job, validRequest} = require('./codex.cjs');

const store = path.resolve(__dirname, '../../.local/apple');
const port = 37842;
function privateIP(ip) {
  return /^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)/.test(ip) && require('node:net').isIPv4(ip);
}
function fingerprint(cert) {
  return new crypto.X509Certificate(cert).fingerprint256.replaceAll(':', '').toLowerCase();
}
function credentials(root) {
  fs.mkdirSync(root, {recursive: true, mode: 0o700});
  const cert = path.join(root, 'server.pem'), key = path.join(root, 'server.key');
  if (!fs.existsSync(cert) || !fs.existsSync(key)) {
    const gitSSL = path.join(process.env.ProgramFiles || 'C:\\Program Files', 'Git', 'usr', 'bin', 'openssl.exe');
    const ssl = process.platform === 'win32' && fs.existsSync(gitSSL) ? gitSSL : 'openssl';
    execFileSync(ssl, ['req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-sha256', '-days', '825',
      '-subj', '/CN=Watdex', '-keyout', key, '-out', cert], {stdio: 'ignore', timeout: 20000});
    fs.chmodSync(key, 0o600);
  }
  return {cert: fs.readFileSync(cert), key: fs.readFileSync(key), minVersion: 'TLSv1.2'};
}
function equal(input, expected) {
  return typeof input === 'string' && !!expected && Buffer.byteLength(input) === expected.length &&
    crypto.timingSafeEqual(Buffer.from(input), Buffer.from(expected));
}
async function playBell() {
  const run = promisify(execFile);
  const options = {windowsHide: true, timeout: 5000};
  if (process.platform === 'darwin') return run('/usr/bin/afplay', ['/System/Library/Sounds/Glass.aiff'], options);
  if (process.platform === 'win32') {
    return run(path.join(process.env.SystemRoot, 'System32/WindowsPowerShell/v1.0/powershell.exe'),
      ['-NoProfile', '-NonInteractive', '-Command',
        "$ErrorActionPreference='Stop'; [System.Media.SystemSounds]::Asterisk.Play(); Start-Sleep -Milliseconds 850"], options);
  }
  throw Error('audio');
}
function createBridge({root = store, pair = false, play = playBell, source, enqueue, Client = Codex} = {}) {
  const tls = credentials(root);
  const cwd = path.join(root, 'empty');
  fs.mkdirSync(cwd, {recursive: true, mode: 0o700});
  const device = path.join(root, 'device');
  let token = fs.existsSync(device) ? fs.readFileSync(device, 'utf8') : '';
  if (token && !/^[0-9a-f]{64}$/.test(token)) throw Error('invalidDevice');
  let code = (pair || !token) ? crypto.randomInt(100000, 1000000).toString() : '';
  const until = Date.now() + 5 * 60_000;
  let attempts = 5, bell = 0, checking = false, login, loginTimer;
  const jobs = new Map(), cancelled = new Map();
  const sessions = controller(source, enqueue, (_, headers) => authorized(headers.authorization));
  function endLogin() {
    clearTimeout(loginTimer);
    const current = login;
    login = null;
    current?.close();
  }
  function clearJobs() {
    for (const job of jobs.values()) job.finish('cancelled');
    jobs.clear();
    cancelled.clear();
    endLogin();
  }
  function authorized(header) {
    if (!equal(header, token && 'Bearer ' + token)) return false;
    // A separate --revoke invocation or re-pairing also invalidates an already running bridge.
    try {
      if (equal(fs.readFileSync(device, 'utf8'), token)) return true;
    } catch { /* Missing or unreadable registration. */ }
    token = '';
    clearJobs();
    return false;
  }
  function sweep() {
    const cutoff = Date.now() - 30 * 60_000;
    for (const [id, job] of jobs) {
      if (job.finished && job.finished < cutoff) jobs.delete(id);
    }
    for (const [id, when] of cancelled) if (when < cutoff) cancelled.delete(id);
  }
  const timer = setInterval(sweep, 60_000).unref();
  const server = https.createServer({...tls, requestTimeout: 15000, headersTimeout: 5000, maxHeaderSize: 4096},
    async (req, res) => {
      const send = (status, data) => {
        if (status === 200 && req.url !== '/pair' && !authorized(req.headers.authorization)) {
          status = 403;
          data = {error:'pair'};
        }
        res.writeHead(status, {'Content-Type': 'application/json', 'Cache-Control': 'no-store'});
        res.end(JSON.stringify(data));
      };
      const fail = (status, error) => send(status, {error});
      try {
        if (req.method !== 'POST' || req.headers.origin !== undefined ||
            req.headers['content-type'] !== 'application/json') return fail(403, 'denied');
        const route = req.url;
        if (route !== '/pair' && !authorized(req.headers.authorization)) return fail(403, 'pair');
        if (['/v2/recent', '/v2/read', '/v2/queue'].includes(route)) return await sessions(req, send);
        let raw = '';
        req.setEncoding('utf8');
        for await (const part of req) {
          raw += part;
          if (raw.length > (route === '/pair' ? 128 : 128000)) return fail(413, 'size');
        }
        let body;
        try { body = JSON.parse(raw); } catch { return fail(400, 'format'); }
        if (!body || typeof body !== 'object') return fail(400, 'format');
        if (route === '/pair') {
          if (!code || Date.now() > until || attempts-- <= 0) return fail(403, 'expired');
          if (!equal(body.code, code)) return fail(403, 'code');
          const next = crypto.randomBytes(32).toString('hex');
          fs.writeFileSync(device, next, {mode: 0o600});
          token = next;
          code = '';
          clearJobs();
          return send(200, {token});
        }
        if (!authorized(req.headers.authorization)) return fail(403, 'pair');
        if (route === '/status') {
          return send(200, {ram: Math.round(100 * (1 - os.freemem() / os.totalmem())), minutes: Math.floor(os.uptime() / 60)});
        }
        if (route === '/bell') {
          if (body.confirmed !== true) return fail(400, 'confirm');
          if (Date.now() - bell < 5000) return fail(429, 'wait');
          bell = Date.now();
          try { await play(); } catch { return fail(503, 'audio'); }
          return send(200, {bell: true});
        }
        if (route === '/account' || route === '/login') {
          if (checking) return fail(409, 'busy');
          checking = true;
          let client;
          try {
            client = new Client(cwd, m => {
              if (m.method === 'account/login/completed' && login === client) endLogin();
            });
            const loggedIn = await client.connect();
            if (!authorized(req.headers.authorization)) return fail(403, 'pair');
            if (loggedIn) endLogin();
            if (loggedIn || route === '/account') return send(200, {loggedIn});
            endLogin();
            const {verificationUrl, userCode} = await client.call('account/login/start', {type: 'chatgptDeviceCode'});
            if (!authorized(req.headers.authorization)) return fail(403, 'pair');
            const url = new URL(verificationUrl);
            if (url.protocol !== 'https:' || !['auth.openai.com', 'chatgpt.com'].includes(url.host) || url.username ||
                url.password || !userCode) return fail(502, 'login');
            login = client;
            loginTimer = setTimeout(endLogin, 15 * 60_000).unref();
            return send(200, {loggedIn, verificationUrl, userCode});
          } finally {
            if (client !== login) client?.close();
            checking = false;
          }
        }
        if (!['/start', '/poll', '/cancel'].includes(route)) return fail(404, 'unknown');
        if (typeof body.id !== 'string' || !uuid.test(body.id)) return fail(400, 'format');
        const id = body.id.toLowerCase();
        let job = jobs.get(id);
        // A small cancellation can arrive before a larger request on a different connection.
        if (!job && route === '/cancel') {
          cancelled.set(id, Date.now());
          if (cancelled.size > 100) cancelled.delete(cancelled.keys().next().value);
        }
        if (cancelled.has(id)) return send(200, {revision:0, text:'', done:true, error:'cancelled'});
        if (route === '/start' && !job) {
          if (!validRequest(body)) return fail(400, 'format');
          sweep();
          if (jobs.size >= 100 || [...jobs.values()].filter(j => !j.finished).length >= 3) return fail(409, 'busy');
          job = new Job(cwd, body, Client);
          jobs.set(id, job);
        }
        if (!job) return fail(410, 'missing');
        if (route === '/cancel') job.finish('cancelled');
        if (route === '/poll' && body.result) job.toolResult(body.result);
        return send(200, await job.poll(body.after));
      } catch { return fail(502, 'codexUnavailable'); }
    });
  server.on('close', () => { clearInterval(timer); clearJobs(); });
  return {server, code, pin: fingerprint(tls.cert)};
}

if (require.main === module) {
  const args = process.argv.slice(2);
  if (args.includes('--revoke')) {
    fs.rmSync(path.join(store, 'device'), {force: true});
    console.log('등록을 해제했습니다. 실행 중인 브리지는 종료해 주세요.');
  } else {
    const ips = Object.values(os.networkInterfaces()).flat().filter(n => n.family === 'IPv4' && !n.internal &&
      privateIP(n.address)).map(n => n.address);
    const host = args.find(x => x.startsWith('--host='))?.slice(7) || ips[0];
    if (!ips.includes(host)) throw Error('사설 Wi-Fi 주소를 확인하고 --host=192.168.x.x 로 실행해 주세요.');
    const {server, code, pin} = createBridge({pair: args.includes('--pair')});
    server.on('error', e => { console.error('Watdex:', e.code); process.exitCode = 1; });
    server.listen(port, host, () => {
      console.log('Watdex · Apple Watch\n워치에 입력할 주소  ' + host);
      console.log('워치와 대조할 지문  ' + pin.slice(0, 12).toUpperCase().match(/.{4}/g).join(' '));
      if (code) console.log('일회용 연결 코드   ' + code + '  (5분 이내, 5회 제한)');
      else console.log('등록된 워치만 허용합니다. 다시 연결하려면 종료 후 --pair 옵션을 사용하세요.');
      console.log('신뢰할 수 있는 Wi-Fi에서만 사용하세요. 종료는 Ctrl+C');
    });
  }
}
module.exports = {createBridge, privateIP};
