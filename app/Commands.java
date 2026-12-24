package dev.jimbot.watch;
import java.util.Locale;

public final class Commands {
    private Commands() {}
    public enum Action { STATUS, BELL, CLOCK, BATTERY, HELP }
    public static Action parse(String input) {
        String s = input.toLowerCase(Locale.ROOT).replaceAll("[^가-힣a-z0-9]","");
        if (s.matches(".*(말아|말고|마$|마라|마세요|안해|취소|그만|하지|꺼줘|끄기|중지|금지|중단|싫어|않|안돼|아니).*")) return Action.HELP;
        if (s.matches("(헤이)?(왓덱스야?|와트덱스야?|watdex야?)?(내)?(노트북|pc|피씨|피시|컴퓨터|신호음|벨)(을|를|에서)?(찾아|찾기|어디있어|어딨어|울려|소리내|소리울려|벨울려|신호음울려)(줘|주세요|봐)?")) return Action.BELL;
        if (s.contains("배터리") || s.contains("밧데리") || s.contains("충전량")) return Action.BATTERY;
        if (s.contains("몇시") || s.contains("시간") || s.contains("날짜") || s.contains("며칠")) return Action.CLOCK;
        if (s.matches(".*(컴퓨터|노트북|pc|피시|피씨|상태|메모리|램|연결).*")) return Action.STATUS;
        return Action.HELP;
    }
}
