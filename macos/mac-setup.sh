#!/bin/bash
# ============================================================
# 맥 초기 개발환경 세팅 스크립트
# 전제: 없음 — Homebrew는 이 스크립트가 자동으로 설치한다(0단계).
#       Xcode.app도 1.5단계에서 자동 설치를 시도한다(App Store 로그인 필요).
#
# 실행 (레포를 clone한 경우): chmod +x mac-setup.sh && ./mac-setup.sh
# 실행 (clone 없이): 스크립트를 파일로 내려받아 내용을 확인한 뒤 실행한다 — 한 단계씩 따로 실행
#   ref=main   # 검토한 버전을 고정하려면 main 대신 커밋 SHA(40자리)
#   mkdir -p ~/co-mac
#   curl -fsSLo ~/co-mac/mac-setup.sh "https://raw.githubusercontent.com/coco-de/desktop/$ref/macos/mac-setup.sh"
#   open -e ~/co-mac/mac-setup.sh                              # 내용 확인
#   chmod +x ~/co-mac/mac-setup.sh && ~/co-mac/mac-setup.sh    # 다 읽은 뒤 실행
#   └ 홈 폴더가 아니라 전용 폴더(~/co-mac)에 둔다 — 홈 폴더에는 보통 .zshrc 가 이미 있어,
#     스크립트가 그 파일을 "옆에 가져다 둔 설정"으로 오인해 팀 설정을 건너뛴다.
#   └ 이 경우 스크립트 파일 하나만 내려오므로, 팀 셸 설정(.zshrc·.p10k.zsh)은
#     0.5단계에서 같은 레포에서 따로 내려받는다.
#   └ 이미 세팅한 맥에서 토큰(환경변수)만 다시 주입하려면: ./mac-setup.sh --env-only
#   └ Dart 글로벌 패키지만 다시 설치/업데이트하려면:    ./mac-setup.sh --dart-only
#   └ 디스크 자동 정리(launchd 4종)만 다시 등록하려면:  ./mac-setup.sh --cleanup-only
#   └ 서명 키체인 로그인 자동 해제(선택): ./mac-setup.sh --keychains-only --help
#
# 기존 맥의 테마/설정을 그대로 가져오려면, 기존 맥에서
#   ~/.zshrc, ~/.p10k.zsh
# 를 이 스크립트와 같은 폴더에 복사해 두세요. (있으면 레포 것 대신 그대로 사용)
# ============================================================
set -e

# ------------------------------------------------------------
# 실행 방식 감지 — 파일로 실행했나, curl 원라이너로 실행했나
#
#   파일로 실행하면(./mac-setup.sh · bash mac-setup.sh) BASH_SOURCE[0]에 그 경로가 들어온다.
#   원라이너(/bin/bash -c "$(curl ...)")로 실행하면 **빈 문자열**이 된다.
#
#   [왜 이걸 구분하나 — 예전에 여기서 사고가 났다]
#   빈 문자열을 그대로 dirname에 넘기면 "."이 나오고, 결국 SCRIPT_DIR이 "지금 터미널이 열려
#   있는 폴더"(대개 홈 폴더)로 잡힌다. 홈 폴더에는 보통 .zshrc가 이미 있으므로,
#   8단계가 그 파일을 "스크립트 옆에 사용자가 놓아둔 설정"으로 착각해
#   `cp ~/.zshrc ~/.zshrc`(자기 자신을 자기 위에 복사)를 시도하고,
#   cp가 오류로 끝나면서 set -e에 걸려 스크립트 전체가 거기서 멈춰버렸다.
#   → 원라이너에는 "옆 폴더"라는 개념 자체가 없으므로, 추측하지 말고 없다고 명시한다.
# ------------------------------------------------------------
if [[ -n "${BASH_SOURCE[0]:-}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  STANDALONE=0
else
  SCRIPT_DIR=""
  STANDALONE=1   # curl 원라이너 — 옆에 놓인 파일이 없다고 본다
fi

# dotfile을 안전하게 복사한다 — 원본과 대상이 같은 파일이면 건너뛴다.
#   $1=원본  $2=대상  $3=사람이 읽을 이름
#   `-ef`는 두 경로가 같은 파일(같은 장치·inode)인지 보는 검사다. 심볼릭 링크로 이어진
#   경우까지 잡아내므로 경로 문자열 비교보다 안전하다.
#   원본이 없으면 1을 반환한다 (호출부가 "기본 설정 생성" 경로로 넘어갈 수 있게).
copy_dotfile() {
  local src="$1" dst="$2" name="$3"
  [[ -f "$src" ]] || return 1
  if [[ "$src" -ef "$dst" ]]; then
    echo "  ✓ $name 이미 제자리에 있음 (복사 생략)"
  else
    cp "$src" "$dst"
    echo "  ✓ $name 반영 완료"
  fi
}

# ------------------------------------------------------------
# 서명 키체인은 선택형이다. 명시적으로 요청한 경우에만 별도 macOS 설정을 실행한다.
# Security.framework helper가 암호를 메모리로 처리하므로 셸·.zshrc·plist에 값이 남지 않는다.
# 기존 --env-only 등의 옵션과 섞으면 아래 일반 파서가 오류로 처리한다.
if [[ "${1:-}" == "--keychains-only" ]]; then
  shift
  if ! xcode-select -p >/dev/null 2>&1; then
    echo "⚠ 서명 키체인 설정에는 Xcode 명령줄 도구가 필요합니다. 전체 설치를 먼저 실행하세요."
    exit 1
  fi
  if [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/signing-keychains/setup.py" ]]; then
    exec /usr/bin/python3 "$SCRIPT_DIR/signing-keychains/setup.py" "$@"
  fi
  # curl 한 줄 실행도 지원한다. 임시 다운로드에는 공개 소스 코드만 들어간다.
  keychain_bundle="$(mktemp -d)"
  trap 'rm -rf "$keychain_bundle"' EXIT
  for source in setup.py helper.m; do
    curl -fsSL "https://raw.githubusercontent.com/coco-de/desktop/main/macos/signing-keychains/$source" \
      -o "$keychain_bundle/$source" || { echo "⚠ 서명 키체인 설정 소스를 받지 못했습니다."; exit 1; }
  done
  /usr/bin/python3 "$keychain_bundle/setup.py" "$@"
  exit $?
fi

# ------------------------------------------------------------
# 실행 옵션 파싱
#   (옵션 없음)  : 전체 설치 (0~10단계)
#   --env-only   : 1Password(op)에서 팀 공용 토큰·Cocode 조직 키를 ~/.zshrc에 주입 (8.5~8.12단계만)
#   --perms-only : Orca 전체 디스크 접근 권한 점검·안내만 다시 실행 (9단계만)
#   --dart-only  : Dart 글로벌 패키지만 다시 설치/업데이트 (4-b단계만)
#   --cleanup-only: 디스크 자동 정리(launchd 4종)만 등록·갱신 (9.5단계만)
#   --keychains-only: 서명 키체인 설정만 실행 (첫 번째 옵션으로 지정, 위에서 처리)
#   -h, --help   : 사용법 출력
#   모르는 옵션은 즉시 에러 종료한다 — 오탈자(예: --env-onyl)가 조용히
#   수 분짜리 전체 설치로 이어지는 사고를 막기 위함이다.
# ------------------------------------------------------------
usage() {
  cat <<'USAGE'
사용법: ./mac-setup.sh [옵션]

  (옵션 없음)   co:code 팀 표준 개발환경 전체 설치 (0~10단계)
                Homebrew가 없으면 0단계에서 자동으로 설치합니다.
                Claude Code에 기본 MCP 11개를 등록합니다(6.6단계).
  --env-only    1Password(op)에서 팀 공용 토큰(ZENHUB_API_TOKEN·JIRA_API_TOKEN·
                SLANG_GPT_API_KEY·DCM_EMAIL·DCM_CI_KEY·SLACK_TEAM_ID·
                SLACK_BOT_TOKEN·TYPESAFE_API_KEY·OPENAI_API_KEY·COCODE_ASC_*·
                COCODE_APPLE_TEAM_ID)를 다시 읽어
                ~/.zshrc에 주입합니다. 앱/도구 설치 단계는 전부 건너뜁니다.
                (토큰이 바뀌었거나, 설치 때 토큰 주입을 건너뛴 경우에 사용)
  --perms-only  Orca의 '전체 디스크 접근 권한'만 다시 점검하고 안내합니다.
                설치·토큰 주입 단계는 전부 건너뜁니다.
                (설치 때 권한 설정을 건너뛰었거나, 권한 창이 계속 뜰 때 사용)
  --dart-only   Dart 글로벌 패키지(coverage·melos·mason_cli·flutter_gen·
                jaspr_cli·serverpod_cli·flutterfire_cli·marionette_mcp·
                mcp_server_dart·coarc·cob)만 다시 설치/업데이트합니다.
                앱 설치·토큰 주입·권한 단계는 전부 건너뜁니다.
                (팀 패키지 목록이 바뀌었거나, 패키지만 최신으로 올리고 싶을 때 사용
                 — Flutter/Dart(fvm)는 이미 설치돼 있어야 합니다)
  --cleanup-only
                디스크 자동 정리 작업 4개만 launchd에 등록·갱신합니다
                (Flutter 테스트 임시 폴더 15분마다 · 러너 캐시 매일 04:10 ·
                Docker 매일 04:40 · 여유 공간 기록·부족 알림 1시간마다).
                설치·토큰 주입·권한 단계는 전부 건너뜁니다.
                (이미 세팅한 맥에 정리 작업만 넣거나 최신으로 바꿀 때 사용)
  --keychains-only [install|refresh|status|verify|uninstall] [옵션]
                서명 키체인 로그인 자동 해제만 설정·확인합니다 (선택형).
                install에는 --laputa-ref / --fastlane-ref의 op:// 참조가 필요합니다.
                fastlane 암호가 실제로 비어 있으면 --fastlane-empty로 명시합니다.
                암호는 login 키체인에 암호화 보관하며 .zshrc·plist에 적지 않습니다.
                상세 도움말: ./mac-setup.sh --keychains-only --help
  -h, --help    이 도움말을 표시합니다
USAGE
}

ENV_ONLY=0
PERMS_ONLY=0
DART_ONLY=0
CLEANUP_ONLY=0
for arg in "$@"; do
  case "$arg" in
    --env-only)   ENV_ONLY=1 ;;
    --perms-only) PERMS_ONLY=1 ;;
    --dart-only)  DART_ONLY=1 ;;
    --cleanup-only) CLEANUP_ONLY=1 ;;
    -h|--help)    usage; exit 0 ;;
    *)
      echo "❌ 알 수 없는 옵션: $arg"
      echo ""
      usage
      exit 1
      ;;
  esac
done

# curl 한 줄 실행에서 `--` 를 빠뜨리면 bash -c 가 첫 인자를 $0(스크립트 이름)으로 먹어
#   옵션이 통째로 사라진다. 예: /bin/bash -c "$(curl …)" --dart-only → $0=--dart-only, $#=0
#   → 파싱 루프가 아무 옵션도 못 보고 **수십 분짜리 전체 설치가 조용히 시작된다.**
#   $0 가 옵션처럼 생겼다면 그 사고가 확실하므로, 설치를 시작하기 전에 멈추고 바른 형태를 보여준다.
#   ⚠ 바르게 `--` 를 붙여 실행하면 $0 는 `--` 자체가 된다(정상 경로) — 그건 걸러내면 안 되므로
#     `--?*`(-- 뒤에 글자가 더 있는 경우)와 `-h` 만 사고로 본다.
if [[ "$0" == --?* || "$0" == "-h" ]]; then
  echo "❌ 옵션이 스크립트에 전달되지 않았습니다: $0"
  echo ""
  echo "   curl 한 줄로 실행할 때는 옵션 앞에 '--' 가 필요합니다:"
  echo "   /bin/bash -c \"\$(curl -fsSL https://raw.githubusercontent.com/coco-de/desktop/main/macos/mac-setup.sh)\" -- $0"
  exit 1
fi

# 모드 옵션들은 하는 일이 서로 달라 함께 쓰면 어느 쪽을 원한 건지 알 수 없다 — 조용히
# 한쪽만 실행하지 말고 무엇을 골라야 하는지 알려주고 멈춘다.
#   (옵션이 하나 늘 때마다 조건을 새로 조합하지 않도록 개수로 센다)
MODE_COUNT=$(( ENV_ONLY + PERMS_ONLY + DART_ONLY + CLEANUP_ONLY ))
if (( MODE_COUNT > 1 )); then
  echo "❌ --env-only · --perms-only · --dart-only · --cleanup-only 는 함께 쓸 수 없습니다 (하나씩 따로 실행해 주세요)"
  exit 1
fi

log()  { echo ""; echo "▶ $1"; }
have() { command -v "$1" >/dev/null 2>&1; }

# 1Password 관련 여러 단계(3.4 GitHub 인증 자동화 · 8.5~8.12 팀 토큰·조직 키 주입)가 공유하는
# 팀 계정 식별자와 계정 확인 함수. 가장 먼저 쓰는 단계(3.4)보다 앞에 두어야 해서 여기 둔다.
TEAM_OP_ACCOUNT="team-cocodeinc.1password.com"   # 팀 1Password 계정 (비밀 아님)

# op에 쓸 수 있는 계정이 등록돼 있는지 확인. 등록됨 0, 아니면 1.
#   ⚠ `op account list`는 계정이 하나도 없어도 종료코드 0에 빈 목록('[]')만 출력한다.
#     따라서 종료코드가 아니라 '출력 내용'으로 판단해야 한다.
op_has_account() {
  local accounts
  accounts="$(op account list --format=json 2>/dev/null </dev/null)" || return 1
  [[ -n "$accounts" && "$accounts" != "[]" ]]
}

# macOS 개인정보 보호(TCC)가 1Password 설정 파일 읽기를 막고 있는지 확인. 막혔으면 0, 아니면 1.
#   ⚠ 이때 op는 오류 없이 '앱이 없는 것'으로 보고 빈 목록만 돌려준다. 앱에서 CLI 통합을 켜도
#     계속 비어 있으므로, --debug 출력에만 나오는 'operation not permitted'로 구분한다.
op_blocked_by_macos() {
  local out
  out="$(op account list --debug 2>&1 </dev/null)" || true
  [[ "$out" == *"1Password"*"operation not permitted"* ]]
}

# 위 상황 전용 안내. macOS 허용 창에서 '허용'을 누르면 바로 풀리고, 창이 없으면 전체 디스크 접근 권한을 켠다.
print_op_blocked_guide() {
  local app="지금 쓰는 터미널 앱"
  if running_inside_orca; then app="Orca"; fi
  echo ""
  echo "  ⏸  macOS가 1Password 연결을 막고 있습니다 — 접근을 허용해 주세요."
  echo ""
  echo "     1Password CLI(op)가 1Password 앱의 설정을 읽어야 하는데, macOS 개인정보 보호 기능이 막았습니다."
  echo "     이 상태에서는 1Password 앱에서 '1Password CLI와 통합'을 켜도 연결되지 않습니다."
  echo ""
  echo "     [방법 1 — 허용 창이 떠 있다면]"
  echo "       '다른 앱의 데이터에 접근하려고 합니다' 창에서 '허용'을 누르고, 여기서 Enter를 누르세요"
  echo "       (창이 다른 창 뒤에 가려져 있을 수 있습니다)"
  echo ""
  echo "     [방법 2 — 창이 없거나 허용해도 그대로라면]"
  echo "       1) 시스템 설정 > 개인정보 보호 및 보안 > 전체 디스크 접근 권한 목록에서 켜기: $app"
  echo "          (목록에 없으면 '+' 로 추가 · 다른 앱의 데이터까지 읽을 수 있는 강한 권한입니다)"
  echo "       2) 여기서 Enter를 눌러 다시 확인합니다"
  echo "       3) 그래도 같은 안내가 나오면 s 를 입력해 나머지 설치를 끝낸 뒤, 위 앱을 완전히 종료(⌘Q)했다가"
  echo "          다시 열고 이 스크립트를 다시 실행하세요 (이미 설치된 항목은 건너뜁니다)"
  echo ""
}

# 1Password CLI 설정 방법을 화면에 그대로 안내한다 (3.35단계와 8.5단계가 함께 쓴다).
#   이 문구는 '왜 필요한지 → 무엇을 누르면 되는지 → 어떻게 확인하는지' 순서로 읽히도록 유지한다.
print_1password_cli_guide() {
  # macOS가 막은 경우에는 아래 일반 안내를 따라 해도 풀리지 않으므로 전용 안내만 보여준다.
  if op_blocked_by_macos; then print_op_blocked_guide; return 0; fi
  echo ""
  echo "  ⏸  GitHub 로그인과 팀 토큰을 가져오려면 1Password CLI 설정이 필요합니다."
  echo ""
  echo "     [무엇을 하는 건가요?]"
  echo "     GitHub·ZenHub 등을 쓰려면 비밀번호 같은 '토큰' 값이 필요합니다. 이 값은 팀 공용 1Password 금고에"
  echo "     들어 있고, 1Password CLI(op)가 그 금고를 대신 열어 읽어옵니다. 아래 설정은 op에게"
  echo "     '1Password 앱에 이미 로그인된 상태를 그대로 써도 된다'고 허락해 주는 과정입니다."
  echo "     (토큰 값은 1Password에만 저장되고, 이 저장소(git)에는 절대 들어가지 않습니다.)"
  echo ""
  echo "     [설정 방법 — 1Password 앱에서]"
  echo "       1) 1Password 앱을 열고 팀 계정($TEAM_OP_ACCOUNT)으로 로그인"
  echo "       2) 앱 메뉴 > 설정(⌘,) > '개발자' 탭 > '1Password CLI와 통합' 체크"
  echo "          · '개발자' 탭이 안 보이면: 설정 > 보안 > 'Touch ID로 잠금 해제'를 먼저 켜세요"
  echo "          · 터미널을 이미 열어둔 상태였다면 체크 후 이 창에서 Enter만 누르면 됩니다"
  echo ""
  echo "     [잘 됐는지 확인하려면 — 새 터미널 창에서]"
  echo "       op account list   ← 팀 계정($TEAM_OP_ACCOUNT)이 목록에 보이면 성공"
  echo "                            · 목록이 비어 있거나 '계정을 추가할까요?'라고 물으면"
  echo "                              위 2번 체크가 아직 안 된 것입니다 (질문에는 n으로 답하세요)"
  echo "                            · 몇 초~수십 초 멈추면 1Password 앱이 잠금 해제(Touch ID)를"
  echo "                              기다리는 중입니다 — 1Password 창에서 승인하면 진행됩니다"
  echo ""
  echo "     ※ 'op account add'를 직접 입력할 필요는 없습니다 — 앱 통합을 켜면 계정이 자동 등록됩니다."
  echo "     ※ 계정 목록에는 보이는데 계속 실패한다면, 팀 'API Token' 금고 접근 권한이 없는 경우입니다."
  echo "        이때는 팀 관리자에게 해당 금고 공유를 요청해 주세요."
  echo ""
}

# 설치할 Flutter 버전 — 4-a단계가 '실행하는 시점의 최신 안정판' 번호(예: 3.50.4)를 조회해 이 값을 바꾼다.
#   여기 적힌 stable(안정판 채널)은 조회에 실패했을 때와, 4-a보다 먼저 실행되는 --dart-only 안내에서 쓰는 기본값이다.
#   설치한 날에 따라 팀원끼리 버전이 다를 수 있다 — 프로젝트별 버전은 각 레포의 .fvmrc 로 맞춘다.
#   윈도우·리눅스 스크립트도 같은 방식이므로 바꿀 때는 셋을 함께 바꾼다.
TEAM_FLUTTER_VERSION="stable"
FLUTTER_RELEASES_URL="https://storage.googleapis.com/flutter_infra_release/releases/releases_macos.json"

# 모든 y/n 확인 프롬프트 자동 통과
#   아래 0단계(Homebrew 자동 설치)보다 반드시 먼저 내보내야 한다 — Homebrew 공식 설치
#   스크립트가 이 값을 보고 "계속하려면 Enter를 누르세요" 대기를 생략하기 때문이다.
export NONINTERACTIVE=1          # Homebrew 비대화 모드
export CI=true                   # 많은 CLI가 CI 모드에서 프롬프트 생략

# ------------------------------------------------------------
# 0. Homebrew (없으면 자동 설치)
#
#   [이 단계가 하는 일 — 비개발자용 설명]
#   Homebrew는 맥에서 개발 도구를 내려받아 설치해주는 프로그램이다. 이 스크립트가 까는
#   도구 대부분이 Homebrew를 거쳐 설치된다. 예전에는 팀원이 brew.sh 안내를 보고 직접
#   설치한 뒤에야 이 스크립트를 돌릴 수 있었지만, 이제는 없으면 여기서 알아서 깔고
#   그대로 계속 진행한다. 준비물 없이 이 스크립트 하나로 끝내기 위한 단계다.
#
#   [왜 공식 설치 스크립트를 쓰나]
#   Homebrew는 자기 자신을 brew로 설치할 수 없다. 공식 설치 스크립트가 유일한 표준
#   경로이며, Homebrew가 필요로 하는 Xcode Command Line Tools(컴파일러 등 기본 개발
#   도구)도 이 스크립트가 함께 설치해준다. 설치에 관리자 권한이 필요해서, 실행 중
#   맥 로그인 암호를 한 번 물어볼 수 있다.
#
#   [설치 위치]
#   칩에 따라 다르다 — Apple Silicon은 /opt/homebrew, Intel은 /usr/local.
#   설치 직후에는 아직 PATH에 반영돼 있지 않으므로 shellenv를 즉시 적용해, 이어지는
#   1단계부터 brew를 바로 쓸 수 있게 한다. (~/.zshrc 영구 반영은 8단계에서 처리)
# ------------------------------------------------------------

# Homebrew 경로 잡기 (Apple Silicon / Intel 자동 감지) — 없으면 1을 반환한다.
# 설치 전/후 두 번 호출하므로 함수로 뺐다.
brew_shellenv() {
  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
  elif [[ -x /usr/local/bin/brew ]]; then
    eval "$(/usr/local/bin/brew shellenv)"
  else
    return 1
  fi
}

if brew_shellenv; then
  :   # 이미 설치돼 있으면 경로만 잡고 넘어간다 (멱등)
elif (( ENV_ONLY || PERMS_ONLY || DART_ONLY || CLEANUP_ONLY )); then
  # --env-only는 op만, --perms-only는 macOS 기본 명령(sqlite3·open)만,
  # --dart-only는 이미 깔려 있는 dart만, --cleanup-only는 macOS 기본 명령(launchctl·cp·curl)만
  # 쓰므로 넷 다 brew로 설치하는 것이 없다 —
  # Homebrew가 없어도 계속 진행한다 (dart가 없으면 아래 --dart-only 블록이 따로 안내한다)
  :
else
  log "0. Homebrew 설치"
  echo "  · Homebrew가 없습니다 → 공식 설치 스크립트로 자동 설치합니다"
  echo "  · 설치 중 맥 로그인(관리자) 암호를 한 번 물어볼 수 있습니다"
  echo "  · Xcode Command Line Tools가 없다면 함께 설치되며, 몇 분 걸릴 수 있습니다"
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" \
    || echo "  ⚠ 설치 스크립트가 오류로 끝났습니다 → 실제 설치 여부를 아래에서 다시 확인합니다"

  # 설치기가 오류를 뱉어도 실제로는 깔렸을 수 있어(마지막 정리 단계만 실패하는 경우 등)
  # 종료 코드가 아니라 brew 실행 파일이 생겼는지로 최종 판정한다.
  if brew_shellenv; then
    echo "  ✓ Homebrew 설치 완료 ($(brew --prefix))"
  else
    # 여기만은 ⚠ 후 계속이 아니라 중단한다 — 이후 단계 대부분이 brew로 설치되므로,
    # 계속 진행해봐야 전부 실패하고 무엇이 원인인지만 알아보기 어려워진다.
    echo ""
    echo "❌ Homebrew 자동 설치에 실패했습니다."
    echo "   이후 단계 대부분이 Homebrew를 필요로 해서 여기서 멈춥니다."
    echo "   https://brew.sh 안내대로 직접 설치하신 뒤 이 스크립트를 다시 실행해 주세요."
    exit 1
  fi
fi

# ------------------------------------------------------------
# 0.5. 팀 셸 설정(.zshrc · .p10k.zsh) 확보
#
#   [왜 필요한가]
#   8단계는 이 스크립트 옆에 있는 .zshrc / .p10k.zsh를 그대로 복사해 팀 공통 셸 설정과
#   터미널 프롬프트 테마를 맞춘다. 그런데 레포를 clone하지 않고 아래처럼 한 줄로 실행하면
#     /bin/bash -c "$(curl -fsSL .../mac-setup.sh)"
#   스크립트 파일 하나만 내려오기 때문에 그 두 파일이 옆에 없다. 그대로 두면 8단계가
#   '기본 설정 생성' 경로로 빠져서, 설치는 성공한 것처럼 보이지만 팀과 다른 셸 환경이
#   만들어진다. → 옆에 없으면 같은 레포에서 직접 내려받아 팀 설정을 그대로 유지한다.
#
#   [둘 다 없을 때만 받는 이유]
#   기존 맥에서 쓰던 .zshrc만 옆에 복사해 두는 사용법(파일 상단 안내)을 존중하기 위함이다.
#   하나라도 옆에 있으면 사용자가 의도적으로 가져온 것으로 보고 건드리지 않는다.
#   단, 원라이너(STANDALONE)에는 '옆 폴더'가 없으므로 이 판단을 아예 하지 않고 항상 받는다 —
#   예전에는 이때 홈 폴더를 옆 폴더로 착각해, 사용자의 기존 ~/.zshrc를 '가져온 설정'으로
#   오인하고 팀 설정을 건너뛰는 문제가 있었다.
#
#   내려받기에 실패해도 중단하지 않는다 — 8단계의 기본 설정 생성 경로로 자연히 넘어간다.
# ------------------------------------------------------------
# 부속 파일(팀 셸 설정 · 디스크 정리 스크립트)은 이 저장소 main 의 최신본을 받는다. 팀 표준이 바뀌면
# 다음 실행부터 따라가게 하려는 의도다. 특정 시점으로 맞추려면 main 을 커밋 SHA 로 바꾼다.
REPO_RAW_BASE="https://raw.githubusercontent.com/coco-de/desktop/main/macos"
# 8단계가 참조할 dotfile 위치. 기본은 스크립트 옆이고, 원라이너 실행이면 임시 폴더로 바뀐다.
DOTFILE_DIR="$SCRIPT_DIR"

if (( ! ENV_ONLY && ! PERMS_ONLY && ! DART_ONLY && ! CLEANUP_ONLY )) \
   && { (( STANDALONE )) || [[ ! -f "$SCRIPT_DIR/.zshrc" && ! -f "$SCRIPT_DIR/.p10k.zsh" ]]; }; then
  log "0.5. 팀 셸 설정(.zshrc · .p10k.zsh) 내려받기"
  echo "  · 스크립트 옆에 설정 파일이 없습니다 (clone 없이 한 줄로 실행한 경우) → 레포에서 직접 받습니다"
  DOTFILE_DIR="$(mktemp -d)"
  for dotfile in .zshrc .p10k.zsh; do
    if curl -fsSL "$REPO_RAW_BASE/$dotfile" -o "$DOTFILE_DIR/$dotfile"; then
      echo "  ✓ $dotfile 내려받음"
    else
      rm -f "$DOTFILE_DIR/$dotfile"
      echo "  ⚠ $dotfile 내려받기 실패 → 건너뜀 (8단계에서 기본 설정으로 대체)"
    fi
  done
fi

# ============================================================
# 실행 단계 맵 (섹션 번호는 삽입 이력상 비순차 — 아래가 실제 실행 순서)
#   0.   Homebrew (없으면 공식 설치 스크립트로 자동 설치 · Xcode Command Line Tools 동반
#        설치 · 관리자 암호를 물어볼 수 있음 · 설치 실패 시에만 중단)
#   0.5. 팀 셸 설정(.zshrc·.p10k.zsh) 확보 — 스크립트 옆에 둘 다 없으면 레포에서 내려받기
#        (clone 없이 curl 한 줄로 실행한 경우 · 실패해도 8단계 기본 설정으로 계속)
#   1.   GUI 앱 (brew cask: 개발툴·브라우저·1Password·op 등 · ego lite만 cask가 없어 공식 dmg를
#        직접 설치 — Apple 공증·서명자 확인 후 복사 · 에이전트 연동은 첫 실행 뒤 앱이 마무리)
#   1.5. Xcode 설치 확인/자동 설치(mas, App Store 로그인 필요) + 개발자 도구 전환
#        (CLT만 활성화돼 있으면 Xcode.app으로 xcode-select 전환 + 최초 실행 동의,
#        sudo 암호 필요 · TTY에서만 시도)
#   1.6. Chrome·ego lite 확장 프로그램 자동 추가 (1Password Nightly, External Extensions
#        드롭인 방식, sudo 필요 · TTY에서만 시도 · 예전에 등록한 ZenHub 확장은 등록 해제)
#   2.   Claude Code CLI
#   2.5. Claude Figma 보조 플러그인 (MCP 직접 등록은 6.6단계)
#        └ 설정 기록/자체완결 설치라 런타임(node·dart)보다 앞서도 무해.
#          런타임은 새 세션에서 MCP 서버가 실제 뜰 때만 필요 (그땐 스크립트 완료 후).
#   2.6. 다른 AI 코딩 CLI (codex=OpenAI(brew cask) · agy=Google Antigravity(공식 스크립트→~/.local/bin))
#   2.7. Slack CLI (공식 설치 스크립트 → /usr/local/bin 또는 ~/.local/bin)
#   3.   CLI 도구 (brew formulae: go·gh·jq·docker 등 · terraform은 HashiCorp 공식 tap에서 항상 최신으로)
#   3.2. Git 사용자 이메일 (git config --global user.email, TTY면 입력·s로 건너뜀)
#   3.3. 브라우저 번역 언어 자동 설정 (Chrome → 한국어로 자동 번역, 영어는 번역 안 함)
#   3.4. GitHub 인증 자동화 (1Password 팀 공용 토큰 → gh auth login + gh auth setup-git,
#        안 되면 TTY에서 브라우저 로그인 · 이미 인증돼 있으면 건너뜀 · 아래 3.5·4단계 cob 설치가 이 인증을 그대로 사용)
#   3.5. cocode-skills 팀 플러그인 (사설 레포 install.sh, gh 인증 필요 — 보통 3.4에서 자동 완료)
#   3.6. AWS CLI 로그인 (aws login 브라우저 로그인 · TTY면 Enter, s로 건너뜀 · 이미 로그인돼 있으면 건너뜀)
#   4.   Flutter/Dart(FVM) · Dart 글로벌 · gcloud · Firebase CLI · DCM · Android SDK/AVD
#        └ cob(co-bricks)도 비공개 레포라 gh 인증 필요 (3.4에서 자동 완료, 안 되면 건너뜀)
#   5.   Python (pyenv)
#   6.   Node.js (nvm)
#   6.5. Claude Code 상태줄 (ccstatusline 먼저 시도 → 대화형이라 자동 등록에 보통 실패 →
#        Awesome CC Statusline(small)로 자동 대체 설치, node 설치 직후에 실행 ·
#        ~/.claude/settings.json 자동 등록)
#   6.6. Claude Code 기본 MCP 11개 직접 등록 (기존 설정 병합)
#   6.7. Trail-code(trail) — AI 에이전트용 코드베이스 지도 CLI 설치 + 사용 통계 끄기
#        (npm, 6단계 Node 이후 · 레포 연결 `trail init` 은 사람이 레포별로 선택해 실행)
#   7.   oh-my-zsh + powerlevel10k
#   7.5. Terminal.app 프로필 폰트 자동 적용 (MesloLGS NF, Terminal.app 실행 중일 때만)
#   8.   ~/.zshrc / ~/.p10k.zsh 반영
#   8.5. ZENHUB_API_TOKEN 주입 (1Password op read → .zshrc, TTY면 안내 후 Enter)
#   8.6. JIRA_API_TOKEN 주입 (1Password op read → .zshrc, mcp-atlassian Docker MCP용)
#   8.7. SLANG_GPT_API_KEY 주입 (1Password op read → .zshrc, slang_gpt 다국어 자동 번역용)
#   8.8. DCM_EMAIL·DCM_CI_KEY 주입 (1Password op read → .zshrc, DCM CI 라이선스 인증용)
#   8.9. SLACK_TEAM_ID·SLACK_BOT_TOKEN 주입 (1Password op read → .zshrc, slack MCP용)
#   8.10. TYPESAFE_API_KEY 주입 (1Password op read → .zshrc, TypeSafe Jev(판단형 AI 모델) SDK용)
#   8.11. OPENAI_API_KEY 주입 (1Password op read → .zshrc, OpenAI SDK용)
#   8.12. COCODE_ASC_*·COCODE_APPLE_TEAM_ID 주입 (Cocode Inc. 조직 Team API 키)
#   9.   앱 권한 — Orca 전체 디스크 접근(Full Disk Access) 점검·안내
#        (TTY면 시스템 설정 창을 열어주고 Enter 대기 · 이미 허용돼 있으면 건너뜀)
#   9.5. 디스크 자동 정리 등록 (launchd 4종 — Flutter 테스트 임시 폴더 15분마다 · 러너 캐시
#        매일 04:10 · Docker 매일 04:40 · 여유 공간 기록·알림 1시간마다 · 실행 중이거나 최근에 쓴 것은 건드리지 않음 · 내용이 같으면 재등록 안 함)
#   10.  설치 검증 + 다음 단계 안내
# 공통 규칙: 모든 단계 멱등(이미 설치 시 스킵) · 실패해도 ⚠ 후 계속 · 시크릿 미커밋
# 실행 옵션: 옵션 없음=전체 실행 · --env-only=8.5~8.12(토큰·조직 키 주입)만 재실행 ·
#            --perms-only=9(앱 권한)만 재실행 · --dart-only=4-b(Dart 글로벌 패키지)만 재실행 ·
#            --cleanup-only=9.5(디스크 자동 정리)만 재실행 · -h/--help=사용법
# ============================================================

