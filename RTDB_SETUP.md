# 알까기 RTDB 비교 테스트

일반 주소에서는 기존 Firestore 대전을 사용합니다. 아래 작업은 RTDB 실험용입니다. 로그인, 방명록, 랭킹, AI 대전은 기존 방식을 유지합니다.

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

## 3. 두 명이 함께 확인하기

웹 변경 사항을 커밋하고 푸시한 다음 Pages 배포가 끝나면 서로 다른 계정 두 개로 같은 종류의 주소에 접속합니다.

- [일반 대전](https://loenna.github.io/hotseawookkang/#games)
- [RTDB 테스트 대전](https://loenna.github.io/hotseawookkang/?alk=rtdb#games)

알까기 → 게임 실행 후 상단의 ‘알까기 · RTDB 테스트’ 표시를 확인합니다. 양쪽에서 매칭 대전을 누릅니다. 공사중 스티커는 유지되며 클릭할 수 있습니다. 두 대기열은 분리되어 서로 매칭되지 않습니다.

같은 기기와 네트워크에서 두 버전을 번갈아 플레이하며 상대 선택 표시, 발사 전달, 턴 전환, 일시정지 및 재개, 퇴장 감지를 비교합니다. 내 발사는 두 버전 모두 즉시 실행됩니다. 시험을 마치면 일반 주소로 다시 접속하면 됩니다.

## 참고

- 테스트 링크는 주소를 아는 로그인 사용자가 이용할 수 있습니다. 운영자 전용은 아닙니다.
- 게임 데이터는 alkV1 아래에만 저장하며 운영 Firestore 대전 데이터는 복사하지 않습니다.
- 방 접근과 턴 전환은 규칙으로 제한합니다. 물리 결과는 발사한 기기가 계산하므로 서버가 모든 돌의 궤적을 검증하지는 않습니다.
- [Firebase 공식 웹 설정 안내](https://firebase.google.com/docs/database/web/start?hl=ko)
