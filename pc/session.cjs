'use strict';
const crypto=require('node:crypto');
const fs=require('node:fs');
const path=require('node:path');
const {execFile}=require('node:child_process');
const {promisify}=require('node:util');
const run=promisify(execFile);
const reader=require('./reader.cjs');
const dataRoot=path.resolve(__dirname,'../.local/jimbot-local');
const deviceFile=path.join(dataRoot,'paired');
const unlockFile=path.join(dataRoot,'ticket');
const random=()=>crypto.randomBytes(32).toString('hex');
function newPairing(){
  fs.mkdirSync(dataRoot,{recursive:true});
  const ticket=random();
  fs.writeFileSync(unlockFile,ticket,{mode:0o600});
  return ticket;
}
function equal(a,b){
  return typeof a==='string'&&typeof b==='string'&&/^[a-f0-9]{64}$/.test(a)&&a.length===b.length&&
    /^[a-f0-9]{64}$/.test(b)&&crypto.timingSafeEqual(Buffer.from(a),Buffer.from(b));
}
function exchange(ticket){
  if(!fs.existsSync(unlockFile)||Date.now()-fs.statSync(unlockFile).mtimeMs>60000||
    !equal(ticket,fs.readFileSync(unlockFile,'utf8')))return null;
  fs.unlinkSync(unlockFile);
  const key=random();
  fs.writeFileSync(deviceFile,key,{mode:0o600});return key;
}
function allowed(token){return fs.existsSync(deviceFile)&&equal(token,fs.readFileSync(deviceFile,'utf8'))}
async function queue(id,message,authorized){
  const opts={windowsHide:true,env:reader.cleanEnv(),timeout:15000,maxBuffer:262144,shell:false};
  const bin=reader.executable();
  const auth=await run(bin,['login','status'],opts);
  if(!/Logged in (?:using|with) ChatGPT/i.test(auth.stdout+auth.stderr))throw Error('login');
  if(!authorized())return;
  await run(bin,['queue','--thread',id,'--message='+message],opts);
}
function controller(source=reader,enqueue,auth=allowed){
  let busy=false;
  const targets=new Map(),used=new Set();
  return async function handle(req,send){
    if(req.method!=='POST')return send(405,{error:'method'});
    const authorized=()=>auth(req.headers['x-jimbot-device'],req.headers);
    const denied=()=>send(403,{error:'pair'});
    if(req.url!=='/v2/pair'&&!authorized())return denied();
    let raw='';req.setEncoding('utf8');
    for await(const part of req){raw+=part;if(raw.length>8192)return send(413,{error:'size'});}
    let input;
    try{input=JSON.parse(raw)}catch{return send(400,{error:'format'})}
    if(!input||typeof input!=='object')return send(400,{error:'format'});
    if(req.url==='/v2/pair'){
      const key=exchange(input.ticket);return key?send(200,{key}):send(403,{error:'ticket'});
    }
    // Pairing can change while receiving the request or waiting for the CLI.
    if(!authorized())return denied();
    if(busy)return send(409,{error:'busy'});
    busy=true;
    try{
      if(req.url==='/v2/recent'){
        const list=await source.recent();
        if(!authorized())return denied();
        targets.clear();
        const items=list.map(t=>{
          const ref=random();targets.set(ref,{...t,until:Date.now()+15*60*1000});
          return {ref,title:t.title,updated:t.updated};
        });
        return send(200,{items});
      }
      const target=targets.get(input.ref);
      if(!target||target.until<Date.now()||!reader.uuid.test(target.id))return send(410,{error:'refresh'});
      if(req.url==='/v2/read'){
        const result=await source.latest(target.id);
        return authorized()?send(200,result):denied();
      }
      if(req.url!=='/v2/queue')return send(404,{error:'unknown'});
      if(input.confirmed!==true||typeof input.message!=='string'||!input.message.trim()||input.message.length>450||
         /[\x00-\x1f]/.test(input.message)||typeof input.requestId!=='string'||!reader.uuid.test(input.requestId))return send(400,{error:'confirm'});
      const requestId=input.requestId.toLowerCase();
      if(used.has(requestId))return send(409,{error:'duplicate'});
      const visible=await source.recent();
      if(!authorized())return denied();
      if(!visible.some(t=>t.id===target.id))return send(410,{error:'refresh'});
      used.add(requestId);
      if(used.size>100)used.delete(used.values().next().value);
      const submit=enqueue||((id,message)=>queue(id,message,authorized));
      await submit(target.id,input.message.trim());
      return authorized()?send(200,{queued:true}):denied();
    }finally{busy=false}
  };
}
module.exports={newPairing,controller,allowed};