# ============================================================
# 9단계(앱 권한) 본체 — Orca 전체 디스크 접근(Full Disk Access)
#
#   [이 단계가 하는 일 — 비개발자용 설명]
#   Orca는 코딩 에이전트라 워크스페이스와 다른 앱의 설정 폴더를 폭넓게 읽는다. macOS는
#   그런 접근을 개인정보 보호(TCC) 기능으로 막고, 폴더를 읽을 때마다 허용 창을 띄운다.
#   이 창에는 '항상 허용'이 없어서, 허용을 눌러도 그 순간 읽은 폴더 하나만 기록된다.
#   → 다른 앱 폴더를 읽을 때마다 같은 창이 계속 뜬다. 이걸 한 번에 끝내는 유일한 방법이
#     '전체 디스크 접근 권한'을 켜 주는 것이라, 이 단계에서 그 설정 창까지 열어 안내한다.
#
#   [왜 스크립트가 대신 켜주지 못하나]
#   권한 기록(TCC.db)은 SIP(시스템 무결성 보호)로 잠겨 있어, sudo로도 프로그램이 직접
#   쓸 수 없다. 회사 관리 기기라면 MDM의 PPPC 페이로드로 사전 배포할 수 있지만, 개인
#   맥에서는 사용자가 시스템 설정에서 직접 켜는 것이 표준이다. 그래서 이 단계는
#   '상태 조회 + 설정 창 자동 열기 + 안내'까지만 자동화한다.
#
#   [정의를 여기 둔 이유]
#   --perms-only 는 설치 단계를 전부 건너뛰고 이 단계만 실행하므로, 설치 블록보다
#   앞에서 정의돼 있어야 한다. 실제 호출은 (전체 실행 시) 아래 9단계 위치에서 한다.
# ============================================================
ORCA_APP_PATH="/Applications/Orca.app"
ORCA_BUNDLE_ID="com.stablyai.orca"
TCC_SYSTEM_DB="/Library/Application Support/com.apple.TCC/TCC.db"
# 10단계 검증 출력에서 재사용할 권한 상태
#   allowed=허용됨 · denied=거부로 기록됨 · unset=아직 기록 없음 ·
#   unknown=조회 불가(권한 없음이 아니라 '모름') · missing-app=Orca 미설치
ORCA_FDA_STATE="unknown"

# Orca의 전체 디스크 접근 권한 상태를 macOS 권한 기록(TCC.db)에서 조회한다.
#   ⚠ 이 기록 파일 자체가 전체 디스크 접근 대상이라, 스크립트를 실행 중인 터미널에
#     그 권한이 없으면 조회가 실패한다. 새로 세팅한 맥에서는 이게 정상이므로
#     실패를 '권한 없음'으로 단정하지 않고 unknown(모름)으로 돌려준다.
orca_fda_state() {
  local raw
  have sqlite3 || { echo "unknown"; return 0; }
  # 먼저 아주 가벼운 질의로 '읽을 수 있는지'만 본다 — 여기서 실패하면 권한이 아니라 조회 자체가 막힌 것이다.
  sqlite3 "$TCC_SYSTEM_DB" "select count(*) from access;" >/dev/null 2>&1 || { echo "unknown"; return 0; }
  raw=$(sqlite3 "$TCC_SYSTEM_DB" \
    "select auth_value from access where service='kTCCServiceSystemPolicyAllFiles' and client='$ORCA_BUNDLE_ID' order by auth_value desc limit 1;" 2>/dev/null || true)
  case "$raw" in
    2)  echo "allowed" ;;   # 허용
    0)  echo "denied"  ;;   # 거부(사용자가 '허용 안 함'을 눌렀거나 기록이 꼬인 상태)
    *)  echo "unset"   ;;   # 기록 없음(빈 값) · 1=미결정 · 3=제한적 — 어느 쪽이든 다시 켜야 한다
  esac
}

# 이 스크립트가 Orca 안의 터미널에서 실행 중인지 판별한다.
#   맞다면 "지금 Orca를 종료하라"고 안내해선 안 된다 — 스크립트 자신이 함께 죽는다.
running_inside_orca() {
  [[ "${__CFBundleIdentifier:-}" == "$ORCA_BUNDLE_ID" || "${TERM_PROGRAM:-}" == "Orca" ]]
}

# 시스템 설정의 '전체 디스크 접근 권한' 창을 바로 연다.
#   macOS 13(Ventura)부터 설정 앱이 바뀌면서 주소도 달라져, 버전에 따라 나눠 호출한다.
open_fda_settings() {
  local major
  major="$(sw_vers -productVersion 2>/dev/null | cut -d. -f1)"
  if [[ "${major:-0}" =~ ^[0-9]+$ ]] && (( major >= 13 )); then
    open "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_AllFiles" >/dev/null 2>&1
  else
    open "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles" >/dev/null 2>&1
  fi
}

print_orca_fda_guide() {
  echo ""
  echo "  ⏸  Orca에 '전체 디스크 접근 권한'을 켜 주세요."
  echo ""
  echo "     [무엇을 하는 건가요?]"
  echo "     Orca는 코딩 에이전트라 작업 폴더와 다른 앱의 설정 폴더를 폭넓게 읽습니다."
  echo "     권한이 없으면 폴더를 하나 읽을 때마다 macOS 허용 창이 반복해서 뜹니다."
  echo "     그 창에는 '항상 허용'이 없어서, 허용을 눌러도 그때 읽은 폴더 하나만 기록됩니다."
  echo "     전체 디스크 접근 권한을 한 번 켜는 것이 이 반복을 끝내는 유일한 방법입니다."
  echo ""
  echo "     [켜는 방법 — 방금 열어드린 시스템 설정 창에서]"
  echo "       1) '개인정보 보호 및 보안 > 전체 디스크 접근 권한' 목록을 봅니다"
  echo "       2) 목록에 Orca가 있으면 → 오른쪽 토글을 켭니다"
  echo "       3) 목록에 없으면 → 왼쪽 아래 '+' 를 눌러 $ORCA_APP_PATH 를 추가합니다"
  echo "          · 함께 열어드린 Finder 창에서 Orca를 목록으로 드래그해도 됩니다"
  echo "          · '+' 를 누르면 암호나 Touch ID를 물어볼 수 있습니다 (정상입니다)"
  echo ""
  echo "     [참고 — 이미 눌렀던 허용/거부 기록을 보고 싶다면]"
  echo "       '개인정보 보호 및 보안 > 파일 및 폴더'에서 Orca 항목을 펼치면 지금까지"
  echo "       허용·거부한 폴더 목록이 보입니다. 실수로 '허용 안 함'을 누른 항목이 있으면"
  echo "       거기서 켜 주면 됩니다."
  echo ""
  echo "     ※ 이 권한은 홈 폴더 전체와 다른 앱의 데이터까지 읽을 수 있는 강한 권한입니다."
  echo "        Orca는 성격상 이 권한이 맞는 도구지만, 무엇을 허용하는지는 알고 계시는 게 좋습니다."
  echo "        (부담스럽다면 s로 건너뛰고 폴더별 허용 창을 그때그때 눌러도 동작은 합니다.)"
  echo ""
}

print_orca_fda_reset_guide() {
  echo ""
  echo "     [권한 기록이 꼬여 창이 계속 뜰 때 — 기록 초기화]"
  echo "       tccutil reset SystemPolicyAllFiles $ORCA_BUNDLE_ID   ← 전체 디스크 접근 기록만 초기화"
  echo "       tccutil reset All $ORCA_BUNDLE_ID                    ← 전부 초기화 (마이크·화면 기록 등도 다시 물어봄)"
  echo "     ※ 스크립트가 대신 실행하지는 않습니다 — 정상적으로 허용해 둔 기록까지 지워질 수 있어"
  echo "        직접 판단해서 실행하시는 편이 안전합니다. 초기화 후에는 위 방법으로 다시 켜 주세요."
}

print_orca_restart_notice() {
  echo ""
  echo "     [마지막 한 단계 — Orca 재시작]"
  echo "     권한은 앱이 '시작하는 시점'에 읽힙니다. 지금 켜져 있는 Orca에는 재시작 전까지 적용되지 않습니다."
  echo "     · 시스템 설정이 '종료 후 다시 열기' 버튼을 띄우면 그 버튼을 누르면 됩니다"
  echo "     · 직접 하려면 Orca에서 ⌘Q (메뉴막대 아이콘까지 완전히 종료) 후 다시 실행하세요"
  if running_inside_orca; then
    echo "     ⚠ 지금 이 스크립트가 Orca 안의 터미널에서 실행 중입니다 — 여기서 Orca를 종료하면"
    echo "        스크립트도 함께 끊깁니다. 재시작은 스크립트가 끝난 뒤에 해주세요."
  fi
}

run_orca_permission_step() {
  log "앱 권한 확인 (Orca 전체 디스크 접근 권한)"

  if [[ ! -d "$ORCA_APP_PATH" ]]; then
    ORCA_FDA_STATE="missing-app"
    echo "  ⚠ $ORCA_APP_PATH 없음 → 건너뜀"
    echo "     (Orca 설치 후 './mac-setup.sh --perms-only' 로 이 단계만 다시 실행할 수 있습니다)"
    return 0
  fi

  ORCA_FDA_STATE="$(orca_fda_state)"

  # 멱등: 이미 허용돼 있으면 아무것도 묻지 않고 넘어간다.
  if [[ "$ORCA_FDA_STATE" == "allowed" ]]; then
    echo "  ✓ Orca 전체 디스크 접근 권한 이미 허용됨 → 건너뜀"
    return 0
  fi

  case "$ORCA_FDA_STATE" in
    denied)
      echo "  ✗ Orca가 '거부'로 기록돼 있습니다 — 켜기 전에 아래 초기화가 필요할 수 있습니다"
      ;;
    unset)
      echo "  · Orca에 전체 디스크 접근 권한이 아직 없습니다"
      ;;
    *)
      echo "  · 현재 권한 상태를 확인할 수 없습니다 — 이 터미널에 전체 디스크 접근 권한이 없어"
      echo "    macOS 권한 기록을 읽지 못한 것이며, 실패가 아니라 '모름'입니다."
      echo "    (이미 켜 두셨다면 아래 안내에서 s 를 눌러 건너뛰셔도 됩니다)"
      ;;
  esac

  # 자동화할 수 있는 부분: 설정 창을 정확한 위치로 열고, 드래그용 Finder 창까지 띄운다.
  #   목록에 추가하고 토글을 켜는 것은 macOS가 사람 손으로만 허용한다.
  open -R "$ORCA_APP_PATH" >/dev/null 2>&1 || true   # Finder에 Orca.app 선택 표시 (드래그 앤 드롭용)
  if open_fda_settings; then
    echo "  · 시스템 설정의 '전체 디스크 접근 권한' 창을 열었습니다"
  else
    echo "  ⚠ 시스템 설정 창을 자동으로 열지 못했습니다 → 직접 여세요:"
    echo "     시스템 설정 > 개인정보 보호 및 보안 > 전체 디스크 접근 권한"
  fi

  print_orca_fda_guide
  if [[ "$ORCA_FDA_STATE" == "denied" ]]; then
    print_orca_fda_reset_guide
  fi

  local fda_ans
  if [[ -t 0 ]]; then
    # 대화형: 권한을 켤 때까지 멈춰서 안내 → Enter로 재확인 (8.5단계 1Password 안내와 같은 패턴)
    while true; do
      printf "     권한을 켜셨으면 Enter(다시 확인) · 나중에 하려면 s 입력 후 Enter: "
      read -r fda_ans || fda_ans="s"
      if [[ "$fda_ans" == "s" || "$fda_ans" == "S" ]]; then
        echo "  ⚠ 전체 디스크 접근 권한 설정 건너뜀"
        echo "     → 나중에 './mac-setup.sh --perms-only' 로 이 안내를 다시 받을 수 있습니다"
        break
      fi
      ORCA_FDA_STATE="$(orca_fda_state)"
      if [[ "$ORCA_FDA_STATE" == "allowed" ]]; then
        echo "  ✓ Orca 전체 디스크 접근 권한 확인됨"
        break
      fi
      if [[ "$ORCA_FDA_STATE" == "unknown" ]]; then
        # 이 터미널에 권한이 없어 확인만 못 하는 상황 — 사용자를 무한히 붙잡지 않는다.
        echo "  · 확인은 못 했습니다(이 터미널에 권한이 없어 조회 불가) — 목록에서 Orca 토글이"
        echo "    켜져 있다면 그대로 진행하셔도 됩니다"
        break
      fi
      echo "  ✗ 아직 허용으로 보이지 않습니다 — 목록에서 Orca 토글이 켜져 있는지 확인 후 다시 Enter"
      echo "     (목록에 Orca가 없다면 '+' 로 $ORCA_APP_PATH 를 먼저 추가해야 합니다)"
    done
  else
    # 비대화형(TTY 없음): 멈추지 않고 건너뜀
    echo "  ⚠ 비대화형 실행이라 여기서 멈추지 않습니다"
    echo "     → 위 안내대로 권한을 켠 뒤 './mac-setup.sh --perms-only' 로 확인해 주세요"
  fi

  print_orca_restart_notice
  return 0
}

# 이 경로를 PATH **맨 앞**으로 보낸다. 이미 뒤쪽에 들어 있으면 거기서 빼서 앞으로 끌어올린다.
#   ⚠ "이미 있으면 그냥 둔다"로 만들면 안 된다 — 팀 .zshrc는 fvm 경로를 넣은 뒤에도 다른 경로들을
#     계속 앞에 덧붙이므로(.zshrc 123행 vs 164~226행), 그중 하나에 다른 dart가 있으면 그쪽이 계속 이긴다.
#     같은 이유로 중복 항목도 남기지 않는다.
path_force_front() {
  local dir="$1" rest
  rest=":$PATH:"
  rest="${rest//:$dir:/:}"   # 기존 항목 제거
  rest="${rest#:}"           # 앞뒤 구분자 정리
  rest="${rest%:}"
  export PATH="$dir${rest:+:$rest}"
}

# ============================================================
# 4-b단계(Dart 글로벌 패키지) 본체
#
#   [이 단계가 하는 일 — 비개발자용 설명]
#   Flutter/Dart로 일할 때 터미널에서 바로 부르는 도구들(테스트 커버리지 측정, 모노레포
#   관리, 코드 템플릿 생성 등)을 컴퓨터 전체에서 쓸 수 있게 깔아 둔다. 프로젝트마다
#   따로 까는 게 아니라 맥에 한 번 깔아 두고 모든 프로젝트에서 함께 쓰는 도구들이다.
#
#   기본 패키지 — 팀 Makefile의 `make pub_global`과 같은 목록이라, 프로젝트를 받자마자
#     바로 빌드·코드생성·테스트를 돌릴 수 있다:
#     coverage · melos · mason_cli · flutter_gen · jaspr_cli · serverpod_cli · flutterfire_cli
#   co:code 추가분 — Claude Code가 쓰는 MCP 서버와 사내 CLI(CI 러너 관리·스캐폴딩):
#     marionette_mcp · mcp_server_dart · coarc(co_arc) · cob(co-bricks)
#
#   [정의를 여기 둔 이유]
#   --dart-only 는 설치 단계를 전부 건너뛰고 이 단계만 실행하므로, 설치 블록보다 앞에서
#   정의돼 있어야 한다 (바로 위 9단계 run_orca_permission_step 과 같은 이유).
#   실제 호출은 (전체 실행 시) 아래 4-b 위치에서 한다.
# ============================================================

# dart 와 전역 패키지 실행 파일을 찾을 수 있게 PATH를 잡는다. 여러 번 불러도 안전하다.
dart_prepare_path() {
  export PUB_CACHE="$HOME/.pub-cache"
  # fvm 기본 버전(4-a에서 지정)의 dart 를 PATH 앞에 둔다.
  #   ⚠ "dart 가 없을 때만" 얹으면 안 된다 — brew dart·Android Studio 번들처럼 **다른** dart가
  #     앞에 있으면 Flutter SDK가 딸리지 않은 그 dart로 패키지를 깔게 되고, flutter_gen·
  #     flutterfire_cli 같은 Flutter 의존 패키지가 알아보기 어려운 에러로 실패한다.
  #     전체 실행의 4-a도 같은 경로를 그대로 앞에 얹으므로 동작이 서로 어긋나지 않는다.
  if [[ -d "$HOME/fvm/default/bin" ]]; then
    path_force_front "$HOME/fvm/default/bin"
  fi
  path_force_front "$PUB_CACHE/bin"
}

run_dart_packages_step() {
  dart_prepare_path
  log "Dart 글로벌 패키지 설치 (coverage, melos, mason_cli, flutter_gen, jaspr_cli, serverpod_cli, flutterfire_cli + marionette_mcp, mcp_server_dart, coarc, cob)"
  # 버전을 고정하지 않는 기본 패키지들은 한 번에 돌린다.
  #   dart pub global activate는 이미 설치돼 있어도 최신으로 다시 활성화만 하므로 여러 번 실행해도 안전하다.
  for pkg in coverage melos mason_cli flutter_gen jaspr_cli; do
    dart pub global activate "$pkg" || echo "  ⚠ $pkg 설치 실패 → 건너뜀"
  done
  # serverpod_cli는 팀이 항상 베타/RC 최신판을 쓴다 — 버전 없이 설치하면 dart pub이
  # 안정판(예: 3.4.13)만 골라 베타를 건너뛰므로, pub.dev에서 실제 최신 버전을 조회해
  # 명시 설치한다. versions 배열은 semver 오름차순으로 내려오므로 마지막 항목이 지금
  # 시점 가장 높은 버전 — major가 올라가도(4→5 등) 손대지 않아도 그대로 따라간다.
  local serverpod_latest=""
  if have jq && have curl; then
    serverpod_latest="$(curl -fsSL --max-time 10 'https://pub.dev/api/packages/serverpod_cli' 2>/dev/null \
      | jq -r '.versions[-1].version // empty' 2>/dev/null || true)"
  fi
  if [[ -n "$serverpod_latest" ]]; then
    dart pub global activate serverpod_cli "$serverpod_latest" \
      || echo "  ⚠ serverpod_cli($serverpod_latest) 설치 실패 → 건너뜀"
  else
    echo "  ⚠ pub.dev 최신 버전 조회 실패(jq/curl 확인 필요) → serverpod_cli 안정판으로 설치"
    dart pub global activate serverpod_cli || echo "  ⚠ serverpod_cli 설치 실패 → 건너뜀"
  fi
  # flutterfire_cli: pub.dev 공개 패키지라 cob과 달리 GitHub 인증 없이 바로 설치된다
  dart pub global activate flutterfire_cli || echo "  ⚠ flutterfire_cli 설치 실패 → 건너뜀"
  # 여기부터는 co:code 추가분 (위 기본 목록에는 없다)
  dart pub global activate marionette_mcp || echo "  ⚠ marionette_mcp 설치 실패 → 건너뜀"
  dart pub global activate mcp_server_dart || echo "  ⚠ mcp_server_dart 설치 실패 → 건너뜀"
  # coarc(co_arc): GitHub Actions 셀프 호스티드 러너 관리 도구. pub.dev 판은 레포보다 늦게 올라와
  #   공개 레포(coco-de/co-package)에서 바로 설치한다 — 공개라 GitHub 로그인 없이도 설치된다.
  GIT_TERMINAL_PROMPT=0 dart pub global activate --source git https://github.com/coco-de/co-package.git --git-path packages/co_arc \
    || echo "  ⚠ coarc(co_arc) 설치 실패 → 건너뜀"
  # cob(co-bricks)는 비공개 레포라 순수 git 인증이 필요하다 — gh 인증(전체 실행이면 3.4단계에서
  # 1Password로 자동 로그인 시도) 상태를 먼저 확인해, 안 돼 있으면 원인을 알 수 있는 안내로 대신한다.
  # (인증 없이 그대로 시도하면 git이 사용자 이름/암호를 물어보다 알아보기 어려운 원문 에러로 실패한다.)
  if have gh && gh auth status >/dev/null 2>&1; then
    # GIT_TERMINAL_PROMPT=0: git 이 자격증명을 못 찾아도 사용자 이름/암호를 물어보며 멈추지
    #   않게 한다. gh 로그인은 돼 있지만 `gh auth setup-git`(3.4단계)이 안 된 맥에서 실제로
    #   입력 대기에 걸려 스크립트가 멈춘 것처럼 보이는 일이 있다 — 물어보는 대신 바로 실패시킨다.
    GIT_TERMINAL_PROMPT=0 dart pub global activate --source git https://github.com/coco-de/co-bricks.git \
      || { echo "  ⚠ cob(co-bricks) 설치 실패 → 건너뜀"
           echo "     (git 자격증명이 없을 수 있습니다 — 'gh auth setup-git' 실행 후 다시 시도해 주세요)"; }
  else
    echo "  ⚠ GitHub 인증이 안 돼 있어 cob(co-bricks) 설치를 건너뜁니다"
    echo "     (gh가 없거나 아직 로그인 전입니다 — 'gh auth login' 을 마친 뒤 다시 실행해 주세요."
    echo "      전체 설치라면 3.4단계가 1Password로 자동 로그인을 시도합니다)"
  fi
  return 0
}

# 10단계 검증과 --dart-only 마무리가 같이 쓰는 Dart 패키지 확인 출력.
#   두 곳에서 같은 기준으로 판정해야 해서 한 군데(여기)만 고치면 되도록 함수로 뽑아 두었다.
#   판정 결과(빠진 패키지 이름들)는 DART_PACKAGES_MISSING 에 남겨, 부른 쪽이 마무리 문구를
#   고를 수 있게 한다 — 하나도 못 깔았는데 '완료'라고 말하지 않기 위함이다.
print_dart_packages_verification() {
  dart_prepare_path
  local dart_list base_missing="" pkg
  dart_list=$(dart pub global list 2>/dev/null || true)

  # 기본 패키지는 개수가 많아 한 줄로 묶고, 빠진 것만 이름으로 알려준다
  #   (목록 조회는 한 번만 하고 그 결과를 재사용한다 — 패키지마다 다시 부르면 그만큼 느려진다)
  for pkg in coverage melos mason_cli flutter_gen jaspr_cli serverpod_cli; do
    echo "$dart_list" | grep -q "^$pkg " || base_missing="$base_missing $pkg"
  done
  echo "  dart 기본 패키지: $([[ -z "$base_missing" ]] \
    && echo '✓ coverage, melos, mason_cli, flutter_gen, jaspr_cli, serverpod_cli' \
    || echo "❌ 누락:$base_missing ('./mac-setup.sh --dart-only' 로 이 단계만 다시 실행할 수 있습니다)")"
  DART_PACKAGES_MISSING="$base_missing"

  # marionette_mcp 는 pub 목록이 아니라 실행 파일 존재로 판정한다 (기존 검증과 같은 기준)
  if [[ -x "$PUB_CACHE/bin/marionette_mcp" ]]; then
    echo "  marionette: ✓"
  else
    echo "  marionette: ❌"
    DART_PACKAGES_MISSING="$DART_PACKAGES_MISSING marionette_mcp"
  fi
  if echo "$dart_list" | grep -q '^mcp_server_dart '; then
    echo "  mcp_server_dart: ✓"
  else
    echo "  mcp_server_dart: ❌"
    DART_PACKAGES_MISSING="$DART_PACKAGES_MISSING mcp_server_dart"
  fi
  if echo "$dart_list" | grep -q '^flutterfire_cli '; then
    echo "  flutterfire_cli: ✓"
  else
    echo "  flutterfire_cli: ❌"
    DART_PACKAGES_MISSING="$DART_PACKAGES_MISSING flutterfire_cli"
  fi
  if echo "$dart_list" | grep -q '^co_arc '; then
    echo "  coarc(co_arc): ✓"
  else
    echo "  coarc(co_arc): ❌ ('./mac-setup.sh --dart-only' 로 다시 설치)"
    DART_PACKAGES_MISSING="$DART_PACKAGES_MISSING coarc"
  fi
  if echo "$dart_list" | grep -q '^cob '; then
    echo "  cob(co-bricks): ✓"
  else
    echo "  cob(co-bricks): ❌ (위 GitHub 인증(gh) 확인 후 재실행)"
    DART_PACKAGES_MISSING="$DART_PACKAGES_MISSING cob"
  fi
}

# --perms-only: 설치·토큰 주입을 전부 건너뛰고 9단계(앱 권한)만 실행하고 끝낸다.
if (( PERMS_ONLY )); then
  run_orca_permission_step
  echo ""
  echo "✅ 앱 권한 점검 완료 (전체 설치는 옵션 없이 './mac-setup.sh' 실행)"
  exit 0
fi

# --dart-only: 설치·토큰 주입·권한 점검을 전부 건너뛰고 4-b(Dart 글로벌 패키지)만 실행한다.
#   Flutter/Dart(fvm)까지 대신 깔아주지는 않는다 — 그건 전체 설치가 할 일이고, 여기서 함께
#   하면 "패키지만 업데이트"라는 이 옵션의 약속이 깨진다. dart가 없으면 안내하고 멈춘다.
if (( DART_ONLY )); then
  dart_prepare_path
  if ! have dart; then
    echo ""
    if have fvm; then
      # fvm 은 있는데 기본 버전이 지정되지 않은 맥 — 4-a의 `fvm global $TEAM_FLUTTER_VERSION` 이 예전 실행에서
      # ⚠ 로 건너뛰어진 경우다. 여기서 대신 깔아주지 않고 복붙할 명령을 그대로 알려준다.
      echo "❌ dart 명령을 찾지 못했습니다 — fvm은 있지만 기본 Flutter 버전이 지정돼 있지 않습니다."
      echo "   → 아래를 먼저 실행한 뒤 다시 시도해 주세요:"
      echo "        fvm global $TEAM_FLUTTER_VERSION"
      echo "        ./mac-setup.sh --dart-only"
    else
      echo "❌ dart 명령을 찾지 못했습니다 — Flutter/Dart(fvm)가 아직 준비되지 않은 맥으로 보입니다."
      echo "   이 옵션은 이미 세팅을 마친 맥에서 '패키지만' 다시 까는 용도라 전체 설치가 먼저입니다."
      echo "   → 옵션 없이 실행해 주세요: ./mac-setup.sh"
    fi
    exit 1
  fi
  # 어떤 dart 로 깔고 있는지 한 줄 남긴다 — brew dart·Android Studio 번들이 섞여 있을 때
  # "왜 어떤 패키지만 실패하지?" 를 이 한 줄로 바로 알 수 있다.
  echo "  · 사용 중인 dart: $(command -v dart)"
  run_dart_packages_step
  log "Dart 글로벌 패키지 업데이트 결과 (--dart-only)"
  print_dart_packages_verification
  echo ""
  if [[ -z "$DART_PACKAGES_MISSING" ]]; then
    echo "✅ 완료! (전체 설치는 옵션 없이 './mac-setup.sh' 실행)"
    echo "   방금 깔린 명령들은 ~/.pub-cache/bin 에 있습니다 — 새 터미널에서 바로 쓸 수 있습니다."
  else
    # 하나라도 빠졌으면 '완료' 배너 대신 다음 행동을 알려준다 (--env-only 8.12와 같은 원칙).
    #   종료코드는 전체 설치와 같은 '경고 후 계속' 철학으로 0을 유지한다.
    echo "⚠ 설치되지 않은 패키지가 있습니다:$DART_PACKAGES_MISSING"
    echo "   위 ⚠ 메시지와 네트워크 상태를 확인한 뒤 './mac-setup.sh --dart-only' 를 다시 실행해 주세요."
    echo "   (cob(co-bricks)은 GitHub 인증이 필요합니다 — 'gh auth login' 후 재시도)"
  fi
  exit 0
fi

# ============================================================
# 9.5단계(디스크 자동 정리) 본체 — launchd 정리 작업 4종
#
#   [이 단계가 하는 일 — 비개발자용 설명]
#   개발하다 보면 맥 디스크가 '쓰고 나서 아무도 치우지 않는 파일'로 조금씩 찹니다. Flutter
#   테스트를 중간에 끊으면 남는 임시 폴더(개당 수 GB~수십 GB), CI 러너가 러너마다 따로 받아 둔
#   캐시, Docker(Colima)가 쓰고 맥에 돌려주지 않은 공간이 그렇습니다. 러너 9개가 도는 팀 맥은
#   여유가 1.5GB 까지 떨어진 적이 있습니다(2026-10-19). 이 단계는 그것들을 정해진 주기로 치우는
#   작업 3개와 여유 공간을 지켜보는 작업 1개를 macOS 예약 작업(launchd)으로 등록합니다.
#     im.cocode.dart-tmp-cleanup      15분마다  Flutter·Dart 테스트 임시 폴더
#     im.cocode.runner-cache-cleanup  매일 04:10  self-hosted 러너 캐시·작업 폴더·안 쓰는 Flutter SDK (러너가 없는 맥은 할 일 없음)
#     im.cocode.docker-disk-cleanup   매일 04:40  Colima 빌드 캐시·주인 없는 익명 볼륨·fstrim (꺼져 있으면 쉼)
#     im.cocode.disk-space-watch      1시간마다  여유 공간 기록, 20% 아래면 알림 (아무것도 지우지 않음)
#   실행 중이거나 최근에 쓴 것은 건드리지 않습니다. 무엇을 언제 지우는지는 disk-cleanup/README.md 에 있습니다.
#
#   [같은 이름으로 등록하는 이유]
#   앞의 두 작업은 이 레포보다 먼저 unibook 레포의 안내로 같은 이름(Label)으로 등록된 맥이 있다.
#   이름을 그대로 쓰면 그 맥에서도 새 판이 옛 판 자리를 갈아끼우고, 같은 일을 하는 작업이 둘이 되지 않는다.
#
#   [정의를 여기 둔 이유]
#   --cleanup-only 는 설치 단계를 전부 건너뛰고 이 단계만 실행하므로, 설치 블록보다 앞에서
#   정의돼 있어야 한다. 실제 호출은 (전체 실행 시) 아래 9.5단계 위치에서 한다.
# ============================================================
DISK_CLEANUP_JOBS="dart-tmp-cleanup:cleanup-dart-tmp.sh runner-cache-cleanup:cleanup-runner-cache.sh docker-disk-cleanup:cleanup-docker-disk.sh disk-space-watch:watch-disk-space.sh"

