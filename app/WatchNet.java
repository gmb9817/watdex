package dev.jimbot.watch;

import java.io.*;
import java.net.*;
import java.util.concurrent.*;
import java.util.concurrent.atomic.AtomicBoolean;

// The musl build has no Android DNS resolver. Resolve only known Codex HTTPS destinations
// using Android's resolver. The official CLI owns TLS and verifies the remote certificate.
final class WatchNet implements AutoCloseable {
    // System screens can destroy the Activity while a tool is running. The relay
    // holds no Activity references. Hand it to the next screen or expire it.
    private static WatchNet saved;
    private static final android.os.Handler main=new android.os.Handler(android.os.Looper.getMainLooper());
    private static final Runnable expire=()->{if(saved!=null){saved.close();saved=null;}};
    static void retain(WatchNet net){
        if(net==null)return;
        main.removeCallbacks(expire);
        if(saved!=null&&saved!=net)saved.close();
        saved=net;main.postDelayed(expire,600000);
    }
    static WatchNet acquire(){
        main.removeCallbacks(expire);
        WatchNet net=saved;saved=null;
        if(net==null){net=new WatchNet();net.start();}
        return net;
    }
    private final ExecutorService jobs=Executors.newCachedThreadPool();
    private final Semaphore capacity=new Semaphore(6);
    private final AtomicBoolean closed=new AtomicBoolean();
    private final java.util.Set<Socket> live=ConcurrentHashMap.newKeySet();
    private volatile ServerSocket listener;
    void start(){
        jobs.execute(()->{
            try(ServerSocket server=new ServerSocket()){
                listener=server;
                if(closed.get())return;
                server.setReuseAddress(true);
                server.bind(new InetSocketAddress(InetAddress.getByName("127.0.0.1"),38491),4);
                while(!closed.get()){
                    Socket client=server.accept();
                    if(!capacity.tryAcquire()){client.close();continue;}
                    live.add(client);
                    jobs.execute(()->{try{route(client);}catch(Exception ignored){}finally{closeOne(client);capacity.release();}});
                }
            }catch(Exception ignored){}
        });
    }
    private void route(Socket local)throws IOException{
        local.setSoTimeout(4500);
        InputStream in=local.getInputStream();
        byte[] raw=new byte[4096];int n=0;
        while(n<raw.length){
            int c=in.read();if(c<0)return;raw[n++]=(byte)c;
            if(n>=4&&raw[n-4]==13&&raw[n-3]==10&&raw[n-2]==13&&raw[n-1]==10)break;
        }
        String line=new String(raw,0,n,"US-ASCII").split("\r\n")[0];
        if(!line.matches("CONNECT (auth\\.openai\\.com|api\\.openai\\.com|chatgpt\\.com|ab\\.chatgpt\\.com):443 HTTP/1\\.[01]"))return;
        String host=line.substring(8,line.indexOf(':'));
        Socket remote=new Socket(Proxy.NO_PROXY);live.add(remote);
        try{
            remote.connect(new InetSocketAddress(host,443),10000);remote.setSoTimeout(120000);local.setSoTimeout(120000);
            local.getOutputStream().write("HTTP/1.1 200 Connection Established\r\n\r\n".getBytes("US-ASCII"));
            jobs.execute(()->pump(local,remote));pump(remote,local);
        }finally{closeOne(remote);}
    }
    private void pump(Socket a,Socket b){
        try{
            byte[] data=new byte[16384];int n;
            while(!closed.get()&&(n=a.getInputStream().read(data))>0)b.getOutputStream().write(data,0,n);
        }catch(IOException ignored){}finally{closeOne(a);closeOne(b);}
    }
    void closeOne(Socket s){live.remove(s);try{s.close();}catch(IOException ignored){}}
    public void close(){
        closed.set(true);
        try{if(listener!=null)listener.close();}catch(IOException ignored){}
        for(Socket s:live)closeOne(s);
        jobs.shutdownNow();
    }
}
