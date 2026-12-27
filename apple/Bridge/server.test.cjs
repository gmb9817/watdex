'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const {once} = require('node:events');
const {randomUUID} = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const https = require('node:https');
const {createBridge, privateIP} = require('./server.cjs');
const {Job, startIsolated} = require('./codex.cjs');

async function fixture(t, options = {}) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'watdex-test-'));
  const {server, code} = createBridge({...options, root});
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => {
    server.close();
    fs.rmSync(root, {recursive: true, force: true});
  });
  const ca = fs.readFileSync(path.join(root, 'server.pem'));
  const post = (route, body = {}, token, headers = {}) => new Promise((resolve, reject) => {
    const req = https.request({
      hostname:'127.0.0.1', port:server.address().port, path:'/' + route, method:'POST', ca,
      servername:'Watdex', agent:false,
      headers:{'Content-Type':'application/json', ...(token ? {authorization:'Bearer ' + token} : {}), ...headers}
    }, res => {
      let data = '';
      res.setEncoding('utf8');
      res.on('data', chunk => { data += chunk; });
      res.on('end', () => resolve({status:res.statusCode, data:JSON.parse(data)}));
    });
    req.once('error', reject);
    req.end(JSON.stringify(body));
  });
  return {root, post, code, pair:async () => (await post('pair', {code})).data.token};
}

test('LAN addresses only, no wildcard or public bind', () => {
  for (const s of ['192.168.1.1', '172.16.0.1', '10.0.0.2']) assert.ok(privateIP(s));
  for (const s of ['127.0.0.1','0.0.0.0','8.8.8.8','172.32.1.1','10.0.256.1']) assert.ok(!privateIP(s));
});

test('one-time pairing, browser denial, protected laptop endpoints and revocation', async t => {
  const {root, post, pair, code} = await fixture(t);
  for (const route of ['status','start','account','login','bell','poll','cancel','v2/recent','v2/queue','v2/read']) {
    assert.equal((await post(route, {}, 'wrong')).status, 403);
  }
  assert.equal((await post('pair', {code}, null, {origin:'https://example.com'})).status, 403);
  const token = await pair();
  assert.match(token, /^[a-f0-9]{64}$/);
  assert.equal((await post('pair', {code})).status, 403);
  assert.equal((await post('status', {}, token)).status, 200);
  assert.equal((await post('v2/pair', {}, token)).status, 404);
  assert.equal((await post('start', {mode:'shell',id:randomUUID()}, token)).status, 400);
  assert.equal((await post('poll', {id:randomUUID()}, token)).status, 410);
  assert.equal((await post('cancel', {id:'not-an-id'}, token)).status, 400);
  fs.unlinkSync(path.join(root,'device'));
  assert.equal((await post('status', {}, token)).status, 403);
});

test('new pairing closes after five incorrect codes', async t => {
  const {post, code} = await fixture(t);
  for (let i=0;i<5;i++) assert.equal((await post('pair', {code:'000000'})).data.error, 'code');
  assert.equal((await post('pair', {code})).data.error, 'expired');
});

test('laptop queue and locate require explicit confirmation, scoped refs and replay protection', async t => {
  let rings = 0;
  const queued = [], id = randomUUID();
  const source = {
    recent:async () => [{id, title:'Test', updated:120}],
    latest:async key => ({state:'completed', summary:key===id?'answer':'wrong', previous:[]})
  };
  const {post, pair} = await fixture(t, {source, enqueue:async (...args) => queued.push(args), play:async () => { rings++; }});
  const token = await pair();
  const {ref} = (await post('v2/recent', {}, token)).data.items[0];
  assert.notEqual(ref,id);
  assert.equal((await post('v2/read', {ref:id}, token)).status, 410);
  assert.equal((await post('v2/read', {ref}, token)).data.summary, 'answer');
  const input = {ref, message:'작업 테스트', requestId:randomUUID()};
  assert.equal((await post('v2/queue', input, token)).status, 400);
  input.confirmed = true;
  assert.equal((await post('v2/queue', input, token)).data.queued, true);
  assert.equal((await post('v2/queue', input, token)).status, 409);
  assert.equal((await post('v2/queue', {...input, requestId:input.requestId.toUpperCase()}, token)).status, 409);
  assert.equal((await post('v2/queue', {...input, requestId:[input.requestId]}, token)).status, 400);
  assert.deepEqual(queued, [[id, input.message]]);
  assert.equal((await post('bell', {}, token)).status, 400);
  assert.equal((await post('bell', {confirmed:true}, token)).data.bell, true);
  assert.equal((await post('bell', {confirmed:true}, token)).status, 429);
  assert.equal(rings, 1);
});