install_disk_cleanup() {
  log "디스크 자동 정리 등록 (Flutter 테스트 임시 폴더 · 러너 캐시 · Docker)"
  local src tmp="" pair job script label plist uid f changed
  uid="$(id -u)"
  if [[ -n "$SCRIPT_DIR" && -d "$SCRIPT_DIR/disk-cleanup" ]]; then
    src="$SCRIPT_DIR/disk-cleanup"
  else
    # curl 한 줄로 실행한 경우 — 옆에 폴더가 없으니 같은 레포에서 받는다
    tmp="$(mktemp -d)"
    src="$tmp"
    for pair in $DISK_CLEANUP_JOBS; do
      for f in "${pair#*:}" "im.cocode.${pair%%:*}.plist"; do
        if ! curl -fsSL "$REPO_RAW_BASE/disk-cleanup/$f" -o "$tmp/$f"; then
          echo "  ⚠ $f 내려받기 실패 → 디스크 자동 정리 등록을 건너뜁니다 (나중에 다시: ./mac-setup.sh --cleanup-only)"
          rm -rf "$tmp"
          return 0
        fi
      done
    done
  fi
  mkdir -p "$HOME/.local/bin" "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
  for pair in $DISK_CLEANUP_JOBS; do
    job="${pair%%:*}"
    script="${pair#*:}"
    label="im.cocode.$job"
    plist="$HOME/Library/LaunchAgents/$label.plist"
    changed=0
    if ! cmp -s "$src/$script" "$HOME/.local/bin/$script"; then
      # 실행 중인 셸 스크립트 위에 그대로 덮어쓰면 그 실행이 엉뚱한 줄을 읽을 수 있다 —
      # 옆에 새로 쓴 뒤 이름만 바꾼다 (실행 중이던 것은 옛 파일을 끝까지 읽는다)
      if cp "$src/$script" "$HOME/.local/bin/.$script.new" \
         && chmod 755 "$HOME/.local/bin/.$script.new" \
         && mv -f "$HOME/.local/bin/.$script.new" "$HOME/.local/bin/$script"; then
        changed=1
      else
        echo "  ⚠ $script 복사 실패 → $label 은 건너뜁니다"
        continue
      fi
    fi
    if ! cmp -s "$src/$label.plist" "$plist"; then
      if cp "$src/$label.plist" "$plist"; then
        changed=1
      else
        echo "  ⚠ $label.plist 복사 실패 → $label 은 건너뜁니다"
        continue
      fi
    fi
    if (( ! changed )) && launchctl print "gui/$uid/$label" >/dev/null 2>&1; then
      echo "  ✓ $label 이미 최신으로 등록됨"
      continue
    fi
    # 바뀐 설정을 읽히려면 내렸다가 다시 올린다 (등록돼 있지 않으면 bootout 은 그냥 실패한다).
    # 막 내린 직후에는 bootstrap 이 'Input/output error' 로 한 번 실패하기도 해 1초 뒤 한 번 더 시도한다.
    launchctl bootout "gui/$uid/$label" >/dev/null 2>&1 || true
    if launchctl bootstrap "gui/$uid" "$plist" 2>/dev/null \
       || { sleep 1; launchctl bootstrap "gui/$uid" "$plist" 2>/dev/null; }; then
      case "$job" in
        dart-tmp-cleanup)     echo "  ✓ $label 등록 (15분마다 · Flutter·Dart 테스트 임시 폴더)" ;;
        runner-cache-cleanup) echo "  ✓ $label 등록 (매일 04:10 · self-hosted 러너 캐시·작업 폴더·안 쓰는 Flutter SDK)" ;;
        disk-space-watch)     echo "  ✓ $label 등록 (1시간마다 · 여유 공간 기록 · 20% 아래면 알림)" ;;
        *)                    echo "  ✓ $label 등록 (매일 04:40 · Colima 빌드 캐시·주인 없는 익명 볼륨·fstrim)" ;;
      esac
    else
      echo "  ⚠ $label 등록 실패 → 수동 등록: launchctl bootstrap gui/$uid $plist"
    fi
  done
  [[ -z "$tmp" ]] || rm -rf "$tmp"
  echo "  · 정리 기록: ~/Library/Logs/dart-tmp-cleanup.log · runner-cache-cleanup.log · docker-disk-cleanup.log · disk-space-watch.log"
}

# 10단계 검증과 --cleanup-only 요약이 함께 쓰는 등록 상태 한 줄
disk_cleanup_status() {
  local pair uid loaded=0 total=0
  uid="$(id -u)"
  for pair in $DISK_CLEANUP_JOBS; do
    total=$((total + 1))
    if launchctl print "gui/$uid/im.cocode.${pair%%:*}" >/dev/null 2>&1; then
      loaded=$((loaded + 1))
    fi
  done
  if (( loaded == total )); then
    echo "✓ ${total}종 등록됨 (기록: ~/Library/Logs/ 의 *-cleanup.log · disk-space-watch.log)"
  else
    echo "❌ ${loaded}/${total} 등록 (다시 등록: ./mac-setup.sh --cleanup-only)"
  fi
}

# --cleanup-only: 설치·토큰 주입·권한 점검을 전부 건너뛰고 9.5(디스크 자동 정리)만 실행한다.
if (( CLEANUP_ONLY )); then
  install_disk_cleanup
  log "디스크 자동 정리 등록 결과 (--cleanup-only)"
  DISK_CLEANUP_STATE="$(disk_cleanup_status)"
  echo "  디스크 자동 정리: $DISK_CLEANUP_STATE"
  echo ""
  if [[ "$DISK_CLEANUP_STATE" == ✓* ]]; then
    echo "✅ 완료! (전체 설치는 옵션 없이 './mac-setup.sh' 실행)"
    echo "   지우기 전에 무엇이 대상인지 보려면: DRY_RUN=1 sh ~/.local/bin/cleanup-runner-cache.sh (Docker는 cleanup-docker-disk.sh)"
  else
    # 하나라도 빠졌으면 '완료' 배너 대신 다음 행동을 알려준다 (--dart-only 와 같은 원칙, 종료코드는 0 유지)
    echo "⚠ 등록되지 않은 작업이 있습니다 — 위 ⚠ 메시지를 확인한 뒤 './mac-setup.sh --cleanup-only' 를 다시 실행해 주세요."
  fi
  exit 0
fi

# ============================================================
# 설치 단계 시작 (1~8단계) — --env-only 실행 시 이 블록 전체를 건너뛴다
#   (--perms-only 는 9단계만, --dart-only 는 4-b단계만, --cleanup-only 는 9.5단계만 위에서 실행하고
#    이미 종료했으므로 셋 다 여기까지 오지 않는다)
#   기존 코드를 옮기지 않고 그대로 감싸기만 했으므로, 블록 안쪽 본문은
#   들여쓰기 없이 유지된다 (짝이 되는 fi는 8.5단계 직전에 있다)
# ============================================================
if (( ! ENV_ONLY )); then

# ------------------------------------------------------------
# 1. GUI 앱 (brew cask)
# ------------------------------------------------------------
log "GUI 앱 설치 (Android Studio, Slack, Figma, Claude Desktop, Chrome, ego lite, 1Password, Tailscale, Orca, Lumide, Zed, Rive, Stats, Caffeine) + 1Password CLI(op — 앱이 아닌 터미널 도구)"

# cask 설치 (이미 /Applications 에 수동 설치된 앱은 건너뜀)
install_cask() {
  # $1: cask 토큰 (brew list/skip 판별용), $2: 앱 이름, $3: 설치 인자(탭 경로 등, 기본값 $1)
  local cask="$1" app="$2" install_target="${3:-$1}"
  if brew list --cask "$cask" >/dev/null 2>&1; then
    echo "  ✓ $cask 이미 설치됨 (brew)"
  elif [[ -n "$app" && ( -d "/Applications/$app" || -d "$HOME/Applications/$app" ) ]]; then
    echo "  ✓ $app 이미 존재 → 건너뜀"
  else
    brew install --cask "$install_target" || echo "  ⚠ $cask 설치 실패 → 건너뜀 (수동 확인 필요)"
  fi
}

# ego lite (Citro Labs) — 사람과 AI 에이전트(Claude Code·Codex 등)가 한 브라우저를 나눠 쓰는
#   크로미움 기반 브라우저. 에이전트는 `ego-browser` 명령으로 내 로그인 상태를 그대로 쓰면서도 내가 보는 탭은 건드리지 않는다.
#   Homebrew cask가 없어 공식 .dmg(https://lite.ego.app/ko)를 직접 내려받아 설치한다.
#   · 이미 설치돼 있으면(/Applications 또는 ~/Applications) 내려받지 않고 건너뛴다 — 업데이트는 하지 않는다.
#   · brew cask와 달리 체크섬이 없어서, 복사하기 전에 아래 둘을 모두 확인한다. 하나라도 다르면 설치하지 않고 건너뛴다.
#       ① Apple 공증(Gatekeeper, spctl) — 단, 이것만으로는 '아무 개발자'의 공증 앱도 통과한다
#       ② 서명 온전성 + 서명자 고정 — `codesign --verify --deep -R=<요구사항>` 이 서명이 깨지지 않았는지와
#          서명 인증서의 팀(Team ID)이 Citro Labs 인지를 함께 본다.
#          (`codesign -dv` 출력을 grep 하는 방식은 쓰지 않는다 — 식별자 문자열에 'TeamIdentifier=…' 줄을 심은
#           가짜 앱이 통과하고, 내용이 바뀌어 서명이 깨진 앱도 이름만 보여 통과한다.)
#     `--strict` 는 쓰지 않는다 — dmg 볼륨의 Finder 속성 때문에 정상 파일도 실패한다.
#     curl 로 받은 파일에는 격리(quarantine) 표시가 붙지 않아 macOS 가 첫 실행 때 검사해 주지 않으므로,
#     이 확인이 그 자리를 대신한다(격리 표시를 지우는 일은 하지 않는다).
#   · 주소는 토큰 없는 `egolite.dmg` 다. 공식 README 의 `egolite-<토큰>.dmg` 는 같은 파일(ETag 동일)을 가리키는
#     마케팅 추적 코드(refcode) 별칭이라 — 쓰면 우리 설치가 그 캠페인으로 집계되고, 코드가 바뀌면 다운로드가 끊긴다.
#   · `ego-browser` 명령과 에이전트용 스킬(Claude Code ~/.claude/skills · Codex ~/.agents/skills)은
#     앱을 처음 실행할 때(온보딩) 앱이 직접 만든다 — 스크립트가 대신할 수 없는 화면 단계라
#     설치 검증과 마지막 안내(11번)에서 알려 준다.
#   · set -e 아래에서도 스크립트가 멈추지 않도록, 실패할 수 있는 명령은 전부 직접 처리한다(어떤 실패도 경고 후 건너뜀).
EGO_LITE_APP="ego lite.app"
EGO_LITE_DMG_BASE="https://cdn.ego.app/setup/macos"
EGO_LITE_TEAM_ID="JGQLC6YQYJ"          # CITRO LABS PTE. LIMITED
EGO_LITE_SYSTEM_APPS="/Applications"
install_ego_lite() {
  local arch="x64" progress="-sS" url tmp
  if [[ -d "$EGO_LITE_SYSTEM_APPS/$EGO_LITE_APP" || -d "$HOME/Applications/$EGO_LITE_APP" ]]; then
    echo "  ✓ ego lite 이미 존재 → 건너뜀"
    return 0
  fi
  # Apple Silicon 판별 — Rosetta 터미널에서는 uname -m 이 x86_64 로 나오므로 sysctl 도 함께 본다
  if [[ "$(uname -m)" == "arm64" || "$(sysctl -n hw.optional.arm64 2>/dev/null)" == "1" ]]; then arch="arm64"; fi
  if [[ -t 2 ]]; then progress="-#"; fi
  url="$EGO_LITE_DMG_BASE/$arch/egolite.dmg"
  tmp=$(mktemp -d "${TMPDIR:-/tmp}/ego-lite.XXXXXX") \
    || { echo "  ⚠ ego lite 임시 폴더를 만들지 못함 → 건너뜀 (수동 설치: https://lite.ego.app/ko)"; return 0; }
  # 본문은 서브셸에서 돌린다 — 어디서 끝나든 EXIT 트랩이 마운트 해제와 임시 파일 정리를 보장한다
  (
    local dest part=""
    # ⚠️ 트랩 안에서는 set -e 가 다시 적용된다 — 아직 마운트 전(다운로드 실패 등)이라 detach 가 실패해도
    #    정리가 끊기지 않도록 `|| true` 가 필요하다. 임시 폴더는 rm -rf 가 아니라 rmdir 로 지운다:
    #    detach 가 끝내 실패해 마운트가 남아 있어도 읽기 전용 볼륨 안을 건드리지 않고(rmdir 은 거기서 실패할 뿐) 조용히 넘어간다
    trap 'hdiutil detach "$tmp/mnt" -quiet >/dev/null 2>&1 || hdiutil detach "$tmp/mnt" -force -quiet >/dev/null 2>&1 || true; rm -f "$tmp/egolite.dmg"; rmdir "$tmp/mnt" "$tmp" 2>/dev/null || true; if [[ -n "$part" ]]; then rm -rf "$part"; fi' EXIT
    echo "  · ego lite($arch) 내려받는 중 — 약 150MB라 네트워크에 따라 몇 분 걸릴 수 있습니다"
    curl -fL "$progress" --retry 3 --connect-timeout 20 --max-time 1200 -o "$tmp/egolite.dmg" "$url" \
      || { echo "  ⚠ ego lite 다운로드 실패 → 건너뜀 (수동 설치: https://lite.ego.app/ko)"; exit 0; }
    mkdir -p "$tmp/mnt" \
      && hdiutil attach "$tmp/egolite.dmg" -nobrowse -readonly -noautoopen -mountpoint "$tmp/mnt" </dev/null >/dev/null 2>&1 \
      || { echo "  ⚠ ego lite 설치 파일을 열지 못함 → 건너뜀 (수동 설치: https://lite.ego.app/ko)"; exit 0; }
    [[ -d "$tmp/mnt/$EGO_LITE_APP" ]] \
      || { echo "  ⚠ ego lite 설치 파일 안에서 $EGO_LITE_APP 을 찾지 못함(파일 구성이 바뀌었을 수 있음) → 건너뜀 (수동 설치: https://lite.ego.app/ko)"; exit 0; }
    # Apple 공증(Gatekeeper) + 서명 온전성 + 서명자(Team ID) 고정 — 모두 맞아야 복사한다
    if ! { spctl --assess --type execute "$tmp/mnt/$EGO_LITE_APP" >/dev/null 2>&1 \
           && codesign --verify --deep -R="anchor apple generic and certificate leaf[subject.OU] = \"$EGO_LITE_TEAM_ID\"" "$tmp/mnt/$EGO_LITE_APP" >/dev/null 2>&1; }; then
      echo "  ⚠ ego lite 서명 검증 실패(Apple 공증·서명 온전성 또는 서명자 불일치) → 설치하지 않고 건너뜀 (수동 설치: https://lite.ego.app/ko)"
      exit 0
    fi
    # 관리자 계정이면 /Applications, 아니면 ~/Applications
    dest="$EGO_LITE_SYSTEM_APPS"
    if [[ ! -w "$dest" ]]; then dest="$HOME/Applications"; fi
    mkdir -p "$dest" \
      || { echo "  ⚠ ego lite 설치 폴더($dest)를 만들지 못함 → 건너뜀 (수동 설치: https://lite.ego.app/ko)"; exit 0; }
    # 설치 폴더 '안'에 임시 이름으로 복사한 뒤 같은 폴더 안에서 이름만 바꾼다 — 이름 바꾸기는 한 번에 끝나서,
    # 도중에 끊기거나 임시 폴더와 설치 폴더가 다른 디스크여도 반쯤 복사된 앱이 설치 위치에 남지 않는다
    part="$dest/.ego-lite-install.$$"
    ditto "$tmp/mnt/$EGO_LITE_APP" "$part" \
      || { echo "  ⚠ ego lite 복사 실패 → 건너뜀 (수동 설치: https://lite.ego.app/ko)"; exit 0; }
    # 내려받는 사이 다른 곳에서 설치됐을 수 있다 — mv 는 이미 있는 폴더 '안으로' 들어가 앱을 망가뜨리므로 옮기기 직전에 다시 확인한다
    if [[ -e "$dest/$EGO_LITE_APP" ]]; then
      echo "  ✓ ego lite 이미 존재(내려받는 사이에 설치됨) → 건너뜀"
      exit 0
    fi
    mv "$part" "$dest/$EGO_LITE_APP" \
      || { echo "  ⚠ ego lite를 $dest 로 옮기지 못함(권한?) → 건너뜀 (수동 설치: https://lite.ego.app/ko)"; exit 0; }
    part=""   # 옮기기 끝 — 트랩이 지울 것이 없다
    echo "  ✓ ego lite 설치 완료 → $dest/$EGO_LITE_APP (최초 1회 직접 실행해야 ego-browser 명령·에이전트 스킬이 등록됩니다 — 마지막 안내 참고)"
  ) || true
}

install_cask android-studio         "Android Studio.app"
install_cask slack                  "Slack.app"
install_cask figma                  "Figma.app"
install_cask claude                 "Claude.app"
install_cask google-chrome          "Google Chrome.app"
# ego lite: 에이전트용 브라우저 — cask가 없어 공식 dmg로 설치한다(위 install_ego_lite 주석 참고)
install_ego_lite
install_cask 1password              "1Password.app"
# 1Password CLI: 터미널에서 1Password 금고를 읽는 `op` 명령. 앱이 아니라 CLI라 /Applications에 없다.
#   이 스크립트에서는 8.5단계에서 팀 공용 ZenHub 토큰을 읽어오는 데 쓴다 (설정 방법은 8.5단계 주석 참고).
install_cask 1password-cli          ""
install_cask tailscale              "Tailscale.app"
install_cask orca                   "Orca.app"                 stablyai/orca/orca
install_cask lumide                 "Lumide.app"
install_cask zed                    "Zed.app"
install_cask rive                   "Rive.app"
# Stats: 메뉴막대에 CPU·메모리·디스크·네트워크 사용량을 띄워 주는 시스템 모니터.
#   설치만으로는 메뉴막대에 나타나지 않고, 최초 1회 직접 실행해야 한다 (마지막 안내 참고).
install_cask stats                  "Stats.app"
# Caffeine: 메뉴막대 아이콘을 눌러 맥이 잠들거나 화면이 꺼지지 않게 하는 앱 (https://www.caffeine-app.net/ko/).
#   긴 빌드·다운로드·발표 때 쓴다. macOS 14 이상 필요 · Stats처럼 최초 1회 직접 실행해야 한다.
#   ⚠ cask 이름이 domzilla-caffeine 이다 — 그냥 caffeine 은 예전 개발사가 배포하던 다른 버전(1.1.4)이다.
install_cask domzilla-caffeine      "Caffeine.app"

# ------------------------------------------------------------
# 1.5. Xcode 설치 확인/자동 설치 + 개발자 도구 전환
#   Xcode.app이 없으면 mas(App Store CLI)로 자동 설치를 시도한다(App Store에 Apple ID로
#   로그인돼 있어야 함 — mas는 로그인 자체는 대신해줄 수 없다). 수십 GB 다운로드라 네트워크
#   상태에 따라 수십 분~수 시간 걸릴 수 있다. mas 미설치·미로그인이면 조용히 건너뛰고
#   App Store에서 직접 설치하도록 안내한다(기존 "전제 조건" 방식과 동일하게 계속 진행).
#
#   Xcode.app은 있지만 Command Line Tools만 활성화된 상태에서 xcodebuild를 실행하면
#   "requires Xcode, but active developer directory ... CommandLineTools" 에러가 난다
#   (cocoapods `pod install`, iOS 빌드 등도 같은 이유로 실패한다). Xcode.app이 있는데
#   xcode-select가 CLT를 가리키면 Xcode.app으로 전환하고 최초 실행 동의(-runFirstLaunch)까지
#   진행한다. sudo 암호 입력이 필요해 TTY에서만 시도한다.
# ------------------------------------------------------------
log "Xcode 설치 확인/자동 설치 + 개발자 도구 전환"

if [[ ! -d /Applications/Xcode.app ]]; then
  brew list mas >/dev/null 2>&1 || brew install mas || true
  if have mas && mas account >/dev/null 2>&1; then
    echo "  · Xcode.app 없음 → mas(App Store CLI)로 자동 설치 시도 (수십 GB 다운로드 · 네트워크에 따라 수십 분~수 시간 소요될 수 있습니다)"
    mas install 497799835 \
      && echo "  ✓ Xcode 설치 완료 (mas)" \
      || echo "  ⚠ mas install 실패 → 건너뜀 (App Store에서 직접 설치: https://apps.apple.com/app/xcode/id497799835)"
  elif have mas; then
    echo "  ⚠ mas가 App Store 계정에 로그인돼 있지 않음 → Xcode 자동 설치 건너뜀 (App Store 앱에 Apple ID로 로그인 후 재실행하거나 직접 설치: https://apps.apple.com/app/xcode/id497799835)"
  else
    echo "  ⚠ mas(App Store CLI) 설치 실패 → Xcode 자동 설치 건너뜀 (App Store에서 직접 설치: https://apps.apple.com/app/xcode/id497799835)"
  fi
fi

if [[ ! -d /Applications/Xcode.app ]]; then
  echo "  ⚠ /Applications/Xcode.app 없음 → 개발자 도구 전환 건너뜀 (Xcode 설치 후 재실행하면 자동 전환됩니다)"
elif [[ "$(xcode-select -p 2>/dev/null)" == "/Applications/Xcode.app/Contents/Developer" ]]; then
  echo "  ✓ xcode-select가 이미 Xcode.app을 가리킴"
elif [[ -t 0 ]]; then
  echo "  · xcode-select가 Command Line Tools를 가리키고 있음 → Xcode.app으로 전환 (sudo 암호 입력 필요)"
  if sudo xcode-select -switch /Applications/Xcode.app/Contents/Developer; then
    sudo xcodebuild -runFirstLaunch >/dev/null 2>&1 \
      && echo "  ✓ Xcode 전환 + 최초 실행(라이선스 동의) 완료" \
      || echo "  ⚠ xcodebuild -runFirstLaunch 실패 → 건너뜀 (수동: sudo xcodebuild -runFirstLaunch)"
  else
    echo "  ⚠ xcode-select 전환 실패 → 건너뜀 (수동: sudo xcode-select -switch /Applications/Xcode.app/Contents/Developer)"
  fi
else
  echo "  ⚠ 비대화형 실행 → Xcode 전환 건너뜀. 수동: sudo xcode-select -switch /Applications/Xcode.app/Contents/Developer && sudo xcodebuild -runFirstLaunch"
fi

# ------------------------------------------------------------
# 1.6. Chrome·ego lite 확장 프로그램 자동 추가 (1Password Nightly)
#   구글이 공식 문서화한 "External Extensions" 드롭인 방식을 쓴다:
#   /Library/Application Support/Google/Chrome/External Extensions/<확장ID>.json 파일을
#   심어두면 다음 실행 시 브라우저가 스토어에서 자동으로 받아 설치한다(Preferences를
#   직접 고치는 방식은 브라우저의 변조 감지로 되돌아가므로 이 공식 경로만 동작한다).
#   ego lite도 Chrome과 '같은 폴더'를 읽는다(0.6.5에서 빈 프로필로 확인) — 그래서 파일 하나로
#   두 브라우저에 함께 적용되며, 이 방식으로는 한쪽에만 넣거나 뺄 수 없다.
#   예전 스크립트가 같은 폴더에 심어 둔 ZenHub 확장 등록 파일은 지운다. 그러면 다음 실행 때
#   두 브라우저에서 ZenHub 확장이 빠진다 (ZenHub MCP와 토큰은 그대로 쓴다).
#   시스템 폴더(/Library)라 sudo가 필요해 TTY에서만 시도하고, 실패해도 경고 후 계속 진행한다.
# ------------------------------------------------------------
log "Chrome·ego lite 확장 프로그램 자동 추가 (1Password Nightly)"

EXTERNAL_EXT_DIR="/Library/Application Support/Google/Chrome/External Extensions"
OP_EXT_ID="gejiddohjgogedgjnonbofjigllpkmbf"           # 1Password Nightly – Password Manager
OP_EXT_URL="https://chromewebstore.google.com/detail/$OP_EXT_ID"
OLD_ZENHUB_EXT_ID="ogcgkffhplmphkaahpmffcafajaocjbd"   # 예전에 등록하던 ZenHub for GitHub

setup_external_extensions() {
  local op_file="$EXTERNAL_EXT_DIR/$OP_EXT_ID.json"
  local zenhub_file="$EXTERNAL_EXT_DIR/$OLD_ZENHUB_EXT_ID.json"
  if [[ -f "$zenhub_file" ]]; then
    if [[ -t 0 ]] && sudo rm -f "$zenhub_file"; then
      echo "  ✓ 예전 ZenHub 확장 등록 해제 (Chrome·ego lite를 다시 실행하면 확장이 제거됩니다)"
    else
      echo "  ⚠ 예전 ZenHub 확장 등록을 지우지 못함 → 건너뜀 (수동: sudo rm \"$zenhub_file\")"
    fi
  fi
  if [[ -f "$op_file" ]]; then
    echo "  ✓ 1Password Nightly 확장 이미 등록됨"
  elif [[ ! -d "/Applications/Google Chrome.app" && ! -d "$HOME/Applications/Google Chrome.app" \
          && ! -d "/Applications/$EGO_LITE_APP" && ! -d "$HOME/Applications/$EGO_LITE_APP" ]]; then
    echo "  · Chrome·ego lite 미설치 → 확장 등록 건너뜀"
  elif [[ ! -t 0 ]]; then
    echo "  ⚠ 비대화형 실행(sudo 불가) → 1Password Nightly 확장 등록 건너뜀 (수동 설치: $OP_EXT_URL)"
  elif sudo mkdir -p "$EXTERNAL_EXT_DIR" \
    && echo '{"external_update_url": "https://clients2.google.com/service/update2/crx"}' | sudo tee "$op_file" >/dev/null; then
    echo "  ✓ 1Password Nightly 확장 등록 완료 (Chrome·ego lite를 다시 실행하면 설치됩니다 — 확인 창이 뜨면 '확장 사용'을 눌러 주세요)"
  else
    echo "  ⚠ 1Password Nightly 확장 등록 실패 → 건너뜀 (수동 설치: $OP_EXT_URL)"
  fi
}
setup_external_extensions

# ------------------------------------------------------------
# 1.7. Pretendard 폰트 설치 (9개 스타일)
#   Figma 시안 등 디자인 작업에서 널리 쓰이는 한글 폰트 — 로컬에 없으면 시안과
#   다른 폰트로 대체 렌더링되어 깨져 보인다. brew cask 하나로 9개 굵기
#   (Thin/ExtraLight/Light/Regular/Medium/SemiBold/Bold/ExtraBold/Black)가
#   한 번에 설치된다.
# ------------------------------------------------------------
# 글꼴 파일을 복사만 하면 macOS 글꼴 목록에 올라가지 않는 경우가 있다(macOS 27에서 확인).
# 그러면 앱이 글꼴을 찾지 못하므로, ~/Library/Fonts 에서 이름이 $1 로 시작하는 파일을
# macOS 에 등록한다. 이미 등록된 글꼴은 그대로 두므로 여러 번 실행해도 된다.
register_fonts() {
  have swift || return 1
  swift - "$HOME/Library/Fonts" "$1" >/dev/null 2>&1 <<'SWIFT'
import CoreText
import Foundation
let args = CommandLine.arguments
let files = try FileManager.default
    .contentsOfDirectory(at: URL(fileURLWithPath: args[1]), includingPropertiesForKeys: nil)
    .filter { $0.lastPathComponent.hasPrefix(args[2]) }
var failed = files.isEmpty
for file in files {
    var error: Unmanaged<CFError>?
    if !CTFontManagerRegisterFontsForURL(file as CFURL, .persistent, &error),
       CFErrorGetCode(error!.takeRetainedValue()) != CTFontManagerError.alreadyRegistered.rawValue {
        failed = true
    }
}
exit(failed ? 1 : 0)
SWIFT
}

log "Pretendard 폰트 설치 (9개 스타일: Thin~Black)"
if brew list --cask font-pretendard >/dev/null 2>&1; then
  echo "  ✓ font-pretendard 이미 설치됨 (brew)"
else
  brew install --cask font-pretendard || echo "  ⚠ font-pretendard 설치 실패 → 건너뜀 (수동 설치: brew install --cask font-pretendard)"
fi
register_fonts "Pretendard" || echo "  ⚠ Pretendard 폰트 등록 실패 → 건너뜀 (수동: 서체 관리자 앱에서 ~/Library/Fonts 의 Pretendard 파일 추가)"

# ------------------------------------------------------------
# 2. Claude Code CLI
#   공식 설치 스크립트(https://claude.ai/install.sh)로 설치한다 — brew cask 대신
#   공식 홈페이지 권장 방식(자동 업데이트 내장). 바이너리가 ~/.local/bin/claude에
#   설치되므로, 같은 실행 세션의 뒷단계(2.5 MCP 설치)와 멱등 체크가 바로 동작하도록
#   PATH에 먼저 반영한다. 기존에 brew cask로 설치된 맥은 감지 후 건너뜀(제거하지 않음).
# ------------------------------------------------------------
log "Claude Code CLI 설치 (공식 설치 스크립트)"
export PATH="$HOME/.local/bin:$PATH"
if have claude; then
  echo "  ✓ claude 이미 설치됨"
else
  curl -fsSL https://claude.ai/install.sh | bash || true
  # 성공 판정은 인스톨러 종료 코드가 아니라 바이너리 존재로 확인한다
  # (curl 실패 시 bash가 빈 입력으로 0 종료하는 false-success, 인스톨러가
  #  설치 후 부수 단계에서 비0 종료하는 false-failure 모두 방지)
  if have claude; then
    echo "  ✓ claude 설치 완료 (~/.local/bin/claude)"
  else
    echo "  ⚠ claude 설치 실패 → 건너뜀 (수동 설치: curl -fsSL https://claude.ai/install.sh | bash)"
  fi
fi

# ------------------------------------------------------------
# 2.5. Claude Code Figma 보조 플러그인
#   디자인 작업용 스킬을 설치한다. 기본 MCP 11개는 런타임 설치가 끝난 6.6단계에서
#   Claude Code에 직접 등록하므로 사설 플러그인 설치 여부에 의존하지 않는다.
# ------------------------------------------------------------
log "Claude Code Figma 보조 플러그인 설치 (기본 MCP 등록은 6.6단계)"

if have claude; then
  # 공식 마켓플레이스 등록 (이미 있으면 무시)
  claude plugin marketplace add anthropics/claude-plugins-official >/dev/null 2>&1 || true

  # 원격 OAuth 플러그인(figma): 설치는 자동, 로그인은 최초 1회 `/mcp`에서 수동
  #   ※ atlassian은 더 이상 OAuth 플러그인으로 설치하지 않는다(아래 토큰 방식으로 대체).
  for p in figma; do
    if claude plugin list 2>/dev/null | grep -q "${p}@claude-plugins-official"; then
      echo "  ✓ ${p} 플러그인 이미 설치됨"
    else
      claude plugin install "${p}@claude-plugins-official" --scope user >/dev/null 2>&1 \
        && echo "  ✓ ${p} 플러그인 설치 (최초 1회 /mcp 로그인 필요)" \
        || echo "  ⚠ ${p} 플러그인 설치 실패 → 건너뜀 (claude 로그인 후 재시도)"
    fi
  done

  # atlassian(jira): 예전엔 OAuth 플러그인이었으나 토큰 방식으로 전환 →
  #   예전 atlassian OAuth 플러그인은 정리하고 6.6단계에서 팀 토큰 방식으로 직접 등록한다.
  if claude plugin list 2>/dev/null | grep -q "atlassian@claude-plugins-official"; then
    claude plugin uninstall atlassian@claude-plugins-official >/dev/null 2>&1 \
      && echo "  · 기존 atlassian OAuth 플러그인 제거 (토큰 방식으로 전환)" \
      || echo "  ⚠ 기존 atlassian OAuth 플러그인 제거 실패 → 수동 제거 필요(claude plugin uninstall atlassian@claude-plugins-official)"
  fi

else
  echo "  ⚠ claude CLI가 없어 MCP 플러그인 설치를 건너뜁니다"
fi

