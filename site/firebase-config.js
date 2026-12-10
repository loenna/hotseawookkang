// Firebase Console > Project settings > Your apps에서 웹 앱 설정값을 복사해 입력하세요.
// Firebase Web API key는 브라우저에 노출되는 식별자입니다. 데이터 접근은 Firestore Rules로 제한합니다.
export const firebaseConfig = {
	apiKey: "",
	authDomain: "",
	projectId: "",
	appId: "",
};

export const firebaseConfigured = Object.values(firebaseConfig).every(
	(value) => typeof value === "string" && value.trim().length > 0,
);
