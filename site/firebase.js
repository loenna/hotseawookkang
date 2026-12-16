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
	deleteDoc,
	doc,
	getDoc,
	getDocs,
	getCountFromServer,
	getFirestore,
	limit,
	onSnapshot,
	orderBy,
	query,
	serverTimestamp,
	setDoc,
	Timestamp,
	runTransaction,
	updateDoc,
	where,
} from "https://www.gstatic.com/firebasejs/13.4.0/firebase-firestore.js";
import { firebaseConfig, firebaseConfigured } from "./firebase-config.js";

const authStatus = document.querySelector("#authStatus");
const signInButton = document.querySelector("#googleSignInButton");
const headerAccount = document.querySelector("#headerAccount");
const headerNickname = document.querySelector("#headerNickname");
const signOutButton = document.querySelector("#signOutButton");
const nicknameForm = document.querySelector("#nicknameForm");
const nicknameInput = document.querySelector("#nicknameInput");
const rankMessage = document.querySelector("#rankMessage");
const rankFootMessage = document.querySelector("#rankFootMessage");
const guestbookForm = document.querySelector("#guestbookForm");
const guestbookMessageInput = document.querySelector("#guestbookMessage");
const guestbookStatus = document.querySelector("#guestbookStatus");
const guestbookComposeTitle = document.querySelector("#guestbookComposeTitle");
const guestbookList = document.querySelector("#guestbookList");
const guestbookSubmit = document.querySelector("#guestbookSubmit");
const guestbookCancelEdit = document.querySelector("#guestbookCancelEdit");
const guestbookCharacterCount = document.querySelector("#guestbookCharacterCount");
const luckLeaderboard = document.querySelector("#luckLeaderboardList");
const watermelonLeaderboard = document.querySelector("#watermelonLeaderboardList");
const gameFrame = document.querySelector("#gameFrame");
const activeRankTitle = document.querySelector("#activeRankTitle");
const activeLeaderboard = document.querySelector("#activeLeaderboard");
let activeGameKey = gameFrame.dataset.game || null;
const INITIAL_LUCK_RECORD_AT_MS = Date.UTC(2026, 11, 11);

function showEmptyRanking(list, message) {
	list.replaceChildren();
	const row = document.createElement("li");
	row.className = "leaderboard-empty";
	row.textContent = message;
	list.append(row);
}

function renderLeaderboard(list, snapshot, formatRecord, getRankKey = null) {
	list.replaceChildren();
	if (snapshot.empty) {
		showEmptyRanking(list, "아직 기록이 없습니다. 첫 기록에 도전해 보세요!");
		return;
	}
	let currentRank = 0;
	let previousRankKey = null;
	snapshot.docs.forEach((entry, index) => {
		const player = entry.data();
		const rankKey = getRankKey ? getRankKey(player) : String(index);
		if (index === 0 || rankKey !== previousRankKey) currentRank = index + 1;
		const row = document.createElement("li");
		row.className = "leaderboard-entry";
		const place = document.createElement("span");
		place.className = "leaderboard-place";
		place.textContent = String(currentRank).padStart(2, "0");
		const name = document.createElement("span");
		name.className = "leaderboard-name";
		name.textContent = player.nickname || "이름 없음";
		const record = document.createElement("span");
		record.className = "leaderboard-score";
		record.textContent = formatRecord(player);
		row.append(place, name, record);
		list.append(row);
		previousRankKey = rankKey;
	});
}

function getLuckRecordTime(player) {
	return player.luckBestAt?.toMillis?.() ?? INITIAL_LUCK_RECORD_AT_MS;
}

function formatLuckRecord(player) {
	return `${Number(player.luckBestStreak || 0)}회 · ${formatProbability(player.luckBestProbability, player.luckBestStreak)}%`;
}

function formatWatermelonRecord(player) {
	return `${Number(player.watermelonBestScore || 0).toLocaleString("ko-KR")}점`;
}

function renderLuckLeaderboard(list, snapshot) {
	const docs = [...snapshot.docs].sort((left, right) => {
		const leftPlayer = left.data();
		const rightPlayer = right.data();
		const streakDifference = Number(rightPlayer.luckBestStreak || 0) - Number(leftPlayer.luckBestStreak || 0);
		if (streakDifference !== 0) return streakDifference;
		const timeDifference = getLuckRecordTime(leftPlayer) - getLuckRecordTime(rightPlayer);
		if (timeDifference !== 0) return timeDifference;
		return String(leftPlayer.nickname || "").localeCompare(String(rightPlayer.nickname || ""), "ko-KR");
	});
	const topRecords = { empty: snapshot.empty, docs: docs.slice(0, 10) };
	renderLeaderboard(
		list,
		topRecords,
		formatLuckRecord,
		(player) => `${Number(player.luckBestStreak || 0)}:${getLuckRecordTime(player)}`,
	);
}

