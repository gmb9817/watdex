package dev.jimbot.watch;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;

/** Watch face shortcut. Never forward extras, transcripts or commands from another app. */
public final class QuickVoice extends Activity {
    static final String ACTION="dev.jimbot.watch.QUICK_VOICE";
    @Override protected void onCreate(Bundle state){
        super.onCreate(state);
        if(state==null)startActivity(new Intent(this,WearCodex.class).setAction(ACTION)
            .addFlags(Intent.FLAG_ACTIVITY_REORDER_TO_FRONT|Intent.FLAG_ACTIVITY_SINGLE_TOP));
        finish();
    }
}
