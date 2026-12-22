# usage-line

Claude Code 터미널의 입력창 바로 아래에 사용량을 한 줄로 보여주는 플러그인(mod)입니다. 세팅 스크립트의 2.5단계에서 자동으로 설치되고, 모든 프로젝트에 적용됩니다.

```
5시간 ██░░░░░░░░ 24% 15:00 초기화  주간 █████████░ 91% 12/25 15:00 초기화  컨텍스트 █░░░░░░░░░ 12%
```

- 70%부터 노란색, 90%부터 빨간색입니다. 터미널이 90칸보다 좁으면 퍼센트만 보여줍니다.
- 한도 정보가 없는 계정(API 과금 등)에는 한도 대신 이 세션의 추정 비용을 보여줍니다.
- 이미 쓰는 상태줄(`statusLine` 설정)은 그대로 두고 그 아래에 한 줄을 더합니다.
- 한도 수치는 Claude의 첫 응답 뒤에 나타납니다. 외부로 보내는 정보는 없습니다.

## 직접 설치·제거

```bash
claude plugin marketplace add coco-de/desktop
claude plugin install usage-line@cocode-desktop --scope user
claude plugin uninstall usage-line@cocode-desktop
```

## 고친 뒤 확인

`plugin.json`의 `version`을 올려야 이미 설치한 사람에게도 반영됩니다.

```bash
claude plugin validate claude-plugins/usage-line
claude plugin test claude-plugins/usage-line
```