function formatProbability(savedProbability, streak) {
	const probability = Number.isFinite(Number(savedProbability))
		? Number(savedProbability)
		: Math.pow(0.5, Number(streak) || 0) * 100;
	return probability.toLocaleString("ko-KR", { minimumFractionDigits: 4, maximumFractionDigits: 4 });
}

function renderActiveRanking() {
	const mine = activeLeaderboard.nextElementSibling;
	mine.hidden = true;
	mine.replaceChildren();
	if (!activeGameKey) {
		activeRankTitle.textContent = "미니 게임 랭킹";
		showEmptyRanking(activeLeaderboard, "플레이할 게임을 선택해 주세요.");
		return;
	}
	const isWatermelon = activeGameKey === "watermelon";
	activeRankTitle.textContent = isWatermelon ? "수박게임 랭킹" : "운빨 도전 랭킹";
	const source = isWatermelon ? watermelonLeaderboard : luckLeaderboard;
	activeLeaderboard.replaceChildren(...Array.from(source.children, row => row.cloneNode(true)));
	const personal = source.nextElementSibling;
	mine.replaceChildren(...Array.from(personal.children, item => item.cloneNode(true)));
	mine.hidden = personal.hidden;
}

window.addEventListener("maesaekkang:game-selected", (event) => {
	activeGameKey = ["luck", "watermelon"].includes(event.detail.game) ? event.detail.game : null;
	renderActiveRanking();
});

if (activeGameKey) renderActiveRanking();

