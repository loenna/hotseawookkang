# 알까기 Realtime Database 운영 안내

알까기 매칭 대전은 RTDB를 사용합니다. 기존 데이터베이스는 그대로 사용합니다. 대전 채팅을 처음 적용할 때는 아래 2번에 따라 database.rules.json의 최신 규칙을 게시해 주세요. 기존 규칙만으로는 채팅을 전송할 수 없습니다. 로그인, 방명록, 랭킹 및 AI 대전은 기존 방식을 유지합니다.

## 1. 데이터베이스 확인

1. [Firebase 콘솔](https://console.firebase.google.com/project/hotseawookkang-gg/database)에서 hotseawookkang-gg 프로젝트를 선택합니다.
2. 빌드 → Realtime Database로 이동합니다. 이미 있다면 기존 주소와 규칙을 확인하고 2번으로 넘어갑니다.
3. 없다면 데이터베이스 만들기 → 싱가포르(asia-southeast1) → 잠금 모드 → 사용 설정을 선택합니다.
4. 데이터 탭에 표시되는 주소를 확인합니다. 코드에서 예상하는 주소는 `https://hotseawookkang-gg-default-rtdb.asia-southeast1.firebasedatabase.app`입니다.
5. 실제 주소가 다르면 [site/firebase-config.js](site/firebase-config.js)의 firebaseConfig 객체 안에 `databaseURL: "실제 데이터베이스 주소",` 항목을 추가합니다. 키에 빈 문자열을 넣으면 사이트의 Firebase 설정 검사를 통과하지 못합니다.

## 2. RTDB 규칙 게시

1. Realtime Database → 규칙 탭을 엽니다. Firestore 규칙은 그대로 둡니다.
2. 새로 만든 잠금 모드 DB라면 [database.rules.json](database.rules.json)의 전체 내용을 복사해 붙여 넣고 게시합니다.
3. 기존 RTDB 데이터나 규칙이 있다면 전체 교체를 피하고 rules 아래에 alkV1 부분만 병합합니다. 상위 경로가 공개 읽기 또는 쓰기를 허용하면 하위 규칙이 이를 막을 수 없으므로 기존 권한을 먼저 확인합니다.

GitHub Pages 배포는 RTDB 규칙을 게시하지 않습니다.

## 3. 배포 후 확인

두 기기에서 페이지를 새로고침한 뒤 서로 다른 계정으로 로그인하고 [미니게임](https://loenna.github.io/hotseawookkang/#games) → 알까기 → 매칭 대전을 누릅니다. 기존 링크의 `?alk=rtdb` 유무와 관계없이 같은 RTDB 대기열에 들어갑니다.

이전 버전을 계속 열어 둔 사용자는 옛 Firestore 대기열에 남을 수 있습니다. 진행 중인 판은 자동 이전하지 않습니다.

## 대전 채팅

- 매칭이 성사되면 바둑판 아래에서 상대와 대화할 수 있습니다. 채팅을 접어도 새 메시지 수가 표시됩니다.
- 한 번에 100자까지 보낼 수 있으며, 빠른 연속 전송을 제한합니다. 대전 화면에는 최근 50개만 표시합니다.
- 대전방의 chat 아래에는 양쪽의 최신 메시지 한 개씩만 유지합니다. 종료하거나 나가면 화면의 대화를 지우고 방 삭제 시 서버의 메시지도 삭제합니다. 별도 대화 기록은 저장하지 않습니다.

## 복구 및 참고

- 전체 복구가 필요하면 site/firebase.js의 useRealtime을 false로 바꾸고 다시 배포합니다. Firestore용 installAlkkagi 함수와 기존 규칙은 보존했습니다. 개별 연결 실패 시에는 다른 대기열로 자동 이동하지 않습니다.
- 게임 데이터는 alkV1 아래에만 저장하며 운영 Firestore 대전 데이터는 복사하지 않습니다.
- 방 접근과 턴 전환은 규칙으로 제한합니다. 물리 결과는 발사한 기기가 계산하므로 서버가 모든 돌의 궤적을 검증하지는 않습니다.
- [Firebase 공식 웹 설정 안내](https://firebase.google.com/docs/database/web/start?hl=ko)