test('revoking a watch while refreshing the task list prevents queue submission', async t => {
  const id = randomUUID(), queued = [];
  let revoke = false;
  const source = {
    recent: async () => {
      if (revoke) fs.unlinkSync(path.join(root, 'device'));
      return [{id, title:'Local fixture', updated:120}];
    }
  };
  const {root, post, pair} = await fixture(t, {source, enqueue:async (...args) => queued.push(args)});
  const token = await pair();
  const {ref} = (await post('v2/recent', {}, token)).data.items[0];
  revoke = true;
  const result = await post('v2/queue', {ref, message:'test', confirmed:true, requestId:randomUUID()}, token);
  assert.deepEqual(queued, []);
  assert.deepEqual(result, {status:403, data:{error:'pair'}});
});

test('revocation during a laptop read suppresses the pending reply', async t => {
  const source = {
    recent: async () => [{id:randomUUID(), title:'Local fixture', updated:120}],
    latest: async () => {
      fs.unlinkSync(path.join(root, 'device'));
      return {summary:'private fixture', previous:[], state:'completed'};
    }
  };
  const {root, post, pair} = await fixture(t, {source});
  const token = await pair();
  const {ref} = (await post('v2/recent', {}, token)).data.items[0];
  assert.deepEqual(await post('v2/read', {ref}, token), {status:403, data:{error:'pair'}});
});

class Client {
  constructor(_, emit) { this.emit = emit; this.sent = []; }
  connect() { return true; }
  async call(method, params) {
    if (method === 'thread/start') {
      this.options = params;
      return {thread:{ephemeral:true, id:randomUUID()}, isolatedDynamicTools:true, sandbox:{type:'readOnly'}, approvalPolicy:'never'};
    }
    if (method === 'turn/start') this.turn = params;
  }
  send(m) { this.sent.push(m); }
  close() { this.emit({method:'closed'}); }
}

test('chat cannot inherit tools and a missing isolation guarantee fails closed', async () => {
  const client = new Client();
  for (const mode of ['chat','edit','files']) {
    await startIsolated(client,mode);
    assert.equal(client.options.isolatedDynamicTools, true);
    assert.deepEqual(client.options.environments, []);
    assert.equal(client.options.sandbox, 'read-only');
    assert.deepEqual(client.options.dynamicTools.map(t=>t.name),
      mode === 'files' ? ['list_watch_files','read_watch_file','write_watch_file'] : []);
  }
  await assert.rejects(startIsolated({call:async () => ({})},'chat'), /isolation/);
});

test('only one job per request id, cancel persists and poll never restarts work', async t => {
  let starts = 0;
  const {post, pair} = await fixture(t, {Client:class extends Client { connect() { starts++; return true; } }});
  const token = await pair();
  const body = {id:randomUUID(), question:'test', mode:'chat', history:[]};
  assert.equal((await post('start', body, token)).status, 200);
  assert.equal((await post('start', body, token)).status, 200);
  assert.equal((await post('start', {...body, id:body.id.toUpperCase()}, token)).status, 200);
  assert.equal(starts, 1);
  assert.equal((await post('cancel', {id:body.id}, token)).data.error, 'cancelled');
  assert.equal((await post('poll', {id:body.id}, token)).data.done, true);
  assert.equal(starts, 1);
});

test('a cancellation arriving ahead of a slow start never launches Codex', async t => {
  let starts = 0;
  const {post, pair} = await fixture(t, {Client:class extends Client { connect() { starts++; return true; } }});
  const token = await pair(), id = randomUUID();
  await post('cancel', {id}, token);
  const reply = await post('start', {id, question:'late request', mode:'chat', history:[]}, token);
  assert.equal(starts, 0);
  assert.equal(reply.data.error, 'cancelled');
  assert.equal((await post('poll', {id}, token)).data.done, true);
});

test('only scoped calls can request watch files and a completed answer replaces streaming text', async t => {
  const job = new Job('.', {question:'test', mode:'files', history:[]}, Client);
  t.after(() => job.finish('cancelled'));
  await new Promise(resolve => setImmediate(resolve));
  const threadId = job.thread;
  job.receive({method:'item/tool/call', id:10, params:{threadId, tool:'shell'}});
  assert.equal(job.client.sent[0].error.code,-32601);
  job.receive({method:'item/tool/call', id:11, params:{threadId, tool:'list_watch_files', arguments:{}}});
  const {tool} = await job.poll();
  assert.equal(tool.name, 'list_watch_files');
  const result = {id:tool.id, output:'{"files":[]}', success:true};
  job.toolResult(result);
  job.toolResult(result);
  assert.equal(job.client.sent.length, 2);
  job.receive({method:'item/agentMessage/delta', params:{threadId, itemId:'first',delta:'partial'}});
  assert.equal((await job.poll()).text, 'partial');
  job.receive({method:'turn/completed',params:{threadId,turn:{status:'completed',items:[{type:'agentMessage',text:'done'}]}}});
  assert.equal((await job.poll()).text, 'done');
  assert.equal((await job.poll()).done, true);
});