# maestro CLI: 팀 표준 세팅에서 제외됨 → 더 이상 설치하지 않는다.
#   ※ pixel-loop 플러그인에 딸린 maestro MCP는 이 CLI가 있어야 뜨므로, 앞으로는 연결되지 않는다.
#     maestro가 꼭 필요한 사람은 직접 설치하면 된다(curl -Ls https://get.maestro.mobile.dev | bash).
#   예전 버전 스크립트로 세팅한 맥에는 아직 남아 있을 수 있는데, 공식 제거 수단이 없어
#   스크립트가 임의 경로를 지우지 않는다 — 위치만 알려주고 삭제는 본인 판단에 맡긴다.
if have maestro; then
  echo "  · maestro CLI가 아직 남아 있습니다 — 팀 표준에서 빠졌으니 필요 없으면 직접 지워 주세요:"
  echo "      rm -rf \"\$HOME/.maestro\"   (그리고 ~/.zshrc의 .maestro/bin PATH 줄 삭제)"
fi
# marionette_mcp / dart mcp-server 는 4단계(Dart 글로벌 패키지 / FVM)에서 설치됨

# flutter-mcp-toolkit (mcp_flutter): 팀 표준 세팅에서 제외됨 → 더 이상 설치하지 않는다.
#   예전 버전 스크립트로 세팅한 맥에는 아직 남아 있을 수 있어, 재실행하면 아래에서 정리된다.
#     · Claude 플러그인 / 마켓플레이스: 자동 제거 (없으면 조용히 건너뜀 — 멱등)
#     · CLI 바이너리: 공식 제거 수단이 없어 스크립트가 임의 경로를 지우지 않는다. 위치만 알려주고 삭제는 본인 판단에 맡긴다
#   ※ 실행 중인 Flutter 앱 조작은 marionette·dart MCP(4단계 설치)로 계속 가능하다
if have claude; then
  # 플러그인 id는 마켓플레이스 이름에 따라 달라져(예: @flutter-mcp-toolkit / @Arenukvern-mcp_flutter)
  # 고정 문자열로 찾지 않고 실제 목록에서 뽑아 쓴다.
  FMT_PLUGIN=$(claude plugin list 2>/dev/null | grep -o 'flutter-mcp-toolkit@[^ ]*' | head -1)
  if [[ -n "$FMT_PLUGIN" ]]; then
    claude plugin uninstall "$FMT_PLUGIN" >/dev/null 2>&1 \
      && echo "  · 기존 flutter-mcp-toolkit 플러그인 제거 (팀 표준 세팅에서 제외됨)" \
      || echo "  ⚠ flutter-mcp-toolkit 플러그인 제거 실패 → 수동 제거 필요(claude plugin uninstall $FMT_PLUGIN)"
  fi
  # 플러그인을 지워도 마켓플레이스 등록은 남으므로 함께 정리한다 (이 마켓플레이스는 이 도구 전용).
  FMT_MARKET=$(claude plugin marketplace list 2>/dev/null | grep -B1 'Arenukvern/mcp_flutter' | sed -n 's/.*❯ *//p' | head -1)
  if [[ -n "$FMT_MARKET" ]]; then
    claude plugin marketplace remove "$FMT_MARKET" >/dev/null 2>&1 \
      && echo "  · 기존 flutter-mcp-toolkit 마켓플레이스 등록 해제" \
      || echo "  ⚠ flutter-mcp-toolkit 마켓플레이스 해제 실패 → 수동 제거 필요(claude plugin marketplace remove $FMT_MARKET)"
  fi
fi
if have flutter-mcp-toolkit; then
  echo "  · flutter-mcp-toolkit CLI가 아직 남아 있습니다 — 팀 표준에서 빠졌으니 필요 없으면 직접 지워 주세요:"
  echo "      rm -f \"$(command -v flutter-mcp-toolkit)\""
fi

# ------------------------------------------------------------
# 2.6. 다른 AI 코딩 CLI (codex, antigravity(agy))
#   Claude Code와 나란히 터미널에서 쓰는 AI 코딩 에이전트 두 가지를 추가로 설치한다.
#     · codex (OpenAI): 공식 Homebrew cask로 설치. 바이너리는 `codex`. 최초 실행 시 ChatGPT 계정 로그인.
#     · agy   (Google Antigravity CLI): 은퇴한 Gemini CLI의 공식 후속 도구. 단일 Go 바이너리라
#             Claude Code와 똑같이 공식 설치 스크립트로 ~/.local/bin/agy 에 설치한다(node·python 불필요).
#             brew로도 받을 수 있으나 GUI 앱과 바이너리 충돌 사례가 있어 공식 스크립트를 쓴다.
#             최초 실행 시 Google 계정으로 로그인.
#   두 도구 모두 멱등(이미 있으면 건너뜀) · 실패 시 ⚠ 후 계속.
# ------------------------------------------------------------
log "다른 AI 코딩 CLI 설치 (codex, antigravity(agy))"

# codex (OpenAI) — 공식 Homebrew cask
if have codex; then
  echo "  ✓ codex 이미 설치됨"
else
  brew install --cask codex \
    && echo "  ✓ codex 설치 완료 (최초 실행 시 codex 로 ChatGPT 로그인)" \
    || echo "  ⚠ codex 설치 실패 → 건너뜀 (수동 설치: brew install --cask codex)"
fi

# agy (Google Antigravity CLI) — 공식 설치 스크립트 (Claude Code와 동일 패턴, ~/.local/bin)
#   같은 실행 세션의 아래 단계·검증에서 바로 잡히도록 PATH를 먼저 반영한다(section 2와 동일).
export PATH="$HOME/.local/bin:$PATH"
if have agy; then
  echo "  ✓ agy(antigravity) 이미 설치됨"
else
  curl -fsSL https://antigravity.google/cli/install.sh | bash || true
  # 성공 판정은 인스톨러 종료 코드가 아니라 바이너리 존재로 확인한다 (Claude Code와 동일 이유)
  if have agy; then
    echo "  ✓ agy(antigravity) 설치 완료 (~/.local/bin/agy, 최초 실행 시 agy 로 Google 로그인)"
  else
    echo "  ⚠ agy 설치 실패 → 건너뜀 (수동 설치: curl -fsSL https://antigravity.google/cli/install.sh | bash)"
  fi
fi

# ------------------------------------------------------------
# 2.7. Slack CLI (slack)
#   Slack 앱/워크플로 개발용 공식 CLI(slackapi/slack-cli). 공식 설치 스크립트가
#   바이너리를 ~/.slack에 내려받고 /usr/local/bin(쓰기 가능 시) 또는 ~/.local/bin에
#   심볼릭 링크를 건다 — claude/agy와 동일하게 성공 판정은 종료 코드가 아니라
#   바이너리 존재(have slack)로 확인한다. ~/.local/bin은 section 2에서 이미 PATH에 반영됨.
# ------------------------------------------------------------
log "Slack CLI 설치 (공식 설치 스크립트)"
if have slack; then
  echo "  ✓ slack 이미 설치됨"
else
  curl -fsSL https://downloads.slack-edge.com/slack-cli/install.sh | bash || true
  if have slack; then
    echo "  ✓ slack 설치 완료 (최초 사용 시 slack login 으로 워크스페이스 인증)"
  else
    echo "  ⚠ slack 설치 실패 → 건너뜀 (수동 설치: curl -fsSL https://downloads.slack-edge.com/slack-cli/install.sh | bash)"
  fi
fi

# ------------------------------------------------------------
# 3. CLI 도구 (go, pyenv, nvm, git 등)
# ------------------------------------------------------------
log "CLI 도구 설치 (go, pyenv, nvm, git, cocoapods, lefthook, cloudflared, terraform 등)"
# zsh-syntax-highlighting, direnv, openjdk@17: 기존 .zshrc에서 참조하는 도구들
# lefthook: 커밋·푸시 직전에 포맷/린트/테스트를 자동으로 돌려주는 Git 훅 관리자.
#   팀 레포에 lefthook.yml 이 있으면 이 CLI가 깔려 있어야 훅이 동작한다
#   (레포별로 최초 1회 `lefthook install` 필요 — 완료 안내 10번 참고).
# cloudflared: 내 컴퓨터의 개발 서버를 외부에서 접속할 수 있는 주소로 연결해 주는 Cloudflare 터널 도구.
FORMULAE=(go pyenv nvm git gh jq cocoapods fastlane awscli colima docker docker-compose zsh-syntax-highlighting direnv openjdk@17 lefthook cloudflared)
for f in "${FORMULAE[@]}"; do
  # 실패해도 멈추지 않는다 — 하나가 안 깔린다고 나머지까지 못 깔 이유가 없다.
  # (가드가 없으면 set -e 때문에 스크립트 전체가 여기서 종료된다)
  brew list "$f" >/dev/null 2>&1 && echo "  ✓ $f 이미 설치됨" \
    || brew install "$f" || echo "  ⚠ $f 설치 실패 → 건너뜀 (수동 설치: brew install $f)"
done

# terraform — 서버·네트워크 같은 인프라를 코드로 관리하는 도구.
#   Homebrew 기본 저장소의 terraform은 라이선스 변경 때문에 1.5.7에 멈춰 있어, 제작사(HashiCorp)
#   공식 tap에서 설치한다. 다른 도구와 달리 이미 있어도 재실행할 때마다 최신 버전으로 올린다.
TF_FORMULA="hashicorp/tap/terraform"
brew tap hashicorp/tap 2>/dev/null || true
brew trust hashicorp/tap 2>/dev/null || true
if brew list --formula --full-name 2>/dev/null | grep -qx "$TF_FORMULA"; then
  if brew upgrade "$TF_FORMULA"; then
    echo "  ✓ terraform 최신 버전 확인 완료"
  else
    echo "  ⚠ terraform 업데이트 실패 → 지금 버전 유지 (수동: brew upgrade $TF_FORMULA)"
  fi
elif brew list --formula terraform >/dev/null 2>&1; then
  # 기본 저장소의 옛 버전(1.5.7)과 공식 tap 버전은 함께 깔 수 없다.
  # 새 버전을 먼저 내려받아 두고, 성공했을 때만 옛 버전을 지우고 바꾼다.
  echo "  · 기본 저장소의 옛 terraform 발견 → HashiCorp 공식 최신 버전으로 교체합니다"
  if brew fetch "$TF_FORMULA" && brew uninstall --formula terraform && brew install "$TF_FORMULA"; then
    echo "  ✓ terraform 최신 버전으로 교체 완료"
  else
    echo "  ⚠ terraform 교체 실패 → 건너뜀 (수동: brew uninstall terraform 실행 후 brew install $TF_FORMULA)"
  fi
elif have terraform; then
  # tfenv 등 다른 방법으로 직접 관리하는 경우 — 건드리지 않는다.
  echo "  ✓ terraform 이미 설치됨 (다른 방법으로 관리 중이라 자동 업데이트는 하지 않습니다)"
else
  brew install "$TF_FORMULA" || echo "  ⚠ terraform 설치 실패 → 건너뜀 (수동 설치: brew install $TF_FORMULA)"
fi

# ------------------------------------------------------------
# 3.2. Git 전역 사용자 이메일 설정 (커밋 작성자 정보)
#   커밋에 기록될 회사 이메일을 입력받아 git config --global user.email에 저장한다.
#   이미 설정돼 있으면 그대로 두고 건너뜀(멱등).
#   파이프 실행(TTY 없음)이면 멈추지 않고 건너뜀(재실행 시 입력 가능).
# ------------------------------------------------------------
log "Git 사용자 이메일 설정 (git config --global user.email)"
GIT_EMAIL_CURRENT="$(git config --global user.email 2>/dev/null || true)"
if [[ -n "$GIT_EMAIL_CURRENT" ]]; then
  echo "  ✓ 이미 설정됨 ($GIT_EMAIL_CURRENT)"
elif [[ -t 0 ]]; then
  while true; do
    printf "  ✉️  커밋에 사용할 회사 이메일을 입력하세요 (예: cody@cocode.im) · 건너뛰려면 s 입력 후 Enter: "
    read -r git_email || git_email="s"
    if [[ "$git_email" == "s" || "$git_email" == "S" ]]; then
      echo "  ⚠ Git 이메일 설정 건너뜀 → 나중에 직접 실행: git config --global user.email <이메일>"
      break
    fi
    if [[ "$git_email" == *@* ]]; then
      git config --global user.email "$git_email"
      echo "  ✓ user.email 설정 완료 ($git_email)"
      break
    fi
    echo "  ✗ 이메일 형식이 아닙니다(@가 없음) — 다시 입력해 주세요."
  done
else
  echo "  ⚠ 비대화형 실행 → Git 이메일 설정 건너뜀. 직접 실행: git config --global user.email <이메일>"
fi

# ------------------------------------------------------------
# 3.3. 브라우저 번역 언어 자동 설정 (Chrome → 한국어)
#   chrome://settings/languages에서 매번
#   "Translate into this language: 한국어" + "Never translate: English"를 손으로
#   설정해야 하는 번거로움을 없앤다. Chromium 계열 브라우저는 이 값을 프로필
#   폴더의 Preferences(JSON) 파일에 저장하므로(translate.enabled·
#   translate_recent_target·translate_blocked_languages), jq로 미리 심어둔다.
#   브라우저가 실행 중이면 종료할 때 심어둔 값을 덮어쓸 수 있어 건너뛰고
#   경고만 남긴다. 프로필이 아직 없으면(최초 설치, 한 번도 실행 안 함) Default
#   프로필 폴더를 새로 만들어 심어둔다 — 최초 실행 때 이 파일을 그대로 읽는다.
#   macOS 개인정보 보호(TCC)가 터미널의 다른 앱 폴더 접근을 막으면 폴더를 만들거나 쓸 때
#   'Operation not permitted'로 실패한다. 편의 설정일 뿐이므로 경고만 남기고 계속 진행한다.
# ------------------------------------------------------------
log "브라우저 번역 언어 자동 설정 (Chrome →한국어로 자동 번역, 영어는 번역 안 함)"

