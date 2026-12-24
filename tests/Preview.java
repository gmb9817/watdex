package dev.jimbot.watch;
import android.graphics.*;
import android.view.*;
import android.widget.*;
import java.io.*;
import org.json.*;

/** Offline data for rendering the production views. Compiled only by build.ps1 -Preview. */
public final class Preview extends WearCodex {
    private final Bitmap[] faces=new Bitmap[4];
    private int step;
    @Override boolean fullAccess(){return true;}
    @Override void initial(){
        connected=logged=true;home();
        handler.postDelayed(this::capture,550);
    }
    @Override void rpc(String method,JSONObject input,Done done){
        try{
            if(method.equals("thread/list")){
                JSONArray data=new JSONArray();int i=0;
                for(String topic:new String[]{"주간 리포트","러닝 기록 요약","워치 배터리"}){
                    data.put(obj("id","sample"+i,"cwd",DIR,"preview",topic,"status",obj("type",i==0?"active":"idle"),
                        "updatedAt",System.currentTimeMillis()/1000-new int[]{12,300,7200}[i++]));
                }
                done.use(obj("data",data));
            }else if(method.equals("thread/resume")){
                done.use(obj("thread",obj("id",input.getString("threadId")),"approvalPolicy","never","sandbox",obj("type","dangerFullAccess")));
            }else if(method.equals("thread/turns/list")){
                JSONArray items=new JSONArray()
                    .put(obj("type","userMessage","content",new JSONArray().put(obj("type","text","text","오늘 얼마나 달렸어?"))))
                    .put(obj("type","agentMessage","text","## 오늘의 러닝\n\n**5.2 km** 달렸어.\n평균 페이스는 `5:40/km`야."));
                done.use(obj("data",new JSONArray().put(obj("status","completed","items",items))));
            }
        }catch(Exception e){throw new RuntimeException(e);}
    }
    private void write(Bitmap bmp,String name)throws Exception{
        try(OutputStream out=new FileOutputStream(new File(getExternalFilesDir(null),name+".png"))){
            bmp.compress(Bitmap.CompressFormat.PNG,100,out);
        }
    }
    private void capture(){
        try{
            Bitmap face=Bitmap.createBitmap(432,432,Bitmap.Config.ARGB_8888);
            Canvas c=new Canvas(face);c.scale(432f/root.getWidth(),432f/root.getHeight());root.draw(c);
            faces[step]=face;
            if(step==0)localChat();
            if(step==1)column.getChildAt(1).performClick();
            if(step==2){chat.leave();settings();}
            if(++step<faces.length){handler.postDelayed(this::capture,350);return;}
            for(int i=0;i<4;i++)write(faces[i],"screen"+i);
            Bitmap gallery=Bitmap.createBitmap(1504,654,Bitmap.Config.ARGB_8888);
            c=new Canvas(gallery);c.drawColor(0xff101214);
            Paint p=new Paint(Paint.ANTI_ALIAS_FLAG|Paint.FILTER_BITMAP_FLAG);
            p.setTypeface(Typeface.create("sans-serif-medium",Typeface.NORMAL));p.setTextSize(44);
            p.setColor(BLUE);c.drawText("›_",44,67,p);p.setColor(FG);c.drawText("Watdex",112,67,p);
            p.setColor(SECOND);p.setTextSize(25);p.setTextAlign(Paint.Align.RIGHT);
            c.drawText("Galaxy Watch7   /   0.8",1452,62,p);
            for(int i=0;i<3;i++){
                float x=260+492*i,y=340;
                p.setStyle(Paint.Style.FILL);
                p.setShader(new LinearGradient(x-216,y-216,x+216,y+216,0xff656c70,0xff272b2f,Shader.TileMode.CLAMP));
                c.drawCircle(x,y,222,p);p.setShader(null);
                BitmapShader shader=new BitmapShader(faces[i],Shader.TileMode.CLAMP,Shader.TileMode.CLAMP);
                Matrix m=new Matrix();m.setTranslate(x-216,y-216);shader.setLocalMatrix(m);
                p.setShader(shader);c.drawCircle(x,y,216,p);p.setShader(null);
                p.setTextAlign(Paint.Align.CENTER);p.setColor(0xffcbd1d3);p.setTextSize(27);
                c.drawText(new String[]{"홈","대화 목록","답변"}[i],x,615,p);
            }
            write(gallery,"watdex");finish();
        }catch(Exception e){throw new RuntimeException(e);}
    }
}
