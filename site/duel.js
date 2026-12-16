(() => {
  const el = id => document.getElementById(id);
  const frame = el("gameFrame");
  const wrap = frame.parentElement;
  const lobby = el("yardLobby");
  const options = lobby.querySelector(".yard-options");
  const status = el("yardStatus");
  const exit = el("yardExit");
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  let room = null;
  let unsubscribe;
  let generation = 0;
  let busy = false;
  const hint = "각도와 힘을 드래그한 뒤 던지기를 누르세요. 40턴이 끝나면 명중 횟수로 승부를 정합니다.";

  function reset(message = "AI는 바로 시작할 수 있어요. 친구 대전은 로그인하고 닉네임을 등록해 주세요.") {
    generation++;
    unsubscribe?.();
    unsubscribe = null;
    room = null;
    window.yardState = null;
    busy = false;
    frame.src = "about:blank";
    wrap.hidden = true;
    options.hidden = false;
    exit.hidden = true;
    el("yardRoom").textContent = "";
    status.textContent = message;
  }

  function start(mode) {
    const url = new URL(frame.dataset.url, location.href);
    url.searchParams.set("mode", mode);
    options.hidden = true;
    exit.hidden = false;
    wrap.hidden = false;
    frame.src = url.href;
    status.textContent = hint;
  }

  window.addEventListener("maesaekkang:game-selected", ({detail}) => {
    if (!lobby.hidden && detail.game !== "yard") reset();
    lobby.hidden = detail.game !== "yard";
    if (lobby.hidden) wrap.hidden = false;
    else reset();
  });
  el("yardBot").onclick = () => {
    if (!busy) {
      el("yardRoom").textContent = "나 vs 멍이 AI";
      start("bot");
    }
  };

  function errorText(error) {
    if (error.code === "permission-denied") return "입장할 수 없습니다. 방 코드와 대전방 권한을 확인해 주세요.";
    if (error.code) return "연결에 실패했습니다. 네트워크를 확인하고 다시 시도해 주세요.";
    return error.message;
  }

  async function enter(create) {
    if (busy) return;
    const api = window.yardBackend;
    const uid = api?.auth.currentUser?.uid;
    const name = api?.profile();
    if (!uid || !name) {
      status.textContent = "상단에서 로그인하고 홈에서 닉네임을 등록한 뒤 다시 시도해 주세요.";
      return;
    }
    const code = create ? Array.from(crypto.getRandomValues(new Uint8Array(6)), n => alphabet[n % 32]).join("")
      : el("yardCode").value.trim().toUpperCase();
    if (!/^[A-HJ-NP-Z2-9]{6}$/.test(code)) {
      status.textContent = "방 코드 6자리를 확인해 주세요.";
      return;
    }
    const ref = api.doc(api.db, "yardRooms", code);
    const ticket = ++generation;
    busy = true;
    status.textContent = "대전방에 연결 중입니다.";
    try {
      await api.runTransaction(api.db, async tx => {
        const snap = await tx.get(ref);
        if (ticket !== generation) throw new Error("취소됨");
        if (create) {
          if (snap.exists()) throw new Error("이미 사용 중인 코드입니다. 다시 만들어 주세요.");
          tx.set(ref, {host:uid, hostName:name, guest:"", guestName:"", moves:[],
            seed:crypto.getRandomValues(new Uint16Array(1))[0], created:api.serverTimestamp()});
        } else {
          if (!snap.exists()) throw new Error("방을 찾을 수 없습니다.");
          const data = snap.data();
          if (data.host === uid || data.guest === uid) return;
          if (data.guest) throw new Error("이미 두 명이 참가하고 있습니다.");
          tx.update(ref, {guest:uid, guestName:name});
        }
      });
      if (ticket !== generation) return;
      room = ref;
      options.hidden = true;
      exit.hidden = false;
      el("yardRoom").textContent = "방 코드 " + code;
      el("yardCode").value = code;
      status.textContent = "친구에게 위 코드를 알려 주세요. 상대가 입장하면 자동으로 시작합니다.";
      unsubscribe = api.onSnapshot(ref, {includeMetadataChanges:true}, snap => {
        if (ticket !== generation) return;
        if (!snap.exists()) return reset("대전방이 종료되었습니다.");
        const d = snap.data();
        if (snap.metadata.hasPendingWrites || snap.metadata.fromCache || !d.guest) return;
        const seat = uid === d.host ? 0 : 1;
        const first = !window.yardState;
        window.yardState = {code, seat, names:[d.hostName,d.guestName], seed:d.seed, moves:d.moves};
        if (first) start("room");
        status.textContent = (seat ? "내 캐릭터는 오른쪽 강아지입니다. " : "내 캐릭터는 왼쪽 고양이입니다. ") + hint;
      }, err => {
        if (ticket === generation) reset(errorText(err));
      });
    } catch (err) {
      if (ticket === generation) reset(errorText(err));
    }
  }
  el("yardCreate").onclick = () => enter(true);
  el("yardJoin").onsubmit = e => { e.preventDefault(); enter(false); };
  exit.onclick = () => {
    const ref = room;
    reset();
    if (ref) window.yardBackend.deleteDoc(ref).catch(() => {
      if (!room && !lobby.hidden) status.textContent = "방 종료에 실패했습니다. 같은 코드로 재입장할 수 있습니다.";
    });
  };

  window.addEventListener("message", async event => {
    if (event.origin !== location.origin || event.source !== frame.contentWindow || !room) return;
    const {type, turn, move} = event.data || {};
    if (type === "yard-exit") return exit.click();
    if (type !== "yard-move" || !window.yardState) return;
    const api = window.yardBackend;
    const ref = room;
    const ticket = generation;
    window.yardState.error = "";
    try {
      await api.runTransaction(api.db, async tx => {
        const snap = await tx.get(ref);
        const d = snap.data();
        if (ticket !== generation || !d || d.moves.length !== turn ||
            [d.host,d.guest][turn % 2] !== api.auth.currentUser?.uid) throw new Error("차례를 확인해 주세요.");
        tx.update(ref, {moves:[...d.moves, move]});
      });
    } catch (err) {
      if (ticket === generation && window.yardState) {
        status.textContent = window.yardState.error = errorText(err);
      }
    }
  });
})();
