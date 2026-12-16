# Firebase 설정 안내

이 문서는 나중에 `매새깡.GG`에 Google 로그인과 SHRIMP SHOT 점수 랭킹을 연결할 때 사용하는 안내입니다.

> **현재는 계정과 랭킹 기능을 보류한 상태입니다.** 지금 웹사이트는 Firebase 코드를 불러오지 않으므로, Firebase 설정값만 입력해도 로그인이나 점수 저장이 시작되지는 않습니다. 이 기능을 다시 진행할 때 아래 Firebase 콘솔 설정과 웹사이트 코드 연결을 함께 완료해야 합니다.

## 준비할 것

- Google 계정
- Firebase 프로젝트를 만들 때 사용할 프로젝트 이름
- GitHub Pages 주소: `https://loenna.github.io/hotseawookkang/`

## 1. Firebase 프로젝트와 웹 앱 만들기

1. [Firebase Console](https://console.firebase.google.com/)에 접속해 Google 계정으로 로그인합니다.
2. **프로젝트 추가**를 눌러 새 프로젝트를 만들고 안내에 따라 완료합니다.
3. 프로젝트 화면에서 웹 앱 추가 아이콘 `</>`를 선택합니다.
4. 앱 이름을 입력합니다. 예: `매새깡.GG`
5. 앱 등록 후 표시되는 Firebase 설정 정보에서 다음 값을 찾습니다.
   - `apiKey`
   - `authDomain`
   - `projectId`
   - `appId`
6. 컴퓨터에서 `D:\Project_MSK\site\firebase-config.js` 파일을 엽니다.
7. Firebase가 알려준 값으로 빈 문자열을 바꿉니다. 예를 들어 `apiKey: ""`는 `apiKey: "Firebase에서_복사한_값"`으로 바꿉니다. 나머지 세 값도 같은 방식으로 입력하고 저장합니다.

이 설정값은 브라우저에서 Firebase 프로젝트를 찾기 위한 정보입니다. 비밀번호, 서비스 계정 키, 개인 액세스 토큰은 여기에 넣지 마세요.

## 2. Google 로그인 사용 설정하기

1. Firebase Console 왼쪽 메뉴에서 **Authentication**을 엽니다.
2. **시작하기**가 보이면 먼저 누릅니다.
3. **Sign-in method(로그인 방법)**에서 **Google**을 선택합니다.
4. 사용 설정을 켜고 저장합니다. 지원 이메일을 물어보면 사용할 이메일을 선택합니다.
5. Authentication 설정의 **Settings(설정) → Authorized domains(승인된 도메인)**을 엽니다.
6. `loenna.github.io`가 목록에 있는지 확인합니다. 없다면 도메인을 추가합니다.

도메인에는 `https://`와 저장소 경로를 넣지 않습니다. 입력할 값은 `loenna.github.io`입니다.

## 3. Firestore 데이터베이스 만들기

1. Firebase Console에서 **Firestore Database**를 엽니다.
2. **데이터베이스 만들기**를 누릅니다.
3. 데이터베이스 위치를 선택합니다. 위치는 나중에 바꾸기 어려우므로 주 사용 지역과 가까운 곳을 고릅니다.
4. 보안 규칙 선택 화면이 나오면 테스트 모드 대신 **프로덕션 모드**를 선택합니다.
5. 데이터베이스 생성이 끝나면 **Rules(규칙)** 탭을 엽니다.
6. 이 저장소의 `D:\Project_MSK\site\firestore.rules` 파일을 엽니다.
7. 파일 내용을 전부 복사해 Firebase 규칙 편집 칸에 붙여넣고 **Publish(게시)**를 누릅니다.

현재 규칙은 `players` 문서의 공개 읽기를 허용하고, 로그인한 사용자가 자신의 UID 문서만 만들거나 수정하도록 제한합니다. 닉네임은 2~16자이고 SHRIMP SHOT 최고 점수와 운빨 게임 기록은 이전보다 나빠질 수 없습니다. 운빨 게임 기록은 `luckBestStreak`(최고 연속 성공 횟수)과 `luckBestProbability`(그 기록의 누적 확률, 퍼센트 숫자) 필드에 저장합니다. 계정 생성 시에는 각각 `0`, `100`으로 시작하고, 성공할 때마다 확률은 `100 × 0.5^연속 성공 횟수`로 줄어듭니다. 예를 들어 2회 연속 성공은 25%입니다. 이메일은 랭킹 문서에 저장하지 않습니다.

## 4. 웹사이트에 Firebase 연결하기

웹사이트 코드 연결은 완료했습니다. 현재 코드에는 Google 로그인, 닉네임 저장, 게임별 TOP 10 랭킹이 포함되어 있습니다. SHRIMP SHOT은 점수를, 운빨 게임은 최고 연속 성공 횟수와 그 누적 확률을 기록합니다.

1. `site/firebase-config.js`의 네 값이 본인 Firebase 웹 앱 정보와 일치하는지 확인합니다.
2. Firebase Console의 **Firestore Database → Rules**에 `site/firestore.rules`의 최신 내용을 게시했는지 확인합니다. 운빨 게임 필드인 `luckBestStreak`, `luckBestProbability`가 포함된 규칙이어야 합니다.
3. 변경 파일을 GitHub 저장소에 커밋하고 푸시합니다.
4. GitHub 저장소의 **Actions** 탭에서 Pages 배포 작업이 성공했는지 확인합니다.
5. 배포가 끝나면 사이트를 열어 Google 로그인과 기록 저장을 확인합니다.

## 5. 연결 후 확인하기

Firebase 코드 연결과 배포를 마친 다음, GitHub Pages 사이트에서 아래 순서로 확인합니다.

1. Google 로그인이 되고 닉네임을 저장할 수 있습니다.
2. SHRIMP SHOT을 플레이하고 시간이 끝나면 새 최고 점수가 저장됩니다.
3. 운빨 게임에서 연속 성공 후 실패하면 더 높은 기록이 저장됩니다.
4. 로그아웃 상태에서도 두 게임의 랭킹을 볼 수 있습니다.
5. 다른 계정은 기존 계정의 닉네임이나 기록을 수정할 수 없습니다.

오류가 나면 먼저 브라우저 주소가 `https://loenna.github.io/hotseawookkang/`인지, `firebase-config.js`의 네 값이 빠짐없이 입력됐는지, 승인 도메인에 `loenna.github.io`가 있는지 확인합니다.

## 담장 너머 멍냥전 친구 대전

AI 대전은 로그인 없이 실행됩니다. 친구 대전을 열기 전에 Firebase 콘솔에서 해당 프로젝트의 Firestore Database → 규칙을 엽니다. 기존 콘솔에만 추가한 규칙이 있으면 먼저 보관하고, 기존 규칙과 site/firestore.rules의 차이를 확인해 yardRooms 블록을 players와 같은 깊이에 추가한 뒤 게시합니다. GitHub Pages 배포만으로 Firestore 규칙이 갱신되지는 않습니다.

서로 다른 두 계정으로 로그인하고 홈에서 닉네임을 등록합니다. 한 사람이 방 만들기를 누르고 다른 사람이 6자리 코드를 입력하면 시작됩니다. 같은 코드로 재입장하면 진행 기록을 복원합니다. 나가기를 누르면 두 사람 모두 대전이 끝나고 방 문서가 삭제됩니다. 탭을 닫아 남은 방은 생성 2시간 뒤부터 접근이 차단되며 자동 삭제되지는 않습니다.

## 점수 조작에 관한 안내

게임 기록은 브라우저에서 Firebase로 전송합니다. Firestore 규칙은 다른 사용자의 문서를 수정하지 못하게 하고 저장 기록이 나빠지는 것을 막지만, 플레이 결과가 정당한지 서버에서 검증하지는 않습니다. 부정 기록까지 막으려면 나중에 서버 검증 기능을 추가해야 합니다.
