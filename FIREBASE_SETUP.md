# SHRIMP SHOT Firebase 설정 안내

이 웹사이트는 **Google 로그인**으로 플레이어를 구분하고, **Cloud Firestore**에 닉네임과 최고 점수를 저장합니다. 랭킹에는 Google 이메일을 저장하거나 표시하지 않습니다.

## 1. Firebase 프로젝트와 웹 앱 만들기

1. [Firebase Console](https://console.firebase.google.com/)을 엽니다.
2. **프로젝트 추가**를 눌러 새 프로젝트를 만듭니다.
3. 프로젝트 화면에서 **웹 앱 추가** 버튼(웹 아이콘 `</>`)을 선택합니다.
4. 앱 이름은 `SHRIMP SHOT`처럼 알아보기 쉬운 이름으로 입력합니다.
5. 웹 앱이 만들어지면 Firebase 설정 코드가 표시됩니다. 여기서 다음 네 값을 복사합니다.
   - `apiKey`
   - `authDomain`
   - `projectId`
   - `appId`
6. 컴퓨터의 `D:\Project_MSK\site\firebase-config.js` 파일을 열어 네 값을 각각 입력하고 저장합니다.

예를 들어 Firebase가 보여준 값이 `apiKey: "abc123"`이라면, 파일의 `apiKey: ""` 부분을 `apiKey: "abc123"`으로 바꾸시면 됩니다. 다른 값도 같은 방식으로 입력해 주세요.

웹 앱 설정값은 웹페이지에서 Firebase 프로젝트를 찾기 위한 공개 식별자입니다. 데이터 접근 제한은 아래 Firestore 규칙이 담당합니다. **서비스 계정 키, 비밀번호, 개인 액세스 토큰은 이 파일에 넣지 마세요.**

## 2. Google 로그인 켜기

1. Firebase Console 왼쪽 메뉴에서 **Authentication**을 엽니다.
2. **Sign-in method**(로그인 방법) 탭에서 **Google**을 선택하고 사용 설정을 켭니다.
3. 같은 Authentication 설정의 **Authorized domains**(승인된 도메인)에 `loenna.github.io`를 추가합니다.

도메인에는 `https://`를 붙이지 말고, `/hotseawookkang/` 같은 저장소 경로도 넣지 마세요. 입력할 값은 `loenna.github.io`입니다.

## 3. Firestore 데이터베이스와 보안 규칙 설정

1. Firebase Console에서 **Firestore Database**를 엽니다.
2. **데이터베이스 만들기**를 눌러 데이터베이스를 생성합니다.
3. 생성 후 **Rules**(규칙) 탭을 엽니다.
4. 저장소의 `D:\Project_MSK\site\firestore.rules` 파일 내용을 전부 복사해 규칙 편집 칸에 붙여넣고 **Publish**(게시)를 누릅니다.

이 규칙은 랭킹 읽기를 허용하고, 로그인한 사용자가 본인 UID에 해당하는 점수 문서만 만들거나 수정하도록 제한합니다. 닉네임은 2~16자이며, 저장된 최고 점수는 낮아지지 않게 설정되어 있습니다. 점수 문서 삭제는 허용하지 않습니다.

## 4. 웹사이트에 적용하기

1. `firebase-config.js`에 네 설정값을 저장합니다.
2. 변경한 파일을 GitHub 저장소에 커밋하고 푸시합니다.
3. **Actions** 탭에서 GitHub Pages 배포 작업이 성공했는지 확인합니다.
4. 사이트에 접속해 Google 로그인, 닉네임 저장, 게임 종료 후 최고 점수 저장, 전체 랭킹 표시를 확인합니다.

랭킹에는 플레이어가 직접 고른 닉네임과 최고 점수만 표시됩니다. 이메일은 공개 랭킹 문서에 기록하지 않습니다.

## 알아둘 점

현재 점수는 브라우저에서 게임 결과를 받아 저장합니다. Firestore 규칙은 사용자가 다른 사람의 문서를 수정하지 못하게 하지만, 게임을 조작한 점수인지까지 판별하지는 못합니다. 친구끼리 가볍게 경쟁하는 초기 버전에는 사용할 수 있으며, 부정 점수를 더 강하게 막으려면 나중에 서버 검증 기능을 추가해야 합니다.
