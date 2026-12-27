using System;
using System.Drawing;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace Watdex {
    internal sealed class Wizard:Form {
        readonly Color ink=Color.FromArgb(244,246,248), muted=Color.FromArgb(178,185,192), mint=Color.FromArgb(136,238,205);
        readonly Label status=new Label();
        readonly Panel body=new Panel();
        readonly ProgressBar progress=new ProgressBar();
        bool working;
        string device,model;
        [STAThread] static void Main(string[] args){
            Application.EnableVisualStyles();
            using(var guard=new Mutex(false,"Local\\Watdex.Setup.09")){
                try{if(!guard.WaitOne(0)){MessageBox.Show("Watdex 설치 창이 이미 열려 있어요.");return;}}
                catch(AbandonedMutexException){}
                try{Application.Run(new Wizard());}finally{guard.ReleaseMutex();}
            }
        }
        Wizard(){
            Text="Watdex  ·  Galaxy Watch";
            Font=new Font("Malgun Gothic",10);
            AutoScaleMode=AutoScaleMode.Dpi;
            ClientSize=new Size(540,528);
            FormBorderStyle=FormBorderStyle.FixedSingle;MaximizeBox=false;StartPosition=FormStartPosition.CenterScreen;
            BackColor=Color.FromArgb(17,19,21);ForeColor=ink;
            Label brand=new Label{Text="›_   Watdex",ForeColor=mint,Font=new Font("Segoe UI",17,FontStyle.Bold)};
            brand.SetBounds(32,20,230,42);Controls.Add(brand);
            string build="Galaxy Watch   /   0.9.2";
#if PERSONAL
            build="개인 업데이트   /   0.9.2";
#endif
#if DIAL
            build="Watdex Dial   /   0.9.2";
#endif
            Label version=new Label{Text=build,TextAlign=ContentAlignment.MiddleRight,ForeColor=muted};
            version.SetBounds(266,26,240,30);Controls.Add(version);
            body.SetBounds(32,80,476,344);Controls.Add(body);
            status.SetBounds(34,439,472,72);status.ForeColor=muted;Controls.Add(status);
            progress.SetBounds(33,424,473,4);progress.Visible=false;progress.Style=ProgressBarStyle.Marquee;Controls.Add(progress);
            FormClosing+=(s,e)=>{if(working&&e.CloseReason==CloseReason.UserClosing)e.Cancel=true;};
            Home();
        }
        void Clear(){
            while(body.Controls.Count>0)body.Controls[0].Dispose();
            status.Text="";
        }
        void Line(string text,int y,int h,bool headline=false){
            var label=new Label{Text=text,ForeColor=headline?ink:muted};
            if(headline)label.Font=new Font("Malgun Gothic",16,FontStyle.Bold);
            label.SetBounds(0,y,474,h);body.Controls.Add(label);
        }
        void Button(string text,int x,int y,int width,Action click,bool primary=true){
            var b=new Button{Text=text,FlatStyle=FlatStyle.Flat,Cursor=Cursors.Hand,
                BackColor=primary?mint:Color.FromArgb(43,47,51),ForeColor=primary?Color.Black:ink,
                Font=new Font("Malgun Gothic",10,FontStyle.Bold)};
            b.FlatAppearance.BorderSize=0;b.SetBounds(x,y,width,46);
            b.Click+=(s,e)=>click();body.Controls.Add(b);
        }
        TextBox Field(int x,int y,int w,bool mask=false){
            var t=new TextBox{Font=new Font("Segoe UI",13),UseSystemPasswordChar=mask,MaxLength=mask?6:21};
            t.SetBounds(x,y,w,36);body.Controls.Add(t);return t;
        }
        void Report(string message){BeginInvoke((Action)(()=>status.Text=message));}
        async void Work(string message,Action action,Action done){
            if(working)return;
            working=true;body.Enabled=false;progress.Visible=true;status.Text=message;
            try{await Task.Run(action);status.Text="";done();}
            catch(Exception e){status.Text=e.Message;}
            finally{working=false;body.Enabled=true;progress.Visible=false;}
        }
        void Home(){
            Clear();Line("Galaxy Watch 연결하기",0,46,true);
            Line("1   PC와 워치를 같은 Wi-Fi에 연결하세요.",65,36);
            Line("2   워치 설정 → 워치 정보 → 소프트웨어 정보에서\n     소프트웨어 버전을 5회 눌러 개발자 옵션을 켜세요.",108,62);
            Line("3   설정 → 개발자 옵션에서 ADB 디버깅과 무선 디버깅을\n     켜고 워치 화면을 열어 두세요.",178,62);
            Button("워치 찾기",0,277,474,()=>Search(""));
            status.Text="Google의 Android 플랫폼 도구를 자동으로 내려받아요.\n처음 연결하는 워치라면 다음 화면에서 페어링할 수 있어요.";
        }
        void Search(string address){
            bool installed=false;
            Work("연결된 워치를 확인하고 있어요.",()=>{
                Installer.Prepare();
                if(address!="")Installer.Connect(address);
                device=Installer.Find();
                if(device!=null){model=Installer.Inspect(device);installed=Installer.Installed(device);}
            },()=>{if(device==null)Pair(false);else Ready(installed);});
        }
        void Pair(bool paired){
            Clear();Line(paired?"연결용 주소 입력":"워치 페어링",0,45,true);
            if(!paired){
                Line("워치의 무선 디버깅 → 새 기기 페어링을 여세요.\n해당 화면의 주소와 코드를 아래에 입력하세요.",52,60);
                Line("IP 주소:포트                                   페어링 코드",123,30);
                var address=Field(0,153,285);var pin=Field(300,153,173,true);
                Button("페어링",0,213,473,()=>{
                    string ip=address.Text,code=pin.Text;pin.Clear();
                    Work("워치와 페어링 중",()=>Installer.Pair(ip,code),()=>Pair(true));
                });
                Button("처음으로",0,277,148,Home,false);
                Button("이미 페어링했어요",161,277,312,()=>Pair(true),false);
                status.Text="예시  192.168.0.10:37123     ·     코드는 저장하지 않아요.";
            }else{
                Line("무선 디버깅 첫 화면으로 돌아가서 IP 주소와 포트를\n입력하세요. 페어링 포트와 다를 수 있어요.",59,70);
                Line("IP 주소:포트",139,30);
                var address=Field(0,168,474);
                Button("연결하기",0,219,474,()=>Search(address.Text.Trim()));
                Button("페어링으로",0,277,184,()=>Pair(false),false);
                Button("자동으로 다시 찾기",197,277,277,()=>Search(""),false);
            }
        }
        void Ready(bool installed){
            Clear();Line("워치를 찾았어요",0,48,true);Line(model,49,36);
            Line(installed?"기존 데이터와 로그인을 유지해요. 실행 중인 작업을\n마치고 저장한 다음 진행하세요.":"처음 설치할 때는 공식 Codex 실행 파일을 내려받아요.\n워치에 최소 500 MB의 여유 공간을 권장해요.",98,64);
            Line("설치가 끝날 때까지 연결을 유지하세요.",169,42);
#if DIAL
            Button(installed?"Watdex 업데이트 및 시계 화면 설치":"Watdex와 시계 화면 설치",0,217,474,()=>Install(false));
#else
            Button(installed?"Watdex 업데이트":"Watdex 설치",0,217,474,()=>Install(false));
#endif
            Button("처음으로",0,277,installed?150:474,Home,false);
            if(installed)Button("재부팅 후 다시 실행",164,277,310,()=>Install(true),false);
            status.Text="Galaxy Watch7에서 개발했어요. 다른 모델은 실험적으로 지원해요.";
        }
        void Install(bool restart){
            Work("설치 상태를 확인하고 있어요.",()=>Installer.Install(device,model,restart,Report),()=>{
#if DIAL
                if(!restart){
                    Clear();Line("Watdex Dial을 설치했어요",0,48,true);
                    Line("1   워치에서 ChatGPT 로그인을 확인하세요.",66,48);
                    Line("2   시계 화면을 길게 눌러 시계 화면 추가에서\n     Watdex Dial을 선택하세요.",121,62);
                    Line("3   왼쪽 버튼으로 Watdex를 열거나 오른쪽 마이크로\n     말한 뒤 인식된 내용을 확인하고 보내세요.",193,64);
                    Button("완료",0,277,474,Close);
                    status.Text="시계 화면은 직접 선택하기 전까지 바뀌지 않아요.";
                    return;
                }
#endif
                Clear();Line("워치에서 Watdex를 열었어요",0,48,true);
                Line("1   필요한 경우 워치의 ChatGPT 로그인으로 연결하세요.",66,48);
                Line("2   기기 설정 → 대화 권한에서 전체 접근을 선택하면\n     파일 변경과 명령 실행이 가능해요.",121,62);
                Line("3   기기 설정 → Watch MCP에서 캘린더를 선택하세요.\n     일정과 알람은 실행 전에 워치에서 확인해요.",193,64);
                Button("완료",0,277,474,Close);
                status.Text="워치를 재부팅하면 이 프로그램에서 ‘재부팅 후 다시 실행’을 선택하세요.";
            });
        }
    }
}
