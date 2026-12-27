package dev.jimbot.watch;

import org.json.*;

/** One activity, one destination. A PC reader never inherits watch execution options. */
enum ChatScope {
    WATCH, PC_READER;

    static final String WATCH_DIR="/data/local/tmp/jimbot-codex-0180/project";

    JSONObject list(int limit,String cursor,boolean interactiveOnly) {
        try {
            JSONObject args=new JSONObject().put("currentAccountOnly",true).put("archived",false)
                .put("limit",limit).put("sortKey","updated_at").put("sortDirection","desc");
            if(this==WATCH)args.put("cwd",WATCH_DIR);
            if(interactiveOnly)args.put("sourceKinds",new JSONArray().put("appServer").put("cli").put("vscode"));
            if(cursor!=null&&!cursor.isEmpty())args.put("cursor",cursor);
            return args;
        }catch(JSONException e){throw new IllegalArgumentException(e);}
    }

    boolean visible(JSONObject thread){
        return thread!=null&&!thread.isNull("id")&&!thread.optString("id").trim().isEmpty()
            &&!thread.optBoolean("ephemeral")&&!thread.optBoolean("archived")
            &&(this==PC_READER||WATCH_DIR.equals(thread.optString("cwd")));
    }

    static JSONObject read(String id) {
        try{return new JSONObject().put("threadId",id).put("includeTurns",false);}
        catch(JSONException e){throw new IllegalArgumentException(e);}
    }

    static JSONObject turns(String id,String cursor) {
        try{
            JSONObject args=new JSONObject().put("threadId",id).put("sortDirection","desc")
                .put("limit",6).put("itemsView","summary");
            if(cursor!=null&&!cursor.isEmpty())args.put("cursor",cursor);
            return args;
        }catch(JSONException e){throw new IllegalArgumentException(e);}
    }

    // The transport must already have authenticated the selected host. No local fallback.
    boolean allows(String method){
        if(this==WATCH)return true;
        return "initialize".equals(method)||"thread/list".equals(method)
            ||"thread/read".equals(method)||"thread/turns/list".equals(method);
    }
}
