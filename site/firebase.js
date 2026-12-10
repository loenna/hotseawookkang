import { initializeApp } from "https://www.gstatic.com/firebasejs/13.4.0/firebase-app.js";
import {
	GoogleAuthProvider,
	getAuth,
	onAuthStateChanged,
	signInWithPopup,
	signOut,
} from "https://www.gstatic.com/firebasejs/13.4.0/firebase-auth.js";
import {
	collection,
	doc,
	getDoc,
	getFirestore,
	limit,
	onSnapshot,
	orderBy,
	query,
	serverTimestamp,
	setDoc,
	runTransaction,
	updateDoc,
	where,
} from "https://www.gstatic.com/firebasejs/13.4.0/firebase-firestore.js";
import { firebaseConfig, firebaseConfigured } from "./firebase-config.js";

const authStatus = document.querySelector("#authStatus");
const signInButton = document.querySelector("#googleSignInButton");
const signOutButton = document.querySelector("#signOutButton");
const nicknameForm = document.querySelector("#nicknameForm");
const nicknameInput = document.querySelector("#nicknameInput");
const rankMessage = document.querySelector("#rankMessage");
const rankFootMessage = document.querySelector("#rankFootMessage");
const leaderboardList = document.querySelector("#leaderboardList");
const gameFrame = document.querySelector(".game-frame");

function showEmptyRanking(message) {
	leaderboardList.replaceChildren();
	const row = document.createElement("li");
	row.className = "leaderboard-empty";
	row.textContent = message;
	leaderboardList.append(row);
}

