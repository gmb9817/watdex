package dev.jimbot.watch;
public class PowerTest {
    private static int count;
    static void check(boolean value){if(!value)throw new AssertionError(count);count++;}
    public static void main(String[] args){
        for(String page:new String[]{"watch","settings","history","chat","files","fresh"}){
            check(PowerPolicy.canRest(page,false,true,0,0,false,false));
            check(!PowerPolicy.canRest(page,true,true,0,0,false,false));
            check(!PowerPolicy.canRest(page,false,true,0,1,false,false));
            check(!PowerPolicy.canRest(page,false,true,1,0,false,false));
            check(!PowerPolicy.canRest(page,false,true,0,0,true,false));
            check(!PowerPolicy.canRest(page,false,true,0,0,false,true));
        }
        for(String page:new String[]{"edit","voiceCheck","review","chatDeleting","login","running","save","removeCheck"})
            check(!PowerPolicy.canRest(page,false,true,0,0,false,false));
        check(PowerPolicy.frameDelay(true,10)>PowerPolicy.frameDelay(false,10));
        check(PowerPolicy.frameDelay(true,2000)>PowerPolicy.frameDelay(true,10));
        System.out.println("Power checks passed: "+count);
    }
}