set_translate_ko() {
  # $1: 사람이 읽는 이름, $2: 실행 중인지 확인할 프로세스명, $3: 프로필이 들어있는 상위 폴더
  local name="$1" proc="$2" profiles_dir="$3"
  local prefs="$profiles_dir/Default/Preferences"

  if ! have jq; then
    echo "  ⚠ jq 없음 → $name 번역 언어 자동 설정 건너뜀"
    return
  fi
  if pgrep -x "$proc" >/dev/null 2>&1; then
    echo "  ⚠ $name 실행 중 → 번역 언어 자동 설정 건너뜀 ($name 완전히 종료한 뒤 스크립트를 다시 실행하세요)"
    return
  fi

  # 여기서 실패를 처리하지 않으면 set -e 때문에 스크립트 전체가 멈춘다.
  if ! mkdir -p "$profiles_dir/Default" 2>/dev/null \
     || ! { [[ -f "$prefs" ]] || echo '{}' > "$prefs"; } 2>/dev/null; then
    echo "  ⚠ $name 설정 폴더에 쓸 수 없음 → 번역 언어 자동 설정 건너뜀 (나머지 설치는 계속합니다)"
    echo "    macOS가 터미널의 접근을 막은 경우: 시스템 설정 > 개인정보 보호 및 보안 > 전체 디스크 접근 권한에서"
    echo "    지금 쓰는 터미널 앱을 켜고 완전히 종료(⌘Q)했다 다시 연 뒤 재실행하거나, chrome://settings/languages 에서 직접 지정하세요"
    return 0
  fi

  local tmp
  tmp="$(mktemp)" || { echo "  ⚠ 임시 파일 생성 실패 → $name 번역 언어 자동 설정 건너뜀"; return 0; }
  if jq '.translate.enabled = true
         | .translate_recent_target = "ko"
         | .translate_blocked_languages = (((.translate_blocked_languages // []) + ["en"]) | unique)' \
       "$prefs" > "$tmp" 2>/dev/null && [[ -s "$tmp" ]] && mv "$tmp" "$prefs" 2>/dev/null; then
    echo "  ✓ $name 번역 언어 자동 설정 완료 (한국어로 번역, 영어는 번역 안 함)"
  else
    rm -f "$tmp"
    echo "  ⚠ $name 번역 언어 자동 설정 실패 → 건너뜀 (수동 설정: 브라우저의 언어 설정 페이지에서 직접 지정)"
  fi
}

set_translate_ko "Google Chrome" "Google Chrome" "$HOME/Library/Application Support/Google/Chrome"

# ------------------------------------------------------------
# 3.35. 로그인 준비 — 1Password CLI 먼저, 브라우저 로그인은 ego lite 에서
#   아래 GitHub(3.4)·AWS(3.6) 로그인은 1Password 를 쓰므로, 1Password CLI 연결을 먼저 마친다.
#   브라우저가 필요한 로그인은 ego lite(1단계 설치)에 1Password Nightly 확장(1.6단계 등록)까지
#   설치된 뒤에 연다 — 그래야 저장해 둔 계정 정보로 바로 로그인할 수 있다.
# ------------------------------------------------------------
log "로그인 준비 (1Password CLI)"
if ! have op; then
  echo "  ⚠ op(1password-cli) 미설치 → 1Password 로그인 확인 건너뜀 (brew install --cask 1password-cli 후 재실행)"
elif [[ -t 0 ]]; then
  while ! op_has_account; do
    print_1password_cli_guide
    printf "     설정을 마쳤으면 Enter(재확인) · 나중에 하려면 s 입력 후 Enter: "
    read -r op_ans || op_ans="s"
    if [[ "$op_ans" == "s" || "$op_ans" == "S" ]]; then break; fi
  done
  unset op_ans
fi
if have op; then
  if op_has_account; then
    echo "  ✓ 1Password CLI 연결됨"
  else
    echo "  ⚠ 1Password CLI 미연결 → 팀 토큰을 쓰는 로그인은 건너뛰거나 직접 로그인합니다"
  fi
fi

# 브라우저 로그인 직전에 한 번만 부른다. ego lite 와 확장이 준비되면 gh·aws 가 ego lite 를 열게 한다.
#   준비할 수 없거나 s 로 건너뛰면 기본 브라우저를 그대로 쓴다.
LOGIN_BROWSER_CHECKED=0
prepare_login_browser() {
  local ext="$HOME/Library/Application Support/Citro Labs/ego lite/Default/Extensions/$OP_EXT_ID" ans
  (( LOGIN_BROWSER_CHECKED )) && return 0
  LOGIN_BROWSER_CHECKED=1
  if [[ ! -d "/Applications/$EGO_LITE_APP" && ! -d "$HOME/Applications/$EGO_LITE_APP" ]]; then
    echo "  ⚠ ego lite 미설치 → 기본 브라우저로 로그인합니다"
    return 0
  fi
  open -a "ego lite" || true
  while [[ ! -d "$ext" ]]; do
    echo "  ⏸  ego lite 의 첫 설정을 마쳐 주세요. 1Password Nightly 확장은 ego lite 를 완전히 종료(⌘Q)했다"
    echo "     다시 켜면 설치됩니다 — 확인 창이 뜨면 '확장 사용'을 눌러 주세요."
    printf "     준비됐으면 Enter(재확인) · 기본 브라우저를 쓰려면 s 입력 후 Enter: "
    read -r ans || ans="s"
    if [[ "$ans" == "s" || "$ans" == "S" ]]; then
      echo "  ⚠ 확장 확인 건너뜀 → 기본 브라우저로 로그인합니다"
      return 0
    fi
    open -a "ego lite" || true
  done
  printf "  ⏸  ego lite 의 1Password 확장에 로그인한 뒤 Enter: "
  read -r ans || true
  export BROWSER='open -a "ego lite" %s'   # aws login 이 읽는다
  export GH_BROWSER='open -a "ego lite"'   # gh auth login 이 읽는다
}

# ------------------------------------------------------------
# 3.4. GitHub 인증 자동화 (1Password 팀 공용 토큰 → gh auth login)
#
#   [이 단계가 하는 일 — 비개발자용 설명]
#   coco-de 조직의 co-bricks·skills 레포는 비공개라서, 바로 아래 3.5단계(cocode-skills)와
#   4단계의 cob(co-bricks) 설치가 GitHub 로그인 없이는 실패한다. 예전에는 사람이 직접
#   'gh auth login'을 실행해야 했는데, 이 단계가 팀 공용 1Password 토큰으로 대신
#   로그인해준다 — ZenHub·Jira 토큰 자동 주입(8.5·8.6단계)과 같은 방식이다.
#
#   [동작 전제]
#   1) op(1password-cli) 설치 + 팀 계정 연결(TEAM_OP_ACCOUNT, 8.5단계와 공유) — 준비가
#      안 됐다면 8.5단계 안내를 먼저 따라 하면 이 단계도 함께 준비된다.
#   2) 1Password 팀 공용 항목: "API Token" 볼트 > "GitHub API Token" > credential 필드
#      (레포 최소 read 권한이면 충분한 Personal Access Token)
#
#   [멱등성]
#   'gh auth login'을 이미 마친 사람(수동이든 이 단계든)은 매번 다시 로그인하지 않고 건너뛴다.
#
#   [준비가 안 됐거나 실패해도]
#   ⚠ 후 계속 진행한다 — 아래 3.5단계와 4단계 cob 설치가 각자 gh 인증 상태를 다시 확인해
#   알맞게 건너뛰므로 전체 설치가 멈추지 않는다.
# ------------------------------------------------------------
log "GitHub 인증 자동화 (1Password → gh auth login)"
GITHUB_TOKEN_OP_REF="op://API Token/GitHub API Token/credential"  # 팀 공용 항목 경로 (토큰 값은 1Password에만 존재)
if have gh && gh auth status >/dev/null 2>&1; then
  echo "  ✓ gh 이미 인증됨 (건너뜀)"
elif have gh && op_has_account; then
  gh_token="$(op read --account "$TEAM_OP_ACCOUNT" "$GITHUB_TOKEN_OP_REF" 2>/dev/null </dev/null)" || gh_token=""
  if [[ -n "$gh_token" ]] \
     && printf '%s' "$gh_token" | gh auth login --hostname github.com --with-token >/dev/null 2>&1 \
     && gh auth setup-git >/dev/null 2>&1; then
    echo "  ✓ 1Password 토큰으로 gh 자동 로그인 완료 (git도 이 인증을 그대로 사용)"
  else
    echo "  ⚠ 1Password에서 GitHub 토큰을 읽지 못했습니다 → 건너뜀 (수동: gh auth login)"
    echo "     ※ 팀 공용 항목이 없다면 1Password 'API Token' 볼트에 'GitHub API Token'(credential 필드,"
    echo "       레포 read 권한 PAT)을 만들어 주세요."
  fi
  unset gh_token
else
  echo "  ⚠ gh 미설치 또는 1Password 계정 미연결 → GitHub 인증 건너뜀 (수동: gh auth login)"
fi

# 1Password 자동 로그인이 안 됐을 때의 대안 — 사람이 보고 있는 터미널이면 브라우저 로그인을 바로 이어서 한다.
#   s 를 입력하면 건너뛰고, 파이프 실행(TTY 없음)이면 묻지 않는다. 실패해도 경고 후 계속 진행한다.
if have gh && [[ -t 0 ]] && ! gh auth status >/dev/null 2>&1; then
  printf "  ⏸  브라우저로 GitHub에 로그인하려면 Enter · 건너뛰려면 s 입력 후 Enter: "
  read -r gh_ans || gh_ans="s"
  if [[ "$gh_ans" == "s" || "$gh_ans" == "S" ]]; then
    echo "  ⚠ GitHub 로그인 건너뜀 (수동: gh auth login → gh auth setup-git)"
  elif prepare_login_browser && gh auth login --hostname github.com --git-protocol https --web && gh auth setup-git; then
    echo "  ✓ gh 브라우저 로그인 완료 (git도 이 인증을 그대로 사용)"
  else
    echo "  ⚠ gh 브라우저 로그인 실패 → 건너뜀 (수동: gh auth login → gh auth setup-git)"
  fi
  unset gh_ans
fi

# ------------------------------------------------------------
# 3.5. cocode-skills 팀 플러그인 설치 (사설 레포 coco-de/skills)
#   marionette·dart·figma(serve)·dev-cycle·coui 등 cc-* 플러그인 번들을 설치한다.
#   private 레포라 `claude plugin marketplace add`가 안 되므로 팀 install.sh로 동기화.
#   전제: gh 인증(gh auth login) + jq(위 3단계에서 설치). rsync는 macOS 기본 제공.
#   바로 위 3.4단계가 1Password 토큰으로 gh 자동 로그인을 먼저 시도하므로, 보통은 이
#   단계에 오기 전에 이미 인증돼 있다. 3.4가 실패했거나 건너뛴 경우에만 아래 else로 빠진다.
# ------------------------------------------------------------
log "cocode-skills 팀 플러그인 설치 (coco-de/skills install.sh)"
if have gh && gh auth status >/dev/null 2>&1; then
  cs_installer="$(mktemp)"
  if gh api repos/coco-de/skills/contents/install.sh --jq '.content' 2>/dev/null \
       | base64 -d > "$cs_installer" && [[ -s "$cs_installer" ]]; then
    bash "$cs_installer" \
      && echo "  ✓ cocode-skills 팀 플러그인 설치 완료" \
      || echo "  ⚠ cocode-skills 설치 실패 → 건너뜀 (재시도: bash <(gh api repos/coco-de/skills/contents/install.sh --jq '.content' | base64 -d))"
  else
    echo "  ⚠ install.sh를 받지 못했습니다 (coco-de/skills 접근 권한 확인) → 건너뜀"
  fi
  rm -f "$cs_installer"
else
  echo "  ⚠ gh 인증 필요 → 위 3.4단계(1Password 자동 로그인) 확인 또는 'gh auth login' 수동 실행 후"
  echo "     재실행하면 cocode-skills 팀 플러그인이 설치됩니다"
fi

# ------------------------------------------------------------
# 3.6. AWS CLI 로그인 (aws login — 브라우저 로그인)
#
#   [이 단계가 하는 일 — 비개발자용 설명]
#   awscli는 설치만으로는 쓸 수 없고 내 AWS 계정으로 로그인해야 한다. `aws login` 은 브라우저에서
#   평소 AWS 콘솔에 들어가듯 로그인하면 잠깐만 유효한 임시 자격 증명을 받아 온다.
#   오래 쓰는 비밀 키(Access Key)를 만들거나 파일에 적어 둘 필요가 없다.
#   · 사람마다 계정이 달라 GitHub처럼 1Password 공용 토큰으로 대신하지 않는다.
#   · 기본 리전이 없으면 aws 가 직접 물어본다 (예: 서울은 ap-northeast-2).
#   · AWS CLI 2.32.0 이상이 필요하고, IAM 사용자라면 로그인 권한(SignInLocalDevelopmentAccess)이 있어야 한다.
#
#   [멱등성] 이미 쓸 수 있는 자격 증명(aws login·SSO·키)이 있으면 건너뛴다.
#   [건너뛰기] s 를 입력하거나 파이프 실행(TTY 없음)이면 건너뛴다. AWS를 안 쓰는 팀원은 s 를 누르면 된다.
# ------------------------------------------------------------
# 지금 자격 증명으로 AWS를 실제로 호출할 수 있는지 확인한다 (10단계 검증에서도 쓴다).
#   네트워크가 막혀도 오래 멈추지 않도록 시간 제한을 두고, EC2 서버용 자격 증명 탐색은 끈다.
aws_logged_in() {
  have aws && AWS_EC2_METADATA_DISABLED=true AWS_PAGER="" AWS_MAX_ATTEMPTS=1 \
    aws sts get-caller-identity --cli-connect-timeout 5 --cli-read-timeout 10 >/dev/null 2>&1 </dev/null
}

log "AWS CLI 로그인 (aws login)"
if ! have aws; then
  echo "  ⚠ awscli 미설치 → AWS 로그인 건너뜀 (3단계 설치 결과 확인 후 재실행)"
elif aws_logged_in; then
  echo "  ✓ AWS 이미 로그인됨 (건너뜀)"
elif [[ -t 0 ]]; then
  printf "  ⏸  브라우저로 AWS에 로그인하려면 Enter · AWS를 쓰지 않으면 s 입력 후 Enter: "
  read -r aws_ans || aws_ans="s"
  if [[ "$aws_ans" == "s" || "$aws_ans" == "S" ]]; then
    echo "  ⚠ AWS 로그인 건너뜀 (나중에 직접: aws login)"
  elif prepare_login_browser && aws login; then
    echo "  ✓ AWS 로그인 완료 (만료되면 다시: aws login)"
  else
    echo "  ⚠ AWS 로그인 실패 → 건너뜀 (수동: aws login · 'login' 명령이 없다고 나오면 먼저 brew upgrade awscli)"
  fi
  unset aws_ans
else
  echo "  ⚠ 비대화형 실행 → AWS 로그인 건너뜀 (수동: aws login)"
fi
unset BROWSER GH_BROWSER   # 로그인에만 ego lite 를 쓴다 — 이후 단계는 기본 브라우저 그대로

# ------------------------------------------------------------
# 4. Flutter/Dart 및 SDK 일괄 (하위 단계는 각 log 라인 참고)
#    4-a FVM+Flutter · 4-b Dart 글로벌 패키지 · 4-c gcloud·Firebase CLI · 4-d DCM · 4-e Android SDK/AVD
# ------------------------------------------------------------
# 4-a. FVM + 최신 안정판 Flutter 글로벌 설치
#   재실행하면 그 시점의 최신 안정판이 설치되고 기본 버전도 그 버전으로 바뀐다(예전 버전은 fvm 에 그대로 남는다).
log "FVM 설치 및 Flutter 최신 안정판 글로벌 설정"
# Flutter 공식 배포 목록에서 지금의 안정판 번호를 읽는다. 채널 이름(stable)이 아니라 번호로 설치하는 이유:
#   fvm 은 이미 받아 둔 stable 을 다시 받지 않아, 재실행해도 예전 버전에 머물기 때문이다.
FLUTTER_LATEST="$(curl -fsSL --max-time 30 "$FLUTTER_RELEASES_URL" 2>/dev/null \
  | jq -r '.current_release.stable as $h | first(.releases[] | select(.hash == $h and .channel == "stable") | .version)' 2>/dev/null || true)"
if [[ "$FLUTTER_LATEST" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  TEAM_FLUTTER_VERSION="$FLUTTER_LATEST"
  echo "  · 현재 최신 안정판: Flutter $TEAM_FLUTTER_VERSION"
else
  echo "  ⚠ Flutter 최신 버전 번호 조회 실패 → 안정판 채널(stable)로 설치합니다"
fi
# 최신 Homebrew는 서드파티 tap을 신뢰 등록(brew trust)해야 설치를 허용한다.
# (brew trust 명령이 없는 구버전 Homebrew에서는 그냥 건너뜀)
brew tap leoafarias/fvm 2>/dev/null || true
brew trust leoafarias/fvm 2>/dev/null || true
brew list fvm >/dev/null 2>&1 && echo "  ✓ fvm 이미 설치됨" || brew install fvm
yes | fvm install "$TEAM_FLUTTER_VERSION" \
  || echo "  ⚠ Flutter $TEAM_FLUTTER_VERSION 설치 실패 → 건너뜀 (수동 설치: fvm install $TEAM_FLUTTER_VERSION)"
yes | fvm global "$TEAM_FLUTTER_VERSION" --force 2>/dev/null || yes | fvm global "$TEAM_FLUTTER_VERSION" \
  || echo "  ⚠ Flutter $TEAM_FLUTTER_VERSION 글로벌 설정 실패 → 건너뜀 (수동 설정: fvm global $TEAM_FLUTTER_VERSION)"
export PATH="$HOME/fvm/default/bin:$PATH"

# 4-b. Dart 글로벌 패키지
#   본체(run_dart_packages_step)는 파일 앞부분에 정의돼 있다 — --dart-only 가 설치 단계를
#   건너뛰고 이 단계만 실행할 수 있어야 하기 때문이다 (9단계와 같은 이유).
run_dart_packages_step

# 4-c. Google Cloud CLI (gcloud)
log "Google Cloud CLI 설치"
if have gcloud; then
  echo "  ✓ gcloud 이미 설치됨"
else
  brew install --cask gcloud-cli 2>/dev/null || brew install --cask google-cloud-sdk || echo "  ⚠ gcloud 설치 실패 → 건너뜀"
fi

# 4-c-2. Firebase CLI (firebase) — Firebase 배포·에뮬레이터·프로젝트 설정 도구. flutterfire configure 도 이걸 쓴다.
#   구글 공식 설치 스크립트로 /usr/local/bin 에 설치한다(맥 암호를 물을 수 있다).
#   공식 실행 파일은 Intel용뿐이라 Apple Silicon 맥에서는 Rosetta 가 있어야 돌아간다.
#   Rosetta 가 없으면 여기서는 건너뛰고, 6.1단계에서 npm 으로 설치한다.
log "Firebase CLI 설치"
if have firebase; then
  echo "  ✓ firebase 이미 설치됨"
elif [[ "$(sysctl -n hw.optional.arm64 2>/dev/null)" == "1" ]] && ! arch -x86_64 /usr/bin/true 2>/dev/null; then
  echo "  · Rosetta가 없어 공식 실행 파일을 쓸 수 없습니다 → Node.js 설치 뒤 6.1단계에서 npm으로 설치합니다"
else
  curl -fsSL https://firebase.tools | bash || true
  hash -r 2>/dev/null || true
  # 공식 스크립트는 일부 실패에서도 성공으로 끝나므로, 명령이 실제로 있는지로 판단한다.
  have firebase && echo "  ✓ firebase 설치 완료 (최초 1회 firebase login 필요)" \
    || echo "  ⚠ firebase 설치 실패 → 6.1단계에서 npm으로 다시 시도합니다"
fi

# 4-d. DCM (Dart Code Metrics)
#   여기서는 dcm CLI 자체만 설치한다. CI/자동화 인증용 이메일+키(DCM_EMAIL·DCM_CI_KEY)는
#   ZenHub·Jira·Slang GPT 토큰처럼 1Password 팀 공용 항목에서 읽어 아래 8.8단계에서 주입한다.
log "DCM 설치"
# 서드파티 tap 신뢰 등록 — 없으면 최신 Homebrew가 "untrusted tap" 에러로 설치를 거부한다
brew tap CQLabs/dcm 2>/dev/null || true
brew trust CQLabs/dcm 2>/dev/null || true
brew list dcm >/dev/null 2>&1 && echo "  ✓ dcm 이미 설치됨" || yes | brew install dcm || echo "  ⚠ dcm 설치 실패 → 건너뜀"

# Android SDK 구성요소 (cmdline-tools, platform-tools, build-tools, platforms, NDK, 에뮬레이터, AVD)
# Android Studio(GUI)를 직접 실행해 SDK 설치 마법사를 거치지 않아도 되도록,
# brew의 cmdline-tools만으로 표준 SDK 위치($ANDROID_HOME)에 필요한 구성요소를 전부 설치한다.
# 4-e. Android SDK 구성요소
log "Android SDK 구성요소 설치 (cmdline-tools, platform-tools, build-tools, platforms, NDK, AVD)"

export ANDROID_HOME="$HOME/Library/Android/sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
mkdir -p "$ANDROID_HOME"

# sdkmanager 실행에는 JDK가 필요 (openjdk@17은 위 3단계에서 설치됨)
JAVA_HOME="$(brew --prefix openjdk@17)/libexec/openjdk.jdk/Contents/Home"
export JAVA_HOME
export PATH="$JAVA_HOME/bin:$PATH"

brew list --cask android-commandlinetools >/dev/null 2>&1 && echo "  ✓ android-commandlinetools 이미 설치됨" || \
  brew install --cask android-commandlinetools || echo "  ⚠ android-commandlinetools 설치 실패 → 건너뜀"

# brew의 cmdline-tools는 구버전인 데다, avdmanager가 심볼릭 링크를 끝까지 따라가 brew 설치
# 경로를 SDK 루트로 인식하기 때문에 $ANDROID_HOME에 설치한 시스템 이미지를 찾지 못한다
# (AVD 생성이 "Package path is not valid"로 실패하던 원인).
# 그래서 brew 것은 부트스트랩으로만 쓰고, 최신 cmdline-tools를 $ANDROID_HOME 안에 정식 설치한다.
BREW_SDKMANAGER="$(brew --prefix)/share/android-commandlinetools/cmdline-tools/latest/bin/sdkmanager"
# 이전 버전 스크립트가 만들어 둔 심볼릭 링크가 있으면 정식 설치를 위해 제거
[[ -L "$ANDROID_HOME/cmdline-tools/latest" ]] && rm "$ANDROID_HOME/cmdline-tools/latest"
if [[ -x "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" ]]; then
  echo "  ✓ cmdline-tools 이미 설치됨 ($ANDROID_HOME/cmdline-tools/latest)"
elif [[ -x "$BREW_SDKMANAGER" ]]; then
  yes | "$BREW_SDKMANAGER" --sdk_root="$ANDROID_HOME" --licenses >/dev/null 2>&1 || true
  yes | "$BREW_SDKMANAGER" --sdk_root="$ANDROID_HOME" "cmdline-tools;latest" \
    || echo "  ⚠ cmdline-tools 설치 실패 → 건너뜀"
fi

SDKMANAGER="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
AVDMANAGER="$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager"
# 정식 설치가 실패했다면 brew 버전으로라도 SDK 구성요소 설치는 계속 진행
if [[ ! -x "$SDKMANAGER" && -x "$BREW_SDKMANAGER" ]]; then
  SDKMANAGER="$BREW_SDKMANAGER"
  AVDMANAGER="$(dirname "$BREW_SDKMANAGER")/avdmanager"
fi

if [[ -x "$SDKMANAGER" ]]; then
  yes | "$SDKMANAGER" --sdk_root="$ANDROID_HOME" --licenses >/dev/null 2>&1 || true

  # 최신 안정 버전 자동 탐지 (프리뷰 채널 제외) — pyenv 최신 버전 탐지와 동일한 방식
  SDK_LIST="$("$SDKMANAGER" --sdk_root="$ANDROID_HOME" --list 2>/dev/null)" || true
  LATEST_PLATFORM=$(echo "$SDK_LIST" | grep -oE '^[[:space:]]*platforms;android-[0-9]+' | tr -d ' ' | sort -t'-' -k2 -n | tail -1)
  LATEST_BUILD_TOOLS=$(echo "$SDK_LIST" | grep -oE '^[[:space:]]*build-tools;[0-9]+\.[0-9]+\.[0-9]+' | tr -d ' ' | sort -t';' -k2 -V | tail -1)

  # NDK는 sdkmanager 목록의 '최신'이 아니라 Flutter가 요구하는 버전으로 고정한다.
  # (목록 최신값은 r30-beta 같은 프리뷰라 Flutter 빌드의 android.ndkVersion과 어긋나
  #  Gradle NDK 불일치를 유발한다. Flutter SDK에 박힌 핀 값을 그대로 사용한다.)
  FLUTTER_ROOT="$(cd "$(dirname "$(command -v flutter 2>/dev/null)")/.." 2>/dev/null && pwd)"
  FLUTTER_NDK="$(grep -oE "ndkVersion = '[0-9.]+'" "$FLUTTER_ROOT/packages/flutter_tools/lib/src/android/gradle_utils.dart" 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)"
  if [[ -n "$FLUTTER_NDK" ]]; then
    LATEST_NDK="ndk;$FLUTTER_NDK"
    echo "  · NDK: Flutter 요구 버전 사용 → $LATEST_NDK"
  else
    LATEST_NDK="ndk;28.2.13676358"
    echo "  ⚠ Flutter NDK 핀을 못 읽어 기본값 사용: $LATEST_NDK"
  fi

  ARCH_ABI="arm64-v8a"
  [[ "$(uname -m)" == "x86_64" ]] && ARCH_ABI="x86_64"
  # 에뮬레이터 시스템 이미지는 최신 platform보다 늦게 배포되기도 한다(예: android-37 platform은 있지만
  # 이미지는 미출시). 최신 platform 번호를 그대로 쓰면 없는 이미지를 받으려다 AVD 생성까지 실패하므로,
  # '실제로 존재하는' google_apis 이미지 중 가장 최신 API 버전을 골라 사용한다.
  IMAGE_API=$(echo "$SDK_LIST" | grep -oE "system-images;android-[0-9]+;google_apis;${ARCH_ABI}" \
    | sed -E 's/system-images;android-([0-9]+).*/\1/' | sort -n | tail -1)
  SYSTEM_IMAGE=""
  [[ -n "$IMAGE_API" ]] && SYSTEM_IMAGE="system-images;android-${IMAGE_API};google_apis;${ARCH_ABI}"

  PACKAGES=("platform-tools" "emulator")
  [[ -n "$LATEST_BUILD_TOOLS" ]] && PACKAGES+=("$LATEST_BUILD_TOOLS")
  [[ -n "$LATEST_PLATFORM" ]] && PACKAGES+=("$LATEST_PLATFORM")
  [[ -n "$SYSTEM_IMAGE" ]] && PACKAGES+=("$SYSTEM_IMAGE")
  [[ -n "$LATEST_NDK" ]] && PACKAGES+=("$LATEST_NDK")

  echo "  설치할 패키지: ${PACKAGES[*]}"
  # 패키지를 하나씩 설치해, 한 패키지가 실패해도 나머지 설치는 계속 진행되게 한다
  for PKG in "${PACKAGES[@]}"; do
    yes | "$SDKMANAGER" --sdk_root="$ANDROID_HOME" "$PKG" \
      || echo "  ⚠ $PKG 설치 실패 → 건너뜀"
  done

  # ANDROID_NDK_HOME은 실제 설치된 디스크 경로 기준으로 잡는다 (요구 버전 우선, 없으면 설치된 것 사용)
  WANT_NDK="${LATEST_NDK#ndk;}"
  if [[ -d "$ANDROID_HOME/ndk/$WANT_NDK" ]]; then
    export ANDROID_NDK_HOME="$ANDROID_HOME/ndk/$WANT_NDK"
  elif ls -d "$ANDROID_HOME"/ndk/*/ >/dev/null 2>&1; then
    ANDROID_NDK_HOME="$(ls -d "$ANDROID_HOME"/ndk/*/ | sort -V | tail -1)"
    export ANDROID_NDK_HOME="${ANDROID_NDK_HOME%/}"
  fi

  # AVD 생성 (이미 있으면 건너뜀) — 이름은 실제 설치한 시스템 이미지의 API 버전을 따른다
  if [[ -x "$AVDMANAGER" && -n "$SYSTEM_IMAGE" ]]; then
    AVD_NAME="Pixel_6_API_${IMAGE_API}"
    if "$AVDMANAGER" list avd 2>/dev/null | grep -q "$AVD_NAME"; then
      echo "  ✓ AVD($AVD_NAME) 이미 존재"
    else
      echo "no" | "$AVDMANAGER" create avd -n "$AVD_NAME" -k "$SYSTEM_IMAGE" -d pixel_6 \
        || echo "  ⚠ AVD 생성 실패 → 건너뜀 (Android Studio Device Manager에서 수동 생성 가능)"
    fi
  elif [[ -x "$AVDMANAGER" ]]; then
    echo "  ⚠ ${ARCH_ABI}용 google_apis 시스템 이미지를 찾지 못해 AVD 생성을 건너뜁니다"
  fi
else
  echo "  ⚠ sdkmanager를 찾을 수 없어 Android SDK 구성요소 설치를 건너뜁니다"
fi

# ------------------------------------------------------------
# 5. Python (pyenv로 최신 3.x)
# ------------------------------------------------------------
log "Python 최신 3.x 설치 (pyenv)"
export PYENV_ROOT="$HOME/.pyenv"
export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init -)" 2>/dev/null || true
LATEST_PY=$(pyenv install --list | grep -E '^\s*3\.[0-9]+\.[0-9]+$' | tail -1 | tr -d ' ')
pyenv versions --bare | grep -qx "$LATEST_PY" && echo "  ✓ Python $LATEST_PY 이미 설치됨" \
  || pyenv install "$LATEST_PY" || echo "  ⚠ Python $LATEST_PY 설치 실패 → 건너뜀 (수동 설치: pyenv install $LATEST_PY)"
pyenv global "$LATEST_PY" || echo "  ⚠ Python 기본 버전 지정 실패 → 건너뜀 (수동 설정: pyenv global $LATEST_PY)"

# ------------------------------------------------------------
# 6. Node.js (nvm으로 LTS, npm 포함)
# ------------------------------------------------------------
log "Node.js LTS 설치 (nvm, npm 포함)"
export NVM_DIR="$HOME/.nvm"
mkdir -p "$NVM_DIR"
# nvm이 안 깔렸으면(3단계 실패) 여기서 멈추지 말고 6단계 전체를 건너뛴다.
# shellcheck disable=SC1091
if source "$(brew --prefix nvm)/nvm.sh" 2>/dev/null; then
  nvm install --lts || echo "  ⚠ Node.js LTS 설치 실패 → 건너뜀 (수동 설치: nvm install --lts)"
  nvm alias default 'lts/*' || echo "  ⚠ Node.js 기본 버전 지정 실패 → 건너뜀 (수동 설정: nvm alias default 'lts/*')"
else
  echo "  ⚠ nvm을 불러오지 못했습니다 → Node.js 설치 건너뜀 (3단계에서 nvm 설치가 실패했을 수 있습니다)"
fi

# 6.1. Firebase CLI 재시도 — 4-c-2단계에서 공식 스크립트로 못 깐 경우에만 npm 으로 설치한다.
if ! have firebase; then
  log "Firebase CLI 설치 (npm으로 다시 시도)"
  if have npm; then
    npm install -g firebase-tools || echo "  ⚠ firebase 설치 실패 → 건너뜀 (수동 설치: npm install -g firebase-tools)"
  else
    echo "  ⚠ npm 없음 → firebase 설치 건너뜀 (6단계 확인 후 재실행)"
  fi
fi

# ------------------------------------------------------------
# 6.5. Claude Code 상태줄(statusline) — ccstatusline → Awesome CC Statusline(small)
#   1차: ccstatusline은 모델·세션 비용·컨텍스트 사용량·git 상태까지 보여주는
#   대화형 TUI 도구다(Node.js 기반, npx로 그때그때 실행 — 별도 설치 불필요:
#   https://github.com/sirmalloc/ccstatusline). 대화형이라 이 스크립트가 값을
#   자동으로 채워 넣을 수 없어, stdin을 막고 한 번 시도만 해 본다(실패해도 무해).
#   2차: 대화형이라 위 시도는 거의 항상 등록에 실패한다 — 그 경우 Awesome CC
#   Statusline을 size=small로 완전 비대화형 설치한다
#   (https://github.com/AwesomeJun/CC-statusline). 크기를 인자로 넘기면 프롬프트
#   없이 바로 ~/.claude/settings.json에 등록된다. jq 의존성은 3단계(CLI 도구)에서
#   이미 설치돼 있다.
#   두 도구 모두 같은 statusLine 키를 쓰므로, 나중에 다른 크기/도구로 바꾸고
#   싶으면 ~/.claude/settings.json의 statusLine 키를 지우고 원하는 쪽을 다시
#   실행하면 된다.
#   ※ 둘 다 node/네트워크가 필요하므로 6단계(Node.js) 바로 뒤에 둔다.
# ------------------------------------------------------------
log "Claude Code 상태줄 확인 (ccstatusline 시도 → 실패 시 Awesome CC Statusline(small)로 자동 대체)"

if grep -q '"statusLine"' "$HOME/.claude/settings.json" 2>/dev/null; then
  echo "  ✓ 상태줄 이미 등록됨 (~/.claude/settings.json)"
else
  npx -y ccstatusline@latest </dev/null >/dev/null 2>&1 || true
  if grep -q '"statusLine"' "$HOME/.claude/settings.json" 2>/dev/null; then
    echo "  ✓ 상태줄 등록 완료 (ccstatusline, ~/.claude/settings.json — Claude Code에서 바로 적용)"
  else
    echo "  ↳ ccstatusline은 대화형 TUI라 자동 등록되지 않음 → Awesome CC Statusline(small)로 자동 설치 시도"
    if curl -fsSL https://raw.githubusercontent.com/AwesomeJun/CC-statusline/main/install.sh 2>/dev/null | bash -s -- small >/dev/null 2>&1; then
      echo "  ✓ 상태줄 등록 완료 (Awesome CC Statusline, size: small — ~/.claude/settings.json)"
    else
      echo "  ⚠ 상태줄 자동 등록 실패 → 사람이 직접 설정해야 합니다 (수동 설정: npx -y ccstatusline@latest 또는 curl -fsSL https://raw.githubusercontent.com/AwesomeJun/CC-statusline/main/install.sh | bash -s -- small, 아래 '다음 단계' 참고)"
    fi
  fi
fi

# ------------------------------------------------------------
# 6.6. Claude Code 기본 MCP
#   기본 11개: cob, dart, figma, marionette, atlassian, mobbin, slack, zenhub,
#              law-mcp, chrome-devtools, playwright
#   chrome-devtools는 윈도우·리눅스와 똑같이 별도 Chrome을 실행한다
#   (예전 스크립트가 저장한 Dia 연결 설정은 재실행하면 이 값으로 바뀐다).
#   로컬 실행 파일은 4단계(Dart)·6단계(Node)에서 준비한다. Figma·Mobbin은 OAuth,
#   Atlassian·Slack·ZenHub는 8.5~8.9단계에서 주입하는 팀 공용 토큰으로 인증한다.
#   law-mcp(법제처 법령 조회)는 인증이 없는 읽기 전용 서버라 준비할 것이 없다.
#   설정을 백업 후 병합한다. 토큰 값 대신 환경변수
#   참조 문법을 저장하며, 등록 확인과 실제 연결·인증 확인은 구분한다.
# ------------------------------------------------------------
log "6.6. Claude Code 기본 MCP 11개 등록"
if have jq; then
  # 따옴표로 감싼 heredoc: ${VAR}를 지금 확장하지 않고 글자 그대로 저장한다.
  MCP_DEFAULTS=$(cat <<'MCP_JSON'
{
  "cob": {"type":"stdio","command":"dart","args":["pub","global","run","cob:cob_mcp"]},
  "dart": {"type":"stdio","command":"dart","args":["mcp-server"]},
  "figma": {"type":"http","url":"https://mcp.figma.com/mcp"},
  "marionette": {"type":"stdio","command":"dart","args":["pub","global","run","marionette_mcp:marionette_mcp"]},
  "atlassian": {"type":"stdio","command":"docker","args":["run","--rm","-i","-e","JIRA_URL","-e","JIRA_USERNAME","-e","JIRA_API_TOKEN","ghcr.io/sooperset/mcp-atlassian:latest","--transport","stdio"],"env":{"JIRA_URL":"https://laputa.atlassian.net","JIRA_USERNAME":"dev@cocode.im","JIRA_API_TOKEN":"${JIRA_API_TOKEN}"}},
  "mobbin": {"type":"http","url":"https://api.mobbin.com/mcp"},
  "slack": {"type":"stdio","command":"npx","args":["-y","@modelcontextprotocol/server-slack"],"env":{"SLACK_TEAM_ID":"${SLACK_TEAM_ID}","SLACK_BOT_TOKEN":"${SLACK_BOT_TOKEN}"}},
  "zenhub": {"type":"http","url":"https://api.zenhub.com/mcp","headers":{"Authorization":"${ZENHUB_API_TOKEN}","X-zh-workspace":"69ae742925c359000f5acf14"}},
  "law-mcp": {"type":"http","url":"https://www.law.go.kr/lawmcp"},
  "chrome-devtools": {"type":"stdio","command":"npx","args":["-y","chrome-devtools-mcp@latest"]},
  "playwright": {"type":"stdio","command":"npx","args":["-y","@playwright/mcp@latest","--browser","chrome"]}
}
MCP_JSON
  )
  mcp_config="$HOME/.claude.json"
  if [[ -f "$mcp_config" ]] && ! jq -e \
    'type == "object" and ((.mcpServers // {}) | type == "object")' "$mcp_config" >/dev/null 2>&1; then
    echo "  ⚠ $mcp_config 형식 확인 필요 → 원본을 유지합니다 (JSON 주석·문법 확인 후 재실행)"
  elif [[ -f "$mcp_config" && ! -f "$mcp_config.bak" ]] && ! cp -p "$mcp_config" "$mcp_config.bak"; then
    echo "  ⚠ claude 설정 백업 실패 → 건너뜀"
  elif ! mcp_tmp=$(mktemp "$mcp_config.tmp.XXXXXX"); then
    echo "  ⚠ claude 임시 파일 생성 실패 → 건너뜀"
  else
    mcp_source="$mcp_config"
    [[ -f "$mcp_source" ]] || mcp_source=/dev/null
    if jq -s --argjson defaults "$MCP_DEFAULTS" '
      (.[0] // {})
      | .mcpServers = ((.mcpServers // {}) + $defaults)
      | if (.mcpServers["mcp-atlassian"].command == "docker"
            and (((.mcpServers["mcp-atlassian"].args // []) | index("ghcr.io/sooperset/mcp-atlassian:latest")) != null))
        then del(.mcpServers["mcp-atlassian"]) else . end
      ' "$mcp_source" > "$mcp_tmp" && mv "$mcp_tmp" "$mcp_config"; then
      echo "  ✓ claude 기본 MCP 11개 등록/갱신 (기존 설정 병합)"
    else
      rm -f "$mcp_tmp"
      echo "  ⚠ claude MCP 설정 저장 실패 → 건너뜀"
    fi
  fi
  unset MCP_DEFAULTS
else
  echo "  ⚠ jq 없음 → 기본 MCP 등록 건너뜀 (수동: brew install jq 후 재실행)"
fi
echo "  · 새 터미널에서 Claude Code를 재시작한 뒤 /mcp 로 확인하세요"

# ------------------------------------------------------------
# 6.7. Trail-code(trail) — AI 에이전트용 코드베이스 지도 CLI (옛 이름 graft)
#   레포의 코드를 읽어 '어디에 뭐가 있고 누가 누구를 부르는지' 지도를 만들어 두고,
#   Claude Code·Codex 같은 에이전트가 파일을 덜 뒤지고 바로 찾게 해 준다
#   (https://github.com/trailhq/Trail-Code · npm 패키지 @trailhq/trail-code).
#   이 단계는 'CLI 설치 + 사용 통계 끄기'까지만 한다. 레포에 연결하는 `trail init` 은
#   스크립트가 대신 돌리지 않는다 — 사용자 설정 파일(.claude 등)을 고치고, 내 Claude 메모·
#   과거 대화를 읽어 팀 공유용 학습(.trail/learnings/)으로 저장할 수 있어서, 쓸지 말지는
#   레포마다 사람이 정한다(아래 '다음 단계' 참고).
#   - Node 22.3 이상(또는 20.16 이상) 필요 → 6단계 nvm LTS가 만족한다. npm 설치 뒤의
#     postinstall 스크립트는 npm 버전에 따라 보류될 수 있어, 성공 여부는 trail 명령이
#     있는지로만 판단한다.
#   - 새 패키지는 trail 명령만 제공한다(옛 graft 명령은 없다).
#   - 설치 순간에 '설치됨' 이벤트가 나갈 수 있어 DO_NOT_TRACK=1 을 붙여 설치하고, 이어서
#     trail telemetry disable 로 사용 통계를 끈다(이 기기에 저장돼 이후에도 유지).
#     하루 한 번 새 버전이 있는지 npm에 묻는 확인은 남는다.
# ------------------------------------------------------------
log "6.7. Trail-code(trail) 설치 + 사용 통계 끄기 (AI 에이전트용 코드베이스 지도)"
if have trail; then
  echo "  ✓ trail 이미 설치됨"
elif have npm; then
  DO_NOT_TRACK=1 npm install -g @trailhq/trail-code || echo "  ⚠ Trail-code 설치 실패 → 건너뜀 (수동: DO_NOT_TRACK=1 npm install -g @trailhq/trail-code)"
else
  echo "  ⚠ npm 없음 → Trail-code 설치 건너뜀 (6단계 확인 후 재실행)"
fi
if have trail; then
  DO_NOT_TRACK=1 trail telemetry disable >/dev/null 2>&1 \
    && echo "  ✓ trail 사용 통계 꺼짐 (확인: trail telemetry status)" \
    || echo "  ⚠ trail 사용 통계 끄기 실패 → 건너뜀 (수동: trail telemetry disable)"
fi

# ------------------------------------------------------------
# 7. oh-my-zsh + powerlevel10k + 플러그인
# ------------------------------------------------------------
log "oh-my-zsh 설치"
if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
  RUNZSH=no KEEP_ZSHRC=yes sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" \
    || echo "  ⚠ oh-my-zsh 설치 실패 → 건너뜀 (테마·플러그인도 함께 건너뛸 수 있습니다)"
else
  echo "  ✓ oh-my-zsh 이미 설치됨"
fi

ZSH_CUSTOM="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"

log "powerlevel10k + 플러그인 설치"
[[ -d "$ZSH_CUSTOM/themes/powerlevel10k" ]] || \
  git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$ZSH_CUSTOM/themes/powerlevel10k" \
  || echo "  ⚠ powerlevel10k 내려받기 실패 → 건너뜀 (프롬프트 테마가 적용되지 않습니다)"
[[ -d "$ZSH_CUSTOM/plugins/zsh-autosuggestions" ]] || \
  git clone --depth=1 https://github.com/zsh-users/zsh-autosuggestions "$ZSH_CUSTOM/plugins/zsh-autosuggestions" \
  || echo "  ⚠ zsh-autosuggestions 내려받기 실패 → 건너뜀"
[[ -d "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" ]] || \
  git clone --depth=1 https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting" \
  || echo "  ⚠ zsh-syntax-highlighting 내려받기 실패 → 건너뜀"
# 기존 .zshrc가 ~/powerlevel10k 를 직접 source 하므로 동일 경로에도 clone
[[ -d "$HOME/powerlevel10k" ]] || \
  git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$HOME/powerlevel10k" \
  || echo "  ⚠ ~/powerlevel10k 내려받기 실패 → 건너뜀 (기존 .zshrc가 이 경로를 참조할 때만 필요)"

# p10k 권장 폰트 (MesloLGS NF)
brew install --cask font-meslo-lg-nerd-font 2>/dev/null || true
register_fonts "MesloLGS" || echo "  ⚠ MesloLGS 폰트 등록 실패 → 건너뜀 (수동: 서체 관리자 앱에서 ~/Library/Fonts 의 MesloLGS 파일 추가)"

# ------------------------------------------------------------
# 7.5. Terminal.app 프로필 폰트 자동 적용
#   위에서 설치한 MesloLGS Nerd Font는 "설치"만으로는 powerlevel10k 아이콘이 제대로
#   보이지 않는다 — 터미널 앱이 실제로 그 폰트를 쓰도록 프로필에서 선택해야 한다.
#   macOS 기본 Terminal.app은 AppleScript로 기본/시작 프로필 폰트를 자동 지정할 수 있어
#   여기서 대신 처리한다(폰트 파일에서 PostScript 이름을 직접 추출해 로케일 영향을 받지
#   않는다). 고정폭 렌더링이 중요한 터미널 용도라 "Mono" 변형을 우선한다.
#   iTerm2 등 다른 터미널 앱은 자동화 대상이 아니라 계속 수동 설정이 필요하다.
#   (Terminal.app을 새로 띄우면 다른 터미널에서 실행 중이어도 원치 않는 창이 열릴 수 있어,
#   현재 실행 터미널이 Terminal.app일 때만 시도한다.)
#   Terminal.app 은 못 찾는 글꼴 이름을 오류 없이 무시하므로, 적용한 뒤 다시 읽어 확인한다.
# ------------------------------------------------------------
# $1 글꼴을 기본·시작 프로필과 지금 창에 지정하고, 실제로 적용된 기본 프로필 글꼴을 출력한다.
apply_terminal_font() {
  osascript - "$1" 2>/dev/null <<'APPLESCRIPT'
on run argv
  set fontName to item 1 of argv
  tell application "Terminal"
    set font name of default settings to fontName
    set font name of startup settings to fontName
    try
      set font name of current settings of selected tab of front window to fontName
    end try
    return font name of default settings
  end tell
end run
APPLESCRIPT
}

log "Terminal.app 프로필 폰트 자동 적용 (MesloLGS NF)"
if [[ "$TERM_PROGRAM" != "Apple_Terminal" ]]; then
  echo "  · Terminal.app이 아닌 터미널(${TERM_PROGRAM:-미확인})에서 실행 중 → 자동 적용 건너뜀 (해당 터미널 앱 환경설정에서 폰트를 MesloLGS NF로 직접 변경해주세요)"
else
  MESLO_FONT_FILE="$(find "$HOME/Library/Fonts" /Library/Fonts -maxdepth 1 -iname '*MesloLGS*Mono*Regular*.ttf' 2>/dev/null | head -1)"
  [[ -z "$MESLO_FONT_FILE" ]] && \
    MESLO_FONT_FILE="$(find "$HOME/Library/Fonts" /Library/Fonts -maxdepth 1 -iname '*MesloLGS*Regular*.ttf' 2>/dev/null | head -1)"
  MESLO_PS_NAME=""
  [[ -n "$MESLO_FONT_FILE" ]] && \
    MESLO_PS_NAME="$(strings "$MESLO_FONT_FILE" 2>/dev/null | grep -E '^[A-Za-z0-9]+-Regular$' | head -1)"

  if [[ -z "$MESLO_PS_NAME" ]]; then
    echo "  ⚠ MesloLGS 폰트 파일을 찾지 못함 → 자동 적용 건너뜀 (Terminal 환경설정 > 프로필 > 폰트를 MesloLGS NF로 직접 변경)"
  elif [[ "$(apply_terminal_font "$MESLO_PS_NAME")" == "$MESLO_PS_NAME" ]]; then
    echo "  ✓ Terminal.app 프로필 폰트를 ${MESLO_PS_NAME}로 자동 적용 (새 창부터 적용되며, 지금 이 창도 즉시 반영됩니다)"
  else
    echo "  ⚠ Terminal.app 폰트 자동 적용 실패 → 건너뜀 (Terminal 을 완전히 종료했다 다시 켠 뒤 재실행하거나, 설정 > 프로필 > 폰트를 MesloLGS NF로 직접 변경)"
  fi
fi

# ------------------------------------------------------------
# 8. ~/.zshrc / ~/.p10k.zsh 반영
#    - 스크립트 옆에 기존 맥의 .zshrc/.p10k.zsh가 있으면 그대로 복사
#    - 옆에 둘 다 없었다면 0.5단계가 레포에서 받아둔 것을 복사 (DOTFILE_DIR가 그쪽을 가리킴)
#    - 그것도 없으면 아래 기본 설정 생성
# ------------------------------------------------------------
log "~/.zshrc 설정"

if copy_dotfile "$DOTFILE_DIR/.p10k.zsh" "$HOME/.p10k.zsh" ".p10k.zsh"; then
  :   # copy_dotfile이 결과 메시지를 직접 출력한다
elif [[ ! -f "$HOME/.p10k.zsh" ]]; then
  # 기존 맥에서 .p10k.zsh를 가져오지 않은 새 맥: powerlevel10k 기본 설정을 복사한다.
  # 이게 없으면 새 셸마다 설정 마법사(p10k configure)가 떠서 "세팅이 정상적이지 않게" 보인다.
  P10K_DEFAULT="$ZSH_CUSTOM/themes/powerlevel10k/config/p10k-lean.zsh"
  if [[ -f "$P10K_DEFAULT" ]]; then
    cp "$P10K_DEFAULT" "$HOME/.p10k.zsh"
    echo "  ✓ 기본 .p10k.zsh 생성 완료 (p10k-lean, 설정 마법사 생략)"
  else
    echo "  ⚠ p10k 기본 설정 템플릿을 찾지 못함 — 새 셸에서 'p10k configure' 직접 실행 필요"
  fi
fi

if [[ -f "$DOTFILE_DIR/.zshrc" ]]; then
  # 원본과 대상이 같은 파일이면 복사도 백업도 하지 않는다 — 자기 자신을 자기 위에 복사하면
  # cp가 오류로 끝나고 set -e에 걸려 스크립트가 여기서 멈춰버린다.
  # (아래 호환 패치는 어느 경우든 그대로 적용한다 — 모두 멱등이라 두 번 걸려도 안전하다)
  if [[ "$DOTFILE_DIR/.zshrc" -ef "$HOME/.zshrc" ]]; then
    echo "  ✓ .zshrc 이미 제자리에 있음 (복사 생략)"
  else
    [[ -f "$HOME/.zshrc" ]] && cp "$HOME/.zshrc" "$HOME/.zshrc.backup.$(date +%Y%m%d%H%M%S)"
    cp "$DOTFILE_DIR/.zshrc" "$HOME/.zshrc"
  fi
  # --- 새 맥 호환 패치 ---
  # JAVA_HOME: 버전 하드코딩 경로 → 설치돼 있을 때만 잡도록 교체
  #   openjdk@17 이 아직 안 깔린 맥에서 셸을 열 때마다 에러가 찍히지 않게 존재 확인을 붙인다.
  #   (경로는 brew 규칙상 항상 /opt/homebrew/opt/openjdk@17 이라 brew를 호출할 필요가 없다)
  sed -i '' 's|^export JAVA_HOME=.*openjdk@17.*|[[ -d /opt/homebrew/opt/openjdk@17 ]] \&\& export JAVA_HOME="/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home"|' "$HOME/.zshrc"
  # 미설치 도구를 무조건 source 하는 라인 → 파일 존재 시에만 source 하도록 가드
  sed -i '' 's|^\. "\$HOME/.local/bin/env"|[[ -f "$HOME/.local/bin/env" ]] \&\& . "$HOME/.local/bin/env"|' "$HOME/.zshrc"
  sed -i '' 's|^eval "\$(direnv hook zsh)"|command -v direnv >/dev/null \&\& eval "$(direnv hook zsh)"|' "$HOME/.zshrc"
  # PATH 중복 증식 방지: 터미널을 중첩해서 열 때마다 같은 경로가 쌓이는 것을 막는다.
  #   예전 맥의 .zshrc를 그대로 가져오는 경우 이 설정이 없어서 셸을 열 때마다 PATH가
  #   10개 이상씩 늘어난다(3단계만 겹쳐도 40개 육박 → 명령 탐색이 느려짐).
  #   이미 있으면 건너뛴다 — 멱등.
  #   (sed 삽입은 구현체마다 문법이 달라 실패하기 쉬우므로, 위 토큰 정리와 같은 임시파일 방식을 쓴다)
  if ! grep -q '^typeset -U path' "$HOME/.zshrc" 2>/dev/null; then
    if {
      echo '# PATH 중복 제거 — 터미널을 중첩해서 열어도 같은 경로가 쌓이지 않게 한다 (mac-setup 자동 추가)'
      echo 'typeset -U path fpath PATH FPATH'
      cat "$HOME/.zshrc"
    } > "$HOME/.zshrc.tmp" 2>/dev/null && mv "$HOME/.zshrc.tmp" "$HOME/.zshrc"; then
      echo "  ✓ PATH 중복 제거 설정 추가"
    else
      rm -f "$HOME/.zshrc.tmp"
      echo "  ⚠ PATH 중복 제거 설정 추가 실패 — 무시하고 계속합니다"
    fi
  fi
  echo "  ✓ .zshrc 반영 완료 (덮어썼다면 기존 파일은 백업됨, 새 맥 호환 패치 적용)"
else
  [[ -f "$HOME/.zshrc" ]] && cp "$HOME/.zshrc" "$HOME/.zshrc.backup.$(date +%Y%m%d%H%M%S)"
  cat > "$HOME/.zshrc" <<'ZSHRC'
# ===== Powerlevel10k instant prompt =====
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# ===== Homebrew =====
if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
elif [[ -x /usr/local/bin/brew ]]; then
  eval "$(/usr/local/bin/brew shellenv)"
fi

# ===== oh-my-zsh =====
export ZSH="$HOME/.oh-my-zsh"
# ~/.p10k.zsh 가 없더라도 설정 마법사가 자동으로 뜨지 않게 한다(정상 프롬프트로 시작).
export POWERLEVEL9K_DISABLE_CONFIGURATION_WIZARD=true
ZSH_THEME="powerlevel10k/powerlevel10k"
plugins=(git zsh-autosuggestions zsh-syntax-highlighting)
source $ZSH/oh-my-zsh.sh

# ===== FVM / Flutter =====
export PATH="$HOME/fvm/default/bin:$PATH"

# ===== Go =====
export GOPATH="$HOME/go"
export PATH="$GOPATH/bin:$PATH"

# ===== Python (pyenv) =====
export PYENV_ROOT="$HOME/.pyenv"
export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init -)"

# ===== Node (nvm) =====
export NVM_DIR="$HOME/.nvm"
[ -s "$(brew --prefix nvm)/nvm.sh" ] && source "$(brew --prefix nvm)/nvm.sh"
[ -s "$(brew --prefix nvm)/etc/bash_completion.d/nvm" ] && source "$(brew --prefix nvm)/etc/bash_completion.d/nvm"

# ===== Android =====
export ANDROID_HOME="$HOME/Library/Android/sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"

# ===== powerlevel10k config =====
[[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh
ZSHRC
  echo "  ✓ 기본 .zshrc 생성 완료 (기존 파일은 백업됨)"
fi

# Claude Code 공식 인스톨러 경로(~/.local/bin) PATH 보장
#   위에서 ~/.zshrc를 새로 만들거나 기존 파일로 교체하므로, 공식 인스톨러가 넣어줬을 수
#   있는 PATH 설정이 사라질 수 있다. 새 터미널에서도 claude가 바로 실행되도록
#   ~/.zshrc 확정 후 PATH 라인이 없으면 추가한다(이미 있으면 건너뜀 — 멱등).
if ! grep -qE '^[[:space:]]*export PATH=.*\.local/bin' "$HOME/.zshrc" 2>/dev/null; then
  {
    echo ''
    echo '# ===== Claude Code (공식 인스톨러, ~/.local/bin) ====='
    echo 'export PATH="$HOME/.local/bin:$PATH"'
  } >> "$HOME/.zshrc"
  echo "  ✓ ~/.zshrc에 ~/.local/bin PATH 추가 (Claude Code)"
fi

fi  # ══ 설치 단계(1~8) 끝 — 여기부터(8.5~8.12 토큰·조직 키 주입)는 --env-only 실행 시에도 수행된다 ══

# --env-only 가드: 아직 전체 세팅을 한 번도 하지 않은 맥이면 토큰을 붙일 ~/.zshrc 골격이
#   없다. 빈 .zshrc를 새로 만들어 토큰만 꽂으면 PATH·테마 등이 빠진 반쪽짜리 설정이 되므로,
#   전체 설치를 먼저 하도록 안내하고 종료한다.
if (( ENV_ONLY )) && [[ ! -f "$HOME/.zshrc" ]]; then
  echo ""
  echo "❌ ~/.zshrc 가 없습니다 — 아직 전체 세팅을 한 번도 하지 않은 맥으로 보입니다."
  echo "   먼저 옵션 없이 전체 설치를 실행해 주세요: ./mac-setup.sh"
  exit 1
fi

# ------------------------------------------------------------
# 8.5. ZENHUB_API_TOKEN 주입 (팀 공용 토큰 — 1Password에서 자동 주입)
#
#   [이 단계가 하는 일 — 비개발자용 설명]
#   ZenHub(이슈 보드)를 Claude Code에서 쓰려면 '토큰'이라는 비밀번호 같은 값이 필요하다.
#   이 값을 사람마다 복사·붙여넣기하지 않도록, 팀 공용 1Password 금고에 넣어 두고
#   1Password CLI(`op`)로 읽어 ~/.zshrc에 자동으로 적어준다.
#   (`op` = 1Password를 터미널에서 쓰는 명령. 1Password 앱과 같은 금고를 본다.)
#   토큰 값은 1Password에만 있고 git에는 절대 커밋되지 않는다.
#   실행 순서상 section 8에서 .zshrc가 확정된 뒤에 실행한다.
#
#   [동작 전제]
#   1) op(1password-cli) 설치됨 — 1단계에서 cask로 설치
#   2) 1Password 앱에 팀 계정(team-cocodeinc)으로 로그인
#   3) 1Password 앱 > 설정(⌘,) > 개발자 > '1Password CLI와 통합' 체크
#      → 이 통합을 켜야 op가 앱의 로그인 세션을 그대로 빌려 쓴다.
#        (안 켜면 op는 등록된 계정이 없어 실패한다. 'op account add'를 직접 할 필요는 없다.)
#   ※ 팀 공용 1Password 항목: "API Token" 볼트 > "ZenHub API Token" > credential 필드
#     (계정이 여러 개인 사용자도 동작하도록 --account로 팀 계정을 명시)
#   ※ 팀 계정 식별자(TEAM_OP_ACCOUNT)와 op_has_account()는 3.4단계보다 앞서 있어야 해서
#     맨 위(have() 바로 아래)에 정의돼 있다 — 이 단계는 그걸 그대로 재사용한다.
#
#   [준비가 안 됐을 때]
#   터미널(TTY)이면 여기서 멈춰 한글 안내를 띄우고, 1Password 설정을 마친 뒤 Enter로 재시도한다.
#   파이프 실행(TTY 없음)이면 멈추지 않고 건너뜀(설정 후 스크립트 재실행 시 자동 주입).
# ------------------------------------------------------------
ZENHUB_TOKEN_OP_REF="op://API Token/ZenHub API Token/credential"      # 팀 공용 항목 경로 (값은 1Password에만 존재)
# jira MCP(mcp-atlassian)도 같은 팀 계정·같은 볼트의 토큰을 쓴다 (아래 8.6단계에서 주입).
#   자격증명은 개발팀 공용 계정(dev@cocode.im)의 Jira 개인 API 토큰(ATATT…)이며,
#   mcp-atlassian이 JIRA_USERNAME+JIRA_API_TOKEN으로 Basic 인증을 내부 처리하므로
#   ~/.zshrc에는 raw 토큰만 JIRA_API_TOKEN으로 주입한다(zenhub와 동일한 단순 패턴).
JIRA_TOKEN_OP_REF="op://API Token/Laputa Atlassian API Token/Jira API Token"  # 팀 공용 항목 경로 (토큰 값은 1Password에만 존재)
# slang_gpt(다국어 자동 번역 CLI)용 GPT 키도 같은 팀 계정·같은 볼트에서 읽는다 (아래 8.7단계에서 주입).
#   MCP 인증용이 아니라 slang_gpt가 셸 환경변수 SLANG_GPT_API_KEY를 직접 읽는 순수 환경변수라
#   claude mcp 등록 단계는 없다.
SLANG_GPT_TOKEN_OP_REF="op://API Token/Slang GPT API Token/credential"  # 팀 공용 항목 경로 (키 값은 1Password에만 존재)
# DCM(Dart 코드 품질 검사)의 CI 라이선스 인증용 '이메일 + 키'도 같은 팀 계정·같은 볼트에서 읽는다 (아래 8.8단계에서 주입).
#   MCP 인증용이 아니라 dcm CLI가 셸 환경변수 DCM_EMAIL·DCM_CI_KEY를 직접 읽어 CI 모드로 활성화하는
#   순수 환경변수라 claude mcp 등록 단계는 없다. 한 항목("DCM CI CD")의 두 필드를 각각 읽는다.
DCM_EMAIL_OP_REF="op://API Token/DCM CI CD/username"     # 팀 공용 항목의 이메일 필드 (값은 1Password에만 존재)
DCM_CI_KEY_OP_REF="op://API Token/DCM CI CD/credential"  # 팀 공용 항목의 CI 키 필드 (값은 1Password에만 존재)
# slack MCP(@modelcontextprotocol/server-slack)용 토큰도 같은 팀 계정·같은 볼트에서 읽는다 (아래 8.9단계에서 주입).
#   한 항목("Cocode Slack")의 두 필드(SLACK_TEAM_ID·SLACK_BOT_TOKEN)를 DCM과 동일하게 각각 읽는다.
SLACK_TEAM_ID_OP_REF="op://API Token/Cocode Slack/SLACK_TEAM_ID"    # 팀 공용 항목의 팀 ID 필드 (값은 1Password에만 존재)
SLACK_BOT_TOKEN_OP_REF="op://API Token/Cocode Slack/SLACK_BOT_TOKEN"  # 팀 공용 항목의 봇 토큰 필드 (값은 1Password에만 존재)
# TypeSafe Jev(판단형 AI 모델) API 키도 같은 팀 계정·같은 볼트에서 읽는다 (아래 8.10단계에서 주입).
#   MCP 인증용이 아니라 TypeSafe SDK(Python·JavaScript)가 셸 환경변수 TYPESAFE_API_KEY를 직접 읽는
#   순수 환경변수라 claude mcp 등록 단계는 없다 (Slang GPT와 같은 단일 값 패턴).
TYPESAFE_TOKEN_OP_REF="op://API Token/TypeSafe Jev/credential"  # 팀 공용 항목 경로 (키 값은 1Password에만 존재)
# OpenAI API 키도 같은 팀 계정·같은 볼트에서 읽는다 (아래 8.11단계에서 주입).
#   MCP 인증용이 아니라 OpenAI SDK(Python·JavaScript)가 셸 환경변수 OPENAI_API_KEY를 직접 읽는
#   순수 환경변수라 claude mcp 등록 단계는 없다 (Slang GPT·TypeSafe와 같은 단일 값 패턴).
OPENAI_TOKEN_OP_REF="op://API Token/OPENAI_API_KEY/credential"  # 팀 공용 항목 경로 (키 값은 1Password에만 존재)
COCODE_ASC_OP_REF="op://API Token/Cocode App Store Connect API"  # Cocode Inc. 조직 전용 Team API 키

# ~/.zshrc에서 기존 ZENHUB_API_TOKEN 라인을 모두 제거한다.
#   빈 값(export ZENHUB_API_TOKEN="")이 남아 있으면 zenhub MCP가 인증 없이 뜨면서
#   `claude mcp list`에는 '✔ Connected'로 보이지만 실제 호출은 "Missing Authorization token"으로
#   실패한다 — 조용히 잘못된 상태가 되므로 빈 줄도 반드시 걷어낸다.
strip_zenhub_token_lines() {
  touch "$HOME/.zshrc"
  # sed 치환은 토큰 특수문자에 취약하므로 grep -v로 줄 단위 제거
  { grep -v '^export ZENHUB_API_TOKEN=' "$HOME/.zshrc" || true; } > "$HOME/.zshrc.tmp"
  mv "$HOME/.zshrc.tmp" "$HOME/.zshrc"
}

# ~/.zshrc의 ZENHUB_API_TOKEN 라인이 '존재하지만 값이 비어 있는' 상태인지 확인. 그렇다면 0.
#   ""/''/따옴표 없음을 모두 처리해야 해서 정규식 대신 셸 파라미터 확장으로 값을 벗겨낸다
#   (정규식으로 빈 문자열 대안을 표현하면 grep 구현체에 따라 에러가 난다).
zenhub_token_line_is_empty() {
  local line val
  line="$(grep '^export ZENHUB_API_TOKEN=' "$HOME/.zshrc" 2>/dev/null | tail -1)"
  [[ -n "$line" ]] || return 1        # 라인 자체가 없으면 정리할 것도 없음
  val="${line#export ZENHUB_API_TOKEN=}"
  val="${val#\"}"; val="${val%\"}"    # 큰따옴표 제거
  val="${val#\'}"; val="${val%\'}"    # 작은따옴표 제거
  [[ -z "$val" ]]
}

# op read → ~/.zshrc의 ZENHUB_API_TOKEN 주입. 성공 시 0, 실패 시 1 반환.
#   ⚠ op 호출에는 반드시 stdin을 </dev/null로 막는다.
#     계정이 등록되지 않은 상태의 op는 "Do you want to add an account manually now? [Y/n]"
#     프롬프트를 띄우고 입력을 기다려 스크립트가 그대로 멈춰버린다. 이 프롬프트는 /dev/tty에
#     직접 출력되기 때문에 2>/dev/null로도 가려지지 않는다. stdin을 막으면 op는 대기 없이
#     즉시 종료코드 1로 실패하고, 아래 안내 루프가 사람이 읽을 수 있는 설명을 대신 보여준다.
inject_zenhub_token() {
  local tok
  op_has_account || return 1
  tok="$(op read --account "$TEAM_OP_ACCOUNT" "$ZENHUB_TOKEN_OP_REF" 2>/dev/null </dev/null)" || return 1
  [[ -n "$tok" ]] || return 1
  strip_zenhub_token_lines
  printf 'export ZENHUB_API_TOKEN=%q\n' "$tok" >> "$HOME/.zshrc"
}

# ── jira MCP(mcp-atlassian) 토큰 헬퍼 — 위 ZenHub 3형제와 동일 패턴 ──────────────
#   op 계정 준비(앱 CLI 통합)는 ZenHub 단계에서 이미 처리되므로, 여기서는 계정 안내를
#   반복하지 않고 '주입 시도 + 정확한 경고'만 한다. mcp-atlassian이 이메일+토큰으로 Basic을
#   내부 처리하므로 ~/.zshrc에는 raw 토큰만 JIRA_API_TOKEN으로 넣는다(zenhub와 동일하게 단순).
strip_jira_token_lines() {
  touch "$HOME/.zshrc"
  { grep -v '^export JIRA_API_TOKEN=' "$HOME/.zshrc" || true; } > "$HOME/.zshrc.tmp"
  mv "$HOME/.zshrc.tmp" "$HOME/.zshrc"
}

jira_token_line_is_empty() {
  local line val
  line="$(grep '^export JIRA_API_TOKEN=' "$HOME/.zshrc" 2>/dev/null | tail -1)"
  [[ -n "$line" ]] || return 1
  val="${line#export JIRA_API_TOKEN=}"
  val="${val#\"}"; val="${val%\"}"
  val="${val#\'}"; val="${val%\'}"
  [[ -z "$val" ]]
}

inject_jira_token() {
  local tok
  op_has_account || return 1
  tok="$(op read --account "$TEAM_OP_ACCOUNT" "$JIRA_TOKEN_OP_REF" 2>/dev/null </dev/null)" || return 1
  [[ -n "$tok" ]] || return 1
  strip_jira_token_lines
  printf 'export JIRA_API_TOKEN=%q\n' "$tok" >> "$HOME/.zshrc"
}

# ── slang_gpt 번역 키 헬퍼 — 위 ZenHub·Jira와 동일 패턴 ──────────────
#   slang_gpt(Flutter 다국어 자동 번역 CLI)가 셸 환경변수 SLANG_GPT_API_KEY를 직접 읽는다.
#   MCP 등록이 없는 순수 환경변수라 주입 3형제만 있으면 된다.
strip_slang_gpt_token_lines() {
  touch "$HOME/.zshrc"
  { grep -v '^export SLANG_GPT_API_KEY=' "$HOME/.zshrc" || true; } > "$HOME/.zshrc.tmp"
  mv "$HOME/.zshrc.tmp" "$HOME/.zshrc"
}

slang_gpt_token_line_is_empty() {
  local line val
  line="$(grep '^export SLANG_GPT_API_KEY=' "$HOME/.zshrc" 2>/dev/null | tail -1)"
  [[ -n "$line" ]] || return 1
  val="${line#export SLANG_GPT_API_KEY=}"
  val="${val#\"}"; val="${val%\"}"
  val="${val#\'}"; val="${val%\'}"
  [[ -z "$val" ]]
}

inject_slang_gpt_token() {
  local tok
  op_has_account || return 1
  tok="$(op read --account "$TEAM_OP_ACCOUNT" "$SLANG_GPT_TOKEN_OP_REF" 2>/dev/null </dev/null)" || return 1
  [[ -n "$tok" ]] || return 1
  strip_slang_gpt_token_lines
  printf 'export SLANG_GPT_API_KEY=%q\n' "$tok" >> "$HOME/.zshrc"
}

# ── DCM CI 인증(이메일+키) 헬퍼 — 위 Slang GPT와 동일 패턴, 단 한 항목에서 두 필드를 읽는다 ──
#   dcm(Dart Code Metrics) CLI가 셸 환경변수 DCM_EMAIL·DCM_CI_KEY를 직접 읽어 CI 모드로 라이선스를
#   활성화한다. MCP 등록이 없는 순수 환경변수라 주입 헬퍼만 있으면 된다. 두 값이 모두 있어야
#   인증되므로 주입은 둘 다 읽는 데 성공했을 때만 한다(반쪽 인증 상태 방지).
strip_dcm_token_lines() {
  touch "$HOME/.zshrc"
  # DCM_EMAIL·DCM_CI_KEY 두 라인을 함께 걷어낸다 (grep -v 두 번 파이프)
  { grep -v '^export DCM_EMAIL=' "$HOME/.zshrc" | grep -v '^export DCM_CI_KEY=' || true; } > "$HOME/.zshrc.tmp"
  mv "$HOME/.zshrc.tmp" "$HOME/.zshrc"
}

# DCM_EMAIL·DCM_CI_KEY 중 하나라도 '라인은 있는데 값이 비어 있음'이면 0 (정리 대상). 둘 다 없거나
#   둘 다 값이 있으면 1. 빈 값이 남으면 dcm이 키를 읽은 것처럼 동작하다 인증만 실패하기 때문.
dcm_token_line_is_empty() {
  local line val var
  for var in DCM_EMAIL DCM_CI_KEY; do
    line="$(grep "^export ${var}=" "$HOME/.zshrc" 2>/dev/null | tail -1)"
    [[ -n "$line" ]] || continue        # 라인 자체가 없으면 이 변수는 정리할 것 없음
    val="${line#export ${var}=}"
    val="${val#\"}"; val="${val%\"}"    # 큰따옴표 제거
    val="${val#\'}"; val="${val%\'}"    # 작은따옴표 제거
    [[ -z "$val" ]] && return 0
  done
  return 1
}

inject_dcm_token() {
  local email key
  op_has_account || return 1
  email="$(op read --account "$TEAM_OP_ACCOUNT" "$DCM_EMAIL_OP_REF" 2>/dev/null </dev/null)" || return 1
  key="$(op read --account "$TEAM_OP_ACCOUNT" "$DCM_CI_KEY_OP_REF" 2>/dev/null </dev/null)" || return 1
  [[ -n "$email" && -n "$key" ]] || return 1   # 둘 다 있어야 주입 (반쪽 인증 방지)
  strip_dcm_token_lines
  printf 'export DCM_EMAIL=%q\n' "$email" >> "$HOME/.zshrc"
  printf 'export DCM_CI_KEY=%q\n' "$key" >> "$HOME/.zshrc"
}

# ── slack MCP 토큰(SLACK_TEAM_ID·SLACK_BOT_TOKEN) 헬퍼 — 위 DCM과 동일 패턴, 한 항목에서 두 필드 ──
#   slack MCP(@modelcontextprotocol/server-slack)가 두 환경변수를 모두 요구하므로 DCM과 동일하게
#   둘 다 읽었을 때만 주입한다(반쪽 인증 방지).
strip_slack_token_lines() {
  touch "$HOME/.zshrc"
  { grep -v '^export SLACK_TEAM_ID=' "$HOME/.zshrc" | grep -v '^export SLACK_BOT_TOKEN=' || true; } > "$HOME/.zshrc.tmp"
  mv "$HOME/.zshrc.tmp" "$HOME/.zshrc"
}

slack_token_line_is_empty() {
  local line val var
  for var in SLACK_TEAM_ID SLACK_BOT_TOKEN; do
    line="$(grep "^export ${var}=" "$HOME/.zshrc" 2>/dev/null | tail -1)"
    [[ -n "$line" ]] || continue
    val="${line#export ${var}=}"
    val="${val#\"}"; val="${val%\"}"
    val="${val#\'}"; val="${val%\'}"
    [[ -z "$val" ]] && return 0
  done
  return 1
}

inject_slack_token() {
  local team_id bot_token
  op_has_account || return 1
  team_id="$(op read --account "$TEAM_OP_ACCOUNT" "$SLACK_TEAM_ID_OP_REF" 2>/dev/null </dev/null)" || return 1
  bot_token="$(op read --account "$TEAM_OP_ACCOUNT" "$SLACK_BOT_TOKEN_OP_REF" 2>/dev/null </dev/null)" || return 1
  [[ -n "$team_id" && -n "$bot_token" ]] || return 1   # 둘 다 있어야 주입 (반쪽 인증 방지)
  strip_slack_token_lines
  printf 'export SLACK_TEAM_ID=%q\n' "$team_id" >> "$HOME/.zshrc"
  printf 'export SLACK_BOT_TOKEN=%q\n' "$bot_token" >> "$HOME/.zshrc"
}

# ── TypeSafe Jev API 키 헬퍼 — 위 Slang GPT와 동일 패턴(단일 값) ──────────────
#   TypeSafe SDK(Python·JavaScript)가 셸 환경변수 TYPESAFE_API_KEY를 직접 읽는다.
#   MCP 등록이 없는 순수 환경변수라 주입 3형제만 있으면 된다.
strip_typesafe_token_lines() {
  touch "$HOME/.zshrc"
  { grep -v '^export TYPESAFE_API_KEY=' "$HOME/.zshrc" || true; } > "$HOME/.zshrc.tmp"
  mv "$HOME/.zshrc.tmp" "$HOME/.zshrc"
}

typesafe_token_line_is_empty() {
  local line val
  line="$(grep '^export TYPESAFE_API_KEY=' "$HOME/.zshrc" 2>/dev/null | tail -1)"
  [[ -n "$line" ]] || return 1
  val="${line#export TYPESAFE_API_KEY=}"
  val="${val#\"}"; val="${val%\"}"
  val="${val#\'}"; val="${val%\'}"
  [[ -z "$val" ]]
}

inject_typesafe_token() {
  local tok
  op_has_account || return 1
  tok="$(op read --account "$TEAM_OP_ACCOUNT" "$TYPESAFE_TOKEN_OP_REF" 2>/dev/null </dev/null)" || return 1
  [[ -n "$tok" ]] || return 1
  strip_typesafe_token_lines
  printf 'export TYPESAFE_API_KEY=%q\n' "$tok" >> "$HOME/.zshrc"
}

# ── OpenAI API 키 헬퍼 — 위 Slang GPT·TypeSafe와 동일 패턴(단일 값) ──────────────
#   OpenAI SDK(Python·JavaScript)가 셸 환경변수 OPENAI_API_KEY를 직접 읽는다.
#   MCP 등록이 없는 순수 환경변수라 주입 3형제만 있으면 된다.
strip_openai_token_lines() {
  touch "$HOME/.zshrc"
  { grep -v '^export OPENAI_API_KEY=' "$HOME/.zshrc" || true; } > "$HOME/.zshrc.tmp"
  mv "$HOME/.zshrc.tmp" "$HOME/.zshrc"
}

openai_token_line_is_empty() {
  local line val
  line="$(grep '^export OPENAI_API_KEY=' "$HOME/.zshrc" 2>/dev/null | tail -1)"
  [[ -n "$line" ]] || return 1
  val="${line#export OPENAI_API_KEY=}"
  val="${val#\"}"; val="${val%\"}"
  val="${val#\'}"; val="${val%\'}"
  [[ -z "$val" ]]
}

inject_openai_token() {
  local tok
  op_has_account || return 1
  tok="$(op read --account "$TEAM_OP_ACCOUNT" "$OPENAI_TOKEN_OP_REF" 2>/dev/null </dev/null)" || return 1
  [[ -n "$tok" ]] || return 1
  strip_openai_token_lines
  printf 'export OPENAI_API_KEY=%q\n' "$tok" >> "$HOME/.zshrc"
}

# Cocode 조직 API 키는 네 필드를 전부 읽고 팀·Issuer를 확인한 뒤 한 번에 교체한다.
# 개인 키·다른 회사 키와 섞이지 않게 COCODE_ 접두사를 쓰며, .p8는 한 줄 base64로 보관한다.
inject_cocode_asc_key() {
  local key_id issuer_id private_key team_id tmp
  op_has_account || return 1
  key_id="$(op read --account "$TEAM_OP_ACCOUNT" "$COCODE_ASC_OP_REF/key_id" 2>/dev/null </dev/null)" || return 1
  issuer_id="$(op read --account "$TEAM_OP_ACCOUNT" "$COCODE_ASC_OP_REF/issuer_id" 2>/dev/null </dev/null)" || return 1
  private_key="$(op read --account "$TEAM_OP_ACCOUNT" "$COCODE_ASC_OP_REF/credential" 2>/dev/null </dev/null)" || return 1
  team_id="$(op read --account "$TEAM_OP_ACCOUNT" "$COCODE_ASC_OP_REF/team_id" 2>/dev/null </dev/null)" || return 1
  [[ "$key_id" =~ ^[A-Z0-9]{10}$ && "$private_key" =~ ^[A-Za-z0-9+/]+={0,2}$ ]] || return 1
  [[ "$team_id" == "DNNK8RH9GY" && "$issuer_id" == "1f078b74-be9f-4985-a055-aa7881dc293a" ]] || return 1
  tmp="$(mktemp "$HOME/.zshrc.asc.XXXXXX")" || return 1
  # 새 파일은 mktemp의 0600 권한을 유지한다. 읽기 실패 시 기존 환경변수는 보존된다.
  { grep -vE '^export (COCODE_ASC_KEY_ID|COCODE_ASC_ISSUER_ID|COCODE_ASC_PRIVATE_KEY_BASE64|COCODE_APPLE_TEAM_ID)=' "$HOME/.zshrc" || true; } > "$tmp"
  if ! printf 'export COCODE_ASC_KEY_ID=%q\nexport COCODE_ASC_ISSUER_ID=%q\nexport COCODE_ASC_PRIVATE_KEY_BASE64=%q\nexport COCODE_APPLE_TEAM_ID=%q\n' \
      "$key_id" "$issuer_id" "$private_key" "$team_id" >> "$tmp"; then
    rm -f "$tmp"
    return 1
  fi
  mv "$tmp" "$HOME/.zshrc" || { rm -f "$tmp"; return 1; }
  unset private_key
}

log "ZENHUB_API_TOKEN 주입 (1Password 공용 토큰)"
# 값이 빈 기존 라인은 먼저 걷어낸다 — 남겨두면 zenhub MCP가 '연결됨'처럼 보이면서
# 실제 호출만 조용히 실패한다. 주입에 성공하면 어차피 새 값으로 다시 기록된다.
if zenhub_token_line_is_empty; then
  strip_zenhub_token_lines
  echo "  · 값이 비어 있던 기존 ZENHUB_API_TOKEN 라인을 제거했습니다 (잘못된 인증 상태 방지)"
fi

# 10단계 검증 출력에서 재사용할 op 상태. 여기서 한 번만 판정한다 —
# op 호출은 1Password 앱 승인(Touch ID)을 기다릴 수 있어 검증 단계에서 다시 부르면 또 멈춘다.
#   missing = op 미설치 · not-ready = 설치됐지만 앱 CLI 통합/권한 미완료 · ready = 토큰까지 읽힘
OP_STATUS="missing"

if ! have op; then
  echo "  ⚠ op(1password-cli) 미설치 → ZENHUB_API_TOKEN 수동 설정 필요"
  echo "     (brew install --cask 1password-cli 로 설치한 뒤 './mac-setup.sh --env-only' 를 실행하면 토큰만 다시 주입됩니다)"
elif inject_zenhub_token; then
  OP_STATUS="ready"
  echo "  ✓ ZENHUB_API_TOKEN 주입 완료 (~/.zshrc, 토큰 값은 커밋되지 않음)"
elif [[ -t 0 ]]; then
  OP_STATUS="not-ready"
  # 대화형: 1Password 로그인 + CLI 통합을 마칠 때까지 멈춰서 안내 → Enter로 재시도
  while true; do
    print_1password_cli_guide
    printf "     설정을 마쳤으면 Enter(재시도) · 나중에 하려면 s 입력 후 Enter: "
    read -r zh_ans || zh_ans="s"
    if [[ "$zh_ans" == "s" || "$zh_ans" == "S" ]]; then
      echo "  ⚠ ZENHUB_API_TOKEN 주입 건너뜀 → 1Password 설정을 마친 뒤 './mac-setup.sh --env-only' 로 토큰만 다시 주입할 수 있습니다"
      break
    fi
    if inject_zenhub_token; then
      OP_STATUS="ready"
      echo "  ✓ ZENHUB_API_TOKEN 주입 완료 (~/.zshrc, 토큰 값은 커밋되지 않음)"
      break
    fi
    # 어느 단계에서 막혔는지 짚어준다 — 계정 자체가 없으면 앱 통합이, 있으면 금고 권한이 원인이다.
    if op_has_account; then
      echo "  ✗ 계정은 등록됐지만 토큰을 읽지 못했습니다."
      echo "     → 팀 계정($TEAM_OP_ACCOUNT)으로 로그인된 상태인지, 'API Token' 금고에"
      echo "       접근 권한이 있는지 확인한 뒤 다시 Enter를 누르세요."
    elif op_blocked_by_macos; then
      echo "  ✗ macOS가 아직 1Password 설정 읽기를 막고 있습니다 → 아래 안내를 다시 확인해 주세요."
    else
      echo "  ✗ 아직 op에 등록된 1Password 계정이 없습니다."
      echo "     → 위 [설정 방법]의 2번('1Password CLI와 통합' 체크)이 켜졌는지 확인한 뒤 다시 Enter를 누르세요."
    fi
  done
else
  # 비대화형(TTY 없음): 멈추지 않고 건너뜀
  OP_STATUS="not-ready"
  echo "  ⚠ op read 실패(비대화형) → 아래 1Password CLI 설정을 마친 뒤 './mac-setup.sh --env-only' 를 실행하면 토큰만 자동 주입됩니다"
  echo "     1) 1Password 앱에 팀 계정($TEAM_OP_ACCOUNT)으로 로그인"
  echo "     2) 앱 > 설정(⌘,) > 개발자 > '1Password CLI와 통합' 체크"
  echo "     3) 확인: op account list  (팀 계정이 보이면 성공)"
fi

# ------------------------------------------------------------
# 8.6. JIRA_API_TOKEN 주입 (개발팀 공용 계정 Jira 토큰 — 1Password에서 자동 주입)
#   ZenHub와 동일한 방식. op 계정 설정(앱 CLI 통합)은 위 8.5에서 이미 안내·처리됐으므로
#   여기서는 그 안내를 반복하지 않고 '주입 시도 + 원인별 경고'만 한다.
#   자격증명은 개발팀 공용 계정(dev@cocode.im)의 Jira 토큰(팀 "API Token" 볼트 > "Laputa Atlassian API Token" > "Jira API Token" 필드).
#   mcp-atlassian(Docker)이 JIRA_USERNAME+JIRA_API_TOKEN으로 Basic 인증을 내부 처리하므로 raw 토큰만 주입한다.
#   (2026-07 실측: 이 토큰으로 mcp-atlassian 경유 실제 Jira 프로젝트 조회 성공 — Rovo 없이 동작 검증됨.)
# ------------------------------------------------------------
log "JIRA_API_TOKEN 주입 (1Password 공용 계정 Jira 토큰, mcp-atlassian용)"
# 주입 여부는 10단계 검증에서 ~/.zshrc의 JIRA_API_TOKEN 값(JIRA_VAL)으로 직접 판단한다.

# 값이 빈 기존 라인은 먼저 걷어낸다 (ZenHub와 동일 — 빈 값이 남으면 MCP가 '연결됨'처럼 보이며 호출만 실패)
if jira_token_line_is_empty; then
  strip_jira_token_lines
  echo "  · 값이 비어 있던 기존 JIRA_API_TOKEN 라인을 제거했습니다 (잘못된 인증 상태 방지)"
fi

if ! have op; then
  echo "  ⚠ op(1password-cli) 미설치 → JIRA_API_TOKEN 미주입 (위 ZenHub 안내와 동일하게 op 설치 후 './mac-setup.sh --env-only' 실행)"
elif inject_jira_token; then
  echo "  ✓ JIRA_API_TOKEN 주입 완료 (~/.zshrc, 토큰 값은 커밋되지 않음)"
else
  # op가 준비됐는데도 못 읽었다면 대개 팀 'API Token' 볼트 접근 권한이 없거나 항목/필드명이 다른 경우.
  if op_has_account; then
    echo "  ⚠ JIRA_API_TOKEN 미주입 — 1Password에서 'Laputa Atlassian API Token > Jira API Token'을 읽지 못했습니다."
    echo "     확인하세요:"
    echo "       1) 팀 'API Token' 볼트 접근 권한이 있는지 (없으면 팀 관리자에게 공유 요청)"
    echo "       2) 볼트에 'Laputa Atlassian API Token' 항목 + 'Jira API Token' 필드가 있는지"
    echo "     확인 후 './mac-setup.sh --env-only' 를 실행하면 토큰만 다시 주입됩니다 (그전까지 jira MCP는 미주입 상태)."
  else
    echo "  ⚠ JIRA_API_TOKEN 미주입 — op 계정이 아직 준비되지 않았습니다 (위 8.5 ZenHub 안내 참고)."
    echo "     op(1Password CLI) 설정을 마친 뒤 './mac-setup.sh --env-only' 를 실행하면 ZenHub·Jira·Slang GPT·DCM·Slack·TypeSafe·OpenAI 토큰이 함께 주입됩니다."
  fi
fi

# ------------------------------------------------------------
# 8.7. SLANG_GPT_API_KEY 주입 (slang_gpt 다국어 자동 번역용 GPT 키 — 1Password에서 자동 주입)
#
#   [이 단계가 하는 일 — 비개발자용 설명]
#   Flutter 앱의 다국어(한국어·영어…) 문구를 자동으로 번역해 주는 도구 slang_gpt가
#   GPT 서비스를 부를 때 쓰는 '키'가 필요하다. ZenHub·Jira 토큰과 똑같이 팀 공용
#   1Password 금고에서 읽어 ~/.zshrc에 적어준다.
#
#   ZenHub(8.5)·Jira(8.6)와 동일한 방식이며, op 계정 설정(앱 CLI 통합) 안내는 8.5에서
#   이미 처리했으므로 여기서는 반복하지 않고 '주입 시도 + 원인별 경고'만 한다.
#   ※ 팀 공용 1Password 항목: "API Token" 볼트 > "Slang GPT API Token" > credential 필드
#   ※ 이 값은 MCP 인증용이 아니라 slang_gpt CLI가 환경변수로 직접 읽는 값이라
#     claude mcp 등록 단계가 없다 (그래서 10단계 검증도 'mcp:' 형태가 아닌 단순 주입 여부만 표시).
# ------------------------------------------------------------
log "SLANG_GPT_API_KEY 주입 (1Password 공용 키, slang_gpt 다국어 자동 번역용)"

# 값이 빈 기존 라인은 먼저 걷어낸다 (ZenHub·Jira와 동일 — 빈 값이 남으면 도구가 키를 읽은 것처럼
# 동작하다 호출만 실패한다)
if slang_gpt_token_line_is_empty; then
  strip_slang_gpt_token_lines
  echo "  · 값이 비어 있던 기존 SLANG_GPT_API_KEY 라인을 제거했습니다 (잘못된 인증 상태 방지)"
fi

if ! have op; then
  echo "  ⚠ op(1password-cli) 미설치 → SLANG_GPT_API_KEY 미주입 (위 ZenHub 안내와 동일하게 op 설치 후 './mac-setup.sh --env-only' 실행)"
elif inject_slang_gpt_token; then
  echo "  ✓ SLANG_GPT_API_KEY 주입 완료 (~/.zshrc, 키 값은 커밋되지 않음)"
else
  # op가 준비됐는데도 못 읽었다면 대개 팀 'API Token' 볼트 접근 권한이 없거나 항목/필드명이 다른 경우.
  if op_has_account; then
    echo "  ⚠ SLANG_GPT_API_KEY 미주입 — 1Password에서 'Slang GPT API Token > credential'을 읽지 못했습니다."
    echo "     확인하세요:"
    echo "       1) 팀 'API Token' 볼트 접근 권한이 있는지 (없으면 팀 관리자에게 공유 요청)"
    echo "       2) 볼트에 'Slang GPT API Token' 항목 + 'credential' 필드가 있는지"
    echo "     확인 후 './mac-setup.sh --env-only' 를 실행하면 키만 다시 주입됩니다 (그전까지 slang_gpt 번역은 사용 불가)."
  else
    echo "  ⚠ SLANG_GPT_API_KEY 미주입 — op 계정이 아직 준비되지 않았습니다 (위 8.5 ZenHub 안내 참고)."
    echo "     op(1Password CLI) 설정을 마친 뒤 './mac-setup.sh --env-only' 를 실행하면 ZenHub·Jira·Slang GPT·DCM·Slack·TypeSafe·OpenAI 토큰이 함께 주입됩니다."
  fi
fi

# ------------------------------------------------------------
# 8.8. DCM_EMAIL·DCM_CI_KEY 주입 (DCM CI 라이선스 인증용 이메일+키 — 1Password에서 자동 주입)
#
#   [이 단계가 하는 일 — 비개발자용 설명]
#   Dart 코드 품질 검사 도구 DCM을 CI/자동화 모드로 인증할 때 쓰는 '이메일 + 키' 한 쌍이 필요하다.
#   ZenHub·Jira·Slang GPT와 똑같이 팀 공용 1Password 금고에서 읽어 ~/.zshrc에 적어준다.
#   dcm CLI가 이 두 환경변수(DCM_EMAIL·DCM_CI_KEY)를 직접 읽어 라이선스를 활성화하므로(MCP 아님)
#   별도 등록·로그인 과정이 없다.
#
#   ZenHub(8.5)·Jira(8.6)·Slang GPT(8.7)와 동일한 방식이며, op 계정 설정(앱 CLI 통합) 안내는
#   8.5에서 이미 처리했으므로 여기서는 반복하지 않고 '주입 시도 + 원인별 경고'만 한다.
#   ※ 팀 공용 1Password 항목: "API Token" 볼트 > "DCM CI CD"
#       · 사용자명(username) 필드 = DCM_EMAIL(이메일)
#       · 자격 증명(credential) 필드 = DCM_CI_KEY(CI 키)
#   ※ 두 값이 모두 있어야 인증되므로, 하나라도 못 읽으면 아무것도 주입하지 않는다(반쪽 인증 방지).
# ------------------------------------------------------------
log "DCM_EMAIL·DCM_CI_KEY 주입 (1Password 공용 항목 'DCM CI CD', DCM CI 라이선스 인증용)"

# 값이 빈 기존 라인은 먼저 걷어낸다 (다른 토큰과 동일 — 빈 값이 남으면 dcm이 키를 읽은 것처럼
# 동작하다 인증만 조용히 실패한다)
if dcm_token_line_is_empty; then
  strip_dcm_token_lines
  echo "  · 값이 비어 있던 기존 DCM_EMAIL/DCM_CI_KEY 라인을 제거했습니다 (잘못된 인증 상태 방지)"
fi

if ! have op; then
  echo "  ⚠ op(1password-cli) 미설치 → DCM_EMAIL·DCM_CI_KEY 미주입 (위 ZenHub 안내와 동일하게 op 설치 후 './mac-setup.sh --env-only' 실행)"
elif inject_dcm_token; then
  echo "  ✓ DCM_EMAIL·DCM_CI_KEY 주입 완료 (~/.zshrc, 값은 커밋되지 않음)"
else
  # op가 준비됐는데도 못 읽었다면 대개 팀 'API Token' 볼트 접근 권한이 없거나 항목/필드명이 다른 경우.
  if op_has_account; then
    echo "  ⚠ DCM_EMAIL·DCM_CI_KEY 미주입 — 1Password에서 'DCM CI CD'의 사용자명(username)/자격 증명(credential)을 읽지 못했습니다."
    echo "     확인하세요:"
    echo "       1) 팀 'API Token' 볼트 접근 권한이 있는지 (없으면 팀 관리자에게 공유 요청)"
    echo "       2) 볼트에 'DCM CI CD' 항목 + 사용자명(username)·자격 증명(credential) 필드가 있는지"
    echo "     확인 후 './mac-setup.sh --env-only' 를 실행하면 값만 다시 주입됩니다 (그전까지 DCM CI 인증은 사용 불가)."
  else
    echo "  ⚠ DCM_EMAIL·DCM_CI_KEY 미주입 — op 계정이 아직 준비되지 않았습니다 (위 8.5 ZenHub 안내 참고)."
    echo "     op(1Password CLI) 설정을 마친 뒤 './mac-setup.sh --env-only' 를 실행하면 ZenHub·Jira·Slang GPT·DCM·Slack·TypeSafe·OpenAI 토큰이 함께 주입됩니다."
  fi
fi

# ------------------------------------------------------------
# 8.9. SLACK_TEAM_ID·SLACK_BOT_TOKEN 주입 (slack MCP용 팀 공용 토큰 — 1Password에서 자동 주입)
#
#   [이 단계가 하는 일 — 비개발자용 설명]
#   slack MCP(6.6단계에서 등록)가 Slack 워크스페이스에 접속할 때 쓰는 '팀 ID + 봇 토큰' 한 쌍이
#   필요하다. ZenHub·Jira·Slang GPT·DCM과 똑같이 팀 공용 1Password 금고에서 읽어 ~/.zshrc에 적어준다.
#
#   ZenHub(8.5)·Jira(8.6)·Slang GPT(8.7)·DCM(8.8)과 동일한 방식이며, op 계정 설정(앱 CLI 통합)
#   안내는 8.5에서 이미 처리했으므로 여기서는 반복하지 않고 '주입 시도 + 원인별 경고'만 한다.
#   ※ 팀 공용 1Password 항목: "API Token" 볼트 > "Cocode Slack" > SLACK_TEAM_ID·SLACK_BOT_TOKEN 필드
#   ※ 두 값이 모두 있어야 인증되므로, 하나라도 못 읽으면 아무것도 주입하지 않는다(반쪽 인증 방지, DCM과 동일).
# ------------------------------------------------------------
log "SLACK_TEAM_ID·SLACK_BOT_TOKEN 주입 (1Password 공용 항목 'Cocode Slack', slack MCP용)"

# 값이 빈 기존 라인은 먼저 걷어낸다 (다른 토큰과 동일 — 빈 값이 남으면 MCP가 '연결됨'처럼 보이며 호출만 실패한다)
if slack_token_line_is_empty; then
  strip_slack_token_lines
  echo "  · 값이 비어 있던 기존 SLACK_TEAM_ID/SLACK_BOT_TOKEN 라인을 제거했습니다 (잘못된 인증 상태 방지)"
fi

if ! have op; then
  echo "  ⚠ op(1password-cli) 미설치 → SLACK_TEAM_ID·SLACK_BOT_TOKEN 미주입 (위 ZenHub 안내와 동일하게 op 설치 후 './mac-setup.sh --env-only' 실행)"
elif inject_slack_token; then
  echo "  ✓ SLACK_TEAM_ID·SLACK_BOT_TOKEN 주입 완료 (~/.zshrc, 값은 커밋되지 않음)"
else
  # op가 준비됐는데도 못 읽었다면 대개 팀 'API Token' 볼트 접근 권한이 없거나 항목/필드명이 다른 경우.
  if op_has_account; then
    echo "  ⚠ SLACK_TEAM_ID·SLACK_BOT_TOKEN 미주입 — 1Password에서 'Cocode Slack'의 SLACK_TEAM_ID/SLACK_BOT_TOKEN을 읽지 못했습니다."
    echo "     확인하세요:"
    echo "       1) 팀 'API Token' 볼트 접근 권한이 있는지 (없으면 팀 관리자에게 공유 요청)"
    echo "       2) 볼트에 'Cocode Slack' 항목 + SLACK_TEAM_ID·SLACK_BOT_TOKEN 필드가 있는지"
    echo "     확인 후 './mac-setup.sh --env-only' 를 실행하면 값만 다시 주입됩니다 (그전까지 slack MCP는 미주입 상태)."
  else
    echo "  ⚠ SLACK_TEAM_ID·SLACK_BOT_TOKEN 미주입 — op 계정이 아직 준비되지 않았습니다 (위 8.5 ZenHub 안내 참고)."
    echo "     op(1Password CLI) 설정을 마친 뒤 './mac-setup.sh --env-only' 를 실행하면 ZenHub·Jira·Slang GPT·DCM·Slack·TypeSafe·OpenAI 토큰이 함께 주입됩니다."
  fi
fi

# ------------------------------------------------------------
# 8.10. TYPESAFE_API_KEY 주입 (TypeSafe Jev 판단형 AI 모델 API 키 — 1Password에서 자동 주입)
#
#   [이 단계가 하는 일 — 비개발자용 설명]
#   TypeSafe는 문장을 읽고 글을 지어내는 대신 '예/아니오 확률 · 보기 중 하나 · 점수'처럼 정해진
#   형태의 판단을 돌려주는 AI 서비스이고, Jev는 그 대표 모델이다. 앱·스크립트에서 이 모델을 부르려면
#   '키'가 필요한데, 다른 팀 공용 토큰과 똑같이 1Password 금고에서 읽어 ~/.zshrc에 적어준다.
#   TypeSafe 공식 SDK(Python·JavaScript)는 환경변수 TYPESAFE_API_KEY를 알아서 읽으므로,
#   주입만 되면 코드에 키를 적지 않고 바로 쓸 수 있다.
#
#   ZenHub(8.5)·Jira(8.6)·Slang GPT(8.7)·DCM(8.8)·Slack(8.9)과 동일한 방식이며, op 계정 설정(앱 CLI 통합)
#   안내는 8.5에서 이미 처리했으므로 여기서는 반복하지 않고 '주입 시도 + 원인별 경고'만 한다.
#   ※ 팀 공용 1Password 항목: "API Token" 볼트 > "TypeSafe Jev" > credential 필드
#   ※ 이 값은 MCP 인증용이 아니라 SDK가 환경변수로 직접 읽는 값이라 claude mcp 등록 단계가 없다
#     (그래서 10단계 검증도 'mcp:' 형태가 아닌 단순 주입 여부만 표시 — Slang GPT와 동일).
# ------------------------------------------------------------
log "TYPESAFE_API_KEY 주입 (1Password 공용 키 'TypeSafe Jev', TypeSafe SDK용)"

# 값이 빈 기존 라인은 먼저 걷어낸다 (다른 토큰과 동일 — 빈 값이 남으면 SDK가 키를 읽은 것처럼
# 동작하다 호출만 인증 오류로 실패한다)
if typesafe_token_line_is_empty; then
  strip_typesafe_token_lines
  echo "  · 값이 비어 있던 기존 TYPESAFE_API_KEY 라인을 제거했습니다 (잘못된 인증 상태 방지)"
fi

if ! have op; then
  echo "  ⚠ op(1password-cli) 미설치 → TYPESAFE_API_KEY 미주입 (위 ZenHub 안내와 동일하게 op 설치 후 './mac-setup.sh --env-only' 실행)"
elif inject_typesafe_token; then
  echo "  ✓ TYPESAFE_API_KEY 주입 완료 (~/.zshrc, 키 값은 커밋되지 않음)"
else
  # op가 준비됐는데도 못 읽었다면 대개 팀 'API Token' 볼트 접근 권한이 없거나 항목/필드명이 다른 경우.
  if op_has_account; then
    echo "  ⚠ TYPESAFE_API_KEY 미주입 — 1Password에서 'TypeSafe Jev > credential'을 읽지 못했습니다."
    echo "     확인하세요:"
    echo "       1) 팀 'API Token' 볼트 접근 권한이 있는지 (없으면 팀 관리자에게 공유 요청)"
    echo "       2) 볼트에 'TypeSafe Jev' 항목 + 'credential' 필드가 있는지"
    echo "     확인 후 './mac-setup.sh --env-only' 를 실행하면 키만 다시 주입됩니다 (그전까지 TypeSafe SDK 호출은 인증 오류로 실패)."
  else
    echo "  ⚠ TYPESAFE_API_KEY 미주입 — op 계정이 아직 준비되지 않았습니다 (위 8.5 ZenHub 안내 참고)."
    echo "     op(1Password CLI) 설정을 마친 뒤 './mac-setup.sh --env-only' 를 실행하면 ZenHub·Jira·Slang GPT·DCM·Slack·TypeSafe·OpenAI 토큰이 함께 주입됩니다."
  fi
fi

# ------------------------------------------------------------
# 8.11. OPENAI_API_KEY 주입 (OpenAI API 키 — 1Password에서 자동 주입)
#
#   [이 단계가 하는 일 — 비개발자용 설명]
#   OpenAI는 ChatGPT를 만든 회사이고, 그 AI 모델(GPT 등)을 앱·스크립트에서 직접 부르려면 '키'가
#   필요하다. 다른 팀 공용 토큰과 똑같이 1Password 금고에서 읽어 ~/.zshrc에 적어준다.
#   OpenAI 공식 SDK(Python·JavaScript)는 환경변수 OPENAI_API_KEY를 알아서 읽으므로,
#   주입만 되면 코드에 키를 적지 않고 바로 쓸 수 있다.
#
#   ZenHub(8.5)·Jira(8.6)·Slang GPT(8.7)·DCM(8.8)·Slack(8.9)·TypeSafe(8.10)와 동일한 방식이며, op 계정 설정(앱 CLI 통합)
#   안내는 8.5에서 이미 처리했으므로 여기서는 반복하지 않고 '주입 시도 + 원인별 경고'만 한다.
#   ※ 팀 공용 1Password 항목: "API Token" 볼트 > "OPENAI_API_KEY" > credential 필드
#   ※ 이 값은 MCP 인증용이 아니라 SDK가 환경변수로 직접 읽는 값이라 claude mcp 등록 단계가 없다
#     (그래서 10단계 검증도 'mcp:' 형태가 아닌 단순 주입 여부만 표시 — Slang GPT·TypeSafe와 동일).
#   ※ slang_gpt(8.7)는 이 변수가 아니라 자기 전용 SLANG_GPT_API_KEY를 읽는다 — 두 변수는 서로 별개다.
#   ※ 주입 줄은 ~/.zshrc 맨 끝(~/.zshrc.local 을 읽는 줄보다 뒤)에 적히므로, ~/.zshrc.local 에 개인
#     OPENAI_API_KEY를 넣어 두었더라도 팀 키가 우선 적용된다. 프로젝트별로 다른 키가 필요하면
#     그 폴더의 .envrc(direnv)에서 export 하면 된다.
# ------------------------------------------------------------
log "OPENAI_API_KEY 주입 (1Password 공용 키 'OPENAI_API_KEY', OpenAI SDK용)"

# 값이 빈 기존 라인은 먼저 걷어낸다 (다른 토큰과 동일 — 빈 값이 남으면 SDK가 키를 읽은 것처럼
# 동작하다 호출만 인증 오류로 실패한다)
if openai_token_line_is_empty; then
  strip_openai_token_lines
  echo "  · 값이 비어 있던 기존 OPENAI_API_KEY 라인을 제거했습니다 (잘못된 인증 상태 방지)"
fi

if ! have op; then
  echo "  ⚠ op(1password-cli) 미설치 → OPENAI_API_KEY 미주입 (위 ZenHub 안내와 동일하게 op 설치 후 './mac-setup.sh --env-only' 실행)"
elif inject_openai_token; then
  echo "  ✓ OPENAI_API_KEY 주입 완료 (~/.zshrc, 키 값은 커밋되지 않음)"
else
  # op가 준비됐는데도 못 읽었다면 대개 팀 'API Token' 볼트 접근 권한이 없거나 항목/필드명이 다른 경우.
  if op_has_account; then
    echo "  ⚠ OPENAI_API_KEY 미주입 — 1Password에서 'OPENAI_API_KEY > credential'을 읽지 못했습니다."
    echo "     확인하세요:"
    echo "       1) 팀 'API Token' 볼트 접근 권한이 있는지 (없으면 팀 관리자에게 공유 요청)"
    echo "       2) 볼트에 'OPENAI_API_KEY' 항목 + 'credential' 필드가 있는지"
    echo "     확인 후 './mac-setup.sh --env-only' 를 실행하면 키만 다시 주입됩니다 (그전까지 OpenAI SDK 호출은 인증 오류로 실패)."
  else
    echo "  ⚠ OPENAI_API_KEY 미주입 — op 계정이 아직 준비되지 않았습니다 (위 8.5 ZenHub 안내 참고)."
    echo "     op(1Password CLI) 설정을 마친 뒤 './mac-setup.sh --env-only' 를 실행하면 ZenHub·Jira·Slang GPT·DCM·Slack·TypeSafe·OpenAI 토큰이 함께 주입됩니다."
  fi
fi

# ------------------------------------------------------------
# 8.12. Cocode Inc. 조직 전용 App Store Connect API 키 주입
#   앱·Bundle ID·프로파일을 브라우저 없이 관리하는 Team API 키(Admin)다.
#   Sign in with Apple 로그인 서명 키와는 별개이며, 개인/다른 조직 키는 주입하지 않는다.
# ------------------------------------------------------------
log "Cocode App Store Connect API 키 주입 (1Password 조직 전용 Team Key)"
if have op && inject_cocode_asc_key; then
  echo "  ✓ COCODE_ASC_*·COCODE_APPLE_TEAM_ID 주입 완료 (~/.zshrc, Cocode Inc. 전용)"
else
  echo "  ⚠ Cocode 조직 API 키 미주입 — 팀 'API Token' 금고 > 'Cocode App Store Connect API'의 네 필드와 조직을 확인하세요."
  echo "     기존 값은 보존됩니다. 확인 후 './mac-setup.sh --env-only' 를 다시 실행하세요."
fi

# ------------------------------------------------------------
# 8.13. --env-only 마무리: 주입 결과만 요약하고 종료 (아래 10단계 전체 검증은 돌리지 않음)
#   토큰 유무는 10단계와 같은 기준(~/.zshrc의 값)으로 판단한다 — MCP의 'Connected' 표시는
#   인증 성공을 뜻하지 않기 때문 (8.5단계 주석 참고).
# ------------------------------------------------------------
if (( ENV_ONLY )); then
  log "환경변수 업데이트 결과 (--env-only)"
  ZH_VAL=$(grep '^export ZENHUB_API_TOKEN=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export ZENHUB_API_TOKEN=//; s/^"//; s/"$//')
  JIRA_VAL=$(grep '^export JIRA_API_TOKEN=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export JIRA_API_TOKEN=//; s/^"//; s/"$//')
  SLANG_GPT_VAL=$(grep '^export SLANG_GPT_API_KEY=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export SLANG_GPT_API_KEY=//; s/^"//; s/"$//')
  # DCM은 이메일+키 두 값이 모두 있어야 인증되므로 둘 다 채워졌을 때만 '주입됨'으로 본다.
  DCM_EMAIL_VAL=$(grep '^export DCM_EMAIL=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export DCM_EMAIL=//; s/^"//; s/"$//')
  DCM_CI_KEY_VAL=$(grep '^export DCM_CI_KEY=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export DCM_CI_KEY=//; s/^"//; s/"$//')
  # slack도 DCM과 동일하게 팀 ID+봇 토큰 두 값이 모두 있어야 인증되므로 둘 다 채워졌을 때만 '주입됨'으로 본다.
  SLACK_TEAM_ID_VAL=$(grep '^export SLACK_TEAM_ID=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export SLACK_TEAM_ID=//; s/^"//; s/"$//')
  SLACK_BOT_TOKEN_VAL=$(grep '^export SLACK_BOT_TOKEN=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export SLACK_BOT_TOKEN=//; s/^"//; s/"$//')
  # TypeSafe 키는 Slang GPT와 같은 단일 값이라 값이 있으면 '주입됨'으로 본다.
  TYPESAFE_VAL=$(grep '^export TYPESAFE_API_KEY=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export TYPESAFE_API_KEY=//; s/^"//; s/"$//')
  # OpenAI 키도 같은 단일 값이라 값이 있으면 '주입됨'으로 본다.
  OPENAI_VAL=$(grep '^export OPENAI_API_KEY=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export OPENAI_API_KEY=//; s/^"//; s/"$//')
  echo "  ZENHUB_API_TOKEN: $([[ -n "$ZH_VAL" ]] && echo '✓ 주입됨' || echo '❌ 미주입 (위 안내 참고)')"
  echo "  JIRA_API_TOKEN  : $([[ -n "$JIRA_VAL" ]] && echo '✓ 주입됨' || echo '❌ 미주입 (위 안내 참고)')"
  echo "  SLANG_GPT_API_KEY: $([[ -n "$SLANG_GPT_VAL" ]] && echo '✓ 주입됨' || echo '❌ 미주입 (위 안내 참고)')"
  echo "  DCM_EMAIL/DCM_CI_KEY: $([[ -n "$DCM_EMAIL_VAL" && -n "$DCM_CI_KEY_VAL" ]] && echo '✓ 주입됨' || echo '❌ 미주입 (위 안내 참고)')"
  echo "  SLACK_TEAM_ID/SLACK_BOT_TOKEN: $([[ -n "$SLACK_TEAM_ID_VAL" && -n "$SLACK_BOT_TOKEN_VAL" ]] && echo '✓ 주입됨' || echo '❌ 미주입 (위 안내 참고)')"
  echo "  TYPESAFE_API_KEY: $([[ -n "$TYPESAFE_VAL" ]] && echo '✓ 주입됨' || echo '❌ 미주입 (위 안내 참고)')"
  echo "  OPENAI_API_KEY: $([[ -n "$OPENAI_VAL" ]] && echo '✓ 주입됨' || echo '❌ 미주입 (위 안내 참고)')"
  for asc_var in COCODE_ASC_KEY_ID COCODE_ASC_ISSUER_ID COCODE_ASC_PRIVATE_KEY_BASE64 COCODE_APPLE_TEAM_ID; do
    if grep -qE "^export ${asc_var}=.+" "$HOME/.zshrc"; then
      echo "  $asc_var: ✓ 주입됨"
    else
      echo "  $asc_var: ❌ 미주입 (위 안내 참고)"
    fi
  done
  echo ""
  if [[ -n "$ZH_VAL" || -n "$JIRA_VAL" || -n "$SLANG_GPT_VAL" || ( -n "$DCM_EMAIL_VAL" && -n "$DCM_CI_KEY_VAL" ) || ( -n "$SLACK_TEAM_ID_VAL" && -n "$SLACK_BOT_TOKEN_VAL" ) || -n "$TYPESAFE_VAL" || -n "$OPENAI_VAL" ]] || grep -qE '^export COCODE_ASC_PRIVATE_KEY_BASE64=.+' "$HOME/.zshrc"; then
    echo "✅ 완료! 새 터미널을 열거나 'source ~/.zshrc' 를 실행한 뒤 claude를 다시 켜세요."
    echo "   (jira MCP는 colima/docker 데몬이 떠 있어야 연결됩니다 — claude/cld 실행 시 꺼져 있으면 자동으로 'colima start' 시도)"
  else
    # 하나도 못 넣었으면 '완료' 배너 대신 다음 행동을 알려준다 (종료코드는 전체 설치와 같은 '경고 후 계속' 철학으로 0 유지)
    echo "⚠ 주입된 토큰이 없습니다 — 위 안내(1Password 앱 CLI 통합·금고 권한)를 마친 뒤"
    echo "   './mac-setup.sh --env-only' 를 다시 실행해 주세요."
  fi
  exit 0
fi

# ------------------------------------------------------------
# 9. 앱 권한 — Orca 전체 디스크 접근(Full Disk Access)
#   본체(run_orca_permission_step)는 파일 앞부분에 정의돼 있다 — --perms-only 가
#   설치 단계를 건너뛰고 이 단계만 실행할 수 있어야 하기 때문이다.
#   설치가 모두 끝난 뒤에 두는 이유: 권한을 켜면 Orca를 재시작해야 하는데, 설치 도중에
#   Orca를 껐다 켜면(특히 Orca 안 터미널에서 실행 중일 때) 설치가 끊길 수 있다.
# ------------------------------------------------------------
run_orca_permission_step

# ------------------------------------------------------------
# 9.5. 디스크 자동 정리 (launchd 4종)
#   본체(install_disk_cleanup)는 파일 앞부분에 정의돼 있다 — --cleanup-only 가
#   설치 단계를 건너뛰고 이 단계만 실행할 수 있어야 하기 때문이다.
# ------------------------------------------------------------
install_disk_cleanup

# ------------------------------------------------------------
# 10. 검증
# ------------------------------------------------------------
log "설치 검증"
echo "  brew    : $(brew --version 2>/dev/null | head -1 || echo '❌ (수동 설치: https://brew.sh)')"
echo "  Xcode.app: $([[ -d /Applications/Xcode.app ]] && echo '✓ 설치됨' || echo '❌ (App Store에서 설치: https://apps.apple.com/app/xcode/id497799835, 또는 mas 로그인 후 재실행)')"
echo "  서명 키체인 자동 해제: $([[ -f "$HOME/Library/LaunchAgents/im.cocode.desktop.signing-keychains.plist" ]] && echo '등록 파일 있음 (상태 확인: ./mac-setup.sh --keychains-only status)' || echo '선택형·미등록 (설정 안내: ./mac-setup.sh --keychains-only --help)')"
echo "  디스크 자동 정리: $(disk_cleanup_status)"
echo "  xcode-select: $(xcode-select -p 2>/dev/null || echo '❌ (Xcode.app 설치 필요 — App Store)')"
# 1Password Nightly 확장(External Extensions 드롭인) 등록 여부 — Chrome과 ego lite가 같은 폴더를 읽어 한 번만 확인한다.
echo "  1Password Nightly 확장(Chrome·ego lite): $([[ -f "$EXTERNAL_EXT_DIR/$OP_EXT_ID.json" ]] && echo '✓ 등록됨 (브라우저 재실행 후 확인 창에서 확장 사용 클릭)' || echo "❌ (수동 설치: $OP_EXT_URL)")"
[[ ! -f "$EXTERNAL_EXT_DIR/$OLD_ZENHUB_EXT_ID.json" ]] \
  || echo "    ↳ ⚠ 예전 ZenHub 확장 등록이 남아 있습니다 (수동: sudo rm \"$EXTERNAL_EXT_DIR/$OLD_ZENHUB_EXT_ID.json\")"
# Stats: 메뉴막대 앱이라 '설치됨'과 '메뉴막대에 보임'이 다르다 — 설치 여부만 확인하고 최초 실행은 마지막 안내로 넘긴다.
echo "  Stats.app: $([[ -d /Applications/Stats.app || -d "$HOME/Applications/Stats.app" ]] && echo '✓ 설치됨 (메뉴막대에 안 보이면 최초 1회 실행 필요)' || echo '❌ (수동 설치: brew install --cask stats)')"
echo "  Caffeine.app: $([[ -d /Applications/Caffeine.app || -d "$HOME/Applications/Caffeine.app" ]] && echo '✓ 설치됨 (메뉴막대에 안 보이면 최초 1회 실행 필요)' || echo '❌ (macOS 14 이상 필요 · 수동 설치: brew install --cask domzilla-caffeine)')"
# ego lite: '설치됨'과 '에이전트에서 쓸 수 있음'이 다르다 — ego-browser 명령과 에이전트용 스킬은 앱을 처음 실행할 때
#   (온보딩) 앱이 만들기 때문이다. 셋(명령·Claude Code 스킬·Codex 스킬)이 모두 없으면 '첫 실행 전',
#   하나라도 있으면 각각의 상태를 따로 보여 준다(명령만 없거나 스킬만 없는 경우도 그대로 드러난다).
#   스킬 위치: Claude Code ~/.claude/skills/ego-browser · Codex ~/.agents/skills/ego-browser (ego lite 공식 가이드)
if [[ -d "/Applications/ego lite.app" || -d "$HOME/Applications/ego lite.app" ]]; then
  EGO_CMD=$([[ -x "$HOME/.local/bin/ego-browser" ]] || have ego-browser && echo '✓' || echo '❌')
  EGO_SKILL_CLAUDE=$([[ -e "$HOME/.claude/skills/ego-browser" ]] && echo '✓' || echo '❌')
  EGO_SKILL_AGENTS=$([[ -e "$HOME/.agents/skills/ego-browser" ]] && echo '✓' || echo '❌')
  if [[ "$EGO_CMD$EGO_SKILL_CLAUDE$EGO_SKILL_AGENTS" == '❌❌❌' ]]; then
    echo "  ego lite: ✓ 설치됨 — 아직 첫 실행 전입니다 (open -a \"ego lite\" 로 최초 1회 실행해 첫 설정을 마치면 ego-browser 명령과 에이전트 스킬이 등록됩니다)"
  else
    echo "  ego lite: ✓ 설치됨 · ego-browser 명령 $EGO_CMD · 에이전트 스킬 — Claude Code $EGO_SKILL_CLAUDE · Codex $EGO_SKILL_AGENTS"
    if [[ "$EGO_CMD$EGO_SKILL_CLAUDE$EGO_SKILL_AGENTS" == *❌* ]]; then
      echo "    ↳ ❌는 ego lite가 아직 만들지 못한 것입니다 — 첫 설정을 마쳤는지 확인하고 ego lite를 완전히 종료했다 다시 실행해 보세요 (에이전트는 먼저 설치돼 있어야 스킬이 들어갑니다. 스킬이 있는데 에이전트에서 안 보이면 그 에이전트를 완전히 종료했다 다시 실행)"
    fi
  fi
else
  echo "  ego lite: ❌ (수동 설치: https://lite.ego.app/ko 에서 Mac용 다운로드)"
fi
echo "  fvm     : $(fvm --version 2>/dev/null || echo '❌ (수동 설치: brew install leoafarias/fvm/fvm)')"
# flutter 는 `… | head -1 || echo '❌'` 로 쓰면 안 된다 — 파이프 결과는 head 의 것(항상 성공)이라
#   설치가 안 돼 있어도 ❌ 대신 빈칸이 나온다. 그래서 have 로 먼저 있는지 확인한다.
echo "  flutter : $(have flutter && flutter --version 2>/dev/null | head -1 || echo "❌ (수동 설치: fvm install $TEAM_FLUTTER_VERSION && fvm global $TEAM_FLUTTER_VERSION)")"
# dart 는 따로 깔지 않는다 — Flutter SDK 에 함께 들어 있다.
echo "  dart    : $(dart --version 2>/dev/null || echo "❌ (fvm global $TEAM_FLUTTER_VERSION 실행 후 새 터미널에서 확인)")"
echo "  go      : $(go version 2>/dev/null || echo '❌')"
echo "  python  : $(pyenv exec python --version 2>/dev/null || echo '❌')"
echo "  node    : $(node --version 2>/dev/null || echo '❌')"
echo "  npm     : $(npm --version 2>/dev/null || echo '❌')"
echo "  claude  : $(claude --version 2>/dev/null || echo '❌ (수동 설치: curl -fsSL https://claude.ai/install.sh | bash)')"
echo "  codex   : $(codex --version 2>/dev/null || echo '❌ (수동 설치: brew install --cask codex)')"
# agy는 최초 실행이 대화형 로그인 마법사라, 검증에서는 버전 호출 대신 바이너리 존재만 확인한다.
echo "  agy(antigravity): $(have agy && echo '✓ 설치됨 (최초 실행 시 agy 로 Google 로그인)' || echo '❌ (수동 설치: curl -fsSL https://antigravity.google/cli/install.sh | bash)')"
echo "  slack   : $(slack --version 2>/dev/null || echo '❌ (수동 설치: curl -fsSL https://downloads.slack-edge.com/slack-cli/install.sh | bash)')"
echo "  lefthook: $(lefthook version 2>/dev/null || echo '❌ (수동 설치: brew install lefthook)')"
echo "  cloudflared: $(cloudflared --version 2>/dev/null || echo '❌ (수동 설치: brew install cloudflared)')"
echo "  firebase: $(firebase --version 2>/dev/null || echo '❌ (수동 설치: curl -sL https://firebase.tools | bash 또는 npm install -g firebase-tools)')"
echo "  terraform: $(have terraform && terraform version 2>/dev/null | head -1 || echo '❌ (수동 설치: brew install hashicorp/tap/terraform)')"
echo "  trail   : $(trail --version 2>/dev/null || echo '❌ (수동 설치: DO_NOT_TRACK=1 npm install -g @trailhq/trail-code)')"
# trail 사용 통계: 6.7단계에서 껐는지 확인한다(trail 이 없으면 줄을 건너뛴다).
have trail && echo "  trail 통계: $(trail telemetry status 2>/dev/null | head -1 | sed 's/^telemetry: //' || echo '확인 불가')"
# 상태줄(ccstatusline / Awesome CC Statusline): 둘 다 brew formula가 아니라
#   npx/curl 실행형이라 have로 확인할 수 없다 — ~/.claude/settings.json의
#   statusLine 키 등록 여부로 판정한다 (어느 쪽이 등록됐는지는 구분하지 않는다).
echo "  상태줄(statusline): $(grep -q '\"statusLine\"' "$HOME/.claude/settings.json" 2>/dev/null \
  && echo '✓ 등록됨 (Claude Code에서 적용)' \
  || echo '❌ 미등록 (수동 설정: npx -y ccstatusline@latest 또는 curl -fsSL https://raw.githubusercontent.com/AwesomeJun/CC-statusline/main/install.sh | bash -s -- small)')"
# 터미널 글꼴: 프롬프트 아이콘이 ? 로 깨지지 않는지 — Terminal.app 에서 실행했을 때만 읽어 볼 수 있다.
if [[ "$TERM_PROGRAM" == "Apple_Terminal" ]]; then
  TERM_FONT="$(osascript -e 'tell application "Terminal" to get font name of default settings' 2>/dev/null)"
  case "$TERM_FONT" in
    MesloLG*) echo "  터미널 글꼴: ✓ $TERM_FONT" ;;
    *)        echo "  터미널 글꼴: ❌ ${TERM_FONT:-확인 불가} (Terminal 설정 > 프로필 > 서체를 MesloLGS NF로 변경)" ;;
  esac
fi
echo "  git email: $(git config --global user.email 2>/dev/null || echo '❌ (git config --global user.email <이메일> 로 설정)')"
# GitHub 인증(gh): 3.4단계에서 1Password 토큰으로 자동 로그인을 시도한 결과 — 이게 돼 있어야
# 아래 cocode-skills·cob(co-bricks) 둘 다 설치된다.
echo "  GitHub 인증(gh): $(have gh && gh auth status >/dev/null 2>&1 \
  && echo '✓ 인증됨' \
  || echo '❌ (1Password "API Token" 볼트의 "GitHub API Token" 항목 확인 또는 gh auth login 후 재실행)')"
# AWS 로그인: 3.6단계 결과 — 로그인은 시간이 지나면 만료되므로 실제 호출로 확인한다.
echo "  AWS 로그인: $(aws_logged_in && echo '✓ 로그인됨' || echo '❌ (AWS를 쓴다면: aws login)')"
# 연결을 시도하지 않고 설정 파일의 등록 여부만 확인한다. 실제 인증은 새 세션에서 확인한다.
for mcp_name in cob dart figma marionette atlassian mobbin slack zenhub law-mcp chrome-devtools playwright; do
  if have jq && jq -e --arg name "$mcp_name" \
    '.mcpServers[$name] != null' "$HOME/.claude.json" >/dev/null 2>&1; then
    echo "  mcp:claude:$mcp_name: ✓ 등록됨 (연결·인증은 새 세션에서 확인)"
  else
    echo "  mcp:claude:$mcp_name: ❌ 미등록 (./mac-setup.sh 재실행 · 6.6단계 확인)"
  fi
done
# op는 '설치됨'과 '설정됨(1Password 앱 CLI 통합)'이 다르다 — 설치만 되고 통합이 꺼져 있으면 토큰을 못 읽는다.
# 8.5단계에서 이미 판정한 OP_STATUS를 그대로 쓴다 (여기서 op를 다시 부르면 앱 승인 대기로 멈출 수 있음).
case "${OP_STATUS:-missing}" in
  ready)     echo "  op(1Password CLI): ✓ 설치 + 팀 계정 연결됨" ;;
  # 원인은 두 가지다 — 앱 CLI 통합이 꺼졌거나, 통합은 켰지만 'API Token' 금고 권한이 없거나.
  # 여기서 op를 다시 불러 구분하면 또 멈출 수 있으므로, 확인 순서만 알려준다.
  not-ready)
    echo "  op(1Password CLI): ⚠ 설치됨 (설정 미완료 — 토큰을 읽지 못했습니다)"
    echo "     ① 1Password 앱 > 설정(⌘,) > 개발자 > '1Password CLI와 통합' 체크 확인 → './mac-setup.sh --env-only' 실행"
    echo "     ② 이미 켜져 있다면 팀 'API Token' 금고 접근 권한이 없는 경우입니다 → 팀 관리자에게 공유 요청"
    ;;
  *)         echo "  op(1Password CLI): ❌ (brew install --cask 1password-cli 후 './mac-setup.sh --env-only' 실행)" ;;
esac
ZH_VAL=$(grep '^export ZENHUB_API_TOKEN=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export ZENHUB_API_TOKEN=//; s/^"//; s/"$//')
# 토큰 유무는 ~/.zshrc 값으로 판단한다. `claude mcp list`의 'Connected'는 서버 연결만 뜻할 뿐
# 인증 성공을 뜻하지 않는다 — 토큰이 비어도 Connected로 보이고 실제 호출만 실패한다.
echo "  mcp:zenhub: $(jq -e '.mcpServers.zenhub != null' "$HOME/.claude.json" >/dev/null 2>&1 \
  && echo "✓ 등록됨$([[ -n "$ZH_VAL" ]] && echo ' + 토큰 주입됨 (새 터미널에서 적용)' || echo ' (⚠ 토큰 미주입 — 1Password 앱 CLI 통합 후 --env-only 재실행)')" \
  || echo '❌')"
# jira(mcp-atlassian): Docker + Jira REST 직결 — zenhub와 동일 기준으로 등록/주입 상태를 본다.
JIRA_VAL=$(grep '^export JIRA_API_TOKEN=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export JIRA_API_TOKEN=//; s/^"//; s/"$//')
echo "  mcp:atlassian(jira): $(jq -e '.mcpServers.atlassian != null' "$HOME/.claude.json" >/dev/null 2>&1 \
  && echo "✓ 등록됨$([[ -n "$JIRA_VAL" ]] && echo ' + 토큰 주입됨 (새 터미널·docker 실행 중이어야 적용)' || echo ' (⚠ 토큰 미주입 — 1Password 앱 CLI 통합/볼트 권한 확인 후 --env-only 재실행)')" \
  || echo '❌')"
# slang_gpt 키: MCP가 아니라 CLI가 셸 환경변수로 직접 읽는 값이라 등록 여부 없이 주입 여부만 본다.
SLANG_GPT_VAL=$(grep '^export SLANG_GPT_API_KEY=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export SLANG_GPT_API_KEY=//; s/^"//; s/"$//')
echo "  SLANG_GPT_API_KEY: $([[ -n "$SLANG_GPT_VAL" ]] \
  && echo '✓ 주입됨 (새 터미널에서 적용 — slang_gpt 다국어 자동 번역용)' \
  || echo '❌ 미주입 (1Password 앱 CLI 통합/볼트 권한 확인 후 --env-only 재실행)')"
# DCM CI 인증 키: MCP가 아니라 dcm CLI가 셸 환경변수로 직접 읽는 값이라 등록 여부 없이 주입 여부만 본다.
#   이메일+키 두 값이 모두 있어야 인증되므로 둘 다 채워졌을 때만 '주입됨'으로 표시한다.
DCM_EMAIL_VAL=$(grep '^export DCM_EMAIL=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export DCM_EMAIL=//; s/^"//; s/"$//')
DCM_CI_KEY_VAL=$(grep '^export DCM_CI_KEY=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export DCM_CI_KEY=//; s/^"//; s/"$//')
echo "  DCM_EMAIL/DCM_CI_KEY: $([[ -n "$DCM_EMAIL_VAL" && -n "$DCM_CI_KEY_VAL" ]] \
  && echo '✓ 주입됨 (새 터미널에서 적용 — DCM CI 라이선스 인증용)' \
  || echo '❌ 미주입 (1Password 앱 CLI 통합/볼트 권한 확인 후 --env-only 재실행)')"
# slack: MCP가 등록됐어도 SLACK_TEAM_ID·SLACK_BOT_TOKEN 둘 다 있어야 실제 호출이 된다 (DCM과 동일 기준).
SLACK_TEAM_ID_VAL=$(grep '^export SLACK_TEAM_ID=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export SLACK_TEAM_ID=//; s/^"//; s/"$//')
SLACK_BOT_TOKEN_VAL=$(grep '^export SLACK_BOT_TOKEN=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export SLACK_BOT_TOKEN=//; s/^"//; s/"$//')
echo "  mcp:slack: $(jq -e '.mcpServers.slack != null' "$HOME/.claude.json" >/dev/null 2>&1 \
  && echo "✓ 등록됨$([[ -n "$SLACK_TEAM_ID_VAL" && -n "$SLACK_BOT_TOKEN_VAL" ]] && echo ' + 토큰 주입됨 (새 터미널에서 적용)' || echo ' (⚠ 토큰 미주입 — 1Password 앱 CLI 통합/볼트 권한 확인 후 --env-only 재실행)')" \
  || echo '❌')"
# TypeSafe Jev 키: MCP가 아니라 TypeSafe SDK가 셸 환경변수로 직접 읽는 값이라 등록 여부 없이 주입 여부만 본다 (Slang GPT와 동일).
TYPESAFE_VAL=$(grep '^export TYPESAFE_API_KEY=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export TYPESAFE_API_KEY=//; s/^"//; s/"$//')
echo "  TYPESAFE_API_KEY: $([[ -n "$TYPESAFE_VAL" ]] \
  && echo '✓ 주입됨 (새 터미널에서 적용 — TypeSafe Jev SDK용)' \
  || echo '❌ 미주입 (1Password 앱 CLI 통합/볼트 권한 확인 후 --env-only 재실행)')"
# OpenAI 키: MCP가 아니라 OpenAI SDK가 셸 환경변수로 직접 읽는 값이라 등록 여부 없이 주입 여부만 본다 (Slang GPT·TypeSafe와 동일).
OPENAI_VAL=$(grep '^export OPENAI_API_KEY=' "$HOME/.zshrc" 2>/dev/null | tail -1 | sed 's/^export OPENAI_API_KEY=//; s/^"//; s/"$//')
echo "  OPENAI_API_KEY: $([[ -n "$OPENAI_VAL" ]] \
  && echo '✓ 주입됨 (새 터미널에서 적용 — OpenAI SDK용)' \
  || echo '❌ 미주입 (1Password 앱 CLI 통합/볼트 권한 확인 후 --env-only 재실행)')"
for asc_var in COCODE_ASC_KEY_ID COCODE_ASC_ISSUER_ID COCODE_ASC_PRIVATE_KEY_BASE64 COCODE_APPLE_TEAM_ID; do
  if grep -qE "^export ${asc_var}=.+" "$HOME/.zshrc"; then
    echo "  $asc_var: ✓ 주입됨 (Cocode Inc. API용)"
  else
    echo "  $asc_var: ❌ 미주입 (--env-only 재실행)"
  fi
done
# Dart 글로벌 패키지 5줄 — 본체는 파일 앞부분의 print_dart_packages_verification 에 있다
#   (--dart-only 마무리에서도 같은 출력을 써야 해서 함수로 뽑아 두었다)
print_dart_packages_verification
CS_COUNT=$(ls -d "$HOME/.claude/plugins/marketplaces/cocode-skills/plugins"/*/ 2>/dev/null | grep -c .)
echo "  cocode-skills: $([[ "$CS_COUNT" -gt 0 ]] && echo "✓ ${CS_COUNT}개 플러그인" || echo '❌ (위 GitHub 인증(gh) 확인 후 재실행)')"
echo "  android : $([[ -x "$ANDROID_HOME/platform-tools/adb" ]] && echo "✓ $ANDROID_HOME" || echo '❌')"
echo "  ndk     : $([[ -n "${ANDROID_NDK_HOME:-}" && -d "${ANDROID_NDK_HOME:-}" ]] && echo "✓ $ANDROID_NDK_HOME" || echo '❌')"
echo "  avd     : $([[ -n "${AVD_NAME:-}" ]] && "$AVDMANAGER" list avd 2>/dev/null | grep -q "$AVD_NAME" && echo "✓ $AVD_NAME" || echo '❌')"
# Orca 전체 디스크 접근: 9단계에서 판정한 값을 쓰되, 그 뒤에 권한을 켰을 수도 있으니 한 번 더 조회한다
#   (권한 조회는 파일 읽기 한 번이라 화면을 멈추지 않는다 — op와 달리 승인 대기가 없다).
if [[ "$ORCA_FDA_STATE" != "missing-app" ]]; then ORCA_FDA_STATE="$(orca_fda_state)"; fi
case "$ORCA_FDA_STATE" in
  allowed)     echo "  Orca 전체 디스크 접근: ✓ 허용됨 (Orca를 완전히 종료했다 다시 실행해야 적용됩니다)" ;;
  denied)      echo "  Orca 전체 디스크 접근: ❌ 거부로 기록됨 (tccutil reset SystemPolicyAllFiles $ORCA_BUNDLE_ID 후 './mac-setup.sh --perms-only')" ;;
  unset)       echo "  Orca 전체 디스크 접근: ❌ 미설정 ('./mac-setup.sh --perms-only' 로 설정 창 안내를 다시 받을 수 있습니다)" ;;
  missing-app) echo "  Orca 전체 디스크 접근: — (Orca 미설치)" ;;
  *)           echo "  Orca 전체 디스크 접근: ⚠ 확인 불가 — 이 터미널에 권한이 없어 '조회만' 못 한 것입니다 (시스템 설정 > 개인정보 보호 및 보안 > 전체 디스크 접근 권한에서 Orca 토글로 직접 확인)" ;;
esac

echo ""
echo "✅ 완료! 다음 단계:"
echo "  1. 새 터미널을 열거나: source ~/.zshrc"
echo "  2. Orca를 완전히 종료(⌘Q, 메뉴막대 아이콘까지)했다가 다시 실행하세요"
echo "     ↳ 9단계에서 켠 '전체 디스크 접근 권한'은 앱이 시작하는 시점에 읽히므로, 재시작 전에는 적용되지 않습니다"
echo "     ↳ 권한을 아직 안 켰거나 폴더 허용 창이 계속 뜬다면: ./mac-setup.sh --perms-only (설치는 건너뛰고 권한 안내만 다시 실행)"
echo "  3. p10k 테마 설정이 없다면: p10k configure"
echo "  4. Android Studio 실행 후 flutter doctor (SDK/NDK/AVD는 이미 자동 설치·구성됨)"
echo "  5. Claude Code 로그인: claude"
echo "     ↳ 함께 설치된 다른 AI 코딩 CLI도 최초 1회 로그인이 필요합니다: codex(실행: codex, ChatGPT 계정) · agy(실행: agy, Antigravity=Google 계정)"
echo "     ↳ Slack CLI로 직접 앱을 개발하려면 최초 1회 워크스페이스 로그인이 필요합니다: slack login (slack MCP는 아래 7번의 팀 공용 토큰으로 별도 인증)"
echo "     ↳ Claude Code 하단 상태줄(모델·비용·컨텍스트·git 상태)은 6.5단계에서 이미 자동으로 설정됐을 겁니다 — ccstatusline이 대화형이라 등록에 실패하면 Awesome CC Statusline(size: small)이 자동으로 대신 등록됩니다. 직접 위젯을 골라 커스터마이징하고 싶다면 \`npx -y ccstatusline@latest\`를, 다른 크기로 바꾸고 싶다면 \`curl -fsSL https://raw.githubusercontent.com/AwesomeJun/CC-statusline/main/install.sh | bash -s -- <크기>\`를 실행하면 됩니다(크기: xs/s/m/l/xl). 되돌리려면 settings.json의 statusLine 키만 지우면 됩니다"
echo "  6. Claude Code에서 /mcp 실행 → figma·mobbin OAuth 로그인 (최초 1회, Mobbin 유료 플랜 필요)"
echo "     ↳ claude mcp list 로 기본 MCP 11개의 실제 연결을 확인하세요"
echo "     ↳ jira(atlassian)는 더 이상 OAuth 로그인이 필요 없습니다 — zenhub처럼 1Password 팀 공용 토큰으로 인증합니다"
echo "  7. zenhub·jira·slang_gpt·DCM·slack·TypeSafe·OpenAI 토큰·Cocode 조직 키(1Password CLI): 실행 중 8.5~8.12단계의 설정 안내를 마치면 자동 주입됩니다"
echo "     ↳ 1Password 앱 로그인(team-cocodeinc) → 설정(⌘,) > 개발자 > '1Password CLI와 통합' 체크"
echo "       ('개발자' 탭이 없으면 설정 > 보안 > 'Touch ID로 잠금 해제'를 먼저 켜세요)"
echo "       확인: op account list 에 팀 계정이 보이면 성공 · 건너뛰었다면 './mac-setup.sh --env-only' 로 토큰만 다시 주입할 수 있습니다"
echo "     ↳ jira 토큰은 팀 'API Token' 볼트 > 'Laputa Atlassian API Token' > 'Jira API Token' 필드(개발팀 공용 계정"
echo "       dev@cocode.im)에서 읽어 주입됩니다. jira MCP는 sooperset/mcp-atlassian(Docker) — Jira REST 직결(Rovo 우회)"
echo "     ↳ SLANG_GPT_API_KEY(slang_gpt 다국어 자동 번역용)는 같은 볼트 > 'Slang GPT API Token' > 'credential' 필드에서"
echo "       읽어 주입됩니다. MCP가 아니라 slang_gpt CLI가 환경변수로 직접 읽는 값이라 별도 로그인이 없습니다"
echo "     ↳ DCM_EMAIL·DCM_CI_KEY(DCM CI 라이선스 인증용)는 같은 볼트 > 'DCM CI CD' 항목의 사용자명(username)·자격 증명(credential)"
echo "       두 필드에서 읽어 주입됩니다. 이 역시 MCP가 아니라 dcm CLI가 환경변수로 직접 읽는 값이라 별도 로그인이 없습니다"
echo "     ↳ SLACK_TEAM_ID·SLACK_BOT_TOKEN(slack MCP용)은 같은 볼트 > 'Cocode Slack' 항목의 SLACK_TEAM_ID·SLACK_BOT_TOKEN"
echo "       두 필드에서 읽어 주입됩니다. slack MCP는 @modelcontextprotocol/server-slack(npx) — 새 터미널에서 claude 실행 시 적용"
echo "     ↳ TYPESAFE_API_KEY(TypeSafe Jev 판단형 AI 모델용)는 같은 볼트 > 'TypeSafe Jev' > 'credential' 필드에서"
echo "       읽어 주입됩니다. MCP가 아니라 TypeSafe SDK(Python·JavaScript)가 환경변수로 직접 읽는 값이라 별도 로그인이 없습니다"
echo "     ↳ OPENAI_API_KEY(OpenAI API용)는 같은 볼트 > 'OPENAI_API_KEY' > 'credential' 필드에서"
echo "       읽어 주입됩니다. MCP가 아니라 OpenAI SDK(Python·JavaScript)가 환경변수로 직접 읽는 값이라 별도 로그인이 없습니다"
echo "       (~/.zshrc 맨 끝에 적히므로 ~/.zshrc.local 의 개인 키보다 팀 키가 우선합니다 — 프로젝트별 키는 그 폴더의 .envrc 에 두세요)"
echo "     ↳ 주입 후에는 반드시 '새 터미널'에서 claude를 다시 실행하세요."
echo "     ↳ Cocode 조직 App Store Connect 키는 'Cocode App Store Connect API'에서 네 필드를 함께 읽습니다."
echo "       COCODE_ASC_KEY_ID·COCODE_ASC_ISSUER_ID·COCODE_ASC_PRIVATE_KEY_BASE64·COCODE_APPLE_TEAM_ID를 사용하세요."
echo "       claude 실행 시점의 환경변수에서 토큰을 읽으므로, 예전 터미널에서 띄운 claude는 토큰을 못 읽습니다."
echo "       (jira MCP가 docker로 뜨는데, colima가 꺼져 있으면 새 .zshrc의 claude/cld 함수가 자동으로 'colima start'를 시도합니다 — 최초 콜드 스타트는 수십 초 걸릴 수 있으니 미리 켜두면 더 빠릅니다)"
echo "  8. GitHub 인증(gh)이 '❌'이면 cocode-skills·cob(co-bricks) 둘 다 설치되지 않습니다 (3.4단계에서 시도)"
echo "     ↳ 자동 로그인은 팀 'API Token' 볼트 > 'GitHub API Token' > 'credential' 필드(레포 read 권한 PAT)에서"
echo "       읽어 처리됩니다 — 항목이 없다면 팀 관리자에게 생성을 요청한 뒤 스크립트를 재실행하세요"
echo "     ↳ 그래도 안 되면 수동으로: gh auth login 후 스크립트 재실행"
echo "       (cob만 다시 깔면 되는 상황이면 './mac-setup.sh --dart-only' 가 더 빠릅니다 — cocode-skills는 전체 재실행이 필요)"
echo "     ↳ AWS를 쓴다면 — 로그인을 건너뛰었거나 만료됐을 때: aws login (브라우저 로그인)"
echo "  9. lefthook(Git 훅)은 레포마다 한 번씩 켜야 합니다 — lefthook.yml 이 있는 프로젝트 폴더에서: lefthook install"
echo "     ↳ 이걸 해야 커밋·푸시할 때 포맷/린트/테스트가 자동으로 돌아갑니다 (설정 파일이 없는 레포에서는 할 일 없음)"
echo " 10. Stats(시스템 모니터)는 최초 1회 직접 실행해야 메뉴막대에 나타납니다: open -a Stats"
echo "     ↳ 실행 후 Stats 설정에서 '로그인 시 시작'을 켜 두면 다음부터는 자동으로 떠 있습니다"
echo "     ↳ Caffeine(잠자기 방지)도 최초 1회 실행하세요: open -a Caffeine — 메뉴막대의 커피잔을 누르면 켜지고, 다시 누르면 꺼집니다"
echo " 11. ego lite(에이전트용 브라우저)를 최초 1회 직접 실행해 첫 설정(온보딩)을 마치세요: open -a \"ego lite\""
echo "     ↳ 온보딩에서 Chrome 데이터(로그인·쿠키·확장·북마크)를 가져올지 한 번 묻습니다 — 가져오면 에이전트가 내 로그인 상태를 그대로 씁니다"
echo "     ↳ 끝나면 ego-browser 명령(보통 ~/.local/bin)과 에이전트용 스킬이 등록됩니다 — Claude Code는 ~/.claude/skills, Codex는 ~/.agents/skills (위 설치 검증의 ego lite 줄에서 확인 · 에이전트는 먼저 설치돼 있어야 합니다)"
echo "     ↳ 이미 켜 둔 에이전트는 완전히 종료했다가 다시 실행해야 스킬이 보입니다 (Claude Code는 Cowork가 아니라 Code 모드에서 사용)"
echo "     ↳ 에이전트는 권한 확인 없는 모드로 실행해야 ego lite를 조작할 수 있습니다 — 권한·샌드박스를 끄는 모드이니 믿는 프로젝트에서만 쓰세요:"
echo "       claude → 팀 .zshrc 의 claude 함수가 이미 --dangerously-skip-permissions · codex → codex-ego (팀 .zshrc 를 쓰는 경우, 새 터미널에서 적용)"
echo "     ↳ 스킬 불러오기(벤더 가이드, 데스크톱 앱 기준): /ego-browser 입력 후 선택 (Codex는 /ego 입력 후 목록에서 선택) — 터미널에서는 ego-browser 스킬을 불러온 뒤 작업을 입력하세요"
echo " 12. Trail-code(trail)를 레포에서 쓰려면(선택) — AGENTS.md가 trail 안내를 담은 프로젝트 폴더에서: trail init --dry-run"
echo "     ↳ 먼저 --dry-run 으로 어떤 파일이 생기고 바뀌는지 확인한 뒤, 괜찮을 때만 trail init 을 실행하세요 (필수가 아닙니다)"
echo "     ↳ trail init 으로 생기는 .claude/settings.json·.trail/ 을 커밋할지는 레포 성격에 따라 팀이 정합니다 — 이 스크립트는 권하지 않습니다"
echo "     ↳ trail init 은 내 Claude 메모·과거 대화를 읽어 .trail/learnings/ 에 저장할 수 있습니다 — 커밋하기 전에 그 폴더의 내용을 꼭 확인하세요"
echo "     ↳ 내 PC 전체 설정(~/.claude 등)을 건드리고 싶지 않다면 trail init --no-global (그래도 그 레포 안의 .claude/settings.local.json 에는 훅이 들어갑니다)"
echo "     ↳ 새로 만든 작업 폴더(git worktree)에는 지도가 자동으로 생기지 않으니 trail build 를 한 번 실행하세요 (이후에는 질의할 때 바뀐 부분만 자동 갱신)"
echo "     ↳ 사용 통계는 꺼 두었습니다(하루 한 번 새 버전 확인은 남습니다). 상태 확인: trail telemetry status"
echo " 13. 재부팅 후 서명 키체인을 자동 해제하려면(선택): ./mac-setup.sh --keychains-only --help"
echo "     ↳ 1Password 원본을 login 키체인에 암호화 보관합니다. 등록 후에는 --keychains-only verify로 반복 서명을 검증하세요"
