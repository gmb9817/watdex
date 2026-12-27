package dev.jimbot.watch;

import java.io.*;
import java.util.concurrent.*;
import okhttp3.*;
import org.json.*;

/** Exercises the watch request scope over a real, loopback-only Codex App Server. */
public final class PcReaderTest extends WebSocketListener {
    private final BlockingQueue<JSONObject> replies=new LinkedBlockingQueue<>();
    private final OkHttpClient client=new OkHttpClient.Builder().proxy(java.net.Proxy.NO_PROXY)
        .followRedirects(false).followSslRedirects(false).retryOnConnectionFailure(false).build();
    private final ChatScope scope=ChatScope.PC_READER;
    private WebSocket ws;
    private int id;

    @Override public void onMessage(WebSocket socket,String text){
        JSONObject msg=new JSONObject(text);
        if(msg.has("id")&&!msg.has("method"))replies.offer(msg);
    }
    @Override public void onFailure(WebSocket socket,Throwable error,Response response){
        replies.offer(new JSONObject().put("failure",error.getClass().getSimpleName()));
    }
    private JSONObject rpc(String method,JSONObject params)throws Exception{
        if(!scope.allows(method))throw new AssertionError(method);
        if(!ws.send(new JSONObject().put("id",++id).put("method",method).put("params",params).toString()))
            throw new IOException("Not connected");
        JSONObject msg=replies.poll(15,TimeUnit.SECONDS);
        if(msg==null||msg.optInt("id")!=id||!msg.has("result"))
            throw new IOException(method+" failed: "+(msg==null?"timeout":msg.optString("failure","RPC error")));
        return msg.getJSONObject("result");
    }
    private void verify(JSONObject fixture)throws Exception{
        for(String method:new String[]{"thread/resume","thread/start","turn/start","thread/delete",
                "turn/interrupt","fs/writeFile","account/read","thread/queue/add","thread/settings/update"})
            assert !scope.allows(method):method;
        JSONObject watch=ChatScope.WATCH.list(15,null,true);
        assert watch.getString("cwd").equals(ChatScope.WATCH_DIR);
        assert ChatScope.WATCH.visible(new JSONObject().put("id","w").put("cwd",ChatScope.WATCH_DIR));
        assert !scope.visible(new JSONObject().put("id","e").put("ephemeral",true));
        assert !scope.visible(new JSONObject().put("id","a").put("archived",true));
        assert !scope.visible(new JSONObject().put("id",JSONObject.NULL));
        assert scope.list(15,"next",true).getString("cursor").equals("next");
        assert ChatScope.turns("t","prior").getString("cursor").equals("prior");
        Request r=new Request.Builder().url("ws://127.0.0.1:"+fixture.getInt("port")+"/")
            .header("Authorization","Bearer "+fixture.getString("token")).build();
        ws=client.newWebSocket(r,this);
        rpc("initialize",new JSONObject().put("clientInfo",new JSONObject()
            .put("name","watdex").put("title","Watdex").put("version","0.10.0")));
        ws.send("{\"method\":\"initialized\",\"params\":{}}");
        JSONObject args=scope.list(15,null,true);
        assert args.getBoolean("currentAccountOnly")&&!args.has("cwd")&&!args.getBoolean("archived");
        JSONArray threads=rpc("thread/list",args).getJSONArray("data");
        assert threads.length()==1:"Expected one isolated conversation";
        JSONObject t=threads.getJSONObject(0);
        assert scope.visible(t)&&!ChatScope.WATCH.visible(t);
        String tid=t.getString("id");
        assert tid.equals(fixture.getString("id"));
        JSONObject info=rpc("thread/read",ChatScope.read(tid)).getJSONObject("thread");
        assert scope.visible(info)&&info.getString("id").equals(tid);
        JSONObject history=rpc("thread/turns/list",ChatScope.turns(tid,null));
        JSONArray rows=history.getJSONArray("data");
        assert rows.length()==1;
        JSONArray items=rows.getJSONObject(0).getJSONArray("items");
        String q="",a="";
        for(int n=0;n<items.length();n++){
            JSONObject item=items.getJSONObject(n);
            if("userMessage".equals(item.optString("type")))q=item.getJSONArray("content").getJSONObject(0).getString("text");
            if("agentMessage".equals(item.optString("type")))a=item.getString("text");
        }
        assert fixture.getString("question").equals(q)&&fixture.getString("answer").equals(a):"Incomplete turn";
        assert info.getString("preview").equals(q);
        // Export only the checked synthetic strings. No session IDs, project paths or profile data.
        if(fixture.has("output")){
            JSONObject clean=new JSONObject().put("id","sample").put("preview",q)
                .put("name","변경 사항 확인").put("status",new JSONObject().put("type","idle"));
            JSONArray cleanItems=new JSONArray()
                .put(new JSONObject().put("type","userMessage").put("content",new JSONArray()
                    .put(new JSONObject().put("type","text").put("text",q))))
                .put(new JSONObject().put("type","agentMessage").put("text",a));
            JSONObject result=new JSONObject()
                .put("thread/list",new JSONObject().put("data",new JSONArray().put(clean)))
                .put("thread/read",new JSONObject().put("thread",clean))
                .put("thread/turns/list",new JSONObject().put("data",new JSONArray()
                    .put(new JSONObject().put("status","completed").put("items",cleanItems))));
            java.nio.file.Files.writeString(java.nio.file.Path.of(fixture.getString("output")),result.toString(),
                java.nio.file.StandardOpenOption.CREATE_NEW);
        }
        System.out.println("PASS: PC list, ID, history, question and answer. Watch filter isolated. Mutations denied.");
    }
    public static void main(String[] args)throws Exception{
        if(!PcReaderTest.class.desiredAssertionStatus())throw new AssertionError("Run with -ea");
        PcReaderTest test=new PcReaderTest();
        try{
            test.verify(new JSONObject(new BufferedReader(new InputStreamReader(System.in,"UTF-8")).readLine()));
        }finally{
            if(test.ws!=null)test.ws.cancel();
            test.client.dispatcher().executorService().shutdownNow();
            test.client.connectionPool().evictAll();
        }
    }
}
