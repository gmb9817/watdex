package dev.jimbot.watch;

import org.json.*;
import static dev.jimbot.watch.WatchMcp.obj;

public class ActivityTest {
    public static void main(String[] args)throws Exception{
        TurnActivity p=new TurnActivity();
        p.begin(10000);p.accepted(obj("startedAt",10),10500);
        assert "3분 5초".equals(p.elapsed(195000));
        assert p.label(72000).equals("새 진행 정보 없음");
        p.status(obj("activeFlags",new JSONArray().put("waitingOnUserInput")),72001);
        assert p.label(150000).equals("답변 필요");
        p.status(obj("activeFlags",new JSONArray().put("waitingOnApproval")),150001);
        assert p.label(150002).equals("승인 대기");
        p.status(obj("activeFlags",new JSONArray()),150003);
        JSONObject item=obj("type","commandExecution","command","am start com.kakao.talk --es content PRIVATE","id","0");
        p.item(item,false,150004);
        assert p.timeline().contains("카카오톡 열기");
        p.item(item,true,150005);
        assert p.timeline().endsWith("종료")&&!p.timeline().contains("PRIVATE")&&!p.timeline().contains("\n");
        p.item(obj("type","reasoning","content","PRIVATE"),false,150006);
        assert !p.timeline().contains("PRIVATE")&&!p.label(150007).contains("PRIVATE");
        for(int i=1;i<=4;i++)p.item(obj("type","mcpToolCall","tool","set_alarm","id","a"+i),true,150008);
        assert p.timeline().split("\n").length==3&&p.timeline().contains("알람 요청");
        p.begin(150100);
        assert p.timeline().isEmpty()&&p.label(150101).equals("요청 전송 중");
        System.out.println("Watch activity tests passed");
    }
}
