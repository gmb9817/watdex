package dev.jimbot.watch;
import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
// Only Android's privileged shell can provision this activity (see manifest).
public final class WatchPair extends Activity {
    @Override public void onCreate(Bundle b){
        super.onCreate(b);
        String key=getIntent().getStringExtra("session");
        getIntent().removeExtra("session");
        if(key!=null&&key.matches("[0-9a-f]{64}")){
            getSharedPreferences("wear",MODE_PRIVATE).edit().putString("key",key).commit();
            startActivity(new Intent(this,WearCodex.class).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TASK|Intent.FLAG_ACTIVITY_NEW_TASK));
        }
        finish();
    }
}
