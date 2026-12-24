package dev.jimbot.watch;

import android.app.*;
import android.content.*;
import android.graphics.*;
import android.graphics.drawable.*;
import android.os.*;
import android.speech.RecognizerIntent;
import android.view.*;
import android.widget.*;
import java.io.*;
import java.net.*;
import java.text.SimpleDateFormat;
import java.util.*;
import java.util.concurrent.*;
import org.json.JSONObject;

public final class MainActivity extends Activity {
    static final int INK=0xff06121f, ACCENT=0xffa4ceff, WHITE=0xfffafafa, SUB=0xffa1a1aa, PANEL=0xff232326;
    final ExecutorService worker=Executors.newSingleThreadExecutor();
    final Handler handler=new Handler(Looper.getMainLooper());
    int sequence, ram, minutes;
    Boolean online;
    String page="home";
    FrameLayout frame;

    float u;
    Button main, other, codex;
    TextView title, value, info, clock;
    boolean busy;
    final Runnable tick=new Runnable(){public void run(){
        clock.setText(android.text.format.DateFormat.getTimeFormat(MainActivity.this).format(new Date()));
        handler.postDelayed(this,60000-System.currentTimeMillis()%60000);
    }};

    @Override public void onCreate(Bundle state){
        super.onCreate(state);
        getWindow().setStatusBarColor(Color.BLACK);
        getWindow().setNavigationBarColor(Color.BLACK);
        measureFace();
        frame=new FrameLayout(this);
        frame.setBackgroundColor(Color.BLACK);


        clock=label(40,22,SUB,false);
        title=label(88,33,WHITE,true);
        value=label(154,42,ACCENT,true);
        info=label(222,24,SUB,false);
        main=button(291,260,76,true);
        other=button(370,194,64,false);
        codex=button(356,130,66,false);
        codex.setTranslationX(px(-61));
        codex.setText("작업");codex.setTextColor(ACCENT);
        codex.setOnClickListener(v->finish());
        main.setOnClickListener(v->{v.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY); primary();});
        other.setOnClickListener(v->{v.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY); if(page.equals("home"))status();else home();});
        setContentView(frame);
        getOnBackInvokedDispatcher().registerOnBackInvokedCallback(0,()->{
            if(page.equals("home"))finish(); else home();
        });
        home();
    }
    void measureFace(){
        android.util.DisplayMetrics m=getResources().getDisplayMetrics();
        u=Math.min(m.widthPixels,m.heightPixels)/432f;
    }
    @Override protected void onResume(){
        super.onResume();tick.run();
        if(page.equals("home")&&!busy)fetch(false);
    }
    @Override protected void onPause(){
        handler.removeCallbacks(tick);super.onPause();
    }
    @Override protected void onDestroy(){sequence++;worker.shutdownNow();super.onDestroy();}
    int px(int n){return Math.round(n*u);}
    void place(View v,int y,int w,int h){
        FrameLayout.LayoutParams lp=new FrameLayout.LayoutParams(px(w),px(h),Gravity.CENTER);
        lp.topMargin=0; frame.addView(v,lp); v.setTranslationY(px(y-216));
    }
    TextView label(int center,int size,int color,boolean bold){
        TextView t=new TextView(this); t.setGravity(Gravity.CENTER); t.setTextColor(color);
        t.setTextSize(0,px(size));t.setIncludeFontPadding(false);
        t.setTypeface(Typeface.create("sans-serif-medium",bold?Typeface.BOLD:Typeface.NORMAL));
        t.setSingleLine(true); place(t,center,center<60?202:348,center==154?68:50);
        return t;
    }
    GradientDrawable pill(int color){
        GradientDrawable g=new GradientDrawable();g.setColor(color);g.setCornerRadius(px(60));return g;
    }
    Button button(int y,int width,int height,boolean vivid){
        Button b=new Button(this);
        b.setBackground(new RippleDrawable(android.content.res.ColorStateList.valueOf(0x44889982),pill(vivid?ACCENT:PANEL),null));
        b.setMinHeight(0); b.setMinWidth(0); b.setMinimumHeight(0); b.setMinimumWidth(0);
        b.setPadding(0,0,0,0);b.setStateListAnimator(null);
        b.setGravity(Gravity.CENTER); b.setTextColor(vivid?INK:WHITE);
        b.setTextSize(0,px(vivid?30:25));b.setTypeface(Typeface.DEFAULT_BOLD);
        b.setIncludeFontPadding(false); b.setAllCaps(false);
        place(b,y,width,height);return b;
    }
    void show(String mode,String heading,String big,String small,String action){
        page=mode;
        title.setText(heading);value.setText(big);
        value.setTextSize(0,px(big.length()>9?30:39));
        info.setText(small);
        boolean start=mode.equals("home");
        codex.setVisibility(start?View.VISIBLE:View.GONE);
        other.setTranslationX(start?px(72):0);
        other.setTranslationY(px(start?140:154));
        other.getLayoutParams().width=px(start?114:194);
        other.requestLayout();
        main.setTranslationY(px(start?63:75));

        main.setText(action);main.setEnabled(!mode.equals("working"));
        main.setAlpha(main.isEnabled()?1f:0.6f);
        other.setText(start?"PC 상태":"홈으로");
        main.setCompoundDrawables(null,null,null,null);
        if(start){
            Drawable d=getDrawable(android.R.drawable.ic_btn_speak_now);
            d.setTint(INK); d.setBounds(0,0,px(36),px(36));main.setCompoundDrawables(d,null,null,null);
            main.setPadding(px(58),0,px(42),0);
        } else main.setPadding(0,0,0,0);
    }
    String link(){return online==null?"PC 확인 중":online?"PC 연결됨":"PC 연결 안 됨";}
    void home(){
        sequence++;busy=false;
        show("home","기기 도구","노트북",link(),"말하기");
        if(online!=null)fetch(false);
    }
    void status(){
        show("working","노트북","확인 중","연결 상태를 확인하고 있어","잠시만");
        fetch(false);
    }
    void primary(){
        switch(page){
            case "home":case "help":case "local":case "cancel":speak();break;
            case "status": show("confirm","노트북 찾기","소리 울릴까?","노트북에서 한 번 재생해","신호음 재생");break;
            case "confirm": show("working","노트북 찾기","전송 중","잠시만 기다려 줘","전송 중");fetch(true);break;
            default:status();
        }
    }
    void speak(){
        sequence++;busy=false;
        try {
            Intent i=new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
            i.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
            i.putExtra(RecognizerIntent.EXTRA_LANGUAGE,"ko-KR");
            i.putExtra(RecognizerIntent.EXTRA_PROMPT,"노트북 상태 · 지금 몇 시야");
            startActivityForResult(i,71);
        }catch(ActivityNotFoundException|SecurityException e){
            show("cancel","음성 입력","사용할 수 없어","워치 음성 설정을 확인해 줘","다시 말하기");
        }
    }
    @Override protected void onActivityResult(int code,int result,Intent data){
        super.onActivityResult(code,result,data);
        if(code!=71)return;
        ArrayList<String> words=data==null?null:data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS);
        if(result!=RESULT_OK||words==null||words.isEmpty()||words.get(0)==null){home();return;}
        switch(Commands.parse(words.get(0))){
            case STATUS:status();break;
            case BELL: show("confirm","노트북 찾기","소리 울릴까?","노트북에서 한 번 재생해","신호음 재생");break;
            case CLOCK:
                Date now=new Date();
                show("local","지금 시각",android.text.format.DateFormat.getTimeFormat(this).format(now),new SimpleDateFormat("M월 d일 EEEE",Locale.KOREAN).format(now),"다시 말하기");break;
            case BATTERY:
                int left=getSystemService(BatteryManager.class).getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY);
                show("local","워치 배터리",left>=0&&left<=100?left+"%":"확인 불가","갤럭시 워치","다시 말하기");break;
            default: show("help","이렇게 말해 봐","노트북 상태","노트북 찾아줘 · 워치 배터리","다시 말하기");
        }
    }
    void fetch(boolean bell){
        final int ticket=++sequence;busy=true;
        worker.execute(()->{
            HttpURLConnection c=null;
            int result=0,mem=0,uptime=0;
            try{
                URL url=new URL("http://127.0.0.1:37841/v1/"+(bell?"bell":"status"));
                c=(HttpURLConnection)url.openConnection(Proxy.NO_PROXY);
                c.setInstanceFollowRedirects(false);c.setConnectTimeout(2000);c.setReadTimeout(bell?6500:3200);
                c.setRequestProperty("X-JimBot",Link.KEY);
                if(bell){c.setRequestMethod("POST");c.setFixedLengthStreamingMode(0);c.setDoOutput(true);c.getOutputStream().close();}
                int rc=c.getResponseCode();
                if(rc==200){
                    try(BufferedReader rd=new BufferedReader(new InputStreamReader(c.getInputStream(),"UTF-8"))){
                        JSONObject j=new JSONObject(rd.readLine());
                        if("JimBot".equals(j.getString("name"))&&j.getInt("v")==1&&(!bell||j.optBoolean("bell"))){
                            mem=j.getInt("ram");uptime=j.getInt("minutes");result=200;
                        }
                    }
                }else if(rc==429||rc==503)result=rc;
            }catch(Exception ignored){}finally{if(c!=null)c.disconnect();}
            final int r=result,m=mem,t=uptime;
            handler.post(()->{
                if(ticket!=sequence||isDestroyed())return;
                busy=false;online=r!=0;ram=m;minutes=t;
                if(page.equals("home")){ info.setText(link());return; }
                if(r==0)show("retry","연결 안 됨","PC를 확인해 줘","Watdex 연결 프로그램 실행","다시 연결");
                else if(r!=200)show("retry","신호음",r==429?"잠깐만":"재생 실패",r==429?"5초 뒤에 다시 시도해 줘":"PC 소리 설정을 확인해 줘","PC 상태");
                else if(bell)show("retry","노트북 찾기","재생 요청 완료","소리는 PC 음량을 따라가","PC 상태");
                else show("status","PC 상태","메모리 "+ram+"%","켜진 지 "+(minutes/60)+"시간 "+(minutes%60)+"분","노트북 찾기");
            });
        });
    }


}
