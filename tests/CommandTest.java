package dev.jimbot.watch;
public final class CommandTest{
    public static void main(String[] args){
        String[][] cases={{"왓덱스야 노트북 찾아줘","BELL"},{"Watdex PC 찾아줘","BELL"},{"왓덱스야 노트북 찾지 마","HELP"},{"와트덱스야 노트북 찾아줘","BELL"},{"PC 상태","STATUS"},{"지금 몇 시야?","CLOCK"},{"내 워치 배터리는?","BATTERY"},{"신호음 울려 줘","BELL"},{"노트북 찾아주지 마","HELP"},{"음악 재생","HELP"},{"","HELP"},{"컴퓨터 메모리","STATUS"},{"노트북 찾아줘 취소","HELP"},{"노트북 찾아봐","BELL"},{"배터리 얼마나 남았어","BATTERY"}};
        for(String[] c:cases)if(!Commands.parse(c[0]).name().equals(c[1])) throw new AssertionError(c[0]);
        System.out.println("Voice intent checks passed: "+cases.length);
    }
}
