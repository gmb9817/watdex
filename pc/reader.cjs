'use strict';
const {spawn}=require('node:child_process');
const readline=require('node:readline');
const path=require('node:path'),fs=require('node:fs');
function executable(){
 if(process.env.CODEX_PATH&&path.isAbsolute(process.env.CODEX_PATH))return process.env.CODEX_PATH;
 if(process.platform!=="win32")return "codex";
 const paths=(process.env.PATH||'').split(path.delimiter).filter(p=>path.isAbsolute(p));
 const desktop=paths.find(p=>/OpenAI\.Codex_[^\\/]+[\\/]app[\\/]resources[\\/]?$/i.test(p)&&fs.existsSync(path.join(p,'codex.exe')));
 if(desktop)return path.join(desktop,'codex.exe');
 const root=path.join(process.env.LOCALAPPDATA||'','OpenAI','Codex','bin');
 if(fs.existsSync(root)){
   const candidates=fs.readdirSync(root,{withFileTypes:true}).filter(d=>d.isDirectory())
    .map(d=>path.join(root,d.name,'codex.exe')).filter(f=>fs.existsSync(f))
    .sort((a,b)=>fs.statSync(b).mtimeMs-fs.statSync(a).mtimeMs);
   if(candidates.length)return candidates[0];
 }
 return 'codex.exe';
}
const uuid=/^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i;
function cleanEnv(){
 const env={...process.env};
 for(const k of Object.keys(env)) if(/API_KEY|SECRET|PASSWORD|TOKEN|CREDENTIAL/i.test(k))delete env[k];
 return env;
}
function rpc(method,params){
 return new Promise((resolve,reject)=>{
   const child=spawn(executable(),['app-server','--forced-login-method','chatgpt','--stdio'],
     {env:cleanEnv(),shell:false,windowsHide:true,stdio:['pipe','pipe','ignore']});
   let done=false;
   function end(err,result){
     if(done)return;done=true;clearTimeout(timer);child.stdin.end();
     if(child.exitCode===null)child.kill();
     if(err)reject(new Error('codexUnavailable'));else resolve(result);
   }
   const timer=setTimeout(()=>end(true),14000);
   child.once('error',()=>end(true));child.once('exit',()=>end(true));
   child.stdin.on('error',()=>end(true));
   function send(id,method,params){child.stdin.write(JSON.stringify({id,method,params})+'\n')}
   const lines=readline.createInterface({input:child.stdout});
   lines.on('line',line=>{
     if(done)return;
     try{
       const msg=JSON.parse(line);
       if(msg.id===undefined)return;
       if(msg.error||msg.method)return end(true);
       if(msg.id===1){send(undefined,'initialized',{});send(2,method,params);}
       if(msg.id===2)end(false,msg.result);
     }catch{end(true)}
   });
   send(1,'initialize',{clientInfo:{name:'watdex',title:'Watdex',version:'0.8.2'}});
 });
}
function brief(s,n){
 const str=Array.from(String(s||'').replace(/\[([^\]]+)\]\([^)]+\)/g,'$1').replace(/\s+/g,' ').trim());
 return str.length>n?str.slice(0,n-1).join('')+'…':str.join('');
}
async function recent(){
 const list=await rpc('thread/list',{archived:false,currentAccountOnly:true,useStateDbOnly:true,sortKey:'updated_at',limit:12});
 return list.data.filter(t=>uuid.test(t.id)&&!t.ephemeral).map(t=>({
    id:t.id,title:brief(t.name||t.preview||'제목 없는 작업',55),updated:t.updatedAt
 }));
}
async function latest(id){
 if(!uuid.test(id))throw Error('invalid');
 const turns=await rpc('thread/turns/list',{threadId:id,limit:3,itemsView:'summary',sortDirection:'desc'});
 const last=turns.data[0];
 const answer=last?.items?.filter(i=>i.type==='agentMessage'&&i.text).at(-1);
 const previous=turns.data.slice(1).map(t=>{
   const user=t.items?.find(i=>i.type==='userMessage');
   const question=user?.content?.filter(i=>i.type==='text').map(i=>i.text).join(' ');
   const reply=t.items?.filter(i=>i.type==='agentMessage'&&i.text).at(-1);
   return {question:brief(question,120),answer:brief(reply?.text,420)};
 }).filter(t=>t.answer);
 return {state:last?.status||'unknown',summary:brief(answer?.text,850),previous};
}
module.exports={recent,latest,cleanEnv,uuid,executable};