if (!firebaseConfigured) {
	authStatus.textContent = "Firebase 설정값을 확인해 주세요.";
	signInButton.disabled = true;
	rankMessage.textContent = "site/firebase-config.js에 웹 앱 설정값을 입력하면 로그인을 사용할 수 있습니다.";
	rankFootMessage.textContent = "Firebase 연결 설정이 필요합니다.";
  guestbookStatus.textContent = "방명록 글쓰기를 사용하려면 Firebase 설정이 필요합니다.";
  guestbookForm.hidden = true;
  guestbookList.replaceChildren(Object.assign(document.createElement("li"), { className: "guestbook-empty", textContent: "방명록을 불러올 수 없습니다." }));
	showEmptyRanking(luckLeaderboard, "Firebase 설정 후 랭킹을 불러옵니다.");
	showEmptyRanking(watermelonLeaderboard, "Firebase 설정 후 랭킹을 불러옵니다.");
	showEmptyRanking(activeLeaderboard, "Firebase 설정 후 랭킹을 불러옵니다.");
} else {
	const app = initializeApp(firebaseConfig);
	const auth = getAuth(app);
	const db = getFirestore(app);
	const googleProvider = new GoogleAuthProvider();
	googleProvider.setCustomParameters({ prompt: "select_account" });
	let currentUser = null;
	let hasProfile = false;
	let guestbookSnapshot = null;
	let editingGuestbookId = null;

	function getKoreaDayKey(date = new Date()) {
		const koreaDate = new Date(date.getTime() + 9 * 60 * 60 * 1000);
		const year = koreaDate.getUTCFullYear();
		const month = String(koreaDate.getUTCMonth() + 1).padStart(2, "0");
		const day = String(koreaDate.getUTCDate()).padStart(2, "0");
		return `${year}${month}${day}`;
	}

	function updateGuestbookAvailability() {
		if (!currentUser) {
			guestbookComposeTitle.hidden = false;
			guestbookComposeTitle.textContent = "방명록 남기기";
			guestbookForm.hidden = true;
			guestbookStatus.textContent = "방명록은 누구나 볼 수 있습니다. 글을 쓰려면 상단에서 로그인해 주세요.";
			return;
		}
		if (!hasProfile) {
			guestbookComposeTitle.hidden = false;
			guestbookComposeTitle.textContent = "방명록 남기기";
			guestbookForm.hidden = true;
			guestbookStatus.textContent = "글을 쓰려면 플레이어 계정에서 닉네임을 먼저 등록해 주세요.";
			return;
		}
		if (editingGuestbookId) {
			guestbookComposeTitle.hidden = false;
			guestbookComposeTitle.textContent = "방명록 수정";
			guestbookForm.hidden = false;
			guestbookStatus.textContent = "글을 수정하고 있습니다.";
			return;
		}
		const todayId = `${currentUser.uid}_${getKoreaDayKey()}`;
		const alreadyPostedToday = guestbookSnapshot?.docs.some((entry) => entry.id === todayId);
		guestbookComposeTitle.hidden = Boolean(alreadyPostedToday);
		guestbookComposeTitle.textContent = "방명록 남기기";
		guestbookForm.hidden = Boolean(alreadyPostedToday);
		guestbookStatus.textContent = alreadyPostedToday
			? "오늘 작성한 글이 있습니다."
			: "계정당 하루 한 번 작성할 수 있습니다. 작성한 글은 수정하거나 삭제할 수 있습니다.";
	}

	function resetGuestbookEditor() {
		editingGuestbookId = null;
		guestbookMessageInput.value = "";
		guestbookSubmit.textContent = "방명록 쓰기";
		guestbookCancelEdit.hidden = true;
		guestbookCharacterCount.textContent = "0 / 300";
		updateGuestbookAvailability();
	}

	function renderGuestbook(snapshot) {
		guestbookList.replaceChildren();
		if (snapshot.empty) {
			const empty = document.createElement("li");
			empty.className = "guestbook-empty";
			empty.textContent = "아직 방명록이 없습니다. 첫 인사를 남겨보세요!";
			guestbookList.append(empty);
			updateGuestbookAvailability();
			return;
		}
		snapshot.docs.forEach((entry) => {
			const postData = entry.data();
			const post = document.createElement("li");
			post.className = "guestbook-post";
			const head = document.createElement("div");
			head.className = "guestbook-post-head";
			const author = document.createElement("span");
			author.className = "guestbook-author";
			author.textContent = postData.nickname || "이름 없음";
			const date = document.createElement("time");
			date.className = "guestbook-date";
			if (postData.createdAt?.toDate) {
				const createdAt = postData.createdAt.toDate();
				date.dateTime = createdAt.toISOString();
				date.textContent = createdAt.toLocaleString("ko-KR", { timeZone: "Asia/Seoul", year: "numeric", month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit" });
			}
			head.append(author, date);
			const message = document.createElement("p");
			message.className = "guestbook-message";
			message.textContent = postData.message || "";
			post.append(head, message);
			if (currentUser && postData.authorUid === currentUser.uid) {
				const actions = document.createElement("div");
				actions.className = "guestbook-post-actions";
				const editButton = document.createElement("button");
				editButton.className = "small-button";
				editButton.type = "button";
				editButton.textContent = "수정";
				editButton.addEventListener("click", () => {
					editingGuestbookId = entry.id;
					guestbookMessageInput.value = postData.message || "";
					guestbookCharacterCount.textContent = `${guestbookMessageInput.value.length} / 300`;
					guestbookSubmit.textContent = "수정 저장";
					guestbookCancelEdit.hidden = false;
					updateGuestbookAvailability();
					guestbookMessageInput.focus();
				});
				const deleteButton = document.createElement("button");
				deleteButton.className = "small-button";
				deleteButton.type = "button";
				deleteButton.textContent = "삭제";
				deleteButton.addEventListener("click", async () => {
					if (!window.confirm("방명록을 삭제할까요? 오늘 작성한 글을 삭제하면 다시 작성할 수 있습니다.")) return;
					deleteButton.disabled = true;
					try {
						await deleteDoc(doc(db, "guestbook", entry.id));
						if (editingGuestbookId === entry.id) resetGuestbookEditor();
						guestbookStatus.textContent = "방명록을 삭제했습니다.";
					} catch (error) {
						console.error("Guestbook delete failed", error);
						guestbookStatus.textContent = "방명록을 삭제하지 못했습니다. 잠시 후 다시 시도해 주세요.";
						deleteButton.disabled = false;
					}
				});
				actions.append(editButton, deleteButton);
				post.append(actions);
			}
			guestbookList.append(post);
		});
		updateGuestbookAvailability();
	}

	guestbookMessageInput.addEventListener("input", () => {
		guestbookCharacterCount.textContent = `${guestbookMessageInput.value.length} / 300`;
	});
	guestbookCancelEdit.addEventListener("click", resetGuestbookEditor);
	guestbookForm.addEventListener("submit", async (event) => {
		event.preventDefault();
		if (!currentUser || !hasProfile) {
			updateGuestbookAvailability();
			return;
		}
		const message = guestbookMessageInput.value.trim();
		if (!message || message.length > 300) {
			guestbookStatus.textContent = "방명록은 1~300자로 입력해 주세요.";
			return;
		}
		const nickname = nicknameInput.value.trim();
		guestbookSubmit.disabled = true;
		try {
			const wasEditing = Boolean(editingGuestbookId);
			if (wasEditing) {
				await updateDoc(doc(db, "guestbook", editingGuestbookId), {
					nickname,
					message,
					updatedAt: serverTimestamp(),
				});
				guestbookStatus.textContent = "방명록을 수정했습니다.";
			} else {
				const dayKey = getKoreaDayKey();
				const entryId = `${currentUser.uid}_${dayKey}`;
				await setDoc(doc(db, "guestbook", entryId), {
					authorUid: currentUser.uid,
					nickname,
					message,
					dayKey,
					createdAt: serverTimestamp(),
					updatedAt: serverTimestamp(),
				});
				guestbookStatus.textContent = "방명록을 남겼습니다.";
			}
			editingGuestbookId = null;
			guestbookMessageInput.value = "";
			guestbookSubmit.textContent = "방명록 쓰기";
			guestbookCancelEdit.hidden = true;
			guestbookCharacterCount.textContent = "0 / 300";
			if (!wasEditing) {
				guestbookComposeTitle.hidden = true;
				guestbookForm.hidden = true;
				guestbookStatus.textContent = "오늘 작성한 글이 있습니다.";
			} else {
				updateGuestbookAvailability();
			}
		} catch (error) {
			console.error("Guestbook save failed", error);
			guestbookStatus.textContent = !editingGuestbookId
				? "오늘 이미 글을 작성하셨거나 Firestore 규칙을 아직 게시하지 않았습니다. 내 글은 수정하거나 삭제할 수 있습니다."
				: "방명록을 저장하지 못했습니다. 잠시 후 다시 시도해 주세요.";
		} finally {
			guestbookSubmit.disabled = false;
		}
	});

	const guestbookQuery = query(collection(db, "guestbook"), orderBy("createdAt", "desc"), limit(100));
	onSnapshot(guestbookQuery,
		(snapshot) => {
			guestbookSnapshot = snapshot;
			renderGuestbook(snapshot);
		},
		(error) => {
			console.error("Guestbook read failed", error);
			guestbookStatus.textContent = "방명록을 불러오지 못했습니다. Firestore 규칙을 게시했는지 확인해 주세요.";
			guestbookList.replaceChildren();
			const errorItem = document.createElement("li");
			errorItem.className = "guestbook-empty";
			errorItem.textContent = "방명록을 불러오지 못했습니다.";
			guestbookList.append(errorItem);
		});
	const rankingLimit = 100;
	const luckQuery = query(
		collection(db, "players"),
		where("luckBestStreak", ">", 0),
		orderBy("luckBestStreak", "desc"),
		limit(rankingLimit),
	);
	const watermelonQuery = query(
		collection(db, "players"),
		where("watermelonBestScore", ">", 0),
		orderBy("watermelonBestScore", "desc"),
		limit(rankingLimit),
	);

	function getWatermelonRecordTime(player) {
		return player.watermelonBestAt?.toMillis?.() ?? 0;
	}

	function renderWatermelonLeaderboard(list, snapshot) {
		const docs = [...snapshot.docs].sort((left, right) => {
			const leftPlayer = left.data();
			const rightPlayer = right.data();
			const scoreDifference = Number(rightPlayer.watermelonBestScore || 0) - Number(leftPlayer.watermelonBestScore || 0);
			if (scoreDifference !== 0) return scoreDifference;
			const timeDifference = getWatermelonRecordTime(leftPlayer) - getWatermelonRecordTime(rightPlayer);
			if (timeDifference !== 0) return timeDifference;
			return String(leftPlayer.nickname || "").localeCompare(String(rightPlayer.nickname || ""), "ko-KR");
		});
		renderLeaderboard(
			list,
			{ empty: snapshot.empty, docs: docs.slice(0, 10) },
			formatWatermelonRecord,
			(player) => `${Number(player.watermelonBestScore || 0)}:${getWatermelonRecordTime(player)}`,
		);
	}

	const personalBoards = [
		{ game: "luck", list: luckLeaderboard, field: "luckBestStreak", time: getLuckRecordTime, format: formatLuckRecord },
		{ game: "watermelon", list: watermelonLeaderboard, field: "watermelonBestScore", time: getWatermelonRecordTime, format: formatWatermelonRecord },
	];
	let stopProfileWatch;
	let myProfile = null;

	function showPersonalRank(board, rank, player) {
		const panel = board.list.nextElementSibling;
		panel.replaceChildren();
		panel.hidden = !rank;
		if (rank) {
			const label = document.createElement("strong");
			label.textContent = `내 순위  ${rank.toLocaleString("ko-KR")}위`;
			const record = document.createElement("span");
			record.textContent = board.format(player);
			panel.append(label, record);
		}
		if (activeGameKey === board.game) renderActiveRanking();
	}

	async function refreshPersonalRank(board) {
		const request = board.request = Symbol();
		const player = myProfile;
		const { field, time, records } = board;
		const score = player?.[field];
		if (!currentUser || !(score > 0) || !records) {
			showPersonalRank(board);
			return;
		}
		const earlier = other => other[field] === score && time(other) < time(player);
		// The last score may be tied with players outside the live query.
		if (records.length < rankingLimit || score > records.at(-1)[field]) {
			const ahead = records.filter(other => other[field] > score || earlier(other));
			showPersonalRank(board, ahead.length + 1, player);
			return;
		}
		showPersonalRank(board);
		try {
			const players = collection(db, "players");
			const [higher, tied] = await Promise.all([
				getCountFromServer(query(players, where(field, ">", score))),
				getDocs(query(players, where(field, "==", score))),
			]);
			if (board.request !== request) return;
			const ahead = tied.docs.filter(entry => earlier(entry.data())).length;
			showPersonalRank(board, higher.data().count + ahead + 1, player);
		} catch (error) {
			if (board.request !== request) return;
			showPersonalRank(board);
			console.error("Personal ranking read failed", error);
		}
	}

	function watchPersonalRanks(user) {
		stopProfileWatch?.();
		myProfile = null;
		personalBoards.forEach(refreshPersonalRank);
		if (!user) return;
		const update = profile => {
			if (currentUser?.uid !== user.uid) return;
			myProfile = profile;
			personalBoards.forEach(refreshPersonalRank);
		};
		stopProfileWatch = onSnapshot(doc(db, "players", user.uid),
			snapshot => update(snapshot.data()),
			() => update(null));
	}

	onSnapshot(luckQuery,
		(snapshot) => {
			renderLuckLeaderboard(luckLeaderboard, snapshot);
			personalBoards[0].records = snapshot.docs.map(entry => entry.data());
			refreshPersonalRank(personalBoards[0]);
		},
		(error) => {
			console.error("Luck leaderboard read failed", error);
			showEmptyRanking(luckLeaderboard, "랭킹을 불러오지 못했습니다. 제작자에게 문의바랍니다.");
			personalBoards[0].records = null;
			refreshPersonalRank(personalBoards[0]);
		});
	onSnapshot(watermelonQuery,
		(snapshot) => {
			renderWatermelonLeaderboard(watermelonLeaderboard, snapshot);
			personalBoards[1].records = snapshot.docs.map(entry => entry.data());
			refreshPersonalRank(personalBoards[1]);
		},
		(error) => {
			console.error("Watermelon leaderboard read failed", error);
			showEmptyRanking(watermelonLeaderboard, "랭킹을 불러오지 못했습니다. 제작자에게 문의바랍니다.");
			personalBoards[1].records = null;
			refreshPersonalRank(personalBoards[1]);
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
					watermelonBestScore: 0,
					createdAt: serverTimestamp(),
					updatedAt: serverTimestamp(),
				});
			}
			hasProfile = true;
			headerNickname.textContent = nickname;
			headerAccount.hidden = false;
			updateGuestbookAvailability();
			signInButton.hidden = true;
			rankMessage.textContent = "닉네임이 저장되었습니다. 이제 미니 게임 기록이 저장됩니다.";
			nicknameForm.querySelector("button").textContent = "저장 완료";
		} catch (error) {
			console.error("Nickname save failed", error);
			rankMessage.textContent = "닉네임을 저장하지 못했습니다. 제작자에게 문의바랍니다.";
		} finally {
			button.disabled = false;
		}
	});

	onAuthStateChanged(auth, async (user) => {
		currentUser = user;
		watchPersonalRanks(user);
		signInButton.hidden = Boolean(user);
		signInButton.disabled = Boolean(user);
		headerAccount.hidden = !user;
		headerNickname.textContent = user ? "닉네임 불러오는 중" : "";
		nicknameForm.hidden = !user;
		hasProfile = false;

		if (!user) {
			authStatus.textContent = "Google 로그인 후 게임 기록을 저장할 수 있습니다.";
			nicknameInput.value = "";
			if (guestbookSnapshot) renderGuestbook(guestbookSnapshot);
			else updateGuestbookAvailability();
			return;
		}

		authStatus.textContent = "로그인되었습니다. 랭킹에 표시할 닉네임을 설정해 주세요.";
		try {
			const profile = await getDoc(doc(db, "players", user.uid));
			if (profile.exists()) {
				hasProfile = true;
				const profileData = profile.data();
				nicknameInput.value = profileData.nickname || "";
				headerNickname.textContent = nicknameInput.value || "닉네임 설정";
				nicknameForm.querySelector("button").textContent = "닉네임 저장";
				authStatus.textContent = "로그인됨 · 미니 게임 기록 저장 가능";
				if (Number(profileData.luckBestStreak || 0) > 0 && !profileData.luckBestAt) {
					try {
						await updateDoc(doc(db, "players", user.uid), {
							luckBestAt: Timestamp.fromMillis(INITIAL_LUCK_RECORD_AT_MS),
							updatedAt: serverTimestamp(),
						});
					} catch (migrationError) {
						console.warn("Legacy luck record timestamp initialization failed", migrationError);
					}
				}
			} else {
				nicknameInput.value = "";
				headerNickname.textContent = "닉네임 설정";
			}
			if (guestbookSnapshot) renderGuestbook(guestbookSnapshot);
			else updateGuestbookAvailability();
		} catch (error) {
			headerNickname.textContent = "닉네임 설정";
			console.error("Profile read failed", error);
			rankMessage.textContent = "프로필을 불러오지 못했습니다. 제작자에게 문의바랍니다.";
		}
	});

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
					luckBestAt: serverTimestamp(),
					updatedAt: serverTimestamp(),
				});
				return true;
			});
			rankMessage.textContent = savedNewBest
				? `운빨 게임 새 기록! ${streak}연속 성공 · 확률 ${formatProbability(probability, streak)}%`
				: "운빨 게임 기록을 확인했습니다. 기존 최고 기록을 유지합니다.";
		} catch (error) {
			console.error("Luck result save failed", error);
			rankMessage.textContent = "운빨 기록을 저장하지 못했습니다. 제작자에게 문의바랍니다.";
		}
	}

	async function saveWatermelonResult(result) {
		if (!currentUser || !hasProfile) {
			rankMessage.textContent = !currentUser
				? "수박게임 기록을 저장하려면 먼저 Google 로그인을 해 주세요."
				: "수박게임 기록을 저장하려면 랭킹 닉네임을 먼저 저장해 주세요.";
			return;
		}
		const score = Number(result.score);
		if (!Number.isSafeInteger(score) || score <= 0) return;
		const profileRef = doc(db, "players", currentUser.uid);
		try {
			const savedNewBest = await runTransaction(db, async (transaction) => {
				const profile = await transaction.get(profileRef);
				if (!profile.exists()) throw new Error("Player profile is missing");
				const oldScore = Number(profile.data().watermelonBestScore || 0);
				if (score <= oldScore) return false;
				transaction.update(profileRef, {
					watermelonBestScore: score,
					watermelonBestAt: serverTimestamp(),
					updatedAt: serverTimestamp(),
				});
				return true;
			});
			rankMessage.textContent = savedNewBest
				? `수박게임 새 기록! ${score.toLocaleString("ko-KR")}점`
				: "수박게임 기록을 확인했습니다. 기존 최고 기록을 유지합니다.";
		} catch (error) {
			console.error("Watermelon result save failed", error);
			rankMessage.textContent = "수박게임 기록을 저장하지 못했습니다. 제작자에게 문의바랍니다.";
		}
	}

	window.addEventListener("message", (event) => {
		if (event.source !== gameFrame.contentWindow || event.origin !== window.location.origin) return;
		if (event.data?.type === "luck-proof-result") void saveLuckResult(event.data);
		if (event.data?.type === "watermelon-result") void saveWatermelonResult(event.data);
	});
}
