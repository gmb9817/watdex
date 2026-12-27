package dev.jimbot.watch;

import java.io.*;
import java.net.*;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.*;
import java.util.*;
import java.util.concurrent.*;
import org.json.*;

// Stateless MCP Streamable HTTP. No SSE stream, polling or LAN listener.
final class WatchMcp implements AutoCloseable {
    interface Actions { String apply(Action action) throws Exception; }
    static final class Action {
        final boolean alarm;
        final String title;
        final ZonedDateTime start,end;
        Action(String name,JSONObject args,Clock clock) throws Exception {
            alarm="set_alarm".equals(name);
            if(!alarm&&!"add_calendar_event".equals(name))throw new IllegalArgumentException("Unknown tool");
            if(args.length()!=(alarm?2:3))throw new IllegalArgumentException("Check the tool arguments.");
            title=string(args,"title").trim();
            if(title.isEmpty()||title.length()>80||title.matches("(?s).*[\\p{Cntrl}\\p{Cf}].*"))
                throw new IllegalArgumentException("Use a short single-line title.");
            start=parse(args,"start",clock);
            if(!start.toInstant().isAfter(clock.instant()))throw new IllegalArgumentException("Time must be in the future.");
            if(alarm){
                ZonedDateTime now=ZonedDateTime.now(clock);
                LocalDate next=now.toLocalDate();
                if(!start.toLocalTime().isAfter(now.toLocalTime()))next=next.plusDays(1);
                if(!start.toLocalDate().equals(next))throw new IllegalArgumentException("Clock supports only the next occurrence of this time. Ask the user.");
                end=null;
            }else{
                end=parse(args,"end",clock);
                if(!end.isAfter(start))throw new IllegalArgumentException("End must follow start.");
            }
        }
        private static String string(JSONObject o,String k){
            if(!(o.opt(k) instanceof String))throw new IllegalArgumentException("Missing "+k);
            return (String)o.opt(k);
        }
        private static ZonedDateTime parse(JSONObject o,String key,Clock clock){
            String s=string(o,key);
            if(!s.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}"))throw new IllegalArgumentException("Use YYYY-MM-DDTHH:mm.");
            LocalDateTime local=LocalDateTime.parse(s);
            if(clock.getZone().getRules().getValidOffsets(local).size()!=1)
                throw new IllegalArgumentException("Ambiguous or nonexistent local time.");
            return local.atZone(clock.getZone());
        }
    }
    static JSONObject obj(Object... pairs) throws JSONException {
        JSONObject o=new JSONObject();
        for(int i=0;i<pairs.length;i+=2)o.put((String)pairs[i],pairs[i+1]);
        return o;
    }
    private static JSONObject tool(String name,String description,String... fields)throws JSONException{
        JSONObject props=obj();
        for(String key:fields)props.put(key,obj("type","string","description",key.equals("title")?
            "Short label, 1 to 80 characters":"Watch local time YYYY-MM-DDTHH:mm (24-hour)"));
        return obj("name",name,"description",description,"inputSchema",obj("type","object","properties",props,
            "required",new JSONArray(Arrays.asList(fields)),"additionalProperties",false));
    }
    private static JSONObject content(String text,boolean error)throws JSONException{
        return obj("content",new JSONArray().put(obj("type","text","text",text)),"isError",error);
    }
    private final Actions actions;
    private final String key;
    private final ServerSocket server;
    private final ExecutorService workers=Executors.newFixedThreadPool(3);
    private final Semaphore limit=new Semaphore(3);
    private final Set<Socket> clients=ConcurrentHashMap.newKeySet();
    WatchMcp(int port,String secret,Actions actions)throws IOException{
        this.actions=actions;key=secret;
        server=new ServerSocket();
        server.setReuseAddress(true);
        server.bind(new InetSocketAddress("127.0.0.1",port),4);
        new Thread(this::listen,"Watch MCP").start();
    }
    JSONObject config()throws JSONException{
        return obj("mcp_servers",obj("watch",obj("url","http://127.0.0.1:"+server.getLocalPort()+"/mcp",
            "http_headers",obj("X-Watdex",key),"tool_timeout_sec",90,"startup_timeout_sec",8)));
    }
    private void listen(){
        while(!server.isClosed()){
            try{
                Socket s=server.accept();
                if(!limit.tryAcquire()){s.close();continue;}
                clients.add(s);
                try{workers.execute(()->{
                    try(Socket client=s){serve(client);}catch(Exception ignored){}
                    finally{clients.remove(s);limit.release();}
                });}catch(RejectedExecutionException e){s.close();return;}
            }catch(IOException e){return;}
        }
    }
    public void close(){
        try{server.close();}catch(IOException ignored){}
        for(Socket s:clients)try{s.close();}catch(IOException ignored){}
        workers.shutdownNow();
    }
    private void serve(Socket s)throws Exception{
        s.setSoTimeout(3500);
        InputStream in=new BufferedInputStream(s.getInputStream());
        byte[] h=new byte[8192];int n=0;
        while(n<h.length){
            int b=in.read();if(b<0)return;h[n++]=(byte)b;
            if(n>=4&&h[n-4]==13&&h[n-3]==10&&h[n-2]==13&&h[n-1]==10)break;
        }
        if(n==h.length)return;
        String[] lines=new String(h,0,n,StandardCharsets.US_ASCII).split("\r\n");
        Map<String,String> headers=new HashMap<>();
        for(int i=1;i<lines.length;i++){
            int p=lines[i].indexOf(':');
            if(p<=0||headers.put(lines[i].substring(0,p).trim().toLowerCase(Locale.ROOT),lines[i].substring(p+1).trim())!=null)
                {reply(s,"400 Bad Request",null);return;}
        }
        if(headers.containsKey("origin")||!("127.0.0.1:"+server.getLocalPort()).equals(headers.get("host"))||
           !MessageDigest.isEqual(key.getBytes(StandardCharsets.UTF_8),headers.getOrDefault("x-watdex","").getBytes(StandardCharsets.UTF_8))){
            reply(s,"403 Forbidden",null);return;
        }
        if(!"POST /mcp HTTP/1.1".equals(lines[0])){reply(s,"405 Method Not Allowed",null);return;}
        if(headers.containsKey("transfer-encoding")||!"application/json".equalsIgnoreCase(headers.getOrDefault("content-type","").split(";",2)[0].trim())||
           !headers.getOrDefault("content-length","").matches("[0-9]{1,5}")){reply(s,"400 Bad Request",null);return;}
        int len=Integer.parseInt(headers.get("content-length"));
        if(len>16384){reply(s,"413 Payload Too Large",null);return;}
        byte[] body=new byte[len];new DataInputStream(in).readFully(body);
        JSONObject result;
        try{result=dispatch(new JSONObject(new String(body,StandardCharsets.UTF_8)));}
        catch(JSONException e){reply(s,"400 Bad Request",null);return;}
        reply(s,result==null?"202 Accepted":"200 OK",result);
    }
    private void reply(Socket s,String status,JSONObject message)throws IOException{
        byte[] data=message==null?new byte[0]:message.toString().getBytes(StandardCharsets.UTF_8);
        OutputStream out=s.getOutputStream();
        out.write(("HTTP/1.1 "+status+"\r\nContent-Type: application/json\r\nConnection: close\r\nContent-Length: "+data.length+"\r\n\r\n").getBytes(StandardCharsets.US_ASCII));
        out.write(data);out.flush();
    }
    private JSONObject dispatch(JSONObject req)throws JSONException{
        if(!"2.0".equals(req.optString("jsonrpc")))throw new JSONException("RPC version");
        if(!req.has("id"))return null;
        Object id=req.get("id");
        if(!(id instanceof Number||id instanceof String))throw new JSONException("RPC id");
        JSONObject out=obj("jsonrpc","2.0","id",id),params=req.optJSONObject("params");
        switch(req.getString("method")){
            case "initialize":
                String v=params==null?"":params.optString("protocolVersion");
                if(!Arrays.asList("2025-03-26","2025-06-18","2025-11-25").contains(v))v="2025-06-18";
                return out.put("result",obj("protocolVersion",v,"capabilities",obj("tools",obj()),
                    "serverInfo",obj("name","watch","version","0.9.2")));
            case "ping":return out.put("result",obj());
            case "tools/list":
                return out.put("result",obj("tools",new JSONArray()
                    .put(tool("watch_time","Get watch date, local time and time zone. Use before scheduling."))
                    .put(tool("add_calendar_event","Add a future event to the selected calendar or open the calendar editor. Check response for save status.","title","start","end"))
                    .put(tool("set_alarm","Request a one-time Clock alarm for the next occurrence only. Dispatch does not confirm it was saved.","title","start"))));
            case "tools/call":
                try{
                    String name=params.getString("name");
                    if("watch_time".equals(name))return out.put("result",content(ZonedDateTime.now().toString(),false));
                    Action action=new Action(name,params.getJSONObject("arguments"),Clock.systemDefaultZone());
                    return out.put("result",content(actions.apply(action),false));
                }catch(DateTimeException e){return out.put("result",content("Invalid local date or time.",true));}
                catch(IllegalArgumentException e){return out.put("result",content(e.getMessage(),true));}
                catch(Exception e){return out.put("result",content("Could not verify completion. Do not retry automatically.",true));}
            default:return out.put("error",obj("code",-32601,"message","Method not found"));
        }
    }
}
