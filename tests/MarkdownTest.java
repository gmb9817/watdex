package dev.jimbot.watch;
import java.util.*;
import static dev.jimbot.watch.WatchMarkdown.*;
public class MarkdownTest {
    private static int tests;
    static void check(boolean condition){
        tests++;
        if(!condition)throw new AssertionError("Markdown check "+tests);
    }
    public static void main(String[] args){
        List<Part> p=parse("## 제목\n\n**강조** *기울임* ~~취소~~ `a_b` [링크](https://example.org) &amp;\n\n> 인용\n\n3. 순서\n4. 다음\n   - 하위\n\n---\n\n```js\n  **literal**\n```");
        check(p.get(0).heading==2&&p.get(0).text.toString().equals("제목"));
        check(p.get(1).text.toString().equals("강조 기울임 취소 a_b 링크 &"));
        check(p.get(1).marks.size()==5);
        check(p.get(1).marks.get(3).style==Style.CODE);
        check("https://example.org".equals(p.get(1).marks.get(4).url));
        check(p.get(2).quote);
        check("3.".equals(p.get(3).marker)&&"4.".equals(p.get(4).marker));
        check(p.get(5).indent==2&&"•".equals(p.get(5).marker));
        check(p.get(6).rule);
        check(p.get(7).code&&"js".equals(p.get(7).language)&&"  **literal**".contentEquals(p.get(7).text));
        p=parse("|이름|수량|\n|---|---|\n|사과|**2**|\n|포도|1|");
        check(p.size()==2&&p.get(0).table);
        check(p.get(0).text.toString().equals("이름  사과\n수량  2"));
        check(p.get(0).marks.size()==3);
        check(parse("```sh\necho hi").get(0).code);
        check(parse("a **bold** end").get(0).marks.get(0).end==6);
        System.out.println("Markdown checks passed: "+tests);
    }
}
