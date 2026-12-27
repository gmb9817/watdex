package dev.jimbot.watch;

import java.io.*;
import java.net.*;
import java.time.*;
import java.util.*;
import org.json.*;
import static dev.jimbot.watch.WatchMcp.obj;

public class McpTest {
    static final Clock now=Clock.fixed(Instant.parse("2026-12-23T12:00:00Z"),ZoneId.of("Asia/Seoul"));
    static void reject(String method,JSONObject args)throws Exception{
        try{new WatchMcp.Action(method,args,now);throw new AssertionError("accepted invalid schedule");}
        catch(IllegalArgumentException|DateTimeException expected){}
    }
    public static void main(String[] args)throws Exception{
        String alarm="set_alarm",event="add_calendar_event";
        JSONObject p=obj("title","출근","start","2026-12-24T07:30");
        assert new WatchMcp.Action(alarm,p,now).start.getHour()==7;
        reject(alarm,obj("title","past","start","2026-12-23T20:59"));
        reject(alarm,obj("title","later","start","2026-12-25T07:30"));
        reject(alarm,obj("title","later","start","2026-12-24T22:00"));
        reject(alarm,obj("title","x","start","2026-12-24T24:30"));
        reject(alarm,obj("title","","start","2026-12-24T08:00"));
        reject("unknown",p);
        reject(event,p);
        reject(event,p.put("end","2026-12-24T07:30"));
        assert !new WatchMcp.Action(event,p.put("end","2026-12-24T08:30"),now).alarm;
        reject(alarm,p);
        String key=UUID.randomUUID().toString();
        try(WatchMcp server=new WatchMcp(0,key,action->"mock dispatch")){
            JSONObject config=server.config();
            String url=config.getJSONObject("mcp_servers").getJSONObject("watch").getString("url");
            HttpURLConnection h=(HttpURLConnection)new URL(url).openConnection(Proxy.NO_PROXY);
            assert h.getResponseCode()==403;
            h.disconnect();
            System.out.println(config);
            System.in.read();
        }
    }
}
