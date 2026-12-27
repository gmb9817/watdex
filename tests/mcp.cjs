// Run with compiled McpTest, a test-only org.json jar and an optional local Codex executable.
// The test creates an isolated ephemeral thread and calls MCP directly without a model prompt.
const {spawn}=require('node:child_process');
const {once}=require('node:events');
const {createInterface}=require('node:readline');
const {resolve}=require('node:path');
const fs=require('node:fs');
const assert=require('node:assert/strict');
const java=spawn(process.argv[2],['-ea','-cp',process.argv[3],'dev.jimbot.watch.McpTest'],{windowsHide:true,stdio:['pipe','pipe','inherit']});
let cli;
const timer=setTimeout(()=>{java.kill();cli?.kill();process.exitCode=1;},35000);
async function run(){
 const [line]=await once(createInterface({input:java.stdout}),'line');
 const config=JSON.parse(line);
 const {url,http_headers}=config.mcp_servers.watch;
 async function request(method,params={},headers={},status=200){
  const res=await fetch(url,{method:'POST',headers:{...http_headers,'Content-Type':'application/json',...headers},
    body:JSON.stringify({jsonrpc:'2.0',id:7,method,params})});
  assert.equal(res.status,status);
  if(status===200)return (await res.json()).result;
 }
 await request('tools/list',{}, {Origin:'https://example.org'},403);
 await request('tools/list',{}, {'X-Watdex':'bad'},403);
 assert.equal((await request('tools/list')).tools.length,3);
 assert.equal((await request('tools/call',{name:'set_alarm',arguments:{}})).isError,true);
 assert.equal((await request('tools/call',{name:'add_calendar_event',arguments:{title:'한글',start:'2039-12-24T15:00',end:'2039-12-24T16:00'}})).content[0].text,'mock dispatch');
 console.log('MCP validation, HTTP and mock calendar tests passed');
 if(!process.argv[4])return;
 const home=fs.mkdtempSync(resolve('.local/test-home-'));
 const env={...process.env,CODEX_HOME:home};
 for(const name of Object.keys(env))if(/API_KEY|ACCESS_TOKEN|AUTH_TOKEN|PASSWORD|SECRET/.test(name))delete env[name];
 cli=spawn(process.argv[4],['app-server','--stdio'],{env,windowsHide:true,stdio:['pipe','pipe','ignore']});
 const pending=new Map();
 const send=(method,params,id)=>cli.stdin.write(JSON.stringify({method,params,id})+'\n');
 const rpc=(method,params,id)=>new Promise((yes,no)=>{pending.set(id,{yes,no});send(method,params,id)});
 createInterface({input:cli.stdout}).on('line',line=>{
   const {id,result,error}=JSON.parse(line);
   if(error)pending.get(id)?.no(Error(error.message.slice(0,180)));
   else if(result)pending.get(id)?.yes(result);
 });
 await rpc('initialize',{clientInfo:{name:'watdex',title:'Watdex',version:'0.9.2'}},1);
 send('initialized',{});
 const {thread}=await rpc('thread/start',{config,ephemeral:true,approvalPolicy:'never',sandbox:'danger-full-access',cwd:home},2);
 const result=await rpc('mcpServer/tool/call',{threadId:thread.id,server:'watch',tool:'watch_time',arguments:{}},3);
 assert.match(result.content[0].text,/^\d{4}-\d\d-\d\dT/);
 console.log('Codex app-server -> Watch MCP watch_time passed');
}
run().catch(e=>{console.error(e);process.exitCode=1;}).finally(()=>{clearTimeout(timer);java.stdin.end();cli?.kill();});
