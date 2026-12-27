package dev.jimbot.watch;

import java.io.*;
import org.json.*;

/** No Internet permission. Replays only sanitized results from the local App Server test. */
public final class PcReader extends WearCodex {
    private JSONObject fixture;
    @Override ChatScope scope(){return ChatScope.PC_READER;}
    @Override boolean saver(){return false;}
    @Override void home(){
        chat.leave();
        open("fixture","PC 연결 테스트",false,false);
        column.addView(new Icon("pc",BLUE,52),p(75),p(68));
        line("오프라인 샘플",29,FG,true,6);
        line("테스트용 PC 대화 한 개를 볼 수 있어. 실제 PC에는 연결되지 않아.",23,SECOND,false,8);
        dock(null,"대화 보기",true,chat::enter,null,null,null);
    }
    @Override void initial(){
        try(InputStream input=getAssets().open("pc-reader.json");
            BufferedReader reader=new BufferedReader(new InputStreamReader(input,"UTF-8"))){
            fixture=new JSONObject(reader.readLine());
            home();
        }catch(Exception e){offline();}
    }
    @Override void back(){if(chat.active)chat.back();else finish();}
    @Override void rpc(String method,JSONObject params,Done done){
        try{
            if(!scope().allows(method)||!fixture.has(method))throw new IOException();
            if(!method.equals("thread/list")&&!"sample".equals(params.optString("threadId")))throw new IOException();
            done.use(fixture.getJSONObject(method));
        }catch(Exception e){offline();}
    }
    @Override void offline(){
        chat.leave();
        open("offline","PC 테스트",false,false);
        notice("테스트 오류","샘플 대화를 읽을 수 없어.");
        dock(null,"닫기",true,this::finish,null,null,null);
    }
}
