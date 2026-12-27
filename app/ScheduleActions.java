package dev.jimbot.watch;

import android.Manifest;
import android.app.Dialog;
import android.content.*;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.net.Uri;
import android.provider.AlarmClock;
import android.provider.CalendarContract;
import android.provider.CalendarContract.Calendars;
import android.provider.CalendarContract.Events;
import android.view.*;
import android.widget.*;
import java.time.*;
import java.time.format.DateTimeFormatter;
import java.util.*;
import java.util.concurrent.*;
import static dev.jimbot.watch.SessionActivity.*;

final class ScheduleActions {
    static final int REQUEST=90;
    private final WearCodex a;
    private Dialog pending;
    ScheduleActions(WearCodex owner){a=owner;}
    private SharedPreferences settings(){return a.getSharedPreferences("wear",Context.MODE_PRIVATE);}
    private static final String READ=Manifest.permission.READ_CALENDAR,WRITE=Manifest.permission.WRITE_CALENDAR;
    private boolean permitted(){
        return a.checkSelfPermission(READ)==PackageManager.PERMISSION_GRANTED&&a.checkSelfPermission(WRITE)==PackageManager.PERMISSION_GRANTED;
    }
    private static Intent editor(){return new Intent(Intent.ACTION_INSERT,Events.CONTENT_URI);}
    private static Intent alarm(){return new Intent(AlarmClock.ACTION_SET_ALARM);}
    private boolean supports(Intent i){return i.resolveActivity(a.getPackageManager())!=null;}
    private Map<Long,String> calendars(){
        Map<Long,String> list=new LinkedHashMap<>();
        if(!permitted())return list;
        try(Cursor c=a.getContentResolver().query(Calendars.CONTENT_URI,new String[]{Calendars._ID,Calendars.CALENDAR_DISPLAY_NAME,Calendars.ACCOUNT_NAME},
                Calendars.VISIBLE+"=1 AND "+Calendars.CALENDAR_ACCESS_LEVEL+">=?",
                new String[]{String.valueOf(Calendars.CAL_ACCESS_CONTRIBUTOR)},null)){
            if(c!=null)while(c.moveToNext()){
                String title=c.getString(1),account=c.getString(2);
                if(title!=null)list.put(c.getLong(0),account==null||account.equals(title)?title:title+" · "+account);
            }
        }catch(RuntimeException e){list.clear();}
        return list;
    }
    private long selected(){return settings().getLong("calendarId",-1);}
    void show(){
        a.open("schedule","Watch MCP",true,false);
        if(!a.fullAccess())a.row("전체 접근 켜기","",a::access);
        else a.line(a.mcp==null?"연결 대기 중":"워치 대화에서 사용 가능",22,BLUE,true,10);
        a.line("알람  ·  "+(supports(alarm())?"시계 앱":"지원 앱 없음"),23,FG,true,8);
        a.line("일정 저장 위치",22,SECOND,false,9);
        boolean editor=supports(editor());
        if(editor)a.row("캘린더 앱 열기",selected()==-1?"선택됨":"",()->choose(-1));
        if(!permitted()){
            a.row("캘린더 권한 허용","",()->a.requestPermissions(new String[]{READ,WRITE},REQUEST));
            a.line("워치에 저장 가능한 캘린더가 있으면 선택할 수 있어.",21,SECOND,false,9);
        }else{
            int rev=a.revision;
            a.worker.execute(()->{
                Map<Long,String> list=calendars();
                a.runOnUiThread(()->{
                    if(a.revision!=rev||a.isDestroyed())return;
                    for(Map.Entry<Long,String> entry:list.entrySet()){
                        long id=entry.getKey();
                        a.row(entry.getValue(),selected()==id?"선택됨":"",()->choose(id));
                    }
                    if(list.isEmpty())a.line(editor?"직접 저장할 캘린더가 없어. 앱에서 저장해 줘.":"이 워치에는 쓸 수 있는 캘린더가 없어.",22,SECOND,false,7);
                });
            });
        }
        a.dock(null,"닫기",false,a::home,null,null,null);
    }
    private void choose(long id){settings().edit().putLong("calendarId",id).apply();show();}
    void cancel(){if(pending!=null)pending.dismiss();}
    private boolean ready(){
        return !a.isDestroyed()&&!a.isFinishing()&&a.connected&&a.foreground&&a.fullAccess()&&
            a.chat.active&&a.chat.busy()&&"chat".equals(a.page);
    }
    // Called on an MCP worker. Neither the model nor the PC receives the selected account name.
    String confirm(WatchMcp.Action action)throws Exception{
        long id=action.alarm?-1:selected();
        String calendar=id<0?null:calendars().get(id);
        CompletableFuture<Boolean> decision=new CompletableFuture<>();
        int[] revision={-1};
        a.runOnUiThread(()->{
            if(decision.isDone()||pending!=null||!ready()){decision.complete(false);return;}
            revision[0]=a.revision;
            Dialog dialog=new Dialog(a,android.R.style.Theme_Material_NoActionBar_Fullscreen);
            dialog.getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
            LinearLayout box=new LinearLayout(a);
            box.setBackgroundColor(BLACK);box.setOrientation(LinearLayout.VERTICAL);box.setGravity(Gravity.CENTER);
            box.setPadding(a.p(52),a.p(45),a.p(52),a.p(38));
            box.addView(a.text(action.alarm?"알람 설정":"일정 추가",25,BLUE,true),-1,a.p(42));
            ScrollView scroll=new ScrollView(a);
            DateTimeFormatter fmt=DateTimeFormatter.ofPattern("M월 d일 HH:mm",Locale.KOREAN);
            String time=action.start.format(fmt);
            if(!action.alarm)time+="\n~ "+action.end.format(fmt);
            String target=action.alarm?"시계 앱":calendar==null?"캘린더 앱에서 저장":calendar;
            scroll.addView(a.text(time+"\n"+action.title+"\n"+target,24,FG,false));
            box.addView(scroll,new LinearLayout.LayoutParams(-1,0,1));
            TextView ok=a.text(action.alarm?"알람 요청":calendar==null?"앱 열기":"저장",24,BLACK,true);
            a.bind(ok,ok.getText().toString(),()->{
                decision.complete(ready()&&revision[0]==a.revision);dialog.dismiss();
            },BLUE,36);
            box.addView(ok,a.p(208),a.p(65));
            TextView no=a.text("취소",23,SECOND,false);
            a.bind(no,"취소",dialog::dismiss,BLACK,30);
            box.addView(no,a.p(160),a.p(57));
            dialog.setContentView(box);
            dialog.setOnDismissListener(d->{if(pending==dialog)pending=null;decision.complete(false);});
            pending=dialog;dialog.show();
            dialog.getWindow().setLayout(-1,-1);
            a.handler.postDelayed(()->{if(dialog.isShowing())dialog.dismiss();},60000);
        });
        try{
            if(!decision.get(62,TimeUnit.SECONDS))throw new IllegalArgumentException("Cancelled or watch not in foreground. No action taken. Do not retry.");
        }finally{decision.complete(false);}
        if(!action.start.toInstant().isAfter(Instant.now())||!ZoneId.systemDefault().equals(action.start.getZone()))
            throw new IllegalArgumentException("Time passed or zone changed. No action taken.");
        if(calendar!=null){
            if(id!=selected()||!calendar.equals(calendars().get(id)))throw new IllegalArgumentException("Calendar changed. Check Watch MCP settings.");
            ContentValues values=new ContentValues();
            values.put(Events.CALENDAR_ID,id);
            values.put(Events.TITLE,action.title);
            values.put(Events.DTSTART,action.start.toInstant().toEpochMilli());
            values.put(Events.DTEND,action.end.toInstant().toEpochMilli());
            values.put(Events.EVENT_TIMEZONE,action.start.getZone().getId());
            Uri uri=a.getContentResolver().insert(Events.CONTENT_URI,values);
            if(uri==null||ContentUris.parseId(uri)<0)throw new IllegalStateException();
            return "Calendar provider saved the event on the watch. Sync to other devices is not verified.";
        }
        CompletableFuture<String> result=new CompletableFuture<>();
        a.runOnUiThread(()->{
            if(!ready()||a.revision!=revision[0]||result.isDone()){result.complete(null);return;}
            try{
                if(action.alarm){
                    a.startActivity(alarm().putExtra(AlarmClock.EXTRA_HOUR,action.start.getHour())
                        .putExtra(AlarmClock.EXTRA_MINUTES,action.start.getMinute())
                        .putExtra(AlarmClock.EXTRA_MESSAGE,action.title).putExtra(AlarmClock.EXTRA_SKIP_UI,true));
                    result.complete("Alarm requested from Clock. Save unverified; ask user to check Clock.");
                }else{
                    a.startActivity(editor().putExtra(Events.TITLE,action.title)
                        .putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME,action.start.toInstant().toEpochMilli())
                        .putExtra(CalendarContract.EXTRA_EVENT_END_TIME,action.end.toInstant().toEpochMilli()));
                    result.complete("Calendar editor opened. User must save there. Save unverified.");
                }
            }catch(ActivityNotFoundException|SecurityException e){result.complete(null);}
        });
        String message;
        try{message=result.get(6,TimeUnit.SECONDS);}finally{result.complete(null);}
        if(message==null)throw new IllegalArgumentException(action.alarm?"No available Clock handler. Check watch Clock.":"Calendar editor unavailable. Select a writable calendar in 기기 설정 → Watch MCP.");
        return message;
    }
}
