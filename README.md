# Watdex

Chat with Codex, edit text files and follow up on laptop tasks from a **Galaxy Watch** or **Apple Watch**. Both apps have a Korean interface with voice input, conversation history and Markdown replies.

**한국어 설치 가이드** · [갤럭시 워치](docs/guide.ko.md) · [애플워치](apple/README.md)

## Compatibility

| | [Galaxy Watch](#galaxy-watch) | [Apple Watch](#apple-watch) |
| --- | --- | --- |
| Watch | Wear OS, Android API 33+ on compatible Samsung models | watchOS 10+ |
| Install with | Windows 10/11 x64 and wireless ADB | Mac and Xcode 16+ |
| Chat with a ChatGPT login | Codex CLI runs on the watch | Codex CLI runs on a paired Mac or Windows PC |
| Chat with the computer off | Yes, once the watch runtime is running | Yes, with a personal OpenAI API key and separate API billing |
| Watch tools | Local files, plus calendar events and alarms via Watch MCP | Text files in Watdex’s own document folder |
| Testing | Galaxy Watch7 LTE tested on hardware | Tested in the watchOS simulator. Physical watch testing is pending. |

AI replies need an internet connection on both platforms. **워치 대화** keeps watch conversations separate from **노트북**, where you can read recent computer sessions and confirm a follow-up for the queue. Laptop tasks use the permissions of the selected session and require an awake computer.

## Installation

### Galaxy Watch

<p align="center">
  <img src="screens/watdex.png" width="660" alt="Galaxy Watch7 showing the Watdex home screen, active threads and a Markdown reply">
</p>

*Galaxy Watch7 with sample conversations. Each watch screen is 432 × 432.*

1. Use the [Windows installer](#windows-installer) if you have it, or [build from source](#building-from-source). Choose a personal build if you want to control laptop sessions.
2. Open **Watdex → ChatGPT 로그인** and [sign in on the watch](#4-sign-in). No API key is required.
3. Tap **워치 대화** and ask “러닝 기록을 관리할 표를 만들어 줘.” Tap **답장** to continue the same conversation.

Once the runtime starts, the PC can sleep. After a watch reboot, use **재부팅 후 다시 실행** in the installer or follow the [restart instructions](#daily-use).

[한국어 가이드](docs/guide.ko.md) · [Hardware requirements](#hardware-requirements) · [Watch MCP](#watch-mcp) · [Full Access](#security)

### Apple Watch

<p align="center">
  <img src="screens/apple/home.png" width="180" alt="Apple Watch home screen with chat, files, laptop and settings">
  <img src="screens/apple/history.png" width="180" alt="Saved conversations on Apple Watch">
  <img src="screens/apple/chat.png" width="180" alt="A formatted answer and reply controls on Apple Watch">
</p>

*46 mm Apple Watch simulator with sample conversations. File tools are off on a fresh install.*

1. On a Mac, open [Watdex.xcodeproj](apple/Watdex.xcodeproj) in Xcode. Select the **Watdex** target, choose your signing team and set a unique bundle identifier.
2. Select your Apple Watch as the run destination and press **⌘R**. Watdex runs without an iPhone companion app.
3. Open **기기 설정 → 기기 연결** and choose how to chat.

#### Paired computer · 노트북 Codex

Use a computer with Node.js 22+, OpenSSL and a compatible Codex CLI signed in with ChatGPT. Watch chats run in temporary Codex sessions on that computer.

1. Connect both devices to the same trusted Wi-Fi. Run [Watdex.command](apple/Watdex.command) on Mac or `node apple/Bridge/server.cjs` from the repository root on Windows.
2. Enter the computer’s address on the watch and tap **주소 확인**. Enter the six-digit pairing code only if all 12 fingerprint characters match.
3. Keep the bridge running while you chat. Keep its credentials in `.local/apple/` private.

#### Direct API · 워치 단독

Enter your personal OpenAI API key on the watch. Watdex saves it in Keychain and calls the Responses API directly. API usage is billed separately from ChatGPT.

#### Local files

You can read saved conversations and edit local files offline.

**File access on watchOS** is limited to Watdex documents. Enabling **전체 접근** lets the model read and overwrite those files without a second confirmation. For a change you can review first, open a file and request a suggested edit.

[한국어 가이드](apple/README.md) · [Mac simulator launcher](apple/Simulator.command) · [Bridge source](apple/Bridge/)

## Galaxy Watch reference

### Hardware requirements

| Device | Status |
| --- | --- |
| Galaxy Watch7 LTE, SM-L305N, API 37 | Tested on hardware, including local file edits and reconnecting after idle |
| Other Galaxy Watch models running Wear OS | Experimental. Check the watch and firmware before installing. |
| Tizen watches or Android API below 33 | Unsupported |

The [Galaxy Watch family spans multiple Wear OS versions](https://www.samsung.com/us/support/answer/ANS10003348/). The model name alone cannot confirm compatibility. The installer checks for a Samsung watch, Android API 33 or later, an ARMv8 shell (`armv8l` or `aarch64`) and a system certificate directory. The kernel must also run standalone AArch64 musl binaries from the ADB shell. The tested watch reports `armv8l` and passes that runtime check.

### Windows installer

If you have **Watdex-Setup-0.9.2.exe**, open it on Windows 10/11 x64. It includes the standalone APK. You do not need an IDE, Java, Node.js or a developer account. The installer UI is in Korean. This is an experimental, unsigned Windows application. Verify the source before running it.

1. Put the watch and computer on the same Wi-Fi. Follow [Samsung's setup guide](https://developer.samsung.com/health/sensor/guide/connect-watch.html) to enable ADB and wireless debugging.
2. Choose **워치 찾기**. For a first connection, enter the pairing address and code locally. Use the address from the main wireless debugging page for the connection step. The ports can differ.
3. Check the model, choose **Watdex 설치**, then sign in on the watch. Keep the installer for **재부팅 후 다시 실행** after a reboot. The installer verifies Google Platform-Tools and official Codex archives by SHA-256. It caches these downloads under the Windows user's local application data.

The standalone build supports on-watch chats, files and Watch MCP. The optional PC bridge needs a personal build. **Never distribute a personal installer or APK.** Update using the same signing identity. Switching builds does not convert their signatures.

### Chats and files

Use the microphone or **새 대화** to start a thread. Review dictated text before sending. A mint waveform marks work in progress. To try a file write, review [Full Access](#security) first, then ask “달린 거리 5.2km를 run.txt에 저장하고 다시 읽어 줘.” Open **워치 파일** to check the result or edit it with a preview.

Long-press a file or thread and confirm its name to delete it. Deleting a conversation leaves its files in place.

### Watch MCP

Open **기기 설정 → 대화 권한 → 전체 접근** after reviewing [Security](#security). Under **기기 설정 → Watch MCP**, allow calendar access and select a writable calendar to save events directly. Alternatively, use an available calendar editor and tap Save there. In a new watch chat, try “내일 오후 3시부터 4시까지 회의 추가해 줘” or “다음 오전 7시에 기상 알람 맞춰 줘”.

The local MCP server on loopback port 38492 uses a process-specific header and runs with Full Access. It exposes `watch_time`, `add_calendar_event` and `set_alarm`. Review the time and title on the watch before confirming. Only the next occurrence of a clock time is supported for alarms. Check the Clock app for the final result. Calendar writes depend on a writable provider or an event editor. Some watches have neither. A local save does not verify cloud sync. The 0.9 installer and scheduling integrations still need hardware validation.

### Building from source

**Build host** · Windows, PowerShell 7, JDK 17, Android SDK Platform 36, Build Tools 36.0.0, Platform-Tools, Node.js 22 and Git. Set `JAVA_HOME` and `ANDROID_HOME`. Put `adb.exe` on PATH. Use a trusted network and a watch you control.

#### 1. Build a personal APK

```powershell
git clone https://github.com/gmb9817/watdex.git
Set-Location watdex
.\build.ps1
```

The build downloads five app libraries and a test-only JSON library from Maven Central, checks SHA-256, compiles the app, verifies its signature and runs the tests. It creates a local signing identity and a personal bridge key on first use. Keep `.local/`, `pc/link.key` and `Watdex.apk` private. Keep a secure backup of your signing material for updates.

For standalone distribution run `.\build.ps1 -Standalone` then `.\setup\package.ps1`. Only the resulting `.local\Watdex-Setup-0.9.2.exe` is intended for sharing. The standalone signing identity is under `.local\standalone`. The packaging script uses the Windows .NET Framework x64 C# compiler. For a private PC-linked build use `.\build.ps1` and `.\setup\package.ps1 -Personal`.

#### 2. Pair the watch

Enable developer options, ADB debugging and wireless debugging on the watch. Open **Pair new device**. Enter the code only in your local terminal. The pairing and connection ports can differ.

```powershell
adb pair WATCH_IP:PAIR_PORT
adb connect WATCH_IP:CONNECT_PORT
adb devices -l
```

#### 3. Install on a fresh device

Use the connected device identifier shown by ADB. Run the read-only check first. It works even before building the APK and reports whether a runtime already exists.

```powershell
.\install.ps1 -Serial 'WATCH_IP:CONNECT_PORT' -CheckOnly
```

Passing the static checks is only a first step. On a fresh watch, the installer transfers the runtime and tests the CLI and code mode host before installing the APK. Firmware restrictions can still prevent startup.

```powershell
.\install.ps1 -Serial 'WATCH_IP:CONNECT_PORT'
```

The installer downloads [Codex 0.180.0](https://github.com/openai/codex/releases/tag/rust-v0.180.0) runtime archives, verifies their pinned hashes and checks each transferred binary. Allow space for roughly 375 MB of executables plus sessions and temporary files. Existing installations are left alone. If a first install is interrupted, inspect the runtime directory before retrying.

#### 4. Sign in

Open **Watdex → ChatGPT 로그인**, visit the address shown on the watch from a trusted browser, enter the device code, then tap **로그인 확인**. Enable device code authorization in your ChatGPT account if prompted. Never post the code or an authentication file in an issue.

### Daily use

For updates, keep the original signing and bridge keys. Installing in place preserves your watch data and PC pairing.

| Situation | What to do |
| --- | --- |
| Rebooted or seeing **실행 대기 중** | Reconnect ADB and run `.\Watch-Start.cmd`. This relaunches the app, so save edits first. |
| Stop the watch runtime | Run `.\Watch-Stop.cmd`. This does not sign you out. |
| Update only the UI | Rebuild with the original key and run `adb -s WATCH_IP:CONNECT_PORT install -r Watdex.apk`. |
| Use PC sessions | Sign into a Windows Codex CLI with ChatGPT. Run `.\Watdex-Pair.cmd` once, then `.\Watdex-Connect.cmd` on later connections. Keep the bridge running. |
| Stop the PC bridge | Close its console or run `.\Watdex-Stop.cmd`. |

The optional bridge requires a Windows Codex CLI with `app-server` and `queue`. Set `CODEX_PATH` to a full executable path if discovery fails. The bridge binds to loopback port 37841. Never expose it to the public internet.

### Battery

**기기 설정 → 배터리 절약** is on by default. The watch controls screen timeout. The UI pauses streaming redraws when hidden, batches Markdown updates and closes idle connections when leaving restorable screens. Pending work, dictation and edits are protected. Returning reopens the connection. The local CLI remains running so you can return without a PC.

On the test watch, the UI socket and local HTTPS relay both closed in the background and reopened on return. A running test turn also completed successfully. These checks measure connection behavior. Battery-life gains have not been benchmarked.

### Security

> **Full Access is optional and high risk.** New installs default to read-only chat. **기기 설정 → 대화 권한 → 전체 접근** requests `danger-full-access` with `approvalPolicy=never`. Commands can change files and settings accessible to the Android shell, including paths outside the project, without another confirmation. The shell has no root access. Changing modes does not undo commands already running.

- **Local data** lives in the [watch runtime directory](native/on-watch.sh) under `/data/local/tmp/`. The `home` directory can contain sign-in credentials and history. The `project` directory holds watch files. These are temporary, shell-accessible paths. A device reset or cleanup can remove them. Uninstalling the APK alone can leave them behind.
- **Network** uses an authenticated local Codex WebSocket on port 38490 and a local HTTPS tunnel on 38491. The tunnel limits its own destinations. Full-access commands are not confined to this tunnel. Prompts and tool output can reach the model provider.
- **Access** should be limited to trusted devices. Use a watch lock, disable wireless debugging when no longer needed, and revoke credentials and remove runtime data before handing the watch to someone else. The optional PC bridge requires debugging to remain connected.

## Development

| Platform | Source | Checks |
| --- | --- | --- |
| Galaxy Watch | [App](app/), [runtime](native/), [Watdex Dial](face/), [Windows installer](setup/) | Run `.\build.ps1` for the [app and bridge tests](tests/). Use `.\build.ps1 -Preview` for the offline sample renderer. |
| Apple Watch | [SwiftUI app](apple/Watch/), [core](apple/Core/), [HTTPS bridge](apple/Bridge/) | Run `swift test --package-path apple` on Mac and `node --test apple/Bridge/server.test.cjs` for the bridge. See the [watchOS test guide](apple/README.md#mac에서-바로-실행하고-검증하기) for simulator tests. |
| Shared PC tools | [Codex session reader and queue](pc/) | Both platforms use these modules to list laptop sessions and queue confirmed requests. |

For custom Android SDK layouts, set `WATDEX_JDK`, `WATDEX_TOOLS`, `WATDEX_ANDROID_JAR` or `WATDEX_ADB`.

## License

[MIT](LICENSE) © 2026 gmb9817. See [third-party notices and design references](THIRD_PARTY.md). Watdex is an independent community project unaffiliated with OpenAI, Samsung or Apple.
