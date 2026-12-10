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
const shrimpLeaderboard = document.querySelector("#shrimpLeaderboardList");
const luckLeaderboard = document.querySelector("#luckLeaderboardList");
const gameFrame = document.querySelector("#gameFrame");
const activeRankTitle = document.querySelector("#activeRankTitle");
const activeLeaderboard = document.querySelector("#activeLeaderboard");
let shrimpRankingSnapshot = null;
let luckRankingSnapshot = null;
let activeGameKey = gameFrame.dataset.game || null;

function showEmptyRanking(list, message) {
	list.replaceChildren();
	const row = document.createElement("li");
	row.className = "leaderboard-empty";
	row.textContent = message;
	list.append(row);
}

function renderLeaderboard(list, snapshot, formatRecord) {
	list.replaceChildren();
	if (snapshot.empty) {
		showEmptyRanking(list, "아직 기록이 없습니다. 첫 기록에 도전해 보세요!");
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
		name.textContent = player.nickname || "이름 없음";
		const record = document.createElement("span");
		record.className = "leaderboard-score";
		record.textContent = formatRecord(player);
		row.append(place, name, record);
		list.append(row);
	});
}

function formatProbability(savedProbability, streak) {
	const probability = Number.isFinite(Number(savedProbability))
		? Number(savedProbability)
		: Math.pow(0.5, Number(streak) || 0) * 100;
	return probability < 0.01 ? "<0.01" : probability.toLocaleString("ko-KR", { maximumFractionDigits: 2 });
}

function renderActiveRanking(gameKey) {
	const isLuckGame = gameKey === "luck";
	activeRankTitle.textContent = isLuckGame ? "운빨 도전 랭킹" : "SHRIMP SHOT 랭킹";
	const snapshot = isLuckGame ? luckRankingSnapshot : shrimpRankingSnapshot;
	if (!snapshot) {
		showEmptyRanking(activeLeaderboard, "랭킹을 불러오는 중입니다.");
		return;
	}
	if (isLuckGame) {
		renderLeaderboard(activeLeaderboard, snapshot,
			(player) => `${Number(player.luckBestStreak || 0)}회 · ${formatProbability(player.luckBestProbability, player.luckBestStreak)}%`);
	} else {
		renderLeaderboard(activeLeaderboard, snapshot,
			(player) => `${Number(player.bestScore || 0).toLocaleString("ko-KR")}점`);
	}
}

window.addEventListener("maesaekkang:game-selected", (event) => {
	activeGameKey = event.detail.game === "luck" ? "luck" : "shrimp";
	renderActiveRanking(activeGameKey);
});

if (activeGameKey) renderActiveRanking(activeGameKey);

