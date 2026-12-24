package dev.jimbot.watch;

/** Only suspend screens that have no pending edits or work and can be restored. */
final class PowerPolicy {
    static boolean canRest(String page,boolean foreground,boolean connected,int pending,int runs,boolean busy,boolean saving){
        if(foreground||!connected||pending!=0||runs!=0||busy||saving)return false;
        switch(page){
            case "watch":case "settings":case "history":case "chat":case "files":case "fresh":return true;
            default:return false;
        }
    }
    static int frameDelay(boolean saving,int length){
        if(!saving)return 140;
        return length>1600?650:320;
    }
}
