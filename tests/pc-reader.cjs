'use strict';
// Test only. Runs a stock App Server on loopback with an empty temporary profile.
// The only conversation follows openai/codex's app-server/tests/common/rollout.rs.
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const net = require('node:net');
const crypto = require('node:crypto');
const {spawn,spawnSync} = require('node:child_process');
const {once} = require('node:events');
const {setTimeout: delay} = require('node:timers/promises');
const [exe,java,classpath,output] = process.argv.slice(2);
if (!path.isAbsolute(exe) || !path.isAbsolute(java) || !classpath) throw Error('Pass Codex, Java and classpath');

async function run() {
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'watdex-pc-reader-'));
  const home=path.join(root,'profile'),cwd=path.join(root,'project');
  const env={HOME:home,USERPROFILE:home,CODEX_HOME:home,TEMP:root,TMP:root,
    SystemRoot:process.env.SystemRoot,PATH:process.env.PATH,LOCALAPPDATA:home,APPDATA:home};
  const opts={env,cwd,windowsHide:true};
  const token=crypto.randomBytes(32).toString('hex'), id=crypto.randomUUID();
  const timestamp=new Date().toISOString();
  const dir=path.join(home,'sessions',...timestamp.slice(0,10).split('-'));
  fs.mkdirSync(dir,{recursive:true});
  fs.mkdirSync(cwd);
  const file=path.join(dir,'rollout-'+timestamp.slice(0,19).replaceAll(':','-')+'-'+id+'.jsonl');
  const question='PC에서 어떤 파일을 바꿨어?';
  const answer='**테스트 프로젝트**에서 두 파일을 바꿨어.\n\n- `app.js`에 검색 기능을 추가했어.\n- `app.test.js`에 빈 검색어 테스트를 넣었어.';
  fs.writeFileSync(file,[
    {type:'session_meta',payload:{id,session_id:id,timestamp,cwd,source:'cli',originator:'codex',cli_version:'0.180.0',model_provider:'openai'}},
    {type:'response_item',payload:{type:'message',role:'user',content:[{type:'input_text',text:question}]}},
    {type:'event_msg',payload:{type:'user_message',message:question,images:[],local_images:[]}},
    {type:'response_item',payload:{type:'message',role:'assistant',content:[{type:'output_text',text:answer}]}},
    {type:'event_msg',payload:{type:'agent_message',message:answer}}
  ].map(o=>JSON.stringify({timestamp,...o})).join('\n')+'\n');
  const version=spawnSync(exe,['--version'],{...opts,encoding:'utf8'}).stdout.trim();
  const schemaDir=path.join(root,'schema');
  const schema=spawnSync(exe,['app-server','generate-json-schema','--experimental','--out',schemaDir],opts);
  if(schema.status!==0) throw Error('Could not generate the App Server schema');
  const remote=JSON.parse(fs.readFileSync(path.join(schemaDir,'ClientRequest.json'))).oneOf
    .map(x=>x.properties.method.enum[0]).filter(m=>m.startsWith('remoteControl/'));
  console.log(version, 'experimental RPCs:', remote.join(', '));
  // Query only the isolated host, never the user's desktop daemon. Do not enable or pair.
  if(remote.includes('remoteControl/status/read')){
    const probe=spawn(exe,['app-server','--listen','stdio://'],{...opts,stdio:['pipe','pipe','ignore']});
    const timeout=setTimeout(()=>probe.kill(),15000);
    const send=x=>probe.stdin.write(JSON.stringify(x)+'\n');
    let status;
    try{
      const lines=require('node:readline').createInterface({input:probe.stdout});
      send({method:'initialize',id:1,params:{clientInfo:{name:'watdex_test',version:'1'},capabilities:{experimentalApi:true}}});
      for await(const line of lines){
        const msg=JSON.parse(line);
        if(msg.error)throw Error('Remote status probe RPC error '+msg.error.code);
        if(msg.id===1){
          send({method:'initialized',params:{}});
          send({method:'remoteControl/status/read',id:2});
        }
        if(msg.id===2){status=msg.result.status;break;}
      }
    }finally{
      clearTimeout(timeout);
      if(probe.exitCode===null&&probe.signalCode===null){const end=once(probe,'exit');probe.kill();await end;}
    }
    if(!status)throw Error('Remote Control status unavailable');
    console.log('Isolated Remote Control host:',status);
  }
  const reservation=net.createServer();
  reservation.listen(0,'127.0.0.1');
  await once(reservation,'listening');
  const port=reservation.address().port;
  await new Promise(resolve=>reservation.close(resolve));
  const digest=crypto.createHash('sha256').update(token).digest('hex');
  const child=spawn(exe,['app-server','--listen','ws://127.0.0.1:'+port,
    '--ws-auth','capability-token','--ws-token-sha256',digest],{...opts,stdio:'ignore'});
  try {
    for(let i=0;;i++){
      if(child.exitCode!==null || i>=100) throw Error('Local App Server unavailable');
      const ready=await new Promise(resolve=>{
        const s=net.connect(port,'127.0.0.1');
        s.once('connect',()=>{s.destroy();resolve(true)});
        s.once('error',()=>resolve(false));
      });
      if(ready)break;
      await delay(100);
    }
    const check=spawnSync(java,['-ea','-cp',classpath,'dev.jimbot.watch.PcReaderTest'],{
      ...opts,encoding:'utf8',timeout:45000,input:JSON.stringify({port,token,id,question,answer,output:output||undefined})+'\n'
    });
    process.stdout.write(check.stdout||'');
    if(check.status!==0)throw Error(check.stderr||'Reader check failed');
  } finally {
    if(child.exitCode===null){const stopped=once(child,'exit');child.kill();await stopped;}
  }
}
run().catch(error=>{console.error(error.message);process.exitCode=1;});
