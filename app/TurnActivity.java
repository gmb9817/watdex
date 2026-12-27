package dev.jimbot.watch;

import java.util.*;
import org.json.*;

/** Display only client-visible status, public updates and known tool labels.
 * No model reasoning payloads, shell arguments or tool output are rendered. */
final class TurnActivity {
    private final LinkedHashMap<String,String> recent=new LinkedHashMap<>();
    private long started,last;
    private String stage="요청 전송 중",flag="";
    void begin(long now){
        recent.clear();flag="";stage="요청 전송 중";started=last=now;
    }
    void accepted(JSONObject turn,long now){
        long seconds=turn.optLong("startedAt",0);
        if(seconds>0&&seconds<=now/1000)started=seconds*1000;
        if("요청 전송 중".equals(stage))stage="Codex 응답 대기";
        last=now;
    }
    static String waitingFor(JSONObject status){
        JSONArray flags=status==null?null:status.optJSONArray("activeFlags");
        for(int i=0;flags!=null&&i<flags.length();i++){
            if("waitingOnUserInput".equals(flags.optString(i)))return "답변 필요";
            if("waitingOnApproval".equals(flags.optString(i)))return "승인 대기";
        }
        return "";
    }
    void status(JSONObject state,long now){
        String next=waitingFor(state);
        if(!next.equals(flag)){flag=next;last=now;}
    }
    void change(String label,long now){stage=label;last=now;}
    void item(JSONObject it,boolean done,long now){
        if(it==null)return;
        String type=it.optString("type"), label;
        switch(type){
            case "agentMessage":
                if(!done)change("답변 작성 중",now);
                else if("commentary".equals(it.optString("phase")))change("작업 진행 중",now);
                return;
            case "reasoning":change(done?"작업 진행 중":"요청 검토 중",now);return;
            case "commandExecution":
                String cmd=it.optString("command");
                label=cmd.contains("com.kakao.talk")&&cmd.contains("am start")?"카카오톡 열기":
                    cmd.contains("uiautomator")||cmd.contains("screencap")?"워치 화면 확인":
                    cmd.contains("input tap")||cmd.contains("input swipe")?"워치 화면 조작":"명령 실행";break;
            case "functionCallOutput":case "dynamicToolCall":case "mcpToolCall":
                switch(it.optString("tool",it.optString("name"))){
                    case "set_alarm":label="알람 요청";break;
                    case "add_calendar_event":label="일정 추가";break;
                    case "watch_time":label="워치 시간 확인";break;
                    case "exec_command":label="명령 실행";break;
                    case "apply_patch":label="파일 수정";break;
                    default:label="mcpToolCall".equals(type)?"MCP 도구 호출":"도구 호출";
                }break;
            case "fileChange":label="파일 수정";break;
            case "webSearch":label="웹 검색";break;
            case "imageView":label="이미지 확인";break;
            case "plan":label="작업 계획";break;
            case "contextCompaction":label="대화 정리";break;
            case "collabAgentToolCall":case "subAgentActivity":label="에이전트 작업";break;
            case "sleep":change("결과 대기 중",now);return;
            default:return;
        }
        boolean failed="failed".equals(it.optString("status"))||it.optInt("exitCode",0)!=0||!it.optBoolean("success",true);
        String key=it.optString("id",type);
        recent.put(key,label+(failed?" · 오류":done?" · 종료":" 중"));
        while(recent.size()>3)recent.remove(recent.keySet().iterator().next());
        change(done?"다음 응답 대기":label+" 중",now);
    }
    String elapsed(long now){
        long sec=Math.max(0,(now-started)/1000);
        return sec<60?sec+"초":(sec/60)+"분 "+(sec%60)+"초";
    }
    String label(long now){
        if(!flag.isEmpty())return flag;
        return now-last>=60000?"새 진행 정보 없음":stage;
    }
    String timeline(){
        StringBuilder lines=new StringBuilder();
        for(String entry:recent.values()){
            if(lines.length()>0)lines.append('\n');
            lines.append(entry);
        }
        return lines.toString();
    }
}
