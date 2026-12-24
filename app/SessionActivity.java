package dev.jimbot.watch;

import android.app.*;
import android.content.*;
import android.content.res.ColorStateList;
import android.graphics.*;
import android.graphics.drawable.*;
import android.os.*;
import android.view.*;
import android.view.inputmethod.*;
import android.widget.*;
import android.speech.RecognizerIntent;
import android.text.*;
import java.util.*;
import java.util.concurrent.*;
import org.json.*;

public class SessionActivity extends Activity {
    static final int BLACK=0xff000000, FG=0xfff6f7f8, SECOND=0xffa2a8ad, BLUE=0xff8aefce, PANEL=0xff202326;
    final ExecutorService worker=Executors.newSingleThreadExecutor();
    final Handler handler=new Handler(Looper.getMainLooper());
    FrameLayout root;
    LinearLayout column;
    ScrollView scroll;
    JSONArray sessions;
    JSONObject chosen,detail;
    String page="",draft="";
    int revision,offset;
    float u;
    @Override protected void onCreate(Bundle state){
        super.onCreate(state);
        u=getResources().getDisplayMetrics().widthPixels/432f;
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        getOnBackInvokedDispatcher().registerOnBackInvokedCallback(0,this::back);
        initial();
    }
    void initial(){recent();}
    @Override protected void onDestroy(){revision++;handler.removeCallbacksAndMessages(null);worker.shutdownNow();super.onDestroy();}
    int p(int val){return Math.round(val*u);}
    void back(){
        switch(page){
            case "sending":return;
            case "edit":if(!draft.isEmpty())confirm(draft);else conversation();break;
            case "confirm":conversation();break;
            case "detail":case "reading":case "sent":showList();break;
            default:finish();
        }
    }
    @Override public boolean onGenericMotionEvent(MotionEvent e){
        if(e.getAction()==MotionEvent.ACTION_SCROLL&&e.isFromSource(InputDevice.SOURCE_ROTARY_ENCODER)&&scroll!=null){
            scroll.smoothScrollBy(0,Math.round(-e.getAxisValue(MotionEvent.AXIS_SCROLL)*p(85)));return true;
        }
        return super.onGenericMotionEvent(e);
    }
    void put(View v,int x,int y,int w,int h){
        FrameLayout.LayoutParams lp=new FrameLayout.LayoutParams(p(w),p(h));lp.leftMargin=p(x);lp.topMargin=p(y);
        root.addView(v,lp);
    }
    TextView text(String s,int size,int color,boolean bold){
        TextView t=new TextView(this);
        t.setText(s);t.setTextColor(color);t.setTextSize(0,p(size));t.setIncludeFontPadding(false);
        t.setTypeface(Typeface.create(bold?"sans-serif-medium":"sans-serif",Typeface.NORMAL));
        t.setGravity(Gravity.CENTER);t.setLineSpacing(p(3),1);t.setBreakStrategy(0);t.setHyphenationFrequency(0);
        return t;
    }
    void bind(View v,String desc,Runnable click,int bg,int radius){
        GradientDrawable base=new GradientDrawable();base.setColor(bg);base.setCornerRadius(p(radius));
        GradientDrawable mask=new GradientDrawable();mask.setColor(Color.WHITE);mask.setCornerRadius(p(radius));
        v.setBackground(new RippleDrawable(ColorStateList.valueOf(0x527ea6dd),base,mask));
        v.setContentDescription(desc);
        v.setOnClickListener(b->{b.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY);click.run();});
    }
    final class Icon extends View {
        final String name;final int tint,sz;
        Icon(String name,int tint,int sz){super(SessionActivity.this);this.name=name;this.tint=tint;this.sz=sz;}
        @Override protected void onDraw(Canvas c){
            super.onDraw(c);Paint b=new Paint(Paint.ANTI_ALIAS_FLAG);
            b.setColor(tint);b.setStyle(Paint.Style.STROKE);b.setStrokeWidth(1.9f);
            b.setStrokeJoin(Paint.Join.ROUND);b.setStrokeCap(Paint.Cap.ROUND);
            c.translate(getWidth()/2f,getHeight()/2f);c.scale(p(sz)/24f,p(sz)/24f);c.translate(-12,-12);
            switch(name){
            case "right":c.drawLine(9,6,15,12,b);c.drawLine(15,12,9,18,b);break;
            case "back":c.drawLine(15,5,8,12,b);c.drawLine(8,12,15,19,b);break;
            case "reload":
                c.drawArc(3,3,21,21,6,312,false,b);c.drawLine(12,6,18.5f,6,b);c.drawLine(18.5f,6,18.5f,0.8f,b);break;
            case "pc":
                c.drawRoundRect(4,4,20,16,2,2,b);c.drawLine(2,19,22,19,b);break;
            case "chat":
                Path d=new Path();d.moveTo(7,3);d.lineTo(17,3);d.quadTo(22,3,22,8);d.lineTo(22,14);
                d.quadTo(22,19,17,19);d.lineTo(11,19);d.lineTo(5,22);d.lineTo(5,18.5f);
                d.quadTo(2,17.5f,2,14);d.lineTo(2,8);d.quadTo(2,3,7,3);c.drawPath(d,b);
                c.drawLine(7,9,17,9,b);c.drawLine(7,13,13,13,b);break;
            case "gear":
                c.drawCircle(12,12,3.3f,b);c.drawCircle(12,12,8,b);
                b.setStrokeWidth(2.9f);
                for(int i=0;i<8;i++){c.drawLine(12,2,12,3.7f,b);c.rotate(45,12,12);}break;
            case "live":
                for(int i=0;i<5;i++){float h=new float[]{2,6,9,4,2}[i];c.drawLine(4+i*4,12-h,4+i*4,12+h,b);}break;
            case "terminal":
                c.drawLine(3,5,10,12,b);c.drawLine(10,12,3,19,b);c.drawLine(12,19,21,19,b);break;
            case "battery":
                c.drawRoundRect(1,6,20,18,3,3,b);c.drawLine(23,10,23,14,b);
                b.setStyle(Paint.Style.FILL);float f=getTag() instanceof Integer?(Integer)getTag()/100f:0;
                c.drawRoundRect(3.5f,8.5f,3.5f+14*f,15.5f,1,1,b);break;
            case "plus":c.drawLine(4,12,20,12,b);c.drawLine(12,4,12,20,b);break;
            case "files":
                Path folder=new Path();folder.moveTo(2,9);folder.lineTo(2,6);folder.quadTo(2,4,4,4);
                folder.lineTo(9,4);folder.lineTo(12,7);folder.lineTo(20,7);folder.quadTo(22,7,22,9);
                folder.lineTo(22,18);folder.quadTo(22,20,20,20);folder.lineTo(4,20);
                folder.quadTo(2,20,2,18);folder.close();c.drawPath(folder,b);c.drawLine(3,10.5f,21,10.5f,b);break;
            case "check":c.drawLine(3,12,9,18,b);c.drawLine(9,18,21,5,b);break;
            case "mic":
                c.drawRoundRect(8.5f,1.5f,15.5f,14,4,4,b);c.drawArc(5,4,19,18,0,180,false,b);
                c.drawLine(12,18,12,22,b);c.drawLine(9,22,15,22,b);break;
            case "keyboard":
                c.drawRoundRect(1.5f,5,22.5f,19,2,2,b);c.drawLine(9,16,15,16,b);
                for(int x=6;x<=18;x+=4)for(int y=9;y<=12;y+=3)c.drawPoint(x,y,b);break;
            }
        }
    }
    void icon(String symbol,String desc,int x,int y,int w,Runnable click){
        Icon v=new Icon(symbol,FG,32);bind(v,desc,click,0,40);put(v,x,y,w,w);
    }
    void open(String name,String heading,boolean back,boolean reload){
        page=name;revision++;root=new FrameLayout(this);root.setBackgroundColor(BLACK);
        scroll=new ScrollView(this);scroll.setVerticalScrollBarEnabled(false);scroll.setOverScrollMode(View.OVER_SCROLL_NEVER);
        column=new LinearLayout(this);column.setOrientation(LinearLayout.VERTICAL);
        column.setGravity(Gravity.CENTER_HORIZONTAL);column.setPadding(p(44),0,p(44),p(12));
        scroll.addView(column,new ScrollView.LayoutParams(-1,-2));put(scroll,0,80,432,252);
        if(back)icon("back","뒤로",60,22,72,this::back);
        if(reload)icon("reload","답변 새로고침",300,22,72,this::read);
        if(heading.isEmpty()){
            TextClock time=new TextClock(this);
            time.setFormat12Hour("h:mm");time.setFormat24Hour("HH:mm");
            time.setGravity(Gravity.CENTER);time.setTextColor(SECOND);
            time.setTextSize(0,p(25));time.setIncludeFontPadding(false);
            time.setTypeface(Typeface.create("sans-serif-medium",Typeface.NORMAL));
            time.setFontFeatureSettings("tnum");
            if("watch".equals(name)){
                put(time,121,24,94,43);
                int battery=getSystemService(BatteryManager.class).getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY);
                if(battery>=0&&battery<=100){
                    int ink=battery<=15?0xffffaf80:BLUE;
                    Icon indicator=new Icon("battery",ink,26);indicator.setTag(battery);
                    put(indicator,223,25,33,42);put(text(battery+"%",20,ink,true),255,25,62,42);
                }
            }else put(time,116,20,200,46);
        }else{
            TextView t=text(heading,25,FG,true);t.setSingleLine(true);t.setEllipsize(TextUtils.TruncateAt.END);
            put(t,123,29,186,55);
        }
        setContentView(root);scroll.setFocusableInTouchMode(true);scroll.requestFocus();
    }
    void dock(String symbol,String label,boolean primary,Runnable click,String side,String desc,Runnable other){
        int ink=primary?0xff041629:FG;
        LinearLayout key=new LinearLayout(this);key.setGravity(Gravity.CENTER);
        bind(key,label,click,primary?BLUE:PANEL,40);
        if(symbol!=null){key.addView(new Icon(symbol,ink,30),p(39),p(46));}
        TextView t=text(label,25,ink,true);
        t.setPadding(p(symbol==null?0:4),0,0,0);key.addView(t);
        put(key,side==null?119:90,338,side==null?194:170,70);
        if(side!=null){
            Icon button=new Icon(side,FG,31);bind(button,desc,other,PANEL,40);put(button,272,338,70,70);
        }
    }
    TextView line(String str,int size,int color,boolean bold,int pad){
        TextView v=text(str,size,color,bold);v.setPadding(p(8),p(pad),p(8),p(pad));
        column.addView(v,new LinearLayout.LayoutParams(-1,-2));return v;
    }
    void divider(){
        View v=new View(this);v.setBackgroundColor(0xff27272a);column.addView(v,new LinearLayout.LayoutParams(p(316),p(1)));
    }
    void notice(String heading,String body){
        column.setPadding(p(52),p(47),p(52),p(15));line(heading,30,FG,true,9);line(body,24,SECOND,false,8);
    }
    void tools(){startActivity(new Intent(this,MainActivity.class));}
    void toolsBar(){dock("pc","노트북",false,this::tools,"reload","목록 새로고침",this::recent);}
    interface Done{void use(JSONObject value)throws Exception;}
    void call(String op,JSONObject input,Done ok){
        final int n=revision;worker.execute(()->{
            try{
                JSONObject out=PairActivity.post(this,op,input);
                runOnUiThread(()->{if(n==revision&&!isDestroyed())try{ok.use(out);}catch(Exception e){error(op,"format");}});
            }catch(Exception e){runOnUiThread(()->{if(n==revision&&!isDestroyed())error(op,e.getMessage());});}
        });
    }
    void error(String op,String why){
        open("error","",false,false);
        if("pair".equals(why))notice("기기 인증 필요","노트북에서\nWatdex-Pair.cmd 실행");
        else if(op.equals("queue"))notice("전송 확인 필요","다시 보내기 전에 PC의 대기열을 확인해 줘.");
        else if("refresh".equals(why))notice("목록이 변경됨","새로고침 후 작업을 다시 골라 줘.");
        else if("busy".equals(why))notice("요청 처리 중","잠시 뒤에 새로고침해 줘.");
        else notice("오프라인","노트북과 로그인 상태를 확인해 줘.");
        toolsBar();
    }
    void loading(String message){
        ProgressBar b=new ProgressBar(this);b.setIndeterminateTintList(ColorStateList.valueOf(BLUE));
        put(b,194,157,44,44);put(text(message,24,SECOND,false),47,219,338,45);
    }
    void recent(){
        open("loading","",false,false);loading("작업 불러오는 중");toolsBar();
        call("recent",new JSONObject(),out->{sessions=out.getJSONArray("items");offset=0;showList();});
    }
    String age(JSONObject obj){
        long stamp=obj.optLong("updated");if(stamp<1)return "노트북";
        long sec=System.currentTimeMillis()/1000-(stamp>100000000000L?stamp/1000:stamp);
        if(sec<60)return "방금";
        if(sec<3600)return sec/60+"분 전";if(sec<86400)return sec/3600+"시간 전";
        if(sec<604800)return sec/86400+"일 전";
        return new java.text.SimpleDateFormat("M월 d일",Locale.KOREAN).format(new Date(System.currentTimeMillis()-sec*1000));
    }
    void showList(){
        if(sessions==null){recent();return;}
        open("list","",false,false);
        column.setPadding(p(48),0,p(48),0);
        if(sessions.length()==0)notice("최근 작업 없음","PC의 Codex에서 대화를 시작해 줘.");
        for(int i=0;i<sessions.length();i++){
            JSONObject item=sessions.optJSONObject(i);if(item==null)continue;
            String name=item.optString("title");String ago=age(item);
            if(i>0)divider();
            LinearLayout row=new LinearLayout(this);row.setGravity(Gravity.CENTER_VERTICAL);
            row.setPadding(p(8),0,p(6),0);
            bind(row,name+" · "+ago,()->{offset=scroll.getScrollY();chosen=item;read();},0,15);
            LinearLayout words=new LinearLayout(this);words.setOrientation(LinearLayout.VERTICAL);
            TextView t=text(name,27,FG,true);t.setGravity(Gravity.START|Gravity.CENTER_VERTICAL);
            t.setSingleLine(true);t.setEllipsize(TextUtils.TruncateAt.END);t.setLetterSpacing(-.022f);
            words.addView(t,-1,p(38));
            TextView sub=text(ago,21,SECOND,false);sub.setGravity(Gravity.START|Gravity.CENTER_VERTICAL);
            words.addView(sub,-1,p(29));
            row.addView(words,new LinearLayout.LayoutParams(0,-2,1));
            row.addView(new Icon("right",0xff858790,25),p(28),p(38));
            column.addView(row,new LinearLayout.LayoutParams(-1,p(83)));
        }
        toolsBar();
        scroll.post(()->{if(page.equals("list"))scroll.scrollTo(0,offset);});
    }
    JSONObject target(){
        JSONObject obj=new JSONObject();
        try{obj.put("ref",chosen.getString("ref"));}catch(Exception ignored){}return obj;
    }
    void read(){
        open("reading","대화",true,false);loading("답변 불러오는 중");
        call("read",target(),out->{detail=out;conversation();});
    }
    String state(){
        switch(detail.optString("state")){
            case "completed":return "완료";case "interrupted":return "중단";
            case "failed":return "실패";case "inProgress":return "진행 중";default:return "기록";
        }
    }
    void body(String s){
        TextView v=line(s,26,0xffe4e4e7,false,10);
        v.setGravity(Gravity.START);v.setLineSpacing(p(6),1);v.setLetterSpacing(-.01f);
    }
    void conversation(){
        draft="";
        open("detail",state()+" · "+age(chosen),true,true);
        line(chosen.optString("title"),28,FG,true,12);
        divider();
        String summary=detail.optString("summary");
        if(summary.isEmpty())line("아직 답변이 없어.",24,SECOND,false,20);
        else body(summary);
        JSONArray previous=detail.optJSONArray("previous");
        if(previous!=null)for(int i=0;i<previous.length();i++){
            JSONObject turn=previous.optJSONObject(i);if(turn==null)continue;
            divider();line("이전 대화",21,SECOND,true,10);
            if(!turn.optString("question").isEmpty())line(turn.optString("question"),24,BLUE,true,6).setGravity(Gravity.START);
            body(turn.optString("answer"));
        }
        dock("mic","답장",true,this::voice,"keyboard","키보드 입력",()->edit(""));
    }
    boolean dictating;
    void voice(){
        Intent i=new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
        i.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
        i.putExtra(RecognizerIntent.EXTRA_LANGUAGE,"ko-KR");
        i.putExtra(RecognizerIntent.EXTRA_PROMPT,"작업에 보낼 메시지");
        try{startActivityForResult(i,72);dictating=true;}
        catch(Exception ex){Toast.makeText(this,"음성 입력을 사용할 수 없어.",Toast.LENGTH_SHORT).show();}
    }
    @Override protected void onActivityResult(int req,int rc,Intent data){
        super.onActivityResult(req,rc,data);
        if(req==72)dictating=false;
        if(chosen==null||req!=72||rc!=RESULT_OK||data==null)return;
        ArrayList<String> words=data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS);
        if(words==null||words.isEmpty()||words.get(0)==null)return;
        String msg=words.get(0).trim();if(msg.isEmpty()||msg.equals("취소"))return;confirm(msg);
    }
    boolean documentEdit(){return false;}
    boolean chatInput(){return false;}
    void edit(String value){
        open("edit","메시지",true,false);
        EditText input=new EditText(this);input.setText(value);input.setTextSize(0,p(27));input.setTextColor(FG);
        input.setHint("무엇을 할까요?");input.setHintTextColor(SECOND);
        input.setInputType(InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_FLAG_CAP_SENTENCES|InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        input.setImeOptions(EditorInfo.IME_ACTION_DONE|EditorInfo.IME_FLAG_NO_PERSONALIZED_LEARNING);
        input.setSingleLine(false);input.setMinLines(3);input.setMaxLines(5);input.setGravity(Gravity.CENTER);
        input.setFilters(new InputFilter[]{new InputFilter.LengthFilter(documentEdit()?2400:450)});
        input.setSelection(input.length());column.addView(input,-1,p(220));
        Runnable done=()->{
            String s=documentEdit()?input.getText().toString():input.getText().toString().trim();
            if(s.isEmpty()){input.setError("메시지를 입력해 줘.");return;}
            getSystemService(InputMethodManager.class).hideSoftInputFromWindow(input.getWindowToken(),0);
            confirm(documentEdit()?s:s.replaceAll("\\s+"," "));
        };
        input.setOnEditorActionListener((v,action,event)->{if(action==EditorInfo.IME_ACTION_DONE){done.run();return true;}return false;});
        dock(null,chatInput()?"보내기":"검토",true,done,null,null,null);
        input.requestFocus();input.postDelayed(()->{if(page.equals("edit"))getSystemService(InputMethodManager.class).showSoftInput(input,InputMethodManager.SHOW_IMPLICIT);},250);
    }
    void confirm(String msg){
        draft=msg;open("confirm","전송 확인",true,false);
        line(chosen.optString("title"),24,SECOND,true,10);
        divider();body(msg);
        if(msg.length()>450){line("450자 이내로 줄여 줘.",24,BLUE,false,12);dock(null,"수정",true,()->edit(msg),null,null,null);return;}
        line("해당 작업의 권한으로 실행될 수 있어.",21,SECOND,false,10);
        dock(null,"대기열 추가",true,()->send(msg),"keyboard","문장 수정",()->edit(msg));
    }
    void send(String msg){
        if(!page.equals("confirm"))return;
        open("sending","",false,false);loading("전송 확인 중");
        JSONObject obj=target();
        try{obj.put("message",msg).put("requestId",UUID.randomUUID().toString()).put("confirmed",true);}
        catch(Exception e){error("queue","format");return;}
        call("queue",obj,res->{
            if(!res.getBoolean("queued")){error("queue","unknown");return;}
            open("sent","",false,false);notice("대기열에 추가됨","실행 상태는 PC에서 확인해 줘.");
            dock(null,"작업 목록",true,this::showList,null,null,null);
        });
    }
}
