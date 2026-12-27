# Watdex · Apple Watch

워치에서 한국어로 질문하고, 대화를 이어 가고, 문서를 직접 편집합니다. iPhone용 Watdex 앱을 따로 설치할 필요가 없는 [watchOS 전용 앱](https://developer.apple.com/documentation/watchos-apps/creating-independent-watchos-apps)입니다. 대화와 파일은 워치에 저장됩니다.

<p>
  <img src="../screens/apple/home.png" width="208" alt="워치 대화, 워치 파일, 노트북, 기기 설정">
  <img src="../screens/apple/history.png" width="208" alt="진행 상태를 보여 주는 대화 목록">
  <img src="../screens/apple/chat.png" width="208" alt="답장 버튼이 있는 러닝 기록 답변">
</p>

46mm Apple Watch 시뮬레이터에서 원본과 같은 예시 대화로 촬영했습니다. 예시에는 전체 접근이 표시되며 **새 설치의 기본값은 읽기 전용**입니다.

## 내 워치에 설치

1. **watchOS 10 이상**의 Apple Watch와 Mac을 준비합니다. Xcode 16 이상에서 워치 버전에 맞는 watchOS 구성 요소를 설치하고 Xcode에 본인의 Apple 계정을 추가합니다.
2. Mac에서 [Watdex.xcodeproj](Watdex.xcodeproj)를 엽니다. 파란 프로젝트 아이콘에서 **TARGETS → Watdex → Signing & Capabilities**로 들어가 본인의 **Team**을 선택합니다. 자동 서명을 켜고 **Bundle Identifier**를 고유한 값으로 바꿉니다. 예를 들어 `com.myname.watdex.watchkitapp`에서 `myname`을 바꿔 주세요.
3. [기기를 Mac에 연결](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices)하고 Xcode에서 안내하는 대로 [개발자 모드](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device/)를 켭니다. 실행 대상에서 본인의 **Apple Watch**와 **Watdex** 스킴을 선택해 **⌘R**을 누릅니다. 다음 업데이트에도 같은 Team과 Bundle Identifier를 사용합니다.
4. 파란색 터미널 아이콘의 Watdex를 엽니다. **워치 파일**은 로그인 없이 쓸 수 있습니다. **워치 대화**를 처음 열 때 아래 두 방식 중 하나를 선택하세요. 이후에는 **기기 설정 → 기기 연결**에서 변경합니다.

| 사용 방식 | 준비할 것 | 대화 처리 |
| --- | --- | --- |
| 노트북 Codex | 같은 사설 Wi-Fi, 실행 중인 Mac 또는 Windows PC, ChatGPT로 로그인한 Codex CLI | 컴퓨터에서 임시 Codex 세션으로 처리합니다. API 키를 입력하지 않습니다. |
| 워치 단독 | 인터넷, 개인 OpenAI API 키와 API 사용 한도 | 워치가 직접 OpenAI Responses API에 연결합니다. 컴퓨터가 꺼져 있어도 대화와 파일 도구를 쓸 수 있습니다. |
| 오프라인 | 설치된 앱 | 저장한 대화 읽기와 파일 생성·편집·삭제를 할 수 있습니다. |

갤럭시 워치판의 Linux용 Codex CLI와 ADB 셸은 Apple Watch에서 실행되지 않습니다. 워치 대화에 허용되는 도구는 두 방식 모두 Watdex 문서의 목록 조회, 읽기, 저장입니다. **노트북** 메뉴의 기존 Codex 작업은 별도 권한으로 실행됩니다.

## 기존 ChatGPT 계정으로 연결

- **Mac**에서 Node.js 22 이상과 Codex CLI를 설치하고, 터미널에서 `codex login status`를 확인합니다. [Watdex.command](Watdex.command)를 더블클릭하거나 저장소 루트에서 `./apple/Watdex.command`를 실행합니다.
- **Windows**에서도 같은 CLI와 Node.js, Git for Windows에 포함된 OpenSSL이 있으면 저장소 루트에서 `node apple/Bridge/server.cjs`를 실행할 수 있습니다. Apple Watch 앱 빌드와 설치에는 Mac이 필요합니다.
- Codex CLI 0.180.0으로 확인했습니다. 다른 경로에 설치했다면 `CODEX_PATH`에 CLI 실행 파일의 절대 경로를 지정하세요. 이 버전의 격리 기능이 없는 CLI에서는 워치 대화 전송이 중단됩니다.

1. 워치와 컴퓨터를 신뢰할 수 있는 같은 Wi-Fi에 연결합니다. 방화벽에서 Node.js의 로컬 네트워크 접근이 필요할 수 있습니다. 컴퓨터에 표시된 IP 주소를 **기기 연결 → 노트북 Codex**에서 입력하고 **주소 확인**을 누릅니다.
2. **컴퓨터와 워치에 보이는 지문 12자리가 모두 같을 때만** 컴퓨터의 6자리 코드를 워치에 입력합니다. 코드는 5분 후 또는 5회 실패 시 만료됩니다. 본인 외에는 코드를 공유하지 마세요.
3. 기존 로그인이 확인되면 **워치 대화**를 누릅니다. 로그인이 필요하면 **코드 받기**로 표시되는 공식 주소를 휴대폰에서 열어 승인하고 **로그인 확인**을 누릅니다. 이 인증은 컴퓨터의 Codex에 적용됩니다. 기기 코드 인증이 제한된 계정은 컴퓨터에서 `codex login`을 먼저 진행하세요.
4. 이후에는 같은 실행 파일을 열어 둡니다. 중단할 때는 터미널에서 **Ctrl+C**를 누릅니다. 노트북이 잠들면 이 방식의 새 질문과 노트북 작업은 연결을 기다립니다.

| 상황 | 조치 |
| --- | --- |
| 주소가 달라짐 | 기기 설정 → 기기 연결 → 노트북 Codex → 다시 연결에서 새 주소를 확인합니다. 같은 인증서와 등록 키는 그대로 사용할 수 있습니다. |
| 다른 네트워크 어댑터가 선택됨 | 브리지를 종료하고 `./apple/Watdex.command --host=192.168.0.10`처럼 컴퓨터의 실제 사설 IPv4 주소를 지정합니다. |
| 코드 만료, 재설치, 새 워치 | 브리지를 종료하고 `./apple/Watdex.command --pair`를 실행합니다. 새 등록을 완료하면 예전 워치의 키가 무효화됩니다. |
| 분실 또는 등록 해제 | 컴퓨터에서 브리지를 종료하고 `./apple/Watdex.command --revoke`를 실행합니다. 워치에서는 **기기 연결 → 노트북 Codex → 연결 삭제**를 누릅니다. |
| Windows에서 옵션 사용 | 명령의 `./apple/Watdex.command` 부분만 `node apple/Bridge/server.cjs`로 바꿉니다. |

## 컴퓨터 없이 대화

**기기 설정 → 기기 연결 → 워치 단독**에서 개인 키를 입력하고 **저장 및 사용**을 누릅니다. 키는 이 워치의 키체인에만 저장하며 컴퓨터 브리지로 전송하지 않습니다. 개인 기기에서만 사용하고 키를 소스나 앱 번들에 넣지 마세요. 삭제하려면 같은 화면에서 **키 삭제**를 누릅니다.

[API 요금은 ChatGPT 구독과 별도로 청구됩니다.](https://help.openai.com/en/articles/9039756-managing-billing-for-chatgpt-and-the-api-platform) 기본 모델은 [gpt-5.4-mini](https://developers.openai.com/api/docs/models/gpt-5.4-mini)입니다. 계정에서 사용할 수 있는 다른 모델은 스트리밍과 함수 호출을 지원해야 합니다. 전송 시 `store: false`를 요청합니다. 응답 도중 watchOS가 앱을 중단하면 부분 답변이 남을 수 있습니다. 중단된 질문은 자동 재전송하지 않습니다.

## 손목에서 사용하기

- **워치 대화**에서 **새 대화** 또는 마이크를 선택합니다. 마이크는 watchOS 시스템 입력 창을 엽니다. 키보드가 먼저 보이면 워치 입력 방식에서 받아쓰기를 선택합니다. 인식된 문장과 전송 대상을 확인한 후 **보내기**를 누릅니다. 처음 보내기 전에는 대화를 저장하지 않습니다.
- **답장**은 같은 대화를 이어갑니다. 최신 문답부터 여섯 개씩 표시하며 **이전 메시지**로 더 읽을 수 있습니다. 최근 완료 문답 최대 12개를 길이 제한 내에서 함께 보냅니다. 대화를 시작한 연결 방식이 유지됩니다. 노트북 연결을 다른 컴퓨터로 바꾸거나 키를 교체하면 이어가는 대화의 문맥도 새 연결로 전송됩니다.
- **연결 대기**에서 **다시 확인**은 기존 작업의 결과만 조회합니다. 브리지는 작업을 최대 12분간 실행하고 완료된 답변을 30분간 메모리에 보관합니다. 브리지를 재시작하면 이 임시 상태는 사라집니다.
- **워치 파일**에서 새 파일을 만들거나 기존 파일을 열어 직접 편집합니다. 텍스트는 UTF-8 8KB, 저장은 최대 2,400자입니다. AI 수정을 요청하면 선택한 문서 내용과 지시를 함께 보냅니다. 수정안을 기다리는 동안 정지 버튼을 누르면 요청을 중단할 수 있습니다. 수정 전후를 검토한 뒤 **적용**해야 저장됩니다. 검토 도중 원본이 바뀌면 저장이 중단됩니다.
- **기기 설정 → 대화 권한 → 전체 접근 허용**을 켜면 워치 대화에서 “달린 거리 5.2 km를 run.txt에 저장하고 다시 읽어 줘”처럼 요청할 수 있습니다. 이 경우 모델이 파일을 읽고 저장할 때 별도 확인을 받지 않습니다. 읽은 파일의 내용이 모델에 전달됩니다. 중요한 파일은 따로 백업하세요.
- **읽기 전용**으로 돌아가면 파일 권한을 갖고 진행 중이던 질문은 중단됩니다. 노트북 등록이나 API 키를 교체하면 이전 연결의 진행 중인 질문도 중단됩니다. 이미 저장한 파일과 받은 답변은 남습니다. 이미 전송한 내용이나 노트북 대기열에 등록한 지시는 취소되지 않습니다.
- 목록에서 대화나 파일 이름을 길게 눌러 **삭제**합니다. 대화와 파일은 각각 삭제되며 앱을 지우면 로컬 기록을 잃을 수 있습니다.
- **노트북**에서 현재 계정의 최근 Codex 작업 최대 12개와 저장된 답변을 봅니다. **대기열 추가**는 기존 작업 권한으로 실행될 수 있는 지시를 보냅니다. 등록 성공은 작업 완료를 뜻하지 않습니다. 전송 상태가 불확실하면 다시 보내기 전에 컴퓨터에서 확인하세요.
- **노트북 → PC 상태**에서 메모리·가동 시간을 확인하거나 신호음 재생을 요청할 수 있습니다. “워치 배터리”, “지금 몇 시야”, “노트북 상태”, “노트북 찾아줘” 명령은 앱에서 구분합니다. 신호음은 확인 후 재생합니다.
- **배터리 절약**은 기본으로 켜집니다. 화면이 꺼지면 새로 그리기와 브리지 조회를 멈추고, 돌아오면 보류된 결과를 조회합니다. 화면과 소리, Bluetooth는 Apple Watch의 설정 앱에서 바꿉니다.

## 연결 보호

브리지는 선택한 사설 IPv4 주소의 TCP 37842에서만 HTTPS로 연결을 받습니다. 공유기 포트 포워딩을 설정하거나 공개 인터넷에 노출하지 마세요. 워치는 최초에 확인한 인증서 전체의 SHA-256 지문을 고정합니다. 브리지의 인증서, 개인 키와 등록 정보는 저장소 아래 `.local/apple/`에 저장됩니다. 이 폴더나 키를 공유하지 마세요. 등록된 워치에서는 최근 노트북 작업을 읽고 지시를 추가할 수 있으므로 화면 잠금을 사용하세요.

## Mac에서 바로 실행하고 검증하기

Xcode와 watchOS 시뮬레이터, Node.js 및 Codex CLI를 설치한 Mac에서 [Simulator.command](Simulator.command)를 더블클릭합니다. 터미널에서 실행할 때는 저장소 루트에서 `./apple/Simulator.command`를 사용합니다. **Watdex Watch** 시뮬레이터를 만들고 앱을 빌드해 설치한 뒤 Mac 내부의 Codex에 연결합니다. Device Hub에서 해당 워치를 열면 됩니다. 이 모드도 실제 계정으로 질문을 보냅니다. 종료하려면 터미널에서 **Ctrl+C**를 누릅니다. 실물 워치용 등록 정보와 별도인 `.local/apple-simulator/`를 사용합니다.

```sh
# 저장소 루트에서 실행
swift test --package-path apple
node --test apple/Bridge/server.test.cjs
xcodebuild -project apple/Watdex.xcodeproj -scheme Watdex \
  -configuration Release -destination 'generic/platform=watchOS' CODE_SIGNING_ALLOWED=NO build
xcrun simctl list devices available
# 아래 WATCH_UDID는 출력된 워치 시뮬레이터 ID로 바꿉니다.
xcodebuild -project apple/Watdex.xcodeproj -scheme Watdex \
  -destination 'platform=watchOS Simulator,id=WATCH_UDID' -parallel-testing-enabled NO test
```

기본 테스트는 외부 모델을 호출하지 않습니다. `WATDEX_LIVE_TEST=1 swift test --package-path apple --filter BridgeTests`는 컴퓨터의 ChatGPT 로그인과 Codex 사용량을 사용해 임시 폴더에서 파일 작성·읽기, 결과 재조회, 수정안 생성을 확인합니다. 예시 화면은 Debug 시뮬레이터 실행 환경 변수 `WATDEX_PREVIEW`를 `home`, `history`, `chat` 중 하나로 지정해 볼 수 있습니다. 이 기능은 기기 빌드에 포함되지 않습니다.

Xcode 27.3, watchOS 27.3 시뮬레이터에서 40mm·46mm·49mm 화면과 Mac 브리지 연결을 확인했습니다. 실제 워치의 서명 설치, 음성 인식, 사설 Wi-Fi 연결, 배터리 지속 시간 및 Windows 브리지 실행은 실물 환경에서 별도 확인이 필요합니다.
