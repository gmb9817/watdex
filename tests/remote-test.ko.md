# Watdex PC 대화 읽기 테스트

이 빌드로는 공식 Codex Remote에 기기를 등록하거나 실제 PC를 제어할 수 없다. PC에서 실행하는 호환성 검사와 워치에서 확인하는 화면을 구분한다.

## PC에서 검사하는 항목

Windows에서 Node.js 22, JDK 17, 데스크톱 앱에 포함된 Codex CLI를 사용한다. 기존 Watdex 빌드 환경에서 저장소 루트의 PowerShell을 연다.

```powershell
$exe = (Get-Command codex.exe).Source
& .\tests\pc-reader.ps1 -Codex $exe
```

1. 임시 프로필과 가상 프로젝트를 만든다. 사용자가 로그인한 프로필을 열지 않는다.
2. 실험용 요청 목록을 생성하고 별도 프로세스에서 `remoteControl/status/read`로 테스트 호스트 상태를 조회한다. 여기서 나온 `disabled`는 사용자 PC의 Remote 설정과 무관하다.
3. 로컬 전용 주소에서 인증이 필요한 공식 App Server를 실행한다. 워치에서 쓰는 Java 요청 코드와 OkHttp로 테스트 대화 한 개를 조회한다. 입력한 샘플 질문과 답변을 실제 응답과 대조하고 서버를 종료한다.
4. PC 목록에 워치 작업 폴더가 적용되지 않는지, 현재 계정 범위가 유지되는지, PC 읽기 모드에서 대화 재개·삭제·메시지 전송·작업 중단·파일 변경 등의 요청이 차단되는지 검사한다.

이 테스트는 임시 디렉터리에 가상 대화를 남길 수 있다. 모델 호출, 실제 대화 전송, 기기 등록, Wi-Fi 브리지 실행은 하지 않는다.

## 워치용 테스트 APK

기존 Android 빌드 환경에서 다음 명령을 실행하면 위 검사도 다시 실행된다.

```powershell
& .\build.ps1 -RemoteTest -TestCodex $exe
```

결과는 `.local/Watdex-remote-test.apk`에 생성된다. 전용 패키지 `dev.watdex.remote.test`와 별도 서명 키를 사용한다. 앱 이름은 **Watdex 테스트**다. 기존 Watdex APK를 덮어쓰지 않는다.

워치 화면에서는 **대화 보기 → 변경 사항 확인**을 선택하면 샘플 질문과 마크다운 답변을 볼 수 있다. 인터넷 권한 없이 APK에 포함된 검증용 대화만 표시한다. 새로고침도 해당 샘플을 다시 읽는다.

## 공식 Remote에서 남은 검증

공개된 제어 기기 등록 인터페이스가 확보되면 워치에 연결할 PC를 선택하고, 다른 네트워크에서 해당 PC의 테스트 대화를 조회한 뒤 연결 해제를 확인한다. 현재 검사는 이 구간을 포함하지 않는다. [공식 연결 안내](https://learn.chatgpt.com/docs/remote-connections)와 [공개 App Server 프로토콜](https://github.com/openai/codex/blob/rust-v0.180.0/codex-rs/app-server-protocol/src/protocol/common.rs#L1332-L1374)을 기준으로 삼았다.
