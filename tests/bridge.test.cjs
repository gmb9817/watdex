const test=require('node:test'),assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const {makeServer}=require('../pc/bridge.cjs');
const headers={'X-JimBot':fs.readFileSync(path.join(__dirname,'../pc/link.key'),'utf8').trim()};
test('Loopback, request key, two allowed actions, confirmation path and cooldown',async t=>{
 let count=0;
 const srv=makeServer(async()=>{count++;return true});
 await new Promise(resolve=>srv.listen(0,'127.0.0.1',resolve));
 t.after(()=>srv.close());
 const base='http://127.0.0.1:'+srv.address().port+'/v1/';
 assert.equal((await fetch(base+'status')).status,403);
 assert.equal((await fetch(base+'bell',{headers})).status,404);
 assert.equal((await fetch(base+'unknown',{headers})).status,404);
 const json=await (await fetch(base+'status',{headers})).json();
 assert.equal(json.name,'JimBot');assert.ok(json.ram>=0&&json.ram<=100);
 assert.equal((await fetch(base+'bell',{headers,method:'POST'})).status,200);
 assert.equal((await fetch(base+'bell',{headers,method:'POST'})).status,429);
 assert.equal(count,1);
});
test('Only paired requests, scoped read, confirmation and no duplicate queueing',async t=>{
 const {controller}=require('../pc/session.cjs');
 const id=require('node:crypto').randomUUID(), queue=[];
 const source={recent:async()=>[{id,title:'테스트',updated:12345}],latest:async()=>({summary:'테스트 완료',state:'completed'})};
 const server=makeServer(null,controller(source,async(...a)=>queue.push(a),x=>x==='test'));
 await new Promise(r=>server.listen(0,'127.0.0.1',r));t.after(()=>server.close());
 const post=(op,data,auth=true)=>fetch('http://127.0.0.1:'+server.address().port+'/v2/'+op,
   {method:'POST',headers:{...headers,'x-jimbot-device':auth?'test':'no'},body:JSON.stringify(data)});
 assert.equal((await post('recent',{},false)).status,403);
 const first=(await (await post('recent',{})).json()).items[0];
 assert.ok(first.ref && !first.id);
 assert.equal((await post('read',{ref:id})).status,410);
 assert.equal((await (await post('read',first)).json()).summary,'테스트 완료');
 const input={ref:first.ref,message:'테스트만 합니다',requestId:require('node:crypto').randomUUID()};
 assert.equal((await post('queue',input)).status,400);assert.equal(queue.length,0);
 input.confirmed=true;
 assert.equal((await post('queue',input)).status,200);
 assert.equal((await post('queue',input)).status,409);
 assert.deepEqual(queue,[[id,input.message]]);
});
