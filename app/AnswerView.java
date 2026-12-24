package dev.jimbot.watch;

import android.app.AlertDialog;
import android.content.Intent;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.text.*;
import android.text.method.LinkMovementMethod;
import android.text.style.*;
import android.view.*;
import android.widget.*;
import static dev.jimbot.watch.SessionActivity.*;
import static dev.jimbot.watch.WatchMarkdown.*;

/** A native, vertically scrollable Codex reply on a round display. */
final class AnswerView extends LinearLayout {
    private final WearCodex a;
    private String source;
    AnswerView(WearCodex owner,String markdown){
        super(owner);a=owner;setOrientation(VERTICAL);
        setPadding(a.p(7),a.p(7),a.p(7),a.p(12));
        a.column.addView(this,-1,-2);
        show(markdown);
    }
    void show(String markdown){
        if(markdown.equals(source))return;
        source=markdown;removeAllViews();
        for(Part p:WatchMarkdown.parse(source))addPart(p);
    }
    private void addPart(Part p){
        if(p.rule){
            View line=new View(a);line.setBackgroundColor(0xff37383c);
            LayoutParams lp=new LayoutParams(-1,a.p(1));lp.setMargins(0,a.p(12),0,a.p(12));addView(line,lp);return;
        }
        LinearLayout row=new LinearLayout(a);
        LayoutParams lp=new LayoutParams(-1,-2);
        lp.leftMargin=a.p(Math.min(3,Math.max(0,p.indent-1))*14);
        lp.topMargin=a.p(getChildCount()==0?4:p.heading>0?22:p.indent>0?7:13);
        addView(row,lp);
        if(p.indent>0){
            TextView marker=a.text(p.marker,24,0xffbec1c8,true);
            marker.setGravity(Gravity.START);
            row.addView(marker,a.p(p.marker.length()>2?45:29),-2);
        }
        LinearLayout block=new LinearLayout(a);block.setOrientation(VERTICAL);
        row.addView(block,new LayoutParams(0,-2,1));
        if(p.code||p.table){
            GradientDrawable bg=new GradientDrawable();bg.setCornerRadius(a.p(15));
            bg.setColor(p.code?0xff191a1e:0xff131417);
            bg.setStroke(a.p(1),0xff303136);block.setBackground(bg);
            block.setPadding(a.p(14),a.p(12),a.p(14),a.p(13));
            if(!p.language.isEmpty()){
                TextView lang=a.text(p.language,19,SECOND,true);
                lang.setGravity(Gravity.START);lang.setPadding(0,0,0,a.p(8));block.addView(lang,-1,-2);
            }
        }
        int size=p.heading==1?33:p.heading==2?30:p.heading>0?27:p.code?22:p.table?23:25;
        TextView v=a.text("",size,p.quote?0xffc0c2ca:FG,p.heading>0);
        v.setGravity(Gravity.START);v.setLineSpacing(a.p(p.code?4:6),1);
        if(p.heading>0)v.setTypeface(Typeface.DEFAULT_BOLD);
        if(p.code){v.setTypeface(Typeface.MONOSPACE);v.setTextColor(0xffdee7f5);}
        SpannableString s=new SpannableString(p.text);
        if(p.quote&&s.length()>0)span(s,new QuoteSpan(0xff73757c,a.p(4),a.p(13)),0,s.length());
        for(Mark m:p.marks){
            int i=m.start,j=m.end;
            switch(m.style){
                case BOLD:span(s,new StyleSpan(Typeface.BOLD),i,j);break;
                case ITALIC:span(s,new StyleSpan(Typeface.ITALIC),i,j);break;
                case STRIKE:span(s,new StrikethroughSpan(),i,j);break;
                case CODE:
                    span(s,new TypefaceSpan("monospace"),i,j);
                    span(s,new RelativeSizeSpan(.91f),i,j);
                    span(s,new BackgroundColorSpan(0xff292b30),i,j);
                    span(s,new ForegroundColorSpan(0xffe5ebf6),i,j);break;
                case LABEL:
                    span(s,new StyleSpan(Typeface.BOLD),i,j);
                    span(s,new ForegroundColorSpan(0xffabb7ca),i,j);break;
                case LINK:
                    Uri uri=Uri.parse(m.url);
                    if(("https".equalsIgnoreCase(uri.getScheme())||"http".equalsIgnoreCase(uri.getScheme()))&&uri.getHost()!=null){
                        span(s,new ClickableSpan(){
                            public void onClick(View ignored){askToOpen(uri);}
                        },i,j);
                        v.setMovementMethod(LinkMovementMethod.getInstance());
                        v.setFocusable(false);v.setLinkTextColor(BLUE);
                    }else span(s,new ForegroundColorSpan(BLUE),i,j);
                    break;
            }
        }
        v.setText(s);block.addView(v,-1,-2);
    }
    private static void span(SpannableString s,Object style,int start,int end){
        s.setSpan(style,start,end,Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
    }
    private void askToOpen(Uri uri){
        new AlertDialog.Builder(a).setTitle("링크 열기").setMessage(uri.toString())
            .setNegativeButton("취소",null).setPositiveButton("열기",(dialog,which)->{
                try{a.startActivity(new Intent(Intent.ACTION_VIEW,uri).addCategory(Intent.CATEGORY_BROWSABLE));}
                catch(RuntimeException e){Toast.makeText(a,"링크를 열 수 없어.",Toast.LENGTH_SHORT).show();}
            }).show();
    }
}
