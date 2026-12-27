# Watdex

**Apple Watch** · [한국어 설치 및 사용 안내](apple/README.md) · [Xcode project](apple/Watdex.xcodeproj) · [Mac simulator launcher](apple/Simulator.command)

The native watchOS app keeps conversations and text files on Apple Watch. Use the [Codex bridge](apple/Watdex.command) with a signed-in computer or supply your own OpenAI API key for independent chat. The watchOS app limits file tools to its own documents.

<p>
  <img src="screens/apple/home.png" width="180" alt="Watdex home on Apple Watch">
  <img src="screens/apple/history.png" width="180" alt="Local conversation list">
  <img src="screens/apple/chat.png" width="180" alt="Markdown reply">
</p>

*Apple Watch simulator, 46 mm, with sample conversations.*

## Galaxy Watch (Wear OS)

**Codex CLI for Galaxy Watch (Wear OS).** Dictate a question, come back to the same thread later, and let Codex work on files stored on your wrist.

[한국어 사용 안내](docs/guide.ko.md) · [Compatibility](#compatibility) · [Installation](#installation) · [Battery](#battery) · [Security](#security) · [MIT](LICENSE)

![Watdex on Galaxy Watch showing the home screen, threads with live status, and a formatted reply](screens/watdex.png)

*Rendered on Galaxy Watch7 at 432 × 432 with sample conversations. The app is listed as Watdex. Its interface and speech prompts are in Korean.*

The Galaxy Watch edition is an independent experiment for Wear OS. The watch runs OpenAI's Codex CLI and its tools. Model inference still uses OpenAI over the internet. A computer sets up the watch and starts the runtime after a reboot. Once running, watch conversations work with the computer asleep.

## Two places to work

| | Watch · 워치 대화 | Laptop · 노트북 |
| --- | --- | --- |
| Where Codex runs | Galaxy Watch | Windows PC |
| Conversations | Persistent threads on the watch | Recent threads from the PC's current account |
| Actions | Voice, keyboard, Markdown replies and local files | Read replies and queue a confirmed instruction |
| Connection | Internet and a running watch runtime | Awake PC, local bridge and ADB reverse |

The two histories stay separate. The watch uses ChatGPT device sign-in. It does not need a developer API key.

## Try it

1. Open **워치 대화** to see the thread list. Tap the microphone to start by voice or **새 대화** for the keyboard. Review dictated text before sending.
2. Ask **“러닝 기록을 관리할 표를 만들어 줘.”** Read the formatted reply and tap **답장** to follow up. A mint waveform marks work in progress.
3. To try a local write, review [Full Access](#security) first. Ask **“달린 거리 5.2km를 run.txt에 저장하고 다시 읽어 줘.”** Open **워치 파일** to check the result. The file editor also supports manual edits with a preview.
4. Long-press a file or thread to delete it. Confirm the name before tapping **삭제**. Deleting a thread leaves its files in place.

## Compatibility

| Device | Status |
| --- | --- |
| Galaxy Watch7 LTE, SM-L305N, API 37 | Tested on hardware, including local file edits and reconnecting after idle |
| Other Galaxy Watch models running Wear OS | Experimental. Check the watch and firmware before installing. |
| Tizen watches or Android API below 33 | Unsupported |

The [Galaxy Watch family spans multiple Wear OS versions](https://www.samsung.com/us/support/answer/ANS10003348/). The model name alone cannot confirm compatibility. The installer checks for a Samsung watch, Android API 33 or later, an ARMv8 shell (`armv8l` or `aarch64`) and a system certificate directory. The kernel must also run standalone AArch64 musl binaries from the ADB shell. The tested watch reports `armv8l` and passes that runtime check.

## Installation

### Windows installer

If you have **Watdex-Setup-0.9.2.exe**, open it on Windows 10/11 x64. It includes the standalone APK. You do not need an IDE, Java, Node.js or a developer account. The installer UI is in Korean. This is an experimental, unsigned Windows application. Verify the source before running it.

1. Put the watch and computer on the same Wi-Fi. Follow [Samsung's setup guide](https://developer.samsung.com/health/sensor/guide/connect-watch.html) to enable ADB and wireless debugging.
2. Choose **워치 찾기**. For a first connection, enter the pairing address and code locally. Use the address from the main wireless debugging page for the connection step. The ports can differ.
3. Check the model, choose **Watdex 설치**, then sign in on the watch. Keep the installer for **재부팅 후 다시 실행** after a reboot. The installer verifies Google Platform-Tools and official Codex archives by SHA-256. It caches these downloads under the Windows user's local application data.

The standalone build supports on-watch chats, files and Watch MCP. The optional PC bridge needs a personal build. **Never distribute a personal installer or APK.** Update using the same signing identity. Switching builds does not convert their signatures.

### Watch MCP

Open **기기 설정 → 대화 권한 → 전체 접근** after reviewing [Security](#security). Under **기기 설정 → Watch MCP**, allow calendar access and select a writable calendar to save events directly. Alternatively, use an available calendar editor and tap Save there. In a new watch chat, try “내일 오후 3시부터 4시까지 회의 추가해 줘” or “다음 오전 7시에 기상 알람 맞춰 줘”.

The local MCP server on loopback port 38492 uses a process-specific header and runs with Full Access. It exposes `watch_time`, `add_calendar_event` and `set_alarm`. Review the time and title on the watch before confirming. Only the next occurrence of a clock time is supported for alarms. Check the Clock app for the final result. Calendar writes depend on a writable provider or an event editor. Some watches have neither. A local save does not verify cloud sync. The 0.9 installer and scheduling integrations still need hardware validation.

### Building from source

**Build host** · Windows, PowerShell 7, JDK 17, Android SDK Platform 36, Build Tools 36.0.0, Platform-Tools, Node.js 22 and Git. Set `JAVA_HOME` and `ANDROID_HOME`. Put `adb.exe` on PATH. Use a trusted network and a watch you control.

### 1. Build a personal APK

```powershell
git clone https://github.com/gmb9817/watdex.git
Set-Location watdex
.\build.ps1
```

The build downloads five app libraries and a test-only JSON library from Maven Central, checks SHA-256, compiles the app, verifies its signature and runs the tests. It creates a local signing identity and a personal bridge key on first use. Keep `.local/`, `pc/link.key` and `Watdex.apk` private. Keep a secure backup of your signing material for updates.

For standalone distribution run `.\build.ps1 -Standalone` then `.\setup\package.ps1`. Only the resulting `.local\Watdex-Setup-0.9.2.exe` is intended for sharing. The standalone signing identity is under `.local\standalone`. The packaging script uses the Windows .NET Framework x64 C# compiler. For a private PC-linked build use `.\build.ps1` and `.\setup\package.ps1 -Personal`.

### 2. Pair the watch

Enable developer options, ADB debugging and wireless debugging on the watch. Open **Pair new device**. Enter the code only in your local terminal. The pairing and connection ports can differ.

```powershell
adb pair WATCH_IP:PAIR_PORT
adb connect WATCH_IP:CONNECT_PORT
adb devices -l
```

### 3. Install on a fresh device

Use the connected device identifier shown by ADB. Run the read-only check first. It works even before building the APK and reports whether a runtime already exists.

```powershell
.\install.ps1 -Serial 'WATCH_IP:CONNECT_PORT' -CheckOnly
```

Passing the static checks is only a first step. On a fresh watch, the installer transfers the runtime and tests the CLI and code mode host before installing the APK. Firmware restrictions can still prevent startup.

```powershell
.\install.ps1 -Serial 'WATCH_IP:CONNECT_PORT'
```

The installer downloads [Codex 0.180.0](https://github.com/openai/codex/releases/tag/rust-v0.180.0) runtime archives, verifies their pinned hashes and checks each transferred binary. Allow space for roughly 375 MB of executables plus sessions and temporary files. Existing installations are left alone. If a first install is interrupted, inspect the runtime directory before retrying.

### 4. Sign in

Open **Watdex → ChatGPT 로그인**, visit the address shown on the watch from a trusted browser, enter the device code, then tap **로그인 확인**. Enable device code authorization in your ChatGPT account if prompted. Never post the code or an authentication file in an issue.

## Daily use

For updates, keep the original signing and bridge keys. Installing in place preserves your watch data and PC pairing.

| Situation | What to do |
| --- | --- |
| Rebooted or seeing **실행 대기 중** | Reconnect ADB and run `.\Watch-Start.cmd`. This relaunches the app, so save edits first. |
| Stop the watch runtime | Run `.\Watch-Stop.cmd`. This does not sign you out. |
| Update only the UI | Rebuild with the original key and run `adb -s WATCH_IP:CONNECT_PORT install -r Watdex.apk`. |
| Use PC sessions | Sign into a Windows Codex CLI with ChatGPT. Run `.\Watdex-Pair.cmd` once, then `.\Watdex-Connect.cmd` on later connections. Keep the bridge running. |
| Stop the PC bridge | Close its console or run `.\Watdex-Stop.cmd`. |

The optional bridge requires a Windows Codex CLI with `app-server` and `queue`. Set `CODEX_PATH` to a full executable path if discovery fails. The bridge binds to loopback port 37841. Never expose it to the public internet.

## Battery

**기기 설정 → 배터리 절약** is on by default. The watch controls screen timeout. The UI pauses streaming redraws when hidden, batches Markdown updates and closes idle connections when leaving restorable screens. Pending work, dictation and edits are protected. Returning reopens the connection. The local CLI remains running so you can return without a PC.

On the test watch, the UI socket and local HTTPS relay both closed in the background and reopened on return. A running test turn also completed successfully. These checks measure connection behavior. Battery-life gains have not been benchmarked.

## Security

> **Full Access is optional and high risk.** New installs default to read-only chat. **기기 설정 → 대화 권한 → 전체 접근** requests `danger-full-access` with `approvalPolicy=never`. Commands can change files and settings accessible to the Android shell, including paths outside the project, without another confirmation. The shell has no root access. Changing modes does not undo commands already running.

- **Local data** lives in the [watch runtime directory](native/on-watch.sh) under `/data/local/tmp/`. The `home` directory can contain sign-in credentials and history. The `project` directory holds watch files. These are temporary, shell-accessible paths. A device reset or cleanup can remove them. Uninstalling the APK alone can leave them behind.
- **Network** uses an authenticated local Codex WebSocket on port 38490 and a local HTTPS tunnel on 38491. The tunnel limits its own destinations. Full-access commands are not confined to this tunnel. Prompts and tool output can reach the model provider.
- **Access** should be limited to trusted devices. Use a watch lock, disable wireless debugging when no longer needed, and revoke credentials and remove runtime data before handing the watch to someone else. The optional PC bridge requires debugging to remain connected.

## Development

| Path | Responsibility |
| --- | --- |
| [app/](app/) | Native Java views, session lifecycle, Markdown, watch-local networking |
| [native/](native/) | ADB launcher and watch-side runtime bootstrap |
| [pc/](pc/) | Optional loopback bridge for Windows sessions |
| [tests/](tests/) | Power policy, Markdown, voice commands, bridge checks and offline preview |

Run `.\build.ps1` for the full checks. Use `.\build.ps1 -Preview` to build the separate, network-free sample renderer. For custom SDK layouts, set `WATDEX_JDK`, `WATDEX_TOOLS`, `WATDEX_ANDROID_JAR` or `WATDEX_ADB`.

## License

[MIT](LICENSE) © 2026 gmb9817. See [third-party notices and design references](THIRD_PARTY.md). Watdex is a community project, unaffiliated with OpenAI and Samsung.
