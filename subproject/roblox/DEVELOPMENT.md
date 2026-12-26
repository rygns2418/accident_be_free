# Roblox판의 소스와 검증 방법

게임을 플레이하거나 Studio에서 편집할 때는 [첫 주행과 내 맵 만들기](README.md)만 보면 됩니다. 이 문서는 코스나 주행 코드를 고친 뒤 플레이스를 다시 만드는 개발자용입니다.

## 사본과 소스 관리

- `AccidentBefree.rbxl`은 Studio에서 즉시 열 수 있는 플레이스입니다. 원하는 이름으로 별도 파일을 저장해 두면 Studio에서 편집한 사본을 빌드 결과와 구별하기 쉽습니다.
- 빌드 도구는 Godot 프로젝트와 이 폴더의 소스를 입력으로 사용합니다. Studio에서 사본에 적용한 변경은 자동으로 소스에 반영되지 않습니다. 재생성 후에도 남길 변경은 원본 도로, 변환 코드 또는 `src/`에 반영하세요.
- `subproject/.gdignore`로 Godot의 원래 가져오기 대상에서 이 폴더를 제외했습니다. Godot 게임 자체는 Roblox나 빌드 도구 없이 실행됩니다.
- 로컬 검증 파일과 의존성은 `.work/`에만 만듭니다. 테스트용 플레이스에는 자동 입력을 실행하는 코드가 있으므로 본인 게임으로 게시할 때는 **AccidentBefree.rbxl**을 사용하세요.

## 재생성

