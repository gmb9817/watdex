using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Net;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace Watdex {
    internal static class Installer {
        internal const string Base = "/data/local/tmp/jimbot-codex-0180";
        internal const string Platform = "platform-tools_r37.0.3-win.zip";
        internal const string AdbHash = "89D108360A3BF2924D3BEA837239EDACCC22FD6FF5BEFD3787C4348A9FE4F09D";
        internal static readonly string[] Tools = {"codex","codex-code-mode-host","bwrap"};
        internal static readonly string[] Hashes = {
            "4ed8e88d543f90fb5d695303f739f3ec50a515cf1d8cf04f6c24e3d5c9b7409c",
            "e8bf862489d767f387807ddfd3b1c2c5fd51ecfba38d9fc432a35c83b92590e8",
            "0073979f7e22ab2bb449634f522b5391c0be719f88d0948cdc6c14c309f0230c"
        };
        static readonly string Cache=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"Watdex","Setup");
        static readonly string RunDir=Path.Combine(Cache,Guid.NewGuid().ToString("N"));
        static string adb;
        static string Hash(string file) {
            using(var sha=SHA256.Create())using(var f=File.OpenRead(file))
                return BitConverter.ToString(sha.ComputeHash(f)).Replace("-","").ToLowerInvariant();
        }
        static string Fetch(string url,string hash) {
            string file=Path.Combine(Cache,Path.GetFileName(url));
            if(!File.Exists(file)||Hash(file)!=hash.ToLowerInvariant()){
                using(var web=new WebClient()){
                    web.Headers.Add("User-Agent","Watdex-Setup/0.9");
                    web.DownloadFile(url,file+".partial");
                }
                if(Hash(file+".partial")!=hash.ToLowerInvariant())throw new Exception("다운로드 파일 검증 실패. 설치를 중단했어요.");
                File.Copy(file+".partial",file,true);
                File.Delete(file+".partial");
            }
            return file;
        }
        static void Extract(string resource) {
            using(var s=Assembly.GetExecutingAssembly().GetManifestResourceStream(resource))
            using(var f=File.Create(Path.Combine(RunDir,resource)))s.CopyTo(f);
        }
        internal static void Prepare(){
            if(adb!=null)return;
            Directory.CreateDirectory(RunDir);
            ServicePointManager.SecurityProtocol=SecurityProtocolType.Tls12;
            string zip=Fetch("https://dl.google.com/android/repository/"+Platform,AdbHash);
            // Keep one verified copy of Platform-Tools per release. A running ADB
            // server may still hold the executable open on the next launch.
            string platform=Path.Combine(Cache,AdbHash);
            if(!Directory.Exists(platform)){
                string temp=Path.Combine(RunDir,"tools");
                ZipFile.ExtractToDirectory(zip,temp);
                Directory.Move(temp,platform);
            }
            using(var archive=ZipFile.OpenRead(zip)){
                foreach(var entry in archive.Entries.Where(e=>e.Name.EndsWith(".exe")||e.Name.EndsWith(".dll"))){
                    using(var sha=SHA256.Create())using(var source=entry.Open()){
                        string original=BitConverter.ToString(sha.ComputeHash(source)).Replace("-","").ToLowerInvariant();
                        if(Hash(Path.Combine(platform,entry.FullName))!=original)throw new Exception("Android 플랫폼 도구의 파일 검증에 실패했어요.");
                    }
                }
            }
            Extract("Watdex.apk");Extract("on-watch.sh");
#if DIAL
            Extract("Watdex-Dial.apk");
#endif
            adb=Path.Combine(platform,"platform-tools","adb.exe");
        }
        static string Quote(string s){return "\""+s+"\"";}
        static string Run(string exe,string args,string input=null){
            var info=new ProcessStartInfo(exe,args){UseShellExecute=false,CreateNoWindow=true,WorkingDirectory=RunDir,
                RedirectStandardOutput=true,RedirectStandardError=true,RedirectStandardInput=true};
            using(var p=Process.Start(info)){
                var output=p.StandardOutput.ReadToEndAsync();
                var error=p.StandardError.ReadToEndAsync();
                if(input!=null)p.StandardInput.WriteLine(input);
                p.StandardInput.Close();
                if(!p.WaitForExit(180000)){p.Kill();throw new Exception("응답 시간이 초과됐어요. 연결을 확인해 주세요.");}
                string text=output.Result.Trim();
                if(p.ExitCode!=0 || text.Contains("Failure [")){
                    string details=text+error.Result;
                    if(details.Contains("INSTALL_FAILED_UPDATE_INCOMPATIBLE"))throw new Exception("서명이 달라요. 기존 앱을 삭제하지 말고 처음 설치한 배포판의 업데이트를 사용하세요.");
                    if(details.Contains("INSTALL_FAILED_VERSION_DOWNGRADE"))throw new Exception("워치에 더 최신 버전이 있어요.");
                    if(details.Contains("NO_SPACE")||details.Contains("No space left")||details.Contains("INSUFFICIENT_STORAGE"))throw new Exception("워치의 저장 공간을 확보해 주세요.");
                    throw new Exception("작업을 마치지 못했어요. 무선 디버깅, 연결 상태와 저장 공간을 확인하세요.");
                }
                return text;
            }
        }
        internal static string Address(string text){
            var match=Regex.Match(text.Trim(),@"^([0-9]{1,3}(?:\.[0-9]{1,3}){3}):([0-9]{1,5})$");
            if(!match.Success||match.Groups[1].Value.Split('.').Any(x=>int.Parse(x)>255)
               ||int.Parse(match.Groups[2].Value)<1||int.Parse(match.Groups[2].Value)>65535)
                throw new Exception("워치에 나온 IP 주소와 포트를 입력하세요. 예) 192.168.0.10:12345");
            return match.Value;
        }
        internal static void Pair(string address,string code){
            if(!Regex.IsMatch(code,@"^[0-9]{6}$"))throw new Exception("새 기기 페어링 화면의 숫자 6자리를 확인하세요.");
            if(!Run(adb,"pair "+Address(address),code).Contains("Successfully paired"))
                throw new Exception("페어링에 실패했어요. 새 코드를 확인하세요.");
        }
        internal static void Connect(string address){
            string response=Run(adb,"connect "+Address(address));
            if(!response.Contains("connected to"))throw new Exception("무선 디버깅 첫 화면의 연결용 포트를 확인하세요.");
        }
        internal static string Find(){
            var devices=new Dictionary<string,string>();
            foreach(string line in Run(adb,"devices").Split('\n')){
                var m=Regex.Match(line,@"^([a-zA-Z0-9._:-]+)\s+device\s*$");
                if(!m.Success)continue;
                string id=m.Groups[1].Value;
                try {
                    string report=Shell(id,"getprop ro.product.manufacturer; getprop ro.product.model; getprop ro.build.version.sdk; uname -m; pm has-feature android.hardware.type.watch; getprop ro.serialno");
                    string[] parts=report.Replace("\r","").Split('\n');
                    if(parts.Length<5||parts[0].ToLowerInvariant()!="samsung"||parts[4]!="true")continue;
                    string serial=parts.Length==6&&parts[5]!="unknown"?parts[5]:id;
                    devices[serial]=id;
                }catch(Exception){continue;}
            }
            if(devices.Count>1)throw new Exception("워치가 여러 대 연결되어 있어요. 한 대만 연결해 주세요.");
            return devices.Values.FirstOrDefault();
        }
        static string Shell(string id,string cmd){return Run(adb,"-s "+id+" shell "+Quote(cmd));}
        internal static string Inspect(string id){
            string[] fields=Shell(id,"getprop ro.product.manufacturer; getprop ro.product.model; getprop ro.build.version.sdk; uname -m; pm has-feature android.hardware.type.watch; if test -d /apex/com.android.conscrypt/cacerts || test -d /system/etc/security/cacerts; then echo yes; fi").Replace("\r","").Split('\n');
            int api;
            if(fields.Length!=6||fields[0].ToLowerInvariant()!="samsung"||fields[4]!="true"||fields[5]!="yes"
                ||!int.TryParse(fields[2],out api)||api<33||!(fields[3]=="aarch64"||fields[3]=="armv8l"))
                throw new Exception("이 기기의 Wear OS 또는 프로세서는 지원하지 않아요.");
            return fields[1]+"   ·   Android API "+api;
        }
        internal static bool Installed(string id){
            return Shell(id,"pm path dev.jimbot.watch").StartsWith("package:");
        }
        static void Push(string id,string source,string target){
            Run(adb,"-s "+id+" push "+Quote(Path.Combine(RunDir,source))+" "+Base+"/"+target);
            if(!Shell(id,"sha256sum "+Base+"/"+target).StartsWith(Hash(Path.Combine(RunDir,source))+" "))
                throw new Exception("워치로 전송한 파일의 검증에 실패했어요.");
        }
        internal static void Install(string id,string model,bool restartOnly,Action<string> status){
            if(Inspect(id)!=model)throw new Exception("연결된 워치가 바뀌었어요. 다시 시작하세요.");
            bool installed=Installed(id);
            string state=Shell(id,"if test -L "+Base+"; then echo unsafe; elif test -x "+Base+"/codex && test -x "+Base+"/codex-code-mode-host && test -x "+Base+"/bwrap; then echo ready; elif test -f "+Base+"/.setup-pending; then echo resume; elif test -e "+Base+"; then echo unknown; else echo new; fi");
            if(state!="new"&&state!="ready"&&state!="resume")throw new Exception("기존 실행 폴더를 확인할 수 없어 덮어쓰지 않았어요.");
            if(restartOnly&&(!installed||state!="ready"))throw new Exception("실행 파일이 없어요. 설치 또는 업데이트를 선택하세요.");
            if(state!="ready"){
                string tar=Path.Combine(Environment.SystemDirectory,"tar.exe");
                if(!File.Exists(tar))throw new Exception("Windows 10 최신 버전 또는 Windows 11이 필요해요.");
                if(state=="new")Shell(id,"umask 077 && mkdir "+Base+" && touch "+Base+"/.setup-pending");
                Shell(id,"umask 077 && cd "+Base+" && mkdir -p home project tmp");
                for(int i=0;i<Tools.Length;i++){
                    string name=Tools[i]+"-aarch64-unknown-linux-musl";
                    status("공식 실행 파일 다운로드 및 검증 중   "+(i+1)+" / 3");
                    string path=Fetch("https://github.com/openai/codex/releases/download/rust-v0.180.0/"+name+".tar.gz",Hashes[i]);
                    Run(tar,"-xf "+Quote(path)+" "+name);
                    status("워치에 실행 파일 전송 중   "+(i+1)+" / 3");
                    Push(id,name,Tools[i]);
                    Shell(id,"chmod 700 "+Base+"/"+Tools[i]);
                    File.Delete(Path.Combine(RunDir,name));
                }
            }
            Shell(id,"cd "+Base+"/project && HOME="+Base+"/home CODEX_HOME="+Base+"/home TMPDIR="+Base+"/tmp "+Base+"/codex --version");
            Shell(id,Base+"/codex-code-mode-host --help >/dev/null");
            if(!restartOnly){
                status("Watdex 설치 및 서명 확인 중");
                string result=Run(adb,"-s "+id+" install "+(installed?"-r ":"")+Quote(Path.Combine(RunDir,"Watdex.apk")));
                if(!result.Contains("Success"))throw new Exception("APK 설치 결과를 확인하지 못했어요.");
#if DIAL
                status("Watdex Dial 시계 화면 설치 중");
                string dial=Run(adb,"-s "+id+" install -r "+Quote(Path.Combine(RunDir,"Watdex-Dial.apk")));
                if(!dial.Contains("Success")||!Shell(id,"pm path dev.watdex.dial").StartsWith("package:"))
                    throw new Exception("Watdex는 업데이트했지만 시계 화면 설치를 확인하지 못했어요.");
#endif
            }
            status("워치에서 Codex 시작 중");
            Push(id,"on-watch.sh","on-watch.sh");
            if(!Shell(id,"sh "+Base+"/on-watch.sh start").Contains("Watch Codex ready"))
                throw new Exception("실행 상태를 확인하지 못했어요. 워치 연결을 확인해 주세요.");
        }
    }
}
