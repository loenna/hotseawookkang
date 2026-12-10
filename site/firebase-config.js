// Firebase Console > Project settings > Your apps에서 웹 앱 설정값을 복사해 입력하세요.
// Firebase Web API key는 브라우저에 노출되는 식별자입니다. 데이터 접근은 Firestore Rules로 제한합니다.
export const firebaseConfig = {
	apiKey: "AIzaSyAW7yXXc6ivihFZW8ounUJKSh5zul_31kY",
	authDomain: "hotseawookkang-gg.firebaseapp.com",
	projectId: "hotseawookkang-gg",
	appId: "1:901389559385:web:4149c2095bf2f40fc27348",
};

export const firebaseConfigured = Object.values(firebaseConfig).every(
	(value) => typeof value === "string" && value.trim().length > 0,
);
