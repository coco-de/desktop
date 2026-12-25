# 🐧 Linux

> 새로 받은 우분투 PC 한 대를 몇 줄의 명령어로 co:code 팀 전체와 똑같은 개발환경으로 만들어주는 스크립트입니다.

이 안내는 [coco-de/desktop](../README.md) 저장소의 Linux 부분입니다.

[![Platform](https://img.shields.io/badge/platform-Ubuntu_22.04%2B_%7C_Debian_12%2B-E95420?logo=ubuntu&logoColor=white)](https://ubuntu.com/)
[![Script](https://img.shields.io/badge/script-Bash-4EAA25?logo=gnubash&logoColor=white)](./linux-setup.sh)
[![Package Manager](https://img.shields.io/badge/package_manager-apt_%2B_snap-E95420?logo=ubuntu&logoColor=white)](https://ubuntu.com/server/docs/package-management)

이 폴더에서 보실 파일은 딱 두 개입니다.

- [`linux-setup.sh`](./linux-setup.sh) — 개발환경을 자동으로 설치해주는 스크립트
- `README.md` — 지금 보고 계신 이 문서

> 💻 **맥북이나 윈도우 PC를 쓰신다면** [macos/](../macos/) 또는 [windows/](../windows/) 안내를 따르세요. 세 폴더는 **같은 도구 목록을 각자의 OS 방식으로** 설치합니다. 무엇이 어떻게 다른지는 [🍎 맥과 무엇이 다른가요](#vs-mac)에 정리해두었습니다.

## 목차

- [🙋 이런 분들을 위한 레포입니다](#who-is-this-for)
- [🚀 빠른 시작](#quickstart)
- [🧰 우리 팀의 기술 스택](#tech-stack)
- [📦 무엇이 설치되나요](#whats-installed)
- [🍎 맥과 무엇이 다른가요](#vs-mac)
- [✅ 설치 후 확인할 것](#after-install)
- [🔒 안전한가요](#is-it-safe)
- [🐛 문제가 생겼나요](#troubleshooting)
- [💬 도움이 필요하신가요](#get-help)

<br>

<a id="who-is-this-for"></a>

## 🙋 이런 분들을 위한 레포입니다

co:code는 엔지니어뿐 아니라 디자이너, PM도 하나의 엔지니어링 조직 아래에서 함께 일합니다. 그래서 **직군과 상관없이, 새로 합류한 모든 팀원이 이 스크립트 하나로 노트북을 세팅**합니다.

"나는 개발자가 아닌데 왜 개발환경 스크립트를 실행하지?" 라는 생각이 드신다면, 이렇게 이해해주시면 됩니다.

- 이 스크립트는 사실 여러 개의 앱과 도구를 하나씩 손으로 내려받아 설치하는 번거로운 과정을, 터미널(글자로 명령을 내리는 화면)에서 대신 자동으로 처리해주는 프로그램일 뿐입니다.
- Slack, Chrome처럼 직군에 관계없이 매일 쓰는 앱들도 이 스크립트가 함께 설치해 드립니다.
- 팀 전체의 노트북 환경이 같으면, 누가 무엇을 도와줄 때 "제 컴퓨터에서는 되는데요?" 같은 상황 없이 서로 빠르게 도와줄 수 있습니다.
- 프로그래밍을 잘 모르셔도 괜찮습니다. 아래 [빠른 시작](#quickstart)만 따라 하시면 됩니다. 실행 중에는 지금 무엇을 하고 있는지 화면에 계속 안내 문구가 표시됩니다.
- 스크립트 코드는 이 저장소의 [`linux-setup.sh`](./linux-setup.sh) 하나뿐이고, 전체가 공개되어 있어 누구나 열어서 무슨 일을 하는지 읽어볼 수 있습니다.

<br>

<a id="quickstart"></a>

## 🚀 빠른 시작

### 준비물

- **Ubuntu 22.04 LTS 이상 또는 Debian 12 이상이 설치된 PC. 이게 전부입니다.**
- 인텔·AMD(x86_64)와 ARM64 둘 다 됩니다.

개발 도구를 미리 깔아둘 필요가 없습니다. 우분투에 기본으로 들어 있는 앱 설치 관리자(`apt`)를 스크립트가 그대로 활용하고, 필요한 저장소는 알아서 등록합니다.

> 💡 **apt가 뭔가요?** 맥의 Homebrew, 윈도우의 winget에 해당하는 우분투 공식 앱 설치 관리자입니다. 이 스크립트가 설치하는 대부분의 도구는 apt를 통해 내려받아집니다.

> 💡 **snap은 뭔가요?** apt 저장소에 없거나 버전이 뒤처지는 앱(Android Studio·Slack 등)을 우분투가 공식으로 배포하는 또 다른 방식입니다. 우분투에는 기본으로 들어 있고, 없으면 스크립트가 설치합니다.

### 실행

스크립트를 먼저 파일로 **내려받아 내용을 직접 확인한 뒤** 실행합니다. 터미널을 열고 (**Ctrl + Alt + T**), 아래 세 단계를 **하나씩 따로** 실행하세요(한꺼번에 붙여넣으면 확인 단계를 건너뛰게 됩니다).

**1단계 — 내려받기.** 전용 폴더(`~/co-linux`)에 저장합니다.

```bash
ref=main
mkdir -p ~/co-linux
curl -fsSLo ~/co-linux/linux-setup.sh "https://raw.githubusercontent.com/coco-de/desktop/$ref/linux/linux-setup.sh"
```

**2단계 — 내용 확인.** 무슨 일을 하는지 읽어 보세요. (`q` 를 누르면 빠져나옵니다)

```bash
less ~/co-linux/linux-setup.sh
```

**3단계 — 실행.** 다 읽으신 뒤에 실행하세요.

```bash
chmod +x ~/co-linux/linux-setup.sh && ~/co-linux/linux-setup.sh
```

> 🔖 **`ref` 는 어느 시점의 스크립트를 받을지 정합니다.** `main` 은 가장 최신 버전입니다. 이미 검토한 버전을 그대로 쓰고 싶다면 `main` 대신 [커밋 번호(SHA, 40자리)](https://github.com/coco-de/desktop/commits/main)를 적으세요. 그 시점의 `linux-setup.sh` 만 받아집니다.

> 💡 **스크립트를 파일로 받아 실행하는 이유가 하나 더 있습니다.** `bash -c "$(curl ...)"` 처럼 내려받은 내용을 바로 실행하는 방식은 내용을 확인할 수 없을 뿐 아니라, 리눅스 커널이 **인자 하나의 크기를 128KiB로 제한**하는데(`MAX_ARG_STRLEN`) 이 스크립트가 그보다 커서 `Argument list too long` 으로 실행 자체가 막힙니다.

> 💾 **스크립트는 `~/co-linux` 에 남습니다.** 나중에 옵션을 쓸 때는 `cd ~/co-linux` 으로 그 폴더에 들어가 `./linux-setup.sh --dart-only` 처럼 다시 쓰면 됩니다. 이 문서의 `./linux-setup.sh …` 명령은 모두 **스크립트가 있는 폴더에서** 실행하는 형태입니다.

> ⏱ **설치에는 30분~2시간 정도 걸립니다.** Android SDK가 수 GB짜리이고 pyenv가 파이썬을 소스에서 직접 빌드해서, 네트워크·CPU 속도에 따라 차이가 큽니다. 중간에 창을 닫지 마시고, 다른 일을 하셔도 됩니다.

> 🔐 **중간에 암호를 한 번 물어봅니다.** 앱 설치에 관리자 권한이 필요해서입니다. 로그인할 때 쓰는 그 암호를 입력하시면 됩니다. (입력해도 화면에 아무 글자도 안 보이는 게 정상입니다.)

<details>
<summary>레포를 통째로 clone해서 실행하고 싶다면 (git에 익숙한 분)</summary>

<br>

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/coco-de/desktop.git
cd desktop/linux
chmod +x linux-setup.sh
./linux-setup.sh
```

**기존에 쓰던 PC의 터미널 설정을 그대로 쓰고 싶다면** 기존 PC(맥 포함)의 `~/.zshrc`·`~/.p10k.zsh`를 **스크립트가 있는 폴더**(clone 한 `desktop/linux` 또는 빠른 시작의 `~/co-linux`)에 복사해 두세요. 스크립트가 레포의 기본 설정 대신 **그 파일을 그대로 씁니다.** 터미널 테마와 개인 별칭을 그대로 옮겨올 수 있습니다. 빠른 시작이라면 2단계(확인)와 3단계(실행) 사이에 복사하면 됩니다.

</details>

<details>
<summary>⚠️ sudo로 실행해야 하나요? (짧은 답: 아니요)</summary>

<br>

**`sudo ./linux-setup.sh` 로 실행하지 마세요.** 스크립트 전체를 관리자로 돌리면 fvm·`dart pub global`·nvm·pyenv가 설치한 것들이 전부 `/root` 폴더에 깔려서, 정작 평소 쓰는 터미널에서는 아무것도 안 보이는 2차 사고가 납니다.

그냥 `./linux-setup.sh` 로 실행하세요. 관리자 권한이 **필요한 순간에만** 스크립트가 암호를 물어봅니다. 암호를 입력할 수 없는 환경이라면 그 단계들은 **명령어와 함께 방법만 안내하고 건너뜁니다.**

</details>

### 다시 실행할 때 쓰는 옵션

모든 단계는 **몇 번을 실행해도 안전**합니다(이미 설치된 건 건너뛰고, terraform은 최신 버전으로 업데이트합니다). 특정 부분만 다시 하고 싶을 때는 아래 옵션을 쓰세요.

| 옵션 | 하는 일 |
|---|---|
| (없음) | 전체 설치 (0~10단계) |
| `--env-only` | 1Password에서 팀 공용 토큰만 다시 읽어 `~/.zshrc`에 주입 |
| `--dart-only` | Dart 글로벌 패키지만 다시 설치/업데이트 |
| `--system-only` | 관리자 권한이 필요한 설정(docker·kvm 그룹, Android 기기 인식 규칙)만 다시 점검 |
| `-h`, `--help` | 사용법 표시 |

> 💡 옵션은 그냥 뒤에 붙이면 됩니다 — `~/co-linux/linux-setup.sh --dart-only` 처럼요.
> (clone 해서 쓰신다면 `./linux-setup.sh --dart-only` 로 똑같이 쓰시면 됩니다.)

<br>
<a id="tech-stack"></a>

## 🧰 우리 팀의 기술 스택

`linux-setup.sh` 하나로 co:code 팀 전체 PC에 실제로 세팅되는 앱·CLI·언어 런타임을 한눈에 모았습니다. 아이콘은 대부분 [Simple Icons](https://simpleicons.org)에서 받아 이 저장소의 [`assets/icons/`](./assets/icons)에 함께 보관하고 있습니다. Simple Icons에 없는 앱·도구는 실제 브랜드 아이콘을 받아 사용했고, 공식 브랜드 아이콘이 아직 없는 도구는 이름만 표기했습니다 (자세한 목록은 아래 표 끝의 각주 참고).

<br>

**📦 패키지 관리자** — 아래 도구 대부분이 이걸 통해 설치됩니다. 우분투에 기본으로 들어 있습니다.

<table>
<tr>
<td align="center" width="100"><img src="assets/icons/ubuntu.svg" width="36" height="36" alt="apt"><br><sub><b>apt</b></sub></td>
<td align="center" width="100"><img src="assets/icons/snapcraft.svg" width="36" height="36" alt="snap"><br><sub><b>snap</b><br>(보조)</sub></td>
<td align="center" width="100"></td>
<td align="center" width="100"></td>
<td align="center" width="100"></td>
</tr>
</table>

**🖥 GUI 앱**

<table>
<tr>
<td align="center" width="100"><img src="assets/icons/androidstudio.svg" width="36" height="36" alt="Android Studio"><br><sub><b>Android Studio</b></sub></td>
<td align="center" width="100"><img src="assets/icons/slack.png" width="36" height="36" alt="Slack"><br><sub><b>Slack</b></sub></td>
<td align="center" width="100"><img src="assets/icons/claude.svg" width="36" height="36" alt="Claude Desktop"><br><sub><b>Claude Desktop</b></sub></td>
<td align="center" width="100"><img src="assets/icons/chrome.svg" width="36" height="36" alt="Google Chrome"><br><sub><b>Google Chrome</b></sub></td>
<td align="center" width="100"><img src="assets/icons/1password.svg" width="36" height="36" alt="1Password"><br><sub><b>1Password</b></sub></td>
</tr>
<tr>
<td align="center" width="100"><img src="assets/icons/tailscale.svg" width="36" height="36" alt="Tailscale"><br><sub><b>Tailscale</b></sub></td>
<td align="center" width="100"><img src="assets/icons/orca.png" width="36" height="36" alt="Orca"><br><sub><b>Orca</b></sub></td>
<td align="center" width="100"><img src="assets/icons/lumide.png" width="36" height="36" alt="Lumide"><br><sub><b>Lumide</b></sub></td>
<td align="center" width="100"><img src="assets/icons/zed.svg" width="36" height="36" alt="Zed"><br><sub><b>Zed</b></sub></td>
<td align="center" width="100"><sub><b>btop</b><br>(Stats 대체)</sub></td>
</tr>
<tr>
<td align="center" width="100"><sub><b>Pretendard</b><br>(폰트)</sub></td>
<td align="center" width="100"></td>
<td align="center" width="100"></td>
<td align="center" width="100"></td>
<td align="center" width="100"></td>
</tr>
</table>

**🛠 CLI 도구**

<table>
<tr>
<td align="center" width="100"><img src="assets/icons/git.svg" width="36" height="36" alt="git"><br><sub><b>git</b></sub></td>
<td align="center" width="100"><img src="assets/icons/go.svg" width="36" height="36" alt="Go"><br><sub><b>go</b></sub></td>
<td align="center" width="100"><img src="assets/icons/python.svg" width="36" height="36" alt="pyenv"><br><sub><b>pyenv</b></sub></td>
<td align="center" width="100"><img src="assets/icons/nvm.svg" width="36" height="36" alt="nvm"><br><sub><b>nvm</b></sub></td>
<td align="center" width="100"><img src="assets/icons/github.svg" width="36" height="36" alt="GitHub CLI"><br><sub><b>gh</b></sub></td>
<td align="center" width="100"><sub><b>jq</b><br>(JSON 처리)</sub></td>
</tr>
<tr>
<td align="center" width="100"><sub><b>awscli</b></sub></td>
<td align="center" width="100"><img src="assets/icons/docker.svg" width="36" height="36" alt="Docker Engine"><br><sub><b>Docker Engine</b><br>(네이티브)</sub></td>
<td align="center" width="100"><sub><b>direnv</b></sub></td>
<td align="center" width="100"><img src="assets/icons/lefthook.svg" width="36" height="36" alt="lefthook"><br><sub><b>lefthook</b><br>(Git 훅)</sub></td>
<td align="center" width="100"><img src="assets/icons/openjdk.svg" width="36" height="36" alt="JDK 17"><br><sub><b>JDK 17</b><br>(OpenJDK)</sub></td>
<td align="center" width="100"><sub><b>KVM</b><br>(에뮬레이터 가속)</sub></td>
</tr>
<tr>
<td align="center" width="100"><img src="assets/icons/claude.svg" width="36" height="36" alt="Claude Code"><br><sub><b>Claude Code</b></sub></td>
<td align="center" width="100"><img src="assets/icons/codex.png" width="36" height="36" alt="codex"><br><sub><b>codex</b><br>(OpenAI)</sub></td>
<td align="center" width="100"><img src="assets/icons/antigravity.png" width="36" height="36" alt="Antigravity"><br><sub><b>agy</b><br>(Antigravity)</sub></td>
<td align="center" width="100"><img src="assets/icons/slack.png" width="36" height="36" alt="Slack CLI"><br><sub><b>slack</b><br>(Slack CLI)</sub></td>
<td align="center" width="100"><img src="assets/icons/1password.svg" width="36" height="36" alt="1Password CLI"><br><sub><b>op</b><br>(1Password CLI)</sub></td>
<td align="center" width="100"><img src="assets/icons/claude.svg" width="36" height="36" alt="ccstatusline"><br><sub><b>ccstatusline</b><br>(상태줄)</sub></td>
</tr>
<tr>
<td align="center" width="100"><img src="assets/icons/trail.png" width="36" height="36" alt="Trail-code"><br><sub><b>trail</b><br>(코드 지도)</sub></td>
<td align="center" width="100"><img src="assets/icons/terraform.svg" width="36" height="36" alt="Terraform"><br><sub><b>terraform</b><br>(최신 버전)</sub></td>
<td align="center" width="100"><img src="assets/icons/cloudflare.svg" width="36" height="36" alt="cloudflared"><br><sub><b>cloudflared</b><br>(Cloudflare 터널)</sub></td>
<td align="center" width="100"></td>
<td align="center" width="100"></td>
<td align="center" width="100"></td>
</tr>
</table>

**🔌 AI 도구 · 기본 MCP 추가 항목**

<table><tr>
<td align="center" width="100"><img src="assets/icons/mobbin.png" width="36" height="36" alt="Mobbin MCP"><br><sub><b>Mobbin MCP</b></sub></td>
<td align="center" width="100"><img src="assets/icons/atlassian.svg" width="36" height="36" alt="Atlassian MCP"><br><sub><b>Atlassian MCP</b></sub></td>
<td align="center" width="100"><img src="assets/icons/zenhub.png" width="36" height="36" alt="ZenHub MCP"><br><sub><b>ZenHub MCP</b></sub></td>
<td align="center" width="100"><sub><b>Law MCP</b><br>(법제처)</sub></td>
<td align="center" width="100"><img src="assets/icons/chrome.svg" width="36" height="36" alt="Chrome DevTools MCP"><br><sub><b>Chrome DevTools</b></sub></td>
<td align="center" width="100"><img src="assets/icons/playwright.png" width="36" height="36" alt="Playwright MCP"><br><sub><b>Playwright MCP</b></sub></td>
</tr></table>

<sub>※ Atlassian의 SVG는 [Simple Icons](https://simpleicons.org), Mobbin·ZenHub·Playwright의 PNG는 공식 사이트 파비콘입니다. Law MCP(법제처)의 파비콘은 16px 하나뿐이라 MCP 표(20px)에만 쓰고 기술 스택 칸에는 이름만 적었습니다.</sub>

**💙 Flutter · Dart 패키지**

<table>
<tr>
<td align="center" width="100"><img src="assets/icons/flutter.svg" width="36" height="36" alt="Flutter"><br><sub><b>Flutter</b><br>(최신 안정판)</sub></td>
<td align="center" width="100"><img src="assets/icons/dart.svg" width="36" height="36" alt="Dart"><br><sub><b>Dart</b></sub></td>
<td align="center" width="100"><img src="assets/icons/dart.svg" width="36" height="36" alt="fvm"><br><sub><b>fvm</b><br>(버전 관리)</sub></td>
<td align="center" width="100"><img src="assets/icons/dart.svg" width="36" height="36" alt="melos"><br><sub><b>melos</b><br>(모노레포)</sub></td>
<td align="center" width="100"><img src="assets/icons/dart.svg" width="36" height="36" alt="mason_cli"><br><sub><b>mason_cli</b><br>(코드 생성)</sub></td>
<td align="center" width="100"><img src="assets/icons/dart.svg" width="36" height="36" alt="cob"><br><sub><b>cob</b><br>(co-bricks)</sub></td>
</tr>
<tr>
<td align="center" width="100"><img src="assets/icons/dart.svg" width="36" height="36" alt="serverpod_cli"><br><sub><b>serverpod_cli</b><br>(백엔드)</sub></td>
<td align="center" width="100"><img src="assets/icons/dart.svg" width="36" height="36" alt="jaspr_cli"><br><sub><b>jaspr_cli</b><br>(웹)</sub></td>
<td align="center" width="100"><img src="assets/icons/dart.svg" width="36" height="36" alt="flutter_gen"><br><sub><b>flutter_gen</b><br>(에셋)</sub></td>
<td align="center" width="100"><img src="assets/icons/firebase.svg" width="36" height="36" alt="flutterfire_cli"><br><sub><b>flutterfire_cli</b></sub></td>
<td align="center" width="100"><img src="assets/icons/dart.svg" width="36" height="36" alt="coverage"><br><sub><b>coverage</b><br>(테스트)</sub></td>
<td align="center" width="100"><sub><b>DCM</b><br>(코드 품질)</sub></td>
</tr>
<tr>
<td align="center" width="100"><img src="assets/icons/dart.svg" width="36" height="36" alt="marionette_mcp"><br><sub><b>marionette_mcp</b></sub></td>
<td align="center" width="100"><img src="assets/icons/dart.svg" width="36" height="36" alt="mcp_server_dart"><br><sub><b>mcp_server_dart</b></sub></td>
<td align="center" width="100"><img src="assets/icons/androidstudio.svg" width="36" height="36" alt="Android SDK"><br><sub><b>Android SDK</b><br>+ NDK · AVD</sub></td>
<td align="center" width="100"><img src="assets/icons/dart.svg" width="36" height="36" alt="coarc"><br><sub><b>coarc</b><br>(CI 러너 관리)</sub></td>
<td align="center" width="100"></td>
<td align="center" width="100"></td>
</tr>
</table>

**☁️ 클라우드 · 런타임**

<table>
<tr>
<td align="center" width="100"><img src="assets/icons/gcloud.svg" width="36" height="36" alt="Google Cloud CLI"><br><sub><b>gcloud</b></sub></td>
<td align="center" width="100"><img src="assets/icons/python.svg" width="36" height="36" alt="Python"><br><sub><b>Python 3.x</b></sub></td>
<td align="center" width="100"><img src="assets/icons/nodejs.svg" width="36" height="36" alt="Node.js"><br><sub><b>Node.js LTS</b></sub></td>
<td align="center" width="100"><img src="assets/icons/npm.svg" width="36" height="36" alt="npm"><br><sub><b>npm</b></sub></td>
<td align="center" width="100"><img src="assets/icons/firebase.svg" width="36" height="36" alt="Firebase CLI"><br><sub><b>firebase</b><br>(Firebase CLI)</sub></td>
</tr>
</table>

**⌨️ 터미널 환경**

<table>
<tr>
<td align="center" width="100"><img src="assets/icons/zsh.svg" width="36" height="36" alt="zsh"><br><sub><b>zsh</b></sub></td>
<td align="center" width="100"><img src="assets/icons/zsh.svg" width="36" height="36" alt="oh-my-zsh"><br><sub><b>oh-my-zsh</b></sub></td>
<td align="center" width="100"><sub><b>powerlevel10k</b><br>(프롬프트)</sub></td>
<td align="center" width="100"><img src="assets/icons/gnome.svg" width="36" height="36" alt="GNOME Terminal"><br><sub><b>GNOME Terminal</b><br>(폰트 자동 적용)</sub></td>
<td align="center" width="100"><sub><b>MesloLGS NF</b><br>(폰트)</sub></td>
</tr>
</table>

<sub>※ 아이콘 출처 — 대부분 [Simple Icons](https://simpleicons.org). Simple Icons에 없어 실제 브랜드 아이콘을 사용한 것: Orca·Lumide·Slack·codex·Antigravity·trail(Trail-code, 제작사 Trail의 로고). 공식 아이콘이 없어 이름만 표기한 것: jq · awscli · direnv · btop · KVM · Pretendard · DCM · powerlevel10k · MesloLGS NF. Dart 생태계 CLI(fvm·melos·mason_cli·jaspr_cli·serverpod_cli·flutter_gen·coverage·coarc·cob·marionette_mcp·mcp_server_dart)는 Dart 아이콘을 공용으로 사용합니다.</sub>

<br>
<a id="whats-installed"></a>

## 📦 무엇이 설치되나요

스크립트는 아래 순서대로 진행합니다. 화면에 `▶ 3. CLI 도구 설치` 처럼 지금 어느 단계인지 계속 표시됩니다.

| 단계 | 하는 일 |
|---|---|
| **0** | apt 기반 구성 — 빌드 필수 패키지, Flutter 리눅스 데스크톱 빌드 의존성, 에뮬레이터 라이브러리 |
| **0.5** | 팀 셸 설정(`.zshrc`·`.p10k.zsh`) 확보 |
| **1** | GUI 앱 — Android Studio · Slack · Chrome · 1Password · Tailscale · Orca · Lumide · Zed · Claude Desktop · btop |
| **1.6** | Chrome 확장 자동 등록 ([1Password Nightly](https://chromewebstore.google.com/detail/gejiddohjgogedgjnonbofjigllpkmbf)) · 예전에 등록한 ZenHub 확장은 등록 해제 |
| **1.7** | Pretendard 폰트 9개 스타일 |
| **1.8** | 1Password CLI(`op`) — 화면 없는 환경에서 1단계를 건너뛴 경우에만 동작 |
| **2** | Claude Code CLI |
| **2.5** | Claude Code Figma 보조 플러그인 |
| **2.6** | 다른 AI 코딩 CLI — codex(OpenAI) · agy(Google Antigravity) |
| **2.7** | Slack CLI |
| **3** | CLI 도구 — go · git · gh · jq · docker · direnv · JDK 17 · awscli · lefthook · terraform(재실행 시 최신 버전으로 업데이트) · cloudflared(Cloudflare 터널) |
| **3.2** | Git 사용자 이메일 설정 |
| **3.3** | Chrome 번역 언어 자동 설정 (한국어) |
| **3.4** | 1Password CLI 연결 확인(안 돼 있으면 안내 후 대기) → GitHub 인증 자동화 (1Password 팀 토큰 → `gh auth login`, 안 되면 브라우저 로그인) |
| **3.5** | cocode-skills 팀 플러그인 |
| **3.6** | AWS CLI 로그인 (`aws login` 브라우저 로그인 · AWS를 안 쓰면 `s`로 건너뜀) |
| **4** | Flutter/Dart(fvm) · Dart 글로벌 패키지 · gcloud · Firebase CLI · DCM · Android SDK/AVD |
| **5** | Python (pyenv로 최신 3.x) |
| **6** | Node.js (nvm으로 LTS) |
| **6.1** | codex 재설치 시도 — 2.6단계는 Node.js보다 앞이라 그때 건너뛰었기 때문. Firebase CLI도 4단계에서 못 깐 경우(ARM64 등) 여기서 npm으로 설치 |
| **6.5** | Claude Code 상태줄 (ccstatusline) |
| **6.6** | Claude Code에 `cob` · `dart` · `figma` · `marionette` · `atlassian` · `mobbin` · `slack` · `zenhub` · `law-mcp` · `chrome-devtools` · `playwright` 직접 등록 ([인증·실행 조건](#default-mcp)) |
| **6.7** | Trail-code(`trail`, AI 에이전트용 코드베이스 지도 CLI) — `DO_NOT_TRACK=1 npm install -g @trailhq/trail-code` 후 `trail telemetry disable`로 사용 통계 끄기 |
| **7** | oh-my-zsh + powerlevel10k |
| **7.5** | 터미널 폰트 자동 적용 (MesloLGS NF) |
| **8** | `~/.zshrc`·`~/.p10k.zsh` 반영 + 기본 셸을 zsh로 변경 |
| **8.5~8.11** | 팀 공용 토큰 7종 주입 (ZenHub · Jira · slang_gpt · DCM · Slack · TypeSafe · OpenAI) |
| **8.12** | Cocode Inc. 조직 App Store Connect API 키 4개 환경변수 주입 (팀·Issuer 확인 후 함께 반영) |
| **9** | 시스템 권한 — docker·kvm 그룹 가입, Android 기기 인식 규칙 |
| **10** | 설치 검증 + 다음 단계 안내 |

<details>
<summary><b>도구별 상세 설명 펼쳐보기</b></summary>

<br>

### 🖥 GUI 앱

| | 도구 | 용도 |
|---|---|---|
| <img src="assets/icons/androidstudio.svg" width="20"> | **Android Studio** | 안드로이드 앱 개발 IDE · 에뮬레이터 관리 (`snap install android-studio --classic`) |
| <img src="assets/icons/slack.png" width="20"> | **Slack** | 팀 커뮤니케이션 (`snap install slack`) |
| <img src="assets/icons/chrome.svg" width="20"> | **Google Chrome** | 팀 표준 브라우저 · Flutter 웹 디버깅 (공식 apt 저장소) |
| <img src="assets/icons/claude.svg" width="20"> | **Claude Desktop** | Claude 데스크톱 앱 (공식 apt 저장소 · 2026년 6월부터 리눅스 정식 베타) |
| <img src="assets/icons/1password.svg" width="20"> | **1Password** + `op` | 팀 공용 비밀번호·토큰 금고. `op`(CLI)는 3.4·8.5~8.11단계가 토큰을 읽는 데 씁니다 (공식 apt 저장소) |
| <img src="assets/icons/tailscale.svg" width="20"> | **Tailscale** | 팀 내부망 VPN (공식 설치 스크립트) |
| <img src="assets/icons/orca.png" width="20"> | **Orca** | 여러 AI 에이전트를 동시에 돌리는 개발 환경 (GitHub 릴리스 AppImage) |
| <img src="assets/icons/lumide.png" width="20"> | **Lumide** | 에이전트 친화 경량 코드 에디터 |
| <img src="assets/icons/zed.svg" width="20"> | **Zed** | 고성능 코드 에디터 (공식 설치 스크립트 → `~/.local/bin`) |
| | **btop** | 터미널에서 CPU·메모리·디스크·네트워크를 보는 시스템 모니터 (맥의 Stats 대체) |
| | **Pretendard** | 팀 표준 한글 폰트 9개 스타일 (`~/.local/share/fonts`) |

### 🛠 CLI 도구

| | 도구 | 용도 |
|---|---|---|
| <img src="assets/icons/git.svg" width="20"> | **git** | 버전 관리 (`apt install git`) |
| <img src="assets/icons/go.svg" width="20"> | **go** | Go 언어 (`apt install golang-go`) |
| <img src="assets/icons/python.svg" width="20"> | **pyenv** | 파이썬 버전 관리 (공식 설치 스크립트 · 파이썬을 **소스에서 빌드**하므로 시간이 걸립니다) |
| <img src="assets/icons/nvm.svg" width="20"> | **nvm** | Node.js 버전 관리 (공식 설치 스크립트) |
| <img src="assets/icons/github.svg" width="20"> | **gh** | GitHub CLI — PR·이슈 조작, 3.4단계 자동 로그인 (공식 apt 저장소) |
| | **jq** | JSON 처리 — 3.3단계 브라우저 설정 편집에도 씁니다 (`apt install jq`) |
| | **awscli** | AWS 명령줄 도구 (공식 zip 설치본 v2). 3.6단계에서 `aws login`으로 로그인합니다 — 2.32.0 이상 필요, IAM 사용자는 `SignInLocalDevelopmentAccess` 권한 필요, 화면 없는 서버는 `aws login --remote` |
| <img src="assets/icons/docker.svg" width="20"> | **Docker Engine** | 컨테이너 실행 — Jira MCP가 이걸로 뜹니다 (공식 apt 저장소 · **리눅스는 네이티브라 colima가 필요 없습니다**) |
| | **direnv** | 폴더별 환경변수 자동 적용 (`apt install direnv`) |
| <img src="assets/icons/lefthook.svg" width="20"> | **lefthook** | 커밋·푸시 직전 포맷/린트/테스트 자동 실행 (레포마다 최초 1회 `lefthook install` 필요) |
| <img src="assets/icons/terraform.svg" width="20"> | **terraform** | 클라우드 인프라를 코드로 관리하는 도구 (HashiCorp 공식 apt 저장소 `https://apt.releases.hashicorp.com` · `apt install terraform` · ⚠ sudo 필요). 스크립트를 다시 실행하면 **최신 버전으로 업데이트**합니다. `tfenv` 등으로 직접 관리 중이면 건드리지 않습니다 |
| <img src="assets/icons/cloudflare.svg" width="20"> | **cloudflared** | 내 컴퓨터에서 돌아가는 개발 서버를 Cloudflare 터널로 외부에서 접속할 수 있는 주소에 연결해 주는 도구 (Cloudflare 공식 apt 저장소 `https://pkg.cloudflare.com/cloudflared` · `apt install cloudflared` · ⚠ sudo 필요). 예: `cloudflared tunnel --url http://localhost:8080`. ⚠ 터널을 켜 둔 동안에는 주소를 아는 누구나 접속할 수 있으니, 다 쓰면 `Ctrl+C`로 꺼 주세요 |
| <img src="assets/icons/openjdk.svg" width="20"> | **JDK 17** | 안드로이드 빌드·`sdkmanager` 구동 (`apt install openjdk-17-jdk`) |
| | **KVM** | 안드로이드 에뮬레이터 하드웨어 가속 (맥의 HVF, 윈도우의 WHPX에 해당) |
| <img src="assets/icons/claude.svg" width="20"> | **Claude Code** | AI 코딩 CLI (공식 설치 스크립트) |
| <img src="assets/icons/trail.png" width="20"> | **trail** (Trail-code) | 코드베이스 '지도'를 만들어 AI 에이전트가 파일을 덜 뒤지고 바로 찾게 해 주는 CLI (옛 이름 graft · [trailhq/Trail-Code](https://github.com/trailhq/Trail-Code) · `DO_NOT_TRACK=1 npm install -g @trailhq/trail-code`, 6.7단계 · ⚠ Node 설치 후에 깔립니다). **사용 통계는 꺼 둔 상태**로 설치하며(하루 한 번 새 버전을 npm에 묻는 확인은 남습니다), 명령은 `trail`입니다 — 옛 `graft` 명령은 없습니다. 레포에 연결하는 `trail init`은 **선택 사항**입니다 ([후속 작업 7번](#after-install)) |
| <img src="assets/icons/codex.png" width="20"> | **codex** | OpenAI 코딩 CLI (`npm install -g @openai/codex` · ⚠ Node 설치 후에 깔립니다) |
| <img src="assets/icons/antigravity.png" width="20"> | **agy** | Google Antigravity CLI |
| <img src="assets/icons/slack.png" width="20"> | **slack** | Slack 앱·워크플로 개발 CLI |
| <img src="assets/icons/claude.svg" width="20"> | **ccstatusline** | Claude Code 터미널 상태줄 |

### 💙 Flutter · Dart

| | 도구 | 용도 |
|---|---|---|
| <img src="assets/icons/flutter.svg" width="20"> | **Flutter (최신 안정판)** | 스크립트를 실행하는 시점의 최신 안정판 번호를 조회해 fvm으로 설치하고 기본 버전으로 지정합니다. 다시 실행하면 그때의 최신 안정판으로 바뀝니다. 프로젝트별 버전은 레포의 `.fvmrc`를 따릅니다 |
| <img src="assets/icons/dart.svg" width="20"> | **Dart** | Flutter 앱과 서버를 작성하는 프로그래밍 언어. Flutter에 함께 들어 있어 따로 설치하지 않습니다 |
| <img src="assets/icons/dart.svg" width="20"> | **fvm** | Flutter 버전 관리 (공식 설치 스크립트) |
| <img src="assets/icons/dart.svg" width="20"> | **melos** | 모노레포 패키지 관리 |
| <img src="assets/icons/dart.svg" width="20"> | **mason_cli** | 코드 템플릿(brick) 생성 |
| <img src="assets/icons/dart.svg" width="20"> | **cob** | co:code 전용 brick 도구 (`coco-de/co-bricks` — **비공개 레포라 GitHub 인증 필요**) |
| <img src="assets/icons/dart.svg" width="20"> | **coarc** (co_arc) | GitHub Actions 실행기(셀프 호스티드 러너)를 관리하는 터미널 도구. 러너 등록·서비스 제어는 맥 기준이라, 리눅스에서는 주로 목록 조회(`coarc list`)에 씁니다. 공개 레포 [`coco-de/co-package`](https://github.com/coco-de/co-package/tree/main/packages/co_arc)에서 설치하며, 쓸 때는 `gh auth login`이 필요합니다 |
| <img src="assets/icons/dart.svg" width="20"> | **serverpod_cli** | Serverpod 백엔드 (`^4.0.0-beta.4`) |
| <img src="assets/icons/dart.svg" width="20"> | **jaspr_cli** | Dart 웹 프레임워크 |
| <img src="assets/icons/dart.svg" width="20"> | **flutter_gen** | 에셋·폰트 코드 생성 |
| <img src="assets/icons/firebase.svg" width="20"> | **flutterfire_cli** | Firebase 연동 설정 |
| <img src="assets/icons/dart.svg" width="20"> | **coverage** | 테스트 커버리지 측정 |
| | **DCM** | Dart 코드 품질 분석 (공식 apt 저장소) |
| <img src="assets/icons/dart.svg" width="20"> | **marionette_mcp** / **mcp_server_dart** | Flutter 앱 제어·추가 MCP 패키지. 기본 `dart` MCP는 SDK에 포함된 공식 `dart mcp-server`로 등록합니다 |
| <img src="assets/icons/androidstudio.svg" width="20"> | **Android SDK** | cmdline-tools · platform-tools · build-tools · NDK · 시스템 이미지 · AVD |

### ☁️ 클라우드 · 런타임 · 터미널

| | 도구 | 용도 |
|---|---|---|
| <img src="assets/icons/gcloud.svg" width="20"> | **gcloud** | Google Cloud CLI (공식 apt 저장소) |
| <img src="assets/icons/firebase.svg" width="20"> | **firebase** | Firebase CLI — 배포·에뮬레이터·프로젝트 설정(`flutterfire configure`에도 필요). 구글 공식 스크립트 `curl -sL https://firebase.tools \| bash`로 `/usr/local/bin`에 설치 (약 300MB · ⚠ sudo 필요 · ⚠ 공식 실행 파일이 amd64용뿐이라 ARM64에서는 `npm install -g firebase-tools`로 대체). 최초 1회 `firebase login` 필요 |
| <img src="assets/icons/python.svg" width="20"> | **Python 3.x** | pyenv로 최신 3.x |
| <img src="assets/icons/nodejs.svg" width="20"> | **Node.js LTS** | nvm으로 LTS (npm 포함) |
| <img src="assets/icons/zsh.svg" width="20"> | **zsh** + **oh-my-zsh** | 팀 표준 셸 (스크립트가 기본 셸로 바꿔줍니다) |
| | **powerlevel10k** | zsh 프롬프트 테마 |
| <img src="assets/icons/gnome.svg" width="20"> | **MesloLGS NF** | powerlevel10k 아이콘용 폰트 — GNOME Terminal이면 자동 적용 |

</details>

<br>
<a id="vs-mac"></a>

## 🍎 맥과 무엇이 다른가요

[macos](../macos/)·[windows](../windows/)와 **같은 도구 목록을 각자의 OS 방식으로** 설치합니다. Flutter 개발에 필요한 것은 전부 갖춰지며, 팀 표준 셸 설정(`.zshrc`·`.p10k.zsh`)도 그대로 씁니다.

### ✅ 리눅스가 더 나은 것

윈도우 이식 때 문제였던 것들이 리눅스에서는 오히려 맥보다 깔끔하게 풀립니다.

| 항목 | 맥 | 리눅스 |
|---|---|---|
| **Docker** | `colima`로 리눅스 VM을 띄워야 도커 데몬이 뜸 | **네이티브로 실행** — VM이 필요 없어 메모리·시작 시간이 절약되고, `colima start`를 잊어 Jira MCP가 끊기는 일도 없습니다 |
| **에뮬레이터 가속** | HVF (자동) | **KVM** — 커널에 내장돼 있어 별도 설치가 거의 없습니다 |
| **cocode-skills 팀 플러그인** | `rsync` 사용 | **동일하게 동작** — `rsync`가 기본 내장이라 윈도우에서 막혔던 문제가 없습니다 |
| **긴 경로 / 심볼릭 링크** | 문제 없음 | 문제 없음 — 윈도우처럼 260자 제한이나 개발자 모드 설정이 필요 없습니다 |

### 🔄 다르게 하는 것 (대체 수단 있음)

| 맥에서는 | 리눅스에서는 | 이유 |
|---|---|---|
| Homebrew | **apt + snap** | 우분투 기본 패키지 관리자를 씁니다. Homebrew on Linux는 500MB 추가 레이어에 소스 빌드가 잦아 쓰지 않습니다 |
| terraform (`hashicorp/tap`) | **HashiCorp 공식 apt 저장소** | 배포판 기본 저장소에는 없습니다. 우분투 25.10처럼 HashiCorp가 패키지를 올리지 않는 버전에서는 LTS(24.04)용을 씁니다 |
| cloudflared (Homebrew 기본 저장소) | **Cloudflare 공식 apt 저장소** | 배포판 기본 저장소에는 없습니다 |
| Terminal.app 폰트 자동 설정 (`osascript`) | **GNOME Terminal `gsettings`** | 데스크톱 환경이 다릅니다. GNOME이 아니면 수동 설정 안내로 대체합니다 |
| Stats (메뉴막대 모니터) | **btop** | Stats는 macOS 전용입니다. btop이 같은 정보를 터미널에서 보여줍니다 |
| `~/Library/Android/sdk` | **`~/Android/Sdk`** | 리눅스 Android Studio의 표준 SDK 경로입니다 |
| `openjdk@17` (brew 고정 경로) | **`/usr/lib/jvm/java-17-openjdk-<arch>`** | 아키텍처(amd64·arm64)마다 경로가 달라 `.zshrc`가 실제 있는 것을 찾아 씁니다 |
| Orca (brew cask) | **AppImage** | 리눅스판은 AppImage로 배포됩니다. `.desktop` 항목도 함께 만들어 앱 목록에 나옵니다 |
| Full Disk Access 권한 (9단계) | **docker·kvm 그룹 가입 + udev 규칙** | macOS 권한 모델이 리눅스에 없습니다. 대신 리눅스에서 실제로 필요한 권한을 잡습니다 |
| `trail`(Trail-code) 설치·동작 확인 완료 (6.7단계) | 같은 npm 패키지를 같은 방식으로 설치하지만 **리눅스 PC에서의 동작은 아직 직접 확인되지 않았습니다** | 패키지에 OS 제한이 없고 네이티브 컴포넌트도 없는 것으로 보이지만, 시험은 맥에서만 했습니다. 설치가 안 돼도 경고만 남기고 건너뛰니, 문제가 있으면 알려 주세요 |

### ❌ 빠진 것 (리눅스에서 불가능)

| 맥에 있는 것 | 왜 없나 | 대안 |
|---|---|---|
| **Xcode · iOS 빌드** | Apple 툴체인은 macOS에서만 동작합니다 | **iOS 빌드·배포는 맥이 필요합니다.** 안드로이드·웹·리눅스 데스크톱 빌드는 전부 됩니다 |
| **CocoaPods** | iOS 의존성 관리 도구입니다 | 위와 같음 |
| **서명 키체인 로그인 자동 해제** (`--keychains-only`) | macOS의 login 키체인·Security.framework·LaunchAgent를 사용하는 설정입니다 | Apple 앱·패키지 서명용 Mac에서 [선택형 설정](../macos/signing-keychains/)을 실행합니다 |
| **fastlane** | 팀에서는 주로 iOS 배포에 씁니다 | 안드로이드 배포만 필요하면 `gem install fastlane`으로 직접 설치할 수 있습니다 |
| **Figma 데스크톱 앱** | 리눅스 빌드가 없습니다 | [figma.com](https://figma.com) 웹 사용. 원격 `figma` MCP는 리눅스에서도 두 AI 도구에 동일하게 등록됩니다 |
| **Rive 데스크톱 앱** | 리눅스 빌드가 없습니다 | [editor.rive.app](https://editor.rive.app) 웹 에디터 — 공식 문서상 데스크톱과 기능이 같습니다 |
| **ego lite (에이전트용 브라우저)** | 맥 전용 앱입니다. 리눅스는 공식 로드맵 단계라 빌드가 없습니다(윈도우도 클로즈드 베타 준비 중) | 에이전트의 브라우저 작업은 기본 MCP(`chrome-devtools`·`playwright`)가 Chrome으로 처리합니다. 정식 출시되면 설치 방식을 확인해 `linux-setup.sh`에 추가합니다 → [맥의 ego lite 설명](../macos/README.md#ego-lite) |
| **Caffeine (잠자기 방지)** | 맥 전용 메뉴막대 앱입니다 | 설정 > 전원에서 화면·절전 시간을 늘리거나, 명령 하나가 끝날 때까지만 막으려면 `systemd-inhibit <명령>`을 씁니다 |
| **mas (App Store CLI)** | App Store가 없습니다 | apt·snap이 그 역할을 합니다 |

> ⚠️ **iOS 개발이 업무에 포함된다면 리눅스 PC만으로는 부족합니다.** Flutter 앱의 iOS 빌드·시뮬레이터·App Store 배포는 macOS에서만 가능하므로, 맥이 별도로 필요합니다.

### 🤔 일부러 하지 않은 것

| 항목 | 왜 |
|---|---|
| **WSL 전용 분기** | WSL 사용자는 [windows](../windows/)를 씁니다. 두 경로를 한 스크립트가 떠안으면 양쪽 다 검증이 어려워집니다 |
| **Fedora·Arch 지원** | 패키지명·저장소가 전부 달라 스크립트가 3배로 복잡해집니다. 다른 배포판에서 실행하면 경고만 하고 되는 것까지는 진행합니다 |
| **Homebrew on Linux** | 맥 포뮬러를 1:1로 재사용할 수 있지만, 500MB 추가 레이어와 잦은 소스 빌드로 설치가 크게 느려집니다 |
| **flatpak** | 우분투 기본은 snap입니다. 둘을 함께 쓰면 설정이 한 겹 늘고 Android Studio 연동이 까다로워집니다 |
| **스크립트 전체를 sudo로 실행** | fvm·pub·nvm·pyenv 설치물이 `/root`에 깔려 평소 터미널에서 안 보이게 됩니다. 필요할 때만 암호를 물어봅니다 |
| **`coarc`로 러너 등록·서비스 제어** | `coarc` 설치는 세 OS가 같지만, 등록·상시 실행은 맥의 예약 실행(launchd) 기준으로 만들어져 리눅스에서는 확인되지 않았습니다. 목록 조회(`coarc list`)만 쓰고, 러너 등록은 맥에서 하세요 |
| **디스크 자동 정리** (맥의 `--cleanup-only`) | 맥에서는 Flutter 테스트 임시 폴더·self-hosted 러너 캐시·Colima VM 디스크를 [예약 작업](../macos/disk-cleanup/)이 정리합니다. 리눅스는 `/tmp`가 재부팅 때 비워지고(systemd-tmpfiles), Docker가 VM 없이 돌아 지운 공간이 바로 돌아오며, 러너 호스트·Xcode는 맥에만 있어 같은 작업을 두지 않았습니다. 재부팅 없이 오래 쓰다 디스크가 부족하면 `du -sh /tmp/dart_test.kernel.* /tmp/flutter_tools.*`로 확인하고, 테스트를 모두 끝낸 뒤 지우세요. Docker 빌드 캐시는 `docker builder prune`으로 비웁니다 |

<br>
<a id="after-install"></a>

## ✅ 설치 후 확인할 것

<a id="default-mcp"></a>

### 🔌 Claude Code 기본 MCP 11개

| | 등록 이름 | 하는 일 · 실행 방법 | 인증·준비 |
|---|---|---|---|
| <img src="assets/icons/dart.svg" width="20"> | `cob` | 팀 코드 템플릿 생성 · `dart pub global run cob:cob_mcp` | 4-b단계의 비공개 `co-bricks` 설치, GitHub 인증 필요 |
| <img src="assets/icons/dart.svg" width="20"> | `dart` | 코드 분석·핫 리로드 · `dart mcp-server` | FVM의 Flutter/Dart SDK |
| <img src="assets/icons/figma.svg" width="20"> | `figma` | Figma 디자인 읽기 · `https://mcp.figma.com/mcp` | 최초 OAuth 로그인 |
| <img src="assets/icons/dart.svg" width="20"> | `marionette` | Flutter 앱 화면 조작 · `dart pub global run marionette_mcp:marionette_mcp` | 앱의 `MarionetteBinding` 설정 + debug 실행 |
| <img src="assets/icons/atlassian.svg" width="20"> | `atlassian` | Jira 작업 · Docker `ghcr.io/sooperset/mcp-atlassian:latest` | `JIRA_API_TOKEN` + Docker 서비스 실행·docker 그룹 적용 |
| <img src="assets/icons/mobbin.png" width="20"> | `mobbin` | 실제 제품의 디자인 사례 검색 · `https://api.mobbin.com/mcp` | 최초 OAuth 로그인 + Mobbin Pro·Team·Enterprise 플랜 |
| <img src="assets/icons/slack.png" width="20"> | `slack` | 팀 메시지 읽기·쓰기 · `npx -y @modelcontextprotocol/server-slack` | `SLACK_TEAM_ID` + `SLACK_BOT_TOKEN` |
| <img src="assets/icons/zenhub.png" width="20"> | `zenhub` | 이슈 보드 관리 · `https://api.zenhub.com/mcp` | `ZENHUB_API_TOKEN`, 팀 워크스페이스 자동 지정 |
| <img src="assets/icons/law.png" width="20"> | `law-mcp` | 한국 법령 조문·시행일·벌칙 조회(법제처 공식·읽기 전용) · `https://www.law.go.kr/lawmcp` | 인증 없음. 조회 질문이 법제처 서버로 전송되므로 제품명·회사명·미공개 기획은 적지 않습니다 |
| <img src="assets/icons/chrome.svg" width="20"> | `chrome-devtools` | 브라우저·네트워크·성능 분석 · `npx -y chrome-devtools-mcp@latest` | Node.js LTS + Chrome |
| <img src="assets/icons/playwright.png" width="20"> | `playwright` | 웹 화면 자동 조작·검증 · `npx -y @playwright/mcp@latest --browser chrome` | Node.js LTS + Chrome |

등록 위치는 Claude Code의 `~/.claude.json`(`mcpServers`, 사용자 범위)입니다. 기존 파일은 최초 한 번 `.bak`으로 백업하고, 기본 11개 정의만 갱신하며 다른 설정·MCP는 유지합니다. 예전 팀 Docker 등록명 `mcp-atlassian`은 `atlassian`으로 통합합니다.

실제 토큰 대신 Claude Code에는 `${VAR}` 참조가 저장됩니다. ZenHub·Jira·Slack 토큰은 기존 1Password 단계에서 `~/.zshrc`에 주입됩니다. **새 터미널에서 Claude Code를 완전히 종료했다 다시 실행**하고 아래를 확인하세요.

> 예전 스크립트가 설치한 OpenCode와 그 설정은 이 스크립트가 지우지 않습니다. 필요 없으면 `npm uninstall -g opencode-ai` 로 직접 지우세요.

```bash
claude mcp list               # 실제 연결 상태 확인 · Claude Code 안에서는 /mcp
```

Claude Code에서는 `/mcp`에서 `figma`·`mobbin`을 각각 인증합니다. 스크립트의 `✓ 등록됨`은 설정 저장 확인이며 로그인·서버 연결 성공과는 다릅니다. 브라우저 MCP 패키지는 최초 연결 때 `npx`가 내려받습니다. 전체 스크립트를 재실행하면 이 등록도 갱신됩니다(`--dart-only`·`--env-only`는 각자의 단계만 실행합니다).

브라우저 디버깅은 **`chrome-devtools` MCP가 별도 Chrome을 실행**하는 방식입니다. `playwright`도 Chrome을 사용합니다.

스크립트가 끝나면 마지막에 설치 검증 결과를 보여줍니다. 이런 모양입니다.

```
▶ 10. 설치 검증

  ✓ zsh          5.9
  ✓ git          2.43.0
  ✓ gh           2.62.0 (인증됨: coco-de-dev)
  ✓ docker       27.3.1  ⚠ 그룹 반영을 위해 재로그인 필요
  ✓ go           1.22.2
  ✓ java         17.0.13
  ✓ fvm/flutter  3.50.4
  ✓ dart         3.14.4 (글로벌 패키지 11/11)
  ✓ gcloud       503.0.0
  ✓ node         v22.11.0 / npm 10.9.0
  ✓ python       3.13.1 (pyenv)
  trail   : ...
  trail 통계: ...
  mcp:claude:figma: ✓ 등록됨 (연결·인증은 새 세션에서 확인)
  ✓ adb          35.0.2
  ✓ AVD          Pixel_7_API_35
  ❌ dcm         → 수동 설치: https://dcm.dev/docs/getting-started/
```

`❌`가 있으면 그 줄에 적힌 수동 설치 명령을 실행하시면 됩니다. 하나 실패해도 나머지는 정상 설치된 상태입니다.

### ⚠️ 반드시 해야 하는 후속 작업

| 순서 | 할 일 | 왜 |
|---|---|---|
| **1** | **로그아웃 후 다시 로그인** (또는 재부팅) | docker·kvm **그룹 가입**과 **기본 셸 변경(zsh)** 은 새 로그인 세션부터 적용됩니다. 이걸 안 하면 `docker ps`가 `permission denied`로 실패하고 터미널도 bash 그대로입니다 |
| **2** | 터미널 폰트를 **MesloLGS NF** 로 | GNOME Terminal이면 자동 적용됩니다. 다른 터미널이면 설정에서 직접 골라주세요. 안 하면 프롬프트 아이콘이 네모(□)로 깨집니다 |
| **3** | `p10k configure` | 프롬프트 모양을 취향대로 (선택) |
| **4** | 레포마다 최초 1회 `lefthook install` | 커밋 훅은 레포별로 등록해야 동작합니다 |
| **5** | 1Password 연동이 안 됐다면 → 켠 뒤 `./linux-setup.sh --env-only` | 팀 공용 토큰(ZenHub·Jira 등) 주입이 건너뛰어졌을 수 있습니다 |
| **6** | Claude Code 재시작 + Figma·Mobbin OAuth 로그인 ([기본 MCP 표](#default-mcp)) | 원격 MCP는 최초 인증이 필요합니다. |
| **7** | (AWS를 쓴다면) `aws login` | 설치 중 건너뛰었거나 로그인이 만료됐을 때 실행합니다 |
| **8** | (선택) 레포에서 `trail` 쓰기 — 프로젝트 폴더에서 먼저 `trail init --dry-run` | AGENTS.md가 trail 안내를 담은 레포에서만 쓰며 **필수가 아닙니다.** 설치만으로는 어떤 레포도 바뀌지 않습니다 |

> **Trail-code(`trail`) 사용 메모** — 먼저 `trail init --dry-run`으로 어떤 파일이 생기고 바뀌는지 확인한 뒤, 괜찮을 때만 `trail init`을 실행하세요.
>
> - 내 PC 전체 설정(`~/.claude` 등)을 건드리고 싶지 않다면 `trail init --no-global`을 쓰세요. 그래도 그 레포 안의 `.claude/settings.local.json`에는 훅이 들어갑니다.
> - `trail init`이 만드는 `.claude/settings.json`·`.trail/`을 커밋할지는 레포 성격에 따라 팀이 정합니다. 이 문서는 어느 쪽도 권하지 않습니다.
> - `trail init`은 내 Claude 메모·과거 대화를 읽어 `.trail/learnings/`에 저장할 수 있습니다. **커밋하기 전에 그 폴더의 내용을 꼭 확인하세요.**
> - 새로 만든 작업 폴더(git worktree)에는 지도가 자동으로 생기지 않으니 `trail build`를 한 번 실행하세요. 이후에는 질의할 때 바뀐 부분만 자동으로 갱신됩니다.
> - 사용 통계는 꺼 둔 상태입니다(`trail telemetry status`로 확인). 리눅스에서의 동작은 아직 직접 확인되지 않았습니다.

<details>
<summary>1Password CLI(op) 연동하는 법</summary>

<br>

3.4단계(GitHub 자동 로그인)와 8.5~8.11단계(팀 토큰 주입)는 1Password에서 값을 읽어옵니다. 연동이 안 돼 있으면 그 단계들이 건너뛰어집니다.

1. 1Password 앱을 열고 팀 계정(`team-cocodeinc.1password.com`)으로 로그인
2. **설정 > 개발자 > "1Password CLI와 통합"** 체크
3. 터미널에서 확인:
   ```bash
   op account list        # 팀 계정이 보이면 성공
   ```
4. 다시 실행:
   ```bash
   ./linux-setup.sh --env-only
   ```

> `OPENAI_API_KEY`(8.11단계)는 OpenAI 공식 SDK(Python·JavaScript)가 환경변수로 바로 읽는 팀 공용 키입니다. 개인 OpenAI 키를 쓰고 있다면 알아 두세요 — `~/.zshrc.local`에 넣어 둔 개인 키는 그대로 있지만 스크립트가 팀 키를 `~/.zshrc` 맨 끝에 적기 때문에 **팀 키가 우선 적용**되고, `~/.zshrc` 안에 직접 적은 `export OPENAI_API_KEY=` 줄은 팀 키로 **교체**됩니다. 특정 프로젝트에서만 개인 키를 쓰려면 그 폴더의 `.envrc`(direnv)에 적고 `direnv allow`를 실행하세요(`.envrc`에는 키가 들어가므로 git에 올리지 마세요). 자세한 설명은 [맥 안내](../macos/README.md)에 있습니다.

> 맥에서는 Touch ID를 함께 켜야 하지만, 리눅스에는 그 항목이 없습니다. 개발자 탭의 CLI 통합만 켜면 됩니다.

</details>

<br>

<a id="is-it-safe"></a>

## 🔒 안전한가요

- **스크립트 전체가 공개돼 있습니다.** [`linux-setup.sh`](./linux-setup.sh) 하나뿐이고, 무엇을 설치하는지 한국어 주석으로 전부 적혀 있습니다. [빠른 시작](#quickstart)은 스크립트를 먼저 파일로 내려받아 읽어 본 뒤 **그 파일을** 실행하는 순서입니다.
- **비밀번호·토큰을 이 저장소에 저장하지 않습니다.** 팀 공용 토큰은 실행 시점에 **1Password에서 직접 읽어옵니다.** 저장소에는 "어느 항목을 읽을지"(`op://API Token/...`)만 적혀 있고 값은 없습니다.

### Cocode 조직 App Store Connect API 키

8.12단계는 팀 계정 `team-cocodeinc.1password.com`의 **`API Token` 금고 → `Cocode App Store Connect API`**에서 `key_id`·`issuer_id`·`credential`·`team_id`를 읽어 **`COCODE_ASC_KEY_ID`·`COCODE_ASC_ISSUER_ID`·`COCODE_ASC_PRIVATE_KEY_BASE64`·`COCODE_APPLE_TEAM_ID`**를 함께 주입합니다. `credential`은 `.p8` 개인 키의 한 줄 base64 보호 필드입니다.

**Cocode Inc. Team API Key(Admin)**이며 팀 `DNNK8RH9GY`와 조직 Issuer가 맞아야 적용됩니다. 다른 회사·개인 키는 기존 값을 바꾸지 않고 건너뜁니다. 앱의 Sign in with Apple 로그인 서명 키와도 별개입니다. `./linux-setup.sh --env-only`로 갱신 후 새 터미널을 여세요. `~/.zshrc`는 `0600` 권한으로 기록됩니다.

JWT·API 호출 방법과 필드 표는 [맥의 Cocode 조직 API 키 설명](../macos/README.md#cocode-asc)을 참고하세요. API 조회·관리는 Linux에서도 가능하고, Xcode 빌드는 여전히 macOS에서 수행합니다.
- **GitHub 토큰은 파일로 떨어뜨리지 않습니다.** 메모리 파이프로만 `gh`에 넘기고, 쓰고 나면 바로 변수에서 지웁니다(`unset`).
- **관리자 권한은 필요한 순간에만** 요청합니다. 스크립트 전체를 `sudo`로 돌리지 않습니다.
- **몇 번을 실행해도 안전합니다.** 이미 설치된 것은 건너뛰고, 설정 파일도 같은 내용을 중복해서 덧붙이지 않습니다.
- **하나가 실패해도 멈추지 않습니다.** 경고를 남기고 다음 단계로 넘어가므로, 한 도구 때문에 나머지가 통째로 안 깔리는 일이 없습니다.

<br>

<a id="troubleshooting"></a>

## 🐛 문제가 생겼나요

<details>
<summary><code>docker: permission denied</code> 가 뜹니다</summary>

<br>

docker 그룹 가입이 **아직 세션에 반영되지 않은** 상태입니다. 그룹 변경은 새 로그인 세션부터 적용됩니다.

```bash
id -nG | tr ' ' '\n' | grep docker    # docker 가 보이면 가입은 된 상태
```

보인다면 **로그아웃 후 다시 로그인**하면 해결됩니다. 안 보인다면:

```bash
./linux-setup.sh --system-only
```

</details>

<details>
<summary>터미널 프롬프트에 네모(□)나 물음표가 보입니다</summary>

<br>

MesloLGS NF 폰트가 터미널에 적용되지 않은 상태입니다. 폰트 파일 자체는 `~/.local/share/fonts`에 설치돼 있습니다.

- **GNOME Terminal**: 메뉴 > 기본 설정 > (프로필 선택) > 텍스트 > "시스템 고정폭 글꼴 사용" 끄기 → **MesloLGS NF** 선택
- **다른 터미널**: 설정에서 글꼴을 `MesloLGS NF` 로 지정

폰트 목록에 안 보이면 캐시를 다시 만들어 주세요.

```bash
fc-cache -f && fc-list | grep -i meslo
```

</details>

<details>
<summary>안드로이드 에뮬레이터가 아주 느립니다</summary>

<br>

KVM 하드웨어 가속이 꺼져 있을 때 그렇습니다. 확인:

```bash
ls -l /dev/kvm                        # 파일이 없으면 BIOS 설정 문제
id -nG | tr ' ' '\n' | grep kvm       # 비어 있으면 그룹 가입 문제
```

- `/dev/kvm`이 **없으면**: PC를 재부팅해 BIOS/UEFI에서 가상화(**Intel VT-x** 또는 **AMD-V/SVM**)를 켜주세요.
- **그룹에 없으면**: `./linux-setup.sh --system-only` 실행 후 재로그인.
- **ARM64 PC라면**: 구글이 ARM64 리눅스용 x86 시스템 이미지를 제공하지 않습니다. 스크립트가 `arm64-v8a` 이미지를 골라 설치하므로 그대로 쓰시면 됩니다.

</details>

<details>
<summary><code>cob</code>(co-bricks)가 설치되지 않았습니다</summary>

<br>

`coco-de/co-bricks`는 **비공개 레포**라 GitHub 인증이 필요합니다. 3.4단계가 1Password로 자동 로그인을 시도하지만, 연동이 안 돼 있으면 건너뜁니다.

```bash
gh auth status              # 인증 상태 확인
gh auth login               # 수동 로그인 (브라우저로 진행)
gh auth setup-git           # ★ 이걸 빼먹으면 git이 계속 인증을 물어봅니다
./linux-setup.sh --dart-only
```

</details>

<details>
<summary>Python(pyenv) 설치가 실패하거나 아주 오래 걸립니다</summary>

<br>

pyenv는 파이썬을 **소스에서 직접 빌드**합니다(수 분~십수 분). 빌드 의존성이 빠지면 조용히 반쪽짜리로 끝나기도 합니다. 스크립트가 5단계에서 필요한 패키지를 함께 깔지만, 실패했다면 직접:

```bash
sudo apt install -y libssl-dev zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev \
  libncursesw5-dev tk-dev libxml2-dev libxmlsec1-dev libffi-dev liblzma-dev
pyenv install 3.13.1
```

</details>

<details>
<summary>스크립트가 중간에 멈춘 것처럼 보입니다</summary>

<br>

대부분 **오래 걸리는 작업**입니다 — Android SDK(수 GB), 파이썬 소스 빌드, Android Studio(snap, 1GB+). 10~20분씩 조용할 수 있습니다.

정말 멈춘 거라면 `Ctrl + C`로 중단한 뒤 **다시 실행**하세요. 이미 끝난 단계는 건너뛰므로 처음부터 다시 하지 않습니다.

</details>

<details>
<summary>우분투가 아닌 배포판에서 쓰고 싶습니다</summary>

<br>

Ubuntu 22.04+ / Debian 12+ 에서만 검증했습니다. Linux Mint·Pop!_OS·Zorin 같은 **우분투 파생 배포판**은 대체로 그대로 동작합니다.

Fedora·Arch에서는 스크립트가 경고를 띄우고 계속 진행하지만, apt를 쓰는 단계가 전부 실패합니다. 그 배포판의 패키지 관리자로 [📦 무엇이 설치되나요](#whats-installed) 목록을 직접 설치하시는 편이 빠릅니다.

</details>

<br>

<a id="get-help"></a>

## 💬 도움이 필요하신가요

- 스크립트가 실패한 단계의 **화면 출력을 그대로 복사해서** 팀 Slack에 올려주세요. `⚠`·`❌` 줄이 원인을 담고 있습니다.
- 도구가 추가·변경되어야 한다면 이 저장소에 이슈나 PR을 남겨주세요. **맥([macos](../macos/))·윈도우([windows](../windows/))도 함께 갱신해야** 세 환경이 어긋나지 않습니다.