if (!firebaseConfigured) {
	authStatus.textContent = "Firebase 프로젝트 설정을 입력하면 Google 로그인과 점수 저장이 활성화됩니다.";
	signInButton.disabled = true;
	rankFootMessage.textContent = "Firebase 설정 필요";
	showEmptyRanking("아직 랭킹을 불러올 수 없습니다.");
} else {
	const app = initializeApp(firebaseConfig);
	const auth = getAuth(app);
	const db = getFirestore(app);
	const googleProvider = new GoogleAuthProvider();
	googleProvider.setCustomParameters({ prompt: "select_account" });
	let currentUser = null;
	let hasProfile = false;

	function renderLeaderboard(snapshot) {
		leaderboardList.replaceChildren();
		if (snapshot.empty) {
			showEmptyRanking("첫 기록을 남겨 상위 랭킹에 도전해보세요.");
			return;
		}
		snapshot.docs.forEach((entry, index) => {
			const player = entry.data();
			const row = document.createElement("li");
			row.className = "leaderboard-entry";
			const place = document.createElement("span");
			place.className = "leaderboard-place";
			place.textContent = String(index + 1).padStart(2, "0");
			const name = document.createElement("span");
			name.className = "leaderboard-name";
			name.textContent = player.nickname;
			const score = document.createElement("span");
			score.className = "leaderboard-score";
			score.textContent = `${Number(player.bestScore || 0).toLocaleString("ko-KR")}점`;
			row.append(place, name, score);
			leaderboardList.append(row);
		});
	}

	const leaderboardQuery = query(collection(db, "players"), where("bestScore", ">", 0), orderBy("bestScore", "desc"), limit(10));
	onSnapshot(leaderboardQuery, renderLeaderboard, (error) => {
		console.error("Leaderboard read failed", error);
		rankFootMessage.textContent = "랭킹을 불러오지 못했습니다. Firestore Rules를 확인해 주세요.";
	});

	signInButton.addEventListener("click", async () => {
		signInButton.disabled = true;
		rankMessage.textContent = "Google 로그인 창을 여는 중입니다.";
		try {
			await signInWithPopup(auth, googleProvider);
			rankMessage.textContent = "로그인되었습니다. 랭킹 닉네임을 설정해 주세요.";
		} catch (error) {
			console.error("Google sign-in failed", error);
			rankMessage.textContent = error.code === "auth/unauthorized-domain"
				? "Firebase Authentication의 승인된 도메인에 loenna.github.io를 추가해 주세요."
				: error.code === "auth/popup-blocked"
					? "브라우저에서 팝업을 허용한 뒤 다시 시도해 주세요."
					: "로그인하지 못했습니다. Google 로그인 제공자와 승인 도메인 설정을 확인해 주세요.";
		} finally {
			signInButton.disabled = Boolean(currentUser);
		}
	});

	signOutButton.addEventListener("click", async () => {
		try {
			await signOut(auth);
			rankMessage.textContent = "로그아웃되었습니다.";
		} catch (error) {
			console.error("Sign-out failed", error);
			rankMessage.textContent = "로그아웃하지 못했습니다.";
		}
	});

	nicknameForm.addEventListener("submit", async (event) => {
		event.preventDefault();
		if (!currentUser) return;
		const nickname = nicknameInput.value.trim();
		const length = Array.from(nickname).length;
		if (length < 2 || length > 16) {
			rankMessage.textContent = "닉네임은 2~16자로 입력해 주세요.";
			return;
		}

		const profileRef = doc(db, "players", currentUser.uid);
		const button = nicknameForm.querySelector("button");
		button.disabled = true;
		try {
			const profile = await getDoc(profileRef);
			if (profile.exists()) {
				await updateDoc(profileRef, { nickname, updatedAt: serverTimestamp() });
			} else {
				await setDoc(profileRef, {
					nickname,
					bestScore: 0,
					normalHits: 0,
					bagsCompleted: 0,
					timeShrimpHits: 0,
					createdAt: serverTimestamp(),
					updatedAt: serverTimestamp(),
				});
			}
			hasProfile = true;
			rankMessage.textContent = "닉네임이 저장되었습니다. 이제 게임 점수가 기록됩니다.";
		} catch (error) {
			console.error("Nickname save failed", error);
			rankMessage.textContent = "닉네임을 저장하지 못했습니다. Firestore Rules를 확인해 주세요.";
		} finally {
			button.disabled = false;
		}
	});

	onAuthStateChanged(auth, async (user) => {
		currentUser = user;
		signInButton.hidden = Boolean(user);
		signInButton.disabled = Boolean(user);
		signOutButton.hidden = !user;
		nicknameForm.hidden = !user;
		hasProfile = false;

		if (!user) {
			authStatus.textContent = "Google 로그인 후 점수를 저장할 수 있습니다.";
			nicknameInput.value = "";
			return;
		}

		authStatus.textContent = "로그인되었습니다. 랭킹에 표시할 닉네임을 설정해 주세요.";
		try {
			const profile = await getDoc(doc(db, "players", user.uid));
			if (profile.exists()) {
				hasProfile = true;
				nicknameInput.value = profile.data().nickname || "";
				const saveButton = nicknameForm.querySelector("button");
				saveButton.textContent = "닉네임 저장";
				authStatus.textContent = "로그인됨 · 점수를 저장하고 랭킹에 참여할 수 있습니다.";
			} else {
				nicknameInput.value = "";
			}
		} catch (error) {
			console.error("Profile read failed", error);
			rankMessage.textContent = "프로필을 불러오지 못했습니다. Firestore Rules를 확인해 주세요.";
		}
	});

	async function saveGameResult(result) {
		if (!currentUser) {
			rankMessage.textContent = "점수를 저장하려면 먼저 Google 로그인을 해 주세요.";
			return;
		}
		if (!hasProfile) {
			rankMessage.textContent = "점수를 저장하려면 먼저 랭킹 닉네임을 설정해 주세요.";
			return;
		}
		const score = Number(result.score);
		if (!Number.isSafeInteger(score) || score < 0) return;

		const profileRef = doc(db, "players", currentUser.uid);
		try {
			const savedNewBest = await runTransaction(db, async (transaction) => {
				const profile = await transaction.get(profileRef);
				if (!profile.exists()) throw new Error("Player profile is missing");
				if (score <= Number(profile.data().bestScore || 0)) return false;
				transaction.update(profileRef, {
					bestScore: score,
					normalHits: Number(result.normalHits) || 0,
					bagsCompleted: Number(result.bagsCompleted) || 0,
					timeShrimpHits: Number(result.timeShrimpHits) || 0,
					updatedAt: serverTimestamp(),
				});
				return true;
			});
			rankMessage.textContent = savedNewBest ? "새 최고 점수를 저장했습니다!" : "기록을 확인했습니다. 현재 최고 점수는 유지됩니다.";
		} catch (error) {
			console.error("Score save failed", error);
			rankMessage.textContent = "점수를 저장하지 못했습니다. Firestore Rules를 확인해 주세요.";
		}
	}

	window.addEventListener("message", (event) => {
		if (event.source !== gameFrame.contentWindow || event.origin !== window.location.origin) return;
		if (event.data?.type !== "shrimp-shot-result") return;
		void saveGameResult(event.data);
	});
}
