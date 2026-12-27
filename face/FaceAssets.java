import java.awt.*;
import java.awt.geom.*;
import java.awt.image.BufferedImage;
import java.io.*;
import javax.imageio.ImageIO;

/** Generates the actual dial glyphs, tap targets and watch picker preview. Run on Windows. */
public class FaceAssets {
    static final Color MINT=new Color(0x88EECD),INK=new Color(0x072823);
    static final int S=3;
    static File out;
    static BufferedImage canvas(int w,int h){
        return new BufferedImage(w*S,h*S,BufferedImage.TYPE_INT_ARGB);
    }
    static Graphics2D g(BufferedImage im){
        Graphics2D g=im.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING,RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING,RenderingHints.VALUE_TEXT_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_INTERPOLATION,RenderingHints.VALUE_INTERPOLATION_BICUBIC);
        g.scale(S,S);
        return g;
    }
    static void write(BufferedImage im,String name,int divisor)throws Exception{
        BufferedImage small=new BufferedImage(im.getWidth()/divisor,im.getHeight()/divisor,BufferedImage.TYPE_INT_ARGB);
        Graphics2D g=small.createGraphics();
        g.drawImage(im.getScaledInstance(small.getWidth(),small.getHeight(),Image.SCALE_AREA_AVERAGING),0,0,null);g.dispose();
        ImageIO.write(small,"png",new File(out,name+".png"));
    }
    static void line(Graphics2D g,float w){g.setStroke(new BasicStroke(w,BasicStroke.CAP_ROUND,BasicStroke.JOIN_ROUND));}
    static void text(Graphics2D g,String value,String family,int size,boolean bold,int cx,int cy){
        Font font=new Font(family,bold?Font.BOLD:Font.PLAIN,size);
        Shape shape=font.createGlyphVector(g.getFontRenderContext(),value).getOutline();
        Rectangle2D bounds=shape.getBounds2D();
        g.fill(AffineTransform.getTranslateInstance(cx-bounds.getCenterX(),cy-bounds.getCenterY()).createTransformedShape(shape));
    }
    static BufferedImage digit(int d){
        BufferedImage im=canvas(d==10?28:76,116);
        Graphics2D g=g(im);
        g.setColor(new Color(0xF2F7F6));
        line(g,15);
        Path2D.Double p=new Path2D.Double();
        switch(d){
            case 0:
                g.draw(new RoundRectangle2D.Double(13,11,50,94,49,49));break;
            case 1:
                p.moveTo(16,29);p.lineTo(43,11);p.lineTo(43,105);break;
            case 2:
                p.moveTo(13,34);p.curveTo(13,1,63,3,63,34);
                p.curveTo(63,58,13,72,13,105);p.lineTo(64,105);break;
            case 3:
                p.moveTo(14,23);p.curveTo(24,3,62,6,62,32);
                p.curveTo(62,48,50,56,34,56);p.curveTo(50,56,63,62,63,80);
                p.curveTo(63,109,26,113,13,91);break;
            case 4:
                p.moveTo(53,105);p.lineTo(53,11);p.lineTo(45,11);
                p.lineTo(10,71);p.lineTo(10,76);p.lineTo(66,76);break;
            case 5:
                p.moveTo(60,11);p.lineTo(17,11);p.lineTo(14,54);
                p.curveTo(27,39,63,39,63,71);p.lineTo(63,79);
                p.curveTo(63,109,26,113,14,91);break;
            case 6:case 9:
                if(d==9)g.rotate(Math.PI,38,58);
                p.moveTo(59,20);p.curveTo(48,4,13,7,13,39);
                p.lineTo(13,80);p.curveTo(13,114,63,114,63,80);
                p.lineTo(63,75);p.curveTo(63,41,13,41,13,75);break;
            case 7:
                p.moveTo(11,11);p.lineTo(64,11);p.lineTo(64,16);p.lineTo(24,105);break;
            case 8:
                g.draw(new RoundRectangle2D.Double(15,11,46,45,44,44));
                g.draw(new RoundRectangle2D.Double(13,56,50,49,48,48));break;
            case 10:
                g.setColor(MINT);
                for(int y:new int[]{35,81})g.fill(new Ellipse2D.Double(5,y-9,18,18));break;
        }
        g.draw(p);g.dispose();return im;
    }
    static BufferedImage track(){
        BufferedImage im=canvas(432,432);Graphics2D g=g(im);
        g.translate(216,216);
        for(int i=0;i<60;i++){
            boolean major=i%5==0,cardinal=i%15==0;
            g.setColor(cardinal?MINT:new Color(major?0x718381:0x354141));
            line(g,cardinal?4:major?3:2);
            g.drawLine(0,-205,0,cardinal?-192:major?-195:-201);
            g.rotate(Math.PI/30);
        }
        g.translate(-216,-216);
        line(g,2);g.setColor(new Color(0xA3B2AF));
        g.drawRoundRect(166,368,25,14,5,5);g.fillRoundRect(193,372,3,6,2,2);
        g.dispose();return im;
    }
    static BufferedImage button(boolean voice){
        // Keep a generous tap area around the visible 76-unit circle.
        BufferedImage im=canvas(96,96); Graphics2D g=g(im);
        g.setColor(voice?MINT:new Color(0x16342F));
        g.fillOval(10,10,76,76);
        if(voice){
            g.setColor(INK);line(g,3.6f);
            g.fillRoundRect(41,29,14,25,14,14);
            g.draw(new Arc2D.Double(35,34,26,26,180,180,Arc2D.OPEN));
            g.drawLine(48,60,48,67);
        }else{
            g.setColor(MINT);line(g,5);
            g.drawPolyline(new int[]{31,43,31},new int[]{36,48,60},3);
            g.drawLine(50,59,65,59);
        }
        g.dispose();return im;
    }
    static BufferedImage render(boolean sleep,String time){
        BufferedImage im=canvas(432,432);Graphics2D g=g(im);
        g.clip(new Ellipse2D.Double(0,0,432,432));
        g.setColor(Color.BLACK);g.fillRect(0,0,432,432);
        if(!sleep){
            g.drawImage(track(),0,0,432,432,null);
            g.drawImage(button(false),112,254,96,96,null);
            g.drawImage(button(true),224,254,96,96,null);
            g.setColor(MINT);g.fillRect(169,371,15,8);
            g.setColor(new Color(0xCCDBD8));text(g,"12월 26일  토","Malgun Gothic",26,false,216,80);
            g.setColor(new Color(0xA3B2AF));text(g,"81%","Segoe UI",22,true,229,375);
        }else g.setComposite(AlphaComposite.SrcOver.derive(115/255f));
        int x=50;
        for(char c:time.toCharArray()){
            int w=c==':'?28:76;
            g.drawImage(digit(c==':'?10:c-'0'),x,sleep?158:116,w,116,null);
            x+=w;
        }
        g.dispose();return im;
    }
    public static void main(String[] args)throws Exception{
        out=new File(args[0]);out.mkdirs();
        if(!new Font("Malgun Gothic",Font.PLAIN,24).canDisplay('말'))throw new IOException("Korean typeface required");
        for(int d=0;d<=10;d++)write(digit(d),d==10?"colon":"digit_"+d,S);
        write(track(),"track",S);write(button(false),"watdex",S);write(button(true),"voice",S);
        write(render(false,"14:36"),"preview",S);
        out=new File(args[1]);out.mkdirs();
        BufferedImage im=canvas(980,496);Graphics2D g=g(im);
        g.setColor(new Color(0x15191B));g.fillRect(0,0,980,496);
        for(int i=0;i<2;i++){
            int x=32+484*i;
            g.setPaint(new GradientPaint(x,15,new Color(0x617070),x+432,410,new Color(0x263233)));
            g.fillOval(x-4,28,440,440);
            g.drawImage(render(i==1,"14:36"),x,32,432,432,null);
        }
        g.dispose();write(im,"Watdex-Dial",S);
        BufferedImage sheet=canvas(760,116);g=g(sheet);
        g.setColor(Color.BLACK);g.fillRect(0,0,760,116);
        for(int d=0;d<10;d++)g.drawImage(digit(d),76*d,0,76,116,null);
        g.dispose();write(sheet,"digits",S);
    }
}