Windows x64, PowerShell 7, Python 3.10 이상(`python` 명령), OpenGL 3 렌더링이 가능한 데스크톱 환경을 사용합니다. 첫 빌드는 [Godot 4.6.1](https://github.com/godotengine/godot/releases/tag/4.6.1-stable), [Lune 0.11.2](https://github.com/lune-org/lune/releases/tag/v0.11.2), [Luau 0.751](https://github.com/luau-lang/luau/releases/tag/0.751), [StyLua 2.7.0](https://github.com/JohnnyMorganz/StyLua/releases/tag/v2.7.0)을 각 프로젝트의 배포 저장소에서 받아 SHA-256을 비교한 뒤 `.work/bin/`에 풉니다. 별도 Roblox 플러그인, API 키, Python 패키지가 필요하지 않습니다.

저장소 루트에서 실행합니다. 첫 명령은 기존 플레이스를 보존한 채 검증한 결과를 `.work/Rebuilt.rbxl`에 저장합니다.

```powershell
Set-Location .\subproject\roblox
pwsh -NoProfile -File .\tools\build.ps1 -Check
```

| 선택 사항 | 동작 |
| --- | --- |
| `-Check` | Luau 주행 규칙, 도로, 교통, 단편 성공 및 실패, 양방향 자유·연습 주행을 검사합니다. |
| `-UseCache` | 이미 추출한 `.parts` 및 `.route`를 재사용합니다. Luau 소스만 고친 경우에 사용하세요. |
| `-Studio` | 추가로 로컬에 설치된 Studio를 실행해 새 테스트용 사본에서 주행과 지면을 확인합니다. |
| `-Release` | 요청한 검사가 모두 성공하면 `AccidentBefree.rbxl`을 갱신합니다. 열려 있으면 중단하고, 기존 파일은 `.work/BeforeBuild-*.rbxl`에 복사합니다. |

최종 파일을 갱신할 때는 Studio에서 해당 파일을 닫고 아래 명령을 실행합니다.

```powershell
pwsh -NoProfile -File .\tools\build.ps1 -Check -Studio -Release
```

배포본에 있는 소스와 파트를 다시 읽어 검사하거나 이전 추출 결과로 Studio의 메뉴, 주행, 시점, 되감기만 빠르게 점검할 수도 있습니다.

```powershell
.\.work\bin\lune.exe run tests/place AccidentBefree.rbxl
pwsh -NoProfile -File .\tools\studio-test.ps1 -Quick
.\.work\bin\stylua.exe --check --syntax Luau --column-width 110 src tests tools/build.luau
```

### 추출 로그 확인

현재 Godot 4.6.1에서 코스 추출 프로세스가 종료될 때 원본의 글꼴 및 셰이더 리소스가 남았다는 경고가 나타날 수 있습니다. 로그는 `.work/export.err`에 보존합니다. 빌드 도구는 종료 시점의 리소스 해제 진단을 별도로 표시합니다. 그 밖의 오류, 추출한 장면 수, 후속 기하 검사 및 실제 플레이스 검사를 각각 확인합니다. Roblox에서 플레이할 때는 이 추출 프로세스를 실행하지 않습니다.

## 지형과 판정 데이터

1. [export.gd](tools/export.gd)가 원본 장면을 빌드하고 모델의 변환 행렬, 조명, 신호, 글자, 충돌 영역과 교통 경로를 추출합니다. `MultiMesh`의 변환 행렬을 얻기 위해 렌더러를 사용합니다. `--headless`는 Godot의 초기 리소스 가져오기에만 사용합니다.
2. [geometry.py](tools/geometry.py)가 휘어진 노면과 교차로를 직육면체 및 쐐기 모양으로 나누고, 경로의 비활성 경계와 방향지시등 전환 지점을 유지하면서 차량 경로를 압축합니다. 좌표는 각 맵의 원점을 더한 후 **1 m당 3.5 스터드**로 변환합니다.
3. [build.luau](tools/build.luau)가 `Workspace/Map`에 Roblox 파트를 배치하고, UTF-8 경계를 지켜 나눈 경로 데이터와 소스 코드를 플레이스에 내장합니다. 원본 영상과 녹음은 읽지 않습니다. 게임 실행 중 파일, 외부 서버 또는 Godot에 접근할 필요가 없습니다.
4. [place.luau](tests/place.luau)가 직렬화한 파일을 다시 열어 소스, 경로 데이터, 파트 수와 크기, 시작 카메라, 예제 간판, 테스트 코드 혼입 여부를 확인합니다.

일반 코스의 `points` 한 행은 거리(m), X, Y, Z, 중앙 경계, 우측 도로 끝, 버스차로 경계, 차선 비트 마스크, 분기부 곡선 차선 순서입니다. 기준점에서의 가로 위치는 진행 방향 오른쪽이 양수입니다. 회전 중에는 차의 실제 위치를 기준 경로에 투영해 거리를 계산합니다. 표시는 `Workspace/Map`, 주행 데이터는 `ReplicatedStorage/Routes` 아래에 맵별로 저장됩니다.

| 바꿀 항목 | 수정 시작점 |
| --- | --- |
| 병점역행 도로와 풍경 | [dongtan_route.gd](../../scripts/dongtan_route.gd), [course_scenery.gd](../../scripts/course_scenery.gd), [dongtan.gd](../../scripts/dongtan.gd) |
| 금호어울림행 도로와 풍경 | [home_route.gd](../../scripts/home_route.gd), [home_scenery.gd](../../scripts/home_scenery.gd), [home_course.gd](../../scripts/home_course.gd) |
| 단편 도로와 상황 | [street.gd](../../scripts/street.gd), [crossing_street.gd](../../scripts/crossing_street.gd), [Lessons](src/Lessons.luau) |
| 운전 감각, 차로와 충돌, 평가 | [Driver](src/Driver.luau), [Road](src/Road.luau), [Session](src/Session.luau), [Rules](src/Rules.luau) |
| 신호와 교통, 급제동, 교차 차량, 보행자 | [Traffic](src/Traffic.luau), [View](src/View.luau) |
| 코스 이름, 메뉴, 키 입력 | [Catalog](src/Catalog.luau), [UI](src/UI.luau), [Start](src/Start.client.luau) |
| 다음 안내 지점, 실시간 지도, 전체 지도 | [Guidance](src/Guidance.luau), [Navigator](src/Navigator.luau), [Overview](src/Overview.luau) |
| 안내 문구, 시점, 음성 | [원본 문구](../../tools/byeongjeom_navigation.ps1), [Prompts](src/Prompts.luau), [NavigationVoice](src/NavigationVoice.luau) |
| 실내, 계기판, 거울, 효과음 | [Models](src/Models.luau), [Instruments](src/Instruments.luau), [Mirror](src/Mirror.luau), [Sound](src/Sound.luau) |

빌더가 원본 문구를 읽어 `NavigationVoice`의 문자열 속성에 넣습니다. 한국어 음성은 [AudioTextToSpeech](https://create.roblox.com/docs/reference/engine/classes/AudioTextToSpeech)로 다음 문장만 미리 불러옵니다. 지점 통과 후 늦게 준비된 안내는 건너뜁니다. 기기나 서비스 상태로 음성이 재생되지 않아도 화면 안내와 주행은 계속됩니다.

Studio에서 `ReplicatedStorage → Drive → Sound`를 선택하면 문자열 속성을 추가할 수 있습니다. `Road`, `Motor`, `Relay`, `Impact`, `Horn`에 본인이 사용 권한이 있고 해당 게임에 허용된 소리의 `rbxassetid://숫자`를 넣으면 각 기본 효과음을 교체합니다. 사용자 지정 소리는 게시 전 해당 게임에서 권한과 재생 여부를 확인하세요.

## 로컬 검증이 확인하는 범위

- [재시작 검사](tests/restart.luau)는 짧은 누름과 취소, [하이브리드 검사](tests/hybrid.luau)는 회생제동과 배터리 충전량 복원, [안내 검사](tests/prompts.luau)는 양방향 코스의 속도별 발화 지점과 중간 출발·되감기를 확인합니다.

- [회귀 검사](tests/regression.luau)는 25cm 간격으로 중심 경로를 확인하고, 방향지시등 자동 해제, 좌우 확인 유효 시간, 후진, 스쿨존 가속, 빨간불, 제한속도 여유, 버스전용차로 침범, 되감기와 중간 출발을 검사합니다.
- [내비게이션 검사](tests/guidance.luau)는 8개 맵의 출발점부터 도착점까지 3m 간격으로 차량 위치와 경로를 대조하고, 안내 전환 지점과 이전 위치 복귀를 확인합니다. Studio에서는 첫 화면의 경로 표시와 주행 중 안내 문구의 잘림 및 겹침도 검사합니다.
- [전용차로 검사](tests/bus.luau)는 원본에서 별도로 추출한 전용차로 다각형과 일반 차량의 회전한 차체를 대조합니다.
- [단편 검사](tests/short.luau)는 6개 성공 경로와 깜빡이, 양쪽 확인 또는 비상등을 일부러 생략한 실패 경로를 비교합니다. [일반 코스 검사](tests/drive.luau)는 시뮬레이션에 가속·감속·조향과 시선 입력을 공급합니다. 두 방향 모두 신호와 회전을 지키며 접촉 없이 도착해야 통과합니다.
- [Studio 검사](tools/studio-test.ps1)는 [Studio CLI](https://create.roblox.com/docs/studio/cli)로 임시 파일을 열고 [StudioTestService](https://create.roblox.com/docs/reference/engine/classes/StudioTestService)를 사용합니다. 메뉴 전환과 재생을 확인한 뒤 주행을 가속 실행합니다. 60분의 1초 단위로 운전을 계산하고 0.4초마다 렌더링과 레이캐스트로 실제 도로가 차 아래 있는지 확인합니다. 재요청 후에도 지면이 없거나 높이 차이가 25cm를 넘으면 실패합니다. 검사는 게시하거나 계정 설정을 바꾸지 않습니다.
- 결과는 `.work/PlayTest-*.log`에 남습니다. `PORT_FINISH` 뒤에 맵, 성공 여부, 주행 거리(m), 접촉 수, 돌발 수, 검사 횟수, 재요청, 바닥 누락, 높이 초과, 최대 오차(m)가 기록됩니다. 이 오차는 게임의 지면과 주행 좌표 간 차이입니다. 실제 도로 측량 오차를 뜻하지 않습니다.

## 실행 구조와 한계

`StarterPlayerScripts/AccidentBefree`가 입력과 각 플레이어의 연습 세션을 담당합니다. 서버의 [RoadFocus](src/Focus.server.luau)는 허용된 맵 이름과 진행 거리를 바탕으로 주변 도로를 불러올 위치만 제어합니다. 점수와 실패 판정은 로컬 연습용이며 서버 경쟁 기록으로 사용하기에 적합하지 않습니다. Studio에서 직접 오브젝트를 움직인 뒤에는 해당 구간의 충돌, 카메라, 차량 경로를 함께 확인하세요. 구간별 파트가 많으므로 원거리 경관은 기기의 그래픽 품질과 스트리밍에 따라 차이가 날 수 있습니다.
