package dev.jimbot.watch;

import android.app.Dialog;
import android.view.*;
import android.widget.*;
import org.json.*;
import static dev.jimbot.watch.SessionActivity.*;

/** Only explicit text or option selections may answer a server question. */
final class WatchQuestions {
    private final WearCodex a;
    private Object request;
    private JSONObject params,answers;
    private int index;
    private Dialog dialog;
    WatchQuestions(WearCodex owner){a=owner;}
    static boolean supported(JSONObject ps){
        if(ps==null||ps.optString("threadId").isEmpty())return false;
        JSONArray qs=ps.optJSONArray("questions");
        if(qs==null||qs.length()==0||qs.length()>12)return false;
        java.util.Set<String> ids=new java.util.HashSet<>();
        for(int i=0;i<qs.length();i++){
            JSONObject q=qs.optJSONObject(i);
            if(q==null||q.optBoolean("isSecret")||q.optString("id").isEmpty()||
                q.optString("question").isEmpty()||!ids.add(q.optString("id")))return false;
        }
        return true;
    }
    boolean offer(JSONObject msg){
        JSONObject ps=msg.optJSONObject("params");
        if(request!=null||!supported(ps))return false;
        request=msg.opt("id");params=ps;answers=new JSONObject();index=0;
        showIfReady();return true;
    }
    void completed(String thread){if(params!=null&&thread.equals(params.optString("threadId")))clear();}
    void resolved(Object id){if(request!=null&&request.equals(id))clear();}
    void clear(){
        request=null;params=null;answers=null;
        if(dialog!=null){dialog.setOnCancelListener(null);dialog.dismiss();dialog=null;}
    }
    private void submit(boolean cancel){
        if(request==null)return;
        JSONObject response=cancel?a.obj("id",request,"error",a.obj("code",-32800,"message","User cancelled")):
            a.obj("id",request,"result",a.obj("answers",answers));
        clear();
        if(a.ws==null||!a.ws.send(response.toString()))a.offline();
    }
    private void choose(JSONObject q,String value){
        if(request==null||value.trim().isEmpty())return;
        try{answers.put(q.optString("id"),a.obj("answers",new JSONArray().put(value)));}
        catch(JSONException e){submit(true);return;}
        if(++index>=params.optJSONArray("questions").length()){submit(false);return;}
        dialog.dismiss();dialog=null;showIfReady();
    }
    private void add(LinearLayout box,String title,Runnable action){
        TextView b=a.text(title,23,FG,true);b.setPadding(a.p(12),a.p(14),a.p(12),a.p(14));
        a.bind(b,title,action,PANEL,25);
        LinearLayout.LayoutParams lp=new LinearLayout.LayoutParams(-1,-2);lp.topMargin=a.p(9);box.addView(b,lp);
    }
    void showIfReady(){
        if(request==null||dialog!=null||!a.foreground||a.isFinishing()||a.isDestroyed())return;
        JSONArray qs=params.optJSONArray("questions");
        JSONObject q=qs.optJSONObject(index);
        Dialog d=new Dialog(a,android.R.style.Theme_Material_NoActionBar_Fullscreen);dialog=d;
        d.getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        d.getWindow().setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
        d.setOnCancelListener(v->{if(dialog==d)submit(true);});
        ScrollView scroll=new ScrollView(a);scroll.setBackgroundColor(BLACK);
        LinearLayout box=new LinearLayout(a);box.setOrientation(LinearLayout.VERTICAL);
        box.setPadding(a.p(53),a.p(55),a.p(53),a.p(80));scroll.addView(box);
        box.addView(a.text("답변 필요  ·  "+(index+1)+"/"+qs.length(),22,BLUE,true),-1,a.p(45));
        box.addView(a.text(q.optString("question"),25,FG,true),-1,-2);
        JSONArray options=q.optJSONArray("options");
        for(int i=0;options!=null&&i<options.length();i++){
            JSONObject option=options.optJSONObject(i);if(option==null)continue;
            String label=option.optString("label"),desc=option.optString("description");
            if(label.trim().isEmpty())continue;
            add(box,label+(desc.isEmpty()?"":"\n"+desc),()->{if(dialog==d)choose(q,label);});
        }
        if(q.optBoolean("isOther")||box.getChildCount()==2){
            EditText text=new EditText(a);text.setHint("직접 입력");text.setTextColor(FG);text.setHintTextColor(SECOND);
            text.setTextSize(0,a.p(24));text.setMaxLines(4);box.addView(text,-1,-2);
            add(box,"답변 보내기",()->{if(dialog==d)choose(q,text.getText().toString().trim());});
        }
        add(box,"취소",()->{if(dialog==d)submit(true);});
        d.setContentView(scroll);d.show();d.getWindow().setLayout(-1,-1);scroll.requestFocus();
    }
}
