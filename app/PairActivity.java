package dev.jimbot.watch;
import android.app.Activity;
import android.os.Bundle;
import android.content.*;
import android.widget.Toast;
import java.net.*;
import java.io.*;
import org.json.JSONObject;
import java.nio.charset.StandardCharsets;

public final class PairActivity extends Activity {
    static JSONObject post(Context ctx,String method,JSONObject input)throws Exception{
        String key=ctx.getSharedPreferences("private",0).getString("device","");
        if(!method.equals("pair")&&key.isEmpty())throw new IOException("pair");
        HttpURLConnection c=(HttpURLConnection)new URL("http://127.0.0.1:37841/v2/"+method).openConnection(Proxy.NO_PROXY);
        try{
            c.setConnectTimeout(3000); c.setReadTimeout(36000); c.setInstanceFollowRedirects(false);
            c.setRequestMethod("POST");c.setDoOutput(true);
            c.setRequestProperty("Content-Type","application/json");
            c.setRequestProperty("X-JimBot",Link.KEY);
            if(!method.equals("pair"))c.setRequestProperty("X-JimBot-Device",key);
            byte[] body=input.toString().getBytes(StandardCharsets.UTF_8);
            c.setFixedLengthStreamingMode(body.length);
            try(OutputStream out=c.getOutputStream()){out.write(body);}
            int code=c.getResponseCode();
            if(code!=200)throw new IOException(code==403?"pair":code==410?"refresh":code==409?"busy":"pc");
            try(BufferedReader br=new BufferedReader(new InputStreamReader(c.getInputStream(),StandardCharsets.UTF_8))){
                return new JSONObject(br.readLine());
            }
        }finally{c.disconnect();}
    }
    @Override protected void onCreate(Bundle state){
        super.onCreate(state);
        String ticket=getIntent().getStringExtra("ticket");getIntent().removeExtra("ticket");
        if(ticket==null||!ticket.matches("[0-9a-f]{64}")){finish();return;}
        new Thread(()->{
            boolean saved=false;
            try{
                String key=post(this,"pair",new JSONObject().put("ticket",ticket)).getString("key");
                if(key.matches("[0-9a-f]{64}"))saved=getSharedPreferences("private",0).edit().putString("device",key).commit();
            }catch(Exception ignored){}
            final boolean ok=saved;
            runOnUiThread(()->{
                if(isDestroyed())return;
                startActivity(new Intent(this,SessionActivity.class).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP));
                Toast.makeText(this,ok?"노트북 연결 완료":"PC에서 다시 연결해 줘",Toast.LENGTH_SHORT).show();
                finish();
            });
        }).start();
    }
}
