import {
	getDatabase, ref, push, get, set, remove, onValue, onDisconnect, runTransaction, serverTimestamp
} from "https://www.gstatic.com/firebasejs/13.4.0/firebase-database.js";

// Shares the Godot command and inbox protocol with the legacy Firestore implementation.
export function installRealtime(app, auth, observeAuth, frame, url) {
	const db = getDatabase(app, url);
	const slot = ref(db, "alkV1/waiting");
	const rooms = ref(db, "alkV1/rooms");
	const roomRef = key => ref(db, "alkV1/rooms/" + key);
	let current;
	const valid = s => current === s && auth.currentUser?.uid === s.uid;
	const now = s => Date.now() + s.offset;
	const send = (s, data) => { if (valid(s)) s.inbox.push(data); };
	const denied = e => /permission.denied/i.test(e.code || e.message);

	// The queue stores only a random room key. A stale ticket can be cleared only
	// after its room disappeared or filled. Never remove a newer host's ticket.
	async function release(key) {
		await runTransaction(slot, value => value === null || value === key ? null : undefined, {applyLocally:false});
	}
	async function clearRoom(room) {
		try {
			await remove(room);
			await onDisconnect(room).cancel();
		} catch (e) {
			if (!denied(e)) console.warn("Alkkagi cleanup", e);
		}
	}
	// Keep the visible conversation local. RTDB only holds the last message per seat.
	function openChat(s) {
		const panel = document.getElementById("alkChat");
		const player = document.getElementById("gamePlayer");
		const body = panel.querySelector("#alkChatBody");
		const log = panel.querySelector("[role=log]");
		const status = panel.querySelector("[role=status]");
		const toggle = panel.querySelector("header button");
		const form = panel.querySelector("form");
		const input = form.querySelector("input");
		const submit = form.querySelector("button");
		const mine = s.side ? "b" : "a";
		const peer = s.side ? "a" : "b";
		const target = ref(db,"alkV1/rooms/"+s.room.key+"/chat/"+mine);
		let unread = 0, last = 0, timer;
		panel.hidden = false;
		player.classList.add("chat-active");
		body.hidden = false;
		toggle.textContent = "접기";
		toggle.setAttribute("aria-expanded","true");
		submit.disabled = false;
		status.textContent = "";
		function append(text, own) {
			const row = document.createElement("div");
			const author = document.createElement("b");
			author.textContent = own ? "나" : "상대";
			if (own) row.className = "mine";
			row.append(author,document.createTextNode(text));
			const follow = own || log.scrollTop + log.clientHeight >= log.scrollHeight - 10;
			log.append(row);
			if (log.childElementCount > 50) log.firstElementChild.remove();
			if (follow) log.scrollTop = log.scrollHeight;
			if (body.hidden && !own) toggle.textContent = "펼치기 (" + (++unread) + ")";
		}
		toggle.onclick = ()=>{
			body.hidden = !body.hidden;
			player.classList.toggle("chat-folded",body.hidden);
			toggle.setAttribute("aria-expanded",String(!body.hidden));
			toggle.textContent = body.hidden ? "펼치기" : "접기";
			unread = 0;
			if (!body.hidden) log.scrollTop = log.scrollHeight;
		};
		input.onkeydown = e=>{
			if (e.key==="Enter" && e.isComposing) e.preventDefault();
		};
		form.onsubmit = async e=>{
			e.preventDefault();
			const text = input.value.trim();
			if (!valid(s) || submit.disabled || !text || text.length>100) return;
			submit.disabled = true;
			status.textContent = "";
			input.value = "";
			const start = Date.now();
			try {
				await set(target,{text,at:serverTimestamp()});
				if (valid(s)) append(text,true);
			} catch (error) {
				if (!valid(s)) return;
				if (!input.value) input.value = text;
				status.textContent = "전송 실패 · 다시 시도해 주세요";
			} finally {
				if (valid(s)) timer=setTimeout(()=>{submit.disabled=false;},Math.max(0,900-(Date.now()-start)));
			}
		};
		s.off.push(()=>{
			clearTimeout(timer);
			panel.hidden = true;
			player.classList.remove("chat-active","chat-folded");
			form.onsubmit = toggle.onclick = input.onkeydown = null;
			input.value = "";
			log.replaceChildren();
			status.textContent = "";
		});
		return chat=>{
			const message = chat?.[peer];
			if (!message || message.at <= last || typeof message.text!=="string") return;
			last = message.at;
			append(message.text,false);
		};
	}
	function stop(message, ended=false) {
		const s = current;
		if (!s) return;
		current = null;
		clearTimeout(s.timeout);
		for (const off of s.off) off();
		if (message) s.inbox.push({kind:"error", message});
		if (s.room) {
			const room = s.room;
			if (ended) {
				if (s.side===0) setTimeout(()=>clearRoom(room),15000);
				else void onDisconnect(room).cancel().catch(()=>{});
			}
			else void clearRoom(room);
		}
		if (s.hostKey && !s.r) void release(s.hostKey).catch(()=>{});
	}
	function fail(s,e) {
		if (current !== s) return;
		console.warn("Alkkagi RTDB",e);
		stop(denied(e) ? "RTDB 대전 권한을 확인해 주세요." : "대전 연결이 끊겼습니다.");
	}
	function state(s,r) {
		let board;
		try { board=JSON.parse(r.board || "[]"); }
		catch { return stop("올바르지 않은 대전 정보입니다."); }
		const shot = r.shot || [];
		if (!Array.isArray(board) || board.length>78 || board.length%3 ||
			!board.every((n,i)=>Number.isFinite(n) && (i%3===2 ? n===0 || n===1 : Math.abs(n)<2000)) ||
			(r.phase==="move" && (!Array.isArray(shot) || shot.length!==3 || !shot.every(Number.isFinite))))
			return stop("올바르지 않은 대전 정보입니다.");
		send(s,{kind:"state",side:s.side,first:r.first,turn:r.turn,phase:r.phase,
			paused:!!r.pause,mine:r.pause===s.uid,shot,board,
			ms:r.ms-(r.pause?0:Math.max(0,now(s)-r.at))});
	}
	function watch(s) {
		const room = s.room;
		s.game = ref(db,"alkV1/rooms/"+room.key+"/game");
		s.pickRef = ref(db,"alkV1/rooms/"+room.key+"/pick");
		s.off.push(onValue(room,snap=>{
			if (!valid(s)) return;
			const data = snap.val();
			if (!data) {
				s.room = null; // The peer or onDisconnect already removed the room.
				void onDisconnect(room).cancel().catch(()=>{});
				return stop("상대가 대전을 나갔습니다.");
			}
			if (!data.b) return;
			s.peer = s.side ? data.a : data.b;
			const r = data.game;
			const changed = s.r?.rev !== r.rev;
			s.r = r;
			if (changed) {
				state(s,r);
				s.pick = -1;
				if (r.phase==="end") return stop(null,true);
			}
			if (!valid(s)) return;
			s.chat ??= openChat(s);
			s.chat(data.chat);
			const pick = !r.pause && r.phase==="aim" && r.active!==s.uid &&
				data.pick?.rev===r.rev ? data.pick.index : -1;
			if (pick !== s.pick) {
				s.pick = pick;
				send(s,{kind:"pick",turn:r.turn,index:pick});
			}
		},e=>fail(s,e)));
	}
	async function join(s) {
		for (let attempt=0; valid(s); attempt++) {
			if (attempt >= 12) return stop("매칭이 지연되고 있습니다. 다시 시도해 주세요.");
			const ticket = (await get(slot)).val();
			if (!valid(s)) return;
			if (!ticket) {
				const room = push(rooms);
				await set(room,{a:s.uid});
				s.room = room;
				s.hostKey = room.key;
				if (!valid(s)) return clearRoom(room);
				await onDisconnect(room).remove();
				if (!valid(s)) return clearRoom(room);
				const claim = await runTransaction(slot,v=>v===null ? room.key : undefined,{applyLocally:false});
				if (!valid(s)) {
					await clearRoom(room);
					await release(room.key);
					return;
				}
				if (claim.committed) {
					s.side=0;
					return watch(s);
				}
				await clearRoom(room);
				s.room=null;
				s.hostKey=null;
				continue;
			}
			const room = roomRef(ticket);
			let waiting;
			try { waiting=(await get(room)).val(); }
			catch(e) { if (!denied(e)) throw e; }
			if (!valid(s)) return;
			if (waiting && !waiting.b) {
				if (waiting.a===s.uid) return stop("이미 매칭 중인 계정입니다.");
				const first=crypto.getRandomValues(new Uint8Array(1))[0]%2;
				try {
					await set(room,{a:waiting.a,b:s.uid,game:{first,active:first?s.uid:waiting.a,
						rev:1,turn:1,phase:"aim",pause:"",ms:32250,at:serverTimestamp()}});
				} catch(e) {
					if (!denied(e)) throw e;
					await release(ticket);
					continue;
				}
				s.room=room;
				s.side=1;
				if (!valid(s)) return clearRoom(room);
				await onDisconnect(room).remove();
				if (!valid(s)) return clearRoom(room);
				watch(s);
				await release(ticket);
				return;
			}
			await release(ticket);
		}
	}
	async function change(s,cmd) {
		const result=await runTransaction(s.game,r=>{
			if (!valid(s) || !r || r.phase==="end" || r.turn!==cmd.turn) return;
			const left=Math.max(0,r.ms-Math.max(0,now(s)-r.at));
			const next={...r,rev:r.rev+1,at:serverTimestamp()};
			if (cmd.kind==="resume" && r.pause===s.uid) return {...next,pause:""};
			if (r.pause) return;
			if (cmd.kind==="pause") return {...next,pause:s.uid,ms:Math.floor(left)};
			if (cmd.kind==="shot" && r.phase==="aim" && r.active===s.uid && left>0)
				return {...next,phase:"move",shot:Array.from(cmd.shot),ms:0};
			const finish=cmd.kind==="finish" && r.phase==="move" && r.active===s.uid;
			const timeout=cmd.kind==="timeout" && r.phase==="aim" && left<=0;
			if (!finish && !timeout) return;
			delete next.shot;
			if (finish) next.board=JSON.stringify(Array.from(cmd.board));
			return {...next,active:r.active===s.uid?s.peer:s.uid,turn:r.turn+1,
				ms:30000,phase:finish && cmd.end?"end":"aim"};
		},{applyLocally:false});
		if (!result.committed && cmd.kind==="shot" && valid(s) && s.r?.phase==="aim") state(s,s.r);
	}
	window.alkCommand=(source,inbox,cmd)=>{
		if (source!==frame.contentWindow || frame.dataset.game!=="alkkagi") return;
		if (cmd.kind==="join") {
			stop();
			const uid=auth.currentUser?.uid;
			if (!uid) return inbox.push({kind:"error",message:"상단에서 로그인한 뒤 이용해 주세요."});
			const s=current={uid,inbox,off:[],offset:0};
			send(s,{kind:"waiting"});
			s.timeout=setTimeout(()=>{if(valid(s)) stop("RTDB 연결 시간을 초과했습니다.");},12000);
			s.off.push(onValue(ref(db,".info/serverTimeOffset"),snap=>{s.offset=snap.val()||0;}));
			s.off.push(onValue(ref(db,".info/connected"),snap=>{
				if (!valid(s)) return;
				if (snap.val()) {
					if (!s.connected) {
						s.connected=true;
						clearTimeout(s.timeout);
						join(s).catch(e=>fail(s,e));
					}
				} else if (s.connected) {
					// The server already has a disconnect handler. Avoid queuing a stale delete.
					s.room=null;
					stop("대전 연결이 끊겼습니다.");
				}
			}));
			return;
		}
		const s=current;
		if (!s || s.inbox!==inbox) return;
		if (cmd.kind==="leave") return stop();
		if (!s.r || !valid(s)) return;
		if (cmd.kind==="pick") {
			if (s.r.active===s.uid && s.r.phase==="aim" && !s.r.pause && cmd.turn===s.r.turn)
				set(s.pickRef,{rev:s.r.rev,index:cmd.index}).catch(e=>{if(!denied(e)) console.warn(e);});
			return;
		}
		change(s,cmd).catch(e=>{
			if (valid(s) && denied(e) && s.r?.phase==="aim" && ["shot","timeout","pause"].includes(cmd.kind)) {
				state(s,s.r);
				return;
			}
			fail(s,e);
		});
	};
	window.addEventListener("maesaekkang:game-selected",()=>stop());
	window.addEventListener("pagehide",()=>stop());
	observeAuth(auth,user=>{if(current && user?.uid!==current.uid) stop("로그인이 필요합니다.");});
}
