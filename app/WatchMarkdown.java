package dev.jimbot.watch;

import java.util.*;
import org.commonmark.node.*;
import org.commonmark.node.Link;
import org.commonmark.parser.Parser;
import org.commonmark.ext.gfm.strikethrough.*;
import org.commonmark.ext.gfm.tables.*;

/** Parse once per display update. No WebView, remote image fetches or HTML execution. */
final class WatchMarkdown {
    private static final Parser PARSER=Parser.builder().extensions(Arrays.asList(
        TablesExtension.create(),StrikethroughExtension.create())).build();
    enum Style { BOLD, ITALIC, STRIKE, CODE, LINK, LABEL }
    static final class Mark {
        final int start,end;
        final Style style;
        final String url;
        Mark(int a,int b,Style s,String u){start=a;end=b;style=s;url=u;}
    }
    static final class Part {
        final StringBuilder text=new StringBuilder();
        final List<Mark> marks=new ArrayList<>();
        int heading,indent;
        boolean code,quote,rule,table;
        String language="",marker="";
        void mark(int start,Style s,String url){
            if(start<text.length())marks.add(new Mark(start,text.length(),s,url));
        }
    }
    private final List<Part> parts=new ArrayList<>();
    static List<Part> parse(String source){
        WatchMarkdown md=new WatchMarkdown();
        try{
            md.blocks(PARSER.parse(source),false,0);
            if(!md.parts.isEmpty())return md.parts;
        }catch(RuntimeException | StackOverflowError malformed){/* Keep the response readable. */}
        Part plain=new Part();plain.text.append(source);
        return Collections.singletonList(plain);
    }
    private void blocks(Node parent,boolean quote,int indent){
        if(indent>20)throw new IllegalArgumentException("Nesting limit");
        int number=parent instanceof OrderedList?((OrderedList)parent).getMarkerStartNumber():1;
        for(Node n=parent.getFirstChild();n!=null;n=n.getNext()){
            if(n instanceof ListItem){
                int start=parts.size();
                blocks(n,quote,indent+1);
                if(start<parts.size())parts.get(start).marker=parent instanceof OrderedList?(number++)+".":"•";
            }else if(n instanceof ListBlock||n instanceof BlockQuote){
                blocks(n,quote||n instanceof BlockQuote,indent);
            }else if(n instanceof TableBlock){
                table(n,quote,indent);
            }else{
                Part p=new Part();p.quote=quote;p.indent=indent;
                if(n instanceof Heading)p.heading=((Heading)n).getLevel();
                if(n instanceof FencedCodeBlock||n instanceof IndentedCodeBlock){
                    p.code=true;
                    String code;
                    if(n instanceof FencedCodeBlock){
                        FencedCodeBlock f=(FencedCodeBlock)n;
                        code=f.getLiteral();
                        String info=f.getInfo()==null?"":f.getInfo().trim().split("\\s+",2)[0];
                        if(info.matches("[a-zA-Z0-9_+.#-]{1,20}"))p.language=info;
                    }else code=((IndentedCodeBlock)n).getLiteral();
                    p.text.append(code.endsWith("\n")?code.substring(0,code.length()-1):code);
                }else if(n instanceof ThematicBreak)p.rule=true;
                else if(n instanceof HtmlBlock)p.text.append(((HtmlBlock)n).getLiteral());
                else inline(n,p);
                parts.add(p);
            }
        }
    }
    private static void inline(Node parent,Part p){
        for(Node n=parent.getFirstChild();n!=null;n=n.getNext()){
            int start=p.text.length();
            if(n instanceof Text)p.text.append(((Text)n).getLiteral());
            else if(n instanceof SoftLineBreak||n instanceof HardLineBreak)p.text.append('\n');
            else if(n instanceof Code){
                p.text.append(((Code)n).getLiteral());
                p.mark(start,Style.CODE,null);
            }else if(n instanceof HtmlInline){
                String s=((HtmlInline)n).getLiteral();
                p.text.append(s.matches("(?i)<br\\s*/?>")?"\n":s);
            }else{
                inline(n,p);
                if(n instanceof StrongEmphasis)p.mark(start,Style.BOLD,null);
                if(n instanceof Emphasis)p.mark(start,Style.ITALIC,null);
                if(n instanceof Strikethrough)p.mark(start,Style.STRIKE,null);
                if(n instanceof Link||n instanceof Image){
                    String url=n instanceof Link?((Link)n).getDestination():((Image)n).getDestination();
                    if(start==p.text.length())p.text.append(n instanceof Image?"이미지":url);
                    p.mark(start,Style.LINK,url);
                }
            }
        }
    }
    // Stack each row so a wide table fits a round display without horizontal scrolling.
    private void table(Node table,boolean quote,int indent){
        List<String> headers=new ArrayList<>();
        int start=parts.size();
        for(Node group=table.getFirstChild();group!=null;group=group.getNext()){
            for(Node row=group.getFirstChild();row!=null;row=row.getNext()){
                Part p=new Part();p.table=true;p.indent=indent;p.quote=quote;
                int col=0;
                for(Node cell=row.getFirstChild();cell!=null;cell=cell.getNext(),col++){
                    if(group instanceof TableHead){
                        Part h=new Part();inline(cell,h);headers.add(h.text.toString());continue;
                    }
                    if(col>0)p.text.append('\n');
                    if(col<headers.size()&&!headers.get(col).isEmpty()){
                        int pos=p.text.length();p.text.append(headers.get(col)).append("  ");
                        p.mark(pos,Style.LABEL,null);
                    }
                    inline(cell,p);
                }
                if(p.text.length()>0)parts.add(p);
            }
        }
        if(start==parts.size()){
            Part p=new Part();p.table=true;p.text.append(String.join(" · ",headers));parts.add(p);
        }
    }
}