if (!firebaseConfigured) {
	authStatus.textContent = "Firebase 설정값을 확인해 주세요.";
	signInButton.disabled = true;
	rankMessage.textContent = "site/firebase-config.js에 웹 앱 설정값을 입력하면 로그인을 사용할 수 있습니다.";
	rankFootMessage.textContent = "Firebase 연결 설정이 필요합니다.";
	showEmptyRanking(shrimpLeaderboard, "Firebase 설정 후 랭킹을 불러옵니다.");
	showEmptyRanking(luckLeaderboard, "Firebase 설정 후 랭킹을 불러옵니다.");
	showEmptyRanking(activeLeaderboard, "Firebase 설정 후 랭킹을 불러옵니다.");
} else {
	const app = initializeApp(firebaseConfig);
	const auth = getAuth(app);
	const db = getFirestore(app);
	const googleProvider = new GoogleAuthProvider();
	googleProvider.setCustomParameters({ prompt: "select_account" });
	let currentUser = null;
	let hasProfile = false;

	const shrimpQuery = query(
		collection(db, "players"),
		where("bestScore", ">", 0),
		orderBy("bestScore", "desc"),
		limit(10),
	);
	const luckQuery = query(
		collection(db, "players"),
		where("luckBestStreak", ">", 0),
		orderBy("luckBestStreak", "desc"),
		limit(10),
	);

	onSnapshot(shrimpQuery,
		(snapshot) => {
			shrimpRankingSnapshot = snapshot;
			renderLeaderboard(shrimpLeaderboard, snapshot,
				(player) => `${Number(player.bestScore || 0).toLocaleString("ko-KR")}점`);
			activeGameKey = gameFrame.dataset.game || null;
			if (activeGameKey === "shrimp") renderActiveRanking("shrimp");
		},
		(error) => {
			console.error("SHRIMP SHOT leaderboard read failed", error);
			showEmptyRanking(shrimpLeaderboard, "랭킹을 불러오지 못했습니다. Firestore 규칙을 확인해 주세요.");
			shrimpRankingSnapshot = null;
			activeGameKey = gameFrame.dataset.game || null;
			if (activeGameKey === "shrimp") showEmptyRanking(activeLeaderboard, "랭킹을 불러오지 못했습니다.");
		});
	onSnapshot(luckQuery,
		(snapshot) => {
			luckRankingSnapshot = snapshot;
			renderLeaderboard(luckLeaderboard, snapshot,
				(player) => `${Number(player.luckBestStreak || 0)}회 · ${formatProbability(player.luckBestProbability, player.luckBestStreak)}%`);
			activeGameKey = gameFrame.dataset.game || null;
			if (activeGameKey === "luck") renderActiveRanking("luck");
		},
		(error) => {
			console.error("Luck leaderboard read failed", error);
			showEmptyRanking(luckLeaderboard, "랭킹을 불러오지 못했습니다. Firestore 규칙을 확인해 주세요.");
			luckRankingSnapshot = null;
			activeGameKey = gameFrame.dataset.game || null;
			if (activeGameKey === "luck") showEmptyRanking(activeLeaderboard, "랭킹을 불러오지 못했습니다.");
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
					luckBestStreak: 0,
					luckBestProbability: 100,
					createdAt: serverTimestamp(),
					updatedAt: serverTimestamp(),
				});
			}
			hasProfile = true;
			rankMessage.textContent = "닉네임이 저장되었습니다. 이제 두 게임의 기록이 저장됩니다.";
			nicknameForm.querySelector("button").textContent = "저장 완료";
		} catch (error) {
			console.error("Nickname save failed", error);
			rankMessage.textContent = "닉네임을 저장하지 못했습니다. Firestore 규칙을 확인해 주세요.";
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
			authStatus.textContent = "Google 로그인 후 게임 기록을 저장할 수 있습니다.";
			nicknameInput.value = "";
			return;
		}

		authStatus.textContent = "로그인되었습니다. 랭킹에 표시할 닉네임을 설정해 주세요.";
		try {
			const profile = await getDoc(doc(db, "players", user.uid));
			if (profile.exists()) {
				hasProfile = true;
				nicknameInput.value = profile.data().nickname || "";
				nicknameForm.querySelector("button").textContent = "닉네임 저장";
				authStatus.textContent = "로그인됨 · SHRIMP SHOT과 운빨 기록 저장 가능";
			} else {
				nicknameInput.value = "";
			}
		} catch (error) {
			console.error("Profile read failed", error);
			rankMessage.textContent = "프로필을 불러오지 못했습니다. Firestore 규칙을 확인해 주세요.";
		}
	});

	async function saveShrimpResult(result) {
		if (!currentUser || !hasProfile) {
			rankMessage.textContent = !currentUser
				? "게임 기록을 저장하려면 먼저 Google 로그인을 해 주세요."
				: "게임 기록을 저장하려면 랭킹 닉네임을 먼저 저장해 주세요.";
			return;
		}
		const score = Number(result.score);
		if (!Number.isSafeInteger(score) || score <= 0) return;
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
			rankMessage.textContent = savedNewBest ? "SHRIMP SHOT 새 최고 점수를 저장했습니다!" : "SHRIMP SHOT 기록을 확인했습니다. 기존 최고 점수를 유지합니다.";
		} catch (error) {
			console.error("SHRIMP SHOT score save failed", error);
			rankMessage.textContent = "SHRIMP SHOT 기록을 저장하지 못했습니다. Firestore 규칙을 확인해 주세요.";
		}
	}

	async function saveLuckResult(result) {
		if (!currentUser || !hasProfile) {
			rankMessage.textContent = !currentUser
				? "게임 기록을 저장하려면 먼저 Google 로그인을 해 주세요."
				: "게임 기록을 저장하려면 랭킹 닉네임을 먼저 저장해 주세요.";
			return;
		}
		const streak = Number(result.streak);
		if (!Number.isSafeInteger(streak) || streak <= 0) return;
		const probability = Math.pow(0.5, streak) * 100;
		const profileRef = doc(db, "players", currentUser.uid);
		try {
			const savedNewBest = await runTransaction(db, async (transaction) => {
				const profile = await transaction.get(profileRef);
				if (!profile.exists()) throw new Error("Player profile is missing");
				const oldStreak = Number(profile.data().luckBestStreak || 0);
				if (streak <= oldStreak) return false;
				transaction.update(profileRef, {
					luckBestStreak: streak,
					luckBestProbability: probability,
					updatedAt: serverTimestamp(),
				});
				return true;
			});
			rankMessage.textContent = savedNewBest
				? `운빨 게임 새 기록! ${streak}연속 성공 · 확률 ${formatProbability(probability, streak)}%`
				: "운빨 게임 기록을 확인했습니다. 기존 최고 기록을 유지합니다.";
		} catch (error) {
			console.error("Luck result save failed", error);
			rankMessage.textContent = "운빨 기록을 저장하지 못했습니다. Firestore 규칙을 확인해 주세요.";
		}
	}

	window.addEventListener("message", (event) => {
		if (event.source !== gameFrame.contentWindow || event.origin !== window.location.origin) return;
		if (event.data?.type === "shrimp-shot-result") void saveShrimpResult(event.data);
		if (event.data?.type === "luck-proof-result") void saveLuckResult(event.data);
	});
}
