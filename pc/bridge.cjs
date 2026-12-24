'use strict';
const http = require('node:http');
const os = require('node:os');
const fs = require('node:fs');
const path = require('node:path');
const {spawn} = require('node:child_process');
const key = fs.readFileSync(path.join(__dirname,'link.key'),'utf8').trim();
if (!/^[a-f0-9]{48}$/.test(key)) throw new Error('Invalid build key');
const port = 37841;
let lastBell = 0;
function status() {
  return {name:'JimBot',v:1, ram:Math.round(100*(1-os.freemem()/os.totalmem())),
    minutes:Math.floor(os.uptime()/60)};
}
function bell() {
  return new Promise(resolve => {
    const p=spawn(path.join(process.env.SystemRoot,'System32','WindowsPowerShell','v1.0','powershell.exe'),
      ['-NoProfile','-NonInteractive','-Command',
       "$ErrorActionPreference='Stop'; [System.Media.SystemSounds]::Asterisk.Play(); Start-Sleep -Milliseconds 850"],
      {windowsHide:true,stdio:'ignore',timeout:4500});
    p.on('error',()=>resolve(false));
    p.on('exit',n=>resolve(n===0));
  });
}
function makeServer(play = bell, route = require('./session.cjs').controller()) {
  return http.createServer({requestTimeout:3000,headersTimeout:3000,maxHeaderSize:4096},async (req,res)=>{
    function send(code,obj) {
      res.writeHead(code,{'Content-Type':'application/json','Cache-Control':'no-store','Connection':'close'});
      res.end(JSON.stringify(obj));
    }
    if(req.headers['x-jimbot']!==key || req.headers.origin) return send(403,{error:'denied'});
    if(req.url.startsWith('/v2/')){
      try{return await route(req,send)}
      catch{return send(502,{error:'codexUnavailable'})}
    }
    if(req.url==='/v1/status' && req.method==='GET') return send(200,status());
    if(req.url!=='/v1/bell' || req.method!=='POST') return send(404,{error:'unknown'});
    if(Date.now()-lastBell<5000) return send(429,{error:'wait'});
    lastBell=Date.now();
    if(!await play()) return send(503,{error:'audio'});
    send(200,{...status(),bell:true});
  });
}
if(require.main===module){
  const server=makeServer();
  server.on('error',e=>{console.error('Watdex: '+e.code);process.exitCode=1});
  server.listen(port,'127.0.0.1',()=>console.log('Watdex ready. Press Ctrl+C to stop.'));
}
module.exports={makeServer};
