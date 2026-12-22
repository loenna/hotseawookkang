import { monthStart, monthWeeks, dateKey } from "./calendar-dates.js";
import { dayMs, dayStart, eventFields, eventLabel, editorValues, publicLink, mapUrl } from "./calendar-events.js";

const panel = document.querySelector("#panel-calendar");
const title = panel.querySelector("#calendarMonth");
const body = panel.querySelector("tbody");
const status = panel.querySelector("#calendarStatus");
const editor = panel.querySelector("#eventEditor");
const viewer = panel.querySelector("#eventViewer");
const form = panel.querySelector("#eventForm");
const fields = form.elements;
const message = form.querySelector("[role=alert]");
const submit = form.querySelector("[type=submit]");
let month = monthStart(new Date());
let midnightTimer, store, unsubscribe, owner;
let items = [];
let editingId = null;
let viewedDay;

export function connectCalendar(service) {
  store = service;
  refreshCalendar();
}

const mapPreview = form.querySelector("#mapPreview");
// The mobile app may copy the name and address together with the URL.
fields.mapLink.addEventListener("paste", event => {
  const text = event.clipboardData?.getData("text/plain") || "";
  const href = text.split(/\s+/).map(mapUrl).find(Boolean);
  if (!href) return;
  event.preventDefault();
  fields.mapLink.value = href;
  syncMapPreview();
});
function syncMapPreview() {
  mapPreview.disabled = !mapUrl(fields.mapLink.value);
}
fields.mapLink.addEventListener("input", syncMapPreview);
mapPreview.onclick = () => {
  const url = mapUrl(fields.mapLink.value);
  if (url) window.open(url, "_blank", "noopener,noreferrer");
};

function openEditor(key, item = null) {
  if (submit.disabled) return;
  if (!store) {
    status.textContent = "로그인 서비스에 연결하지 못했습니다. 새로고침 후 다시 시도해 주세요.";
    return;
  }
  form.reset();
  editingId = item?.id || null;
  editor.querySelector("h2").textContent = item ? "일정 수정" : "일정 추가";
  if (item) {
    fields.allDay.checked = item.allDay;
    for (const [name, value] of Object.entries(editorValues(item))) fields[name].value = value;
  } else {
    fields.startDate.value = fields.endDate.value = key;
  }
  syncTimes();
  syncMapPreview();
  owner = store.user();
  message.textContent = owner ? "" : "일정을 저장하려면 구글 로그인이 필요합니다.";
  submit.textContent = owner ? "저장" : "로그인";
  submit.formNoValidate = !owner;
  editor.showModal();
}

function syncTimes() {
  const hidden = fields.allDay.checked;
  form.querySelector("#eventTimes").hidden = hidden;
  fields.startTime.disabled = fields.endTime.disabled = hidden;
}

fields.allDay.onchange = syncTimes;
fields.startDate.onchange = () => {
  if (fields.endDate.value < fields.startDate.value) fields.endDate.value = fields.startDate.value;
};
panel.querySelectorAll("[data-close]").forEach(button => {
  button.onclick = () => button.closest("dialog").close();
});
panel.querySelector("#calendarAdd").onclick = () => {
  const now = new Date();
  openEditor(dateKey(monthStart(now).getTime() === month.getTime() ? now : month));
};

form.onsubmit = async event => {
  event.preventDefault();
  if (submit.disabled) return;
  if (!store.user()) {
    store.login();
    message.textContent = "로그인 후 저장을 눌러 주세요.";
    submit.textContent = "저장";
    submit.formNoValidate = false;
    return;
  }
  if (owner && owner !== store.user()) {
    message.textContent = "계정이 변경되었습니다. 작성 창을 다시 열어 주세요.";
    return;
  }
  if (!form.reportValidity()) return;
  let item;
  try {
    item = eventFields({ ...Object.fromEntries(new FormData(form)), allDay: fields.allDay.checked });
  } catch (error) {
    message.textContent = error.message;
    return;
  }
  if (!navigator.onLine) {
    message.textContent = "인터넷 연결을 확인한 뒤 저장해 주세요.";
    return;
  }
  submit.disabled = true;
  message.textContent = "저장 중입니다.";
  try {
    const key = fields.startDate.value;
    await store.save(item, editingId);
    if (!editor.open) return;
    editor.close();
    month = monthStart(new Date(key + "T12:00"));
    refreshCalendar();
  } catch (error) {
    message.textContent = error.code === "permission-denied" ? "저장 권한이 없습니다. 로그인과 일정 등록 권한을 확인해 주세요." : "일정을 저장하지 못했습니다. 다시 시도해 주세요.";
  } finally {
    submit.disabled = false;
  }
};

function addOwnerActions(article, item, key) {
  const actions = document.createElement("div");
  actions.className = "event-actions";
  const edit = document.createElement("button");
  const remove = document.createElement("button");
  edit.type = remove.type = "button";
  edit.className = "button";
  remove.className = "button event-delete";
  edit.textContent = "수정";
  remove.textContent = "삭제";
  edit.onclick = () => {
    if (store.user() !== item.authorUid) return;
    viewer.close();
    openEditor(key, item);
  };
  remove.onclick = async () => {
    if (store.user() !== item.authorUid) return;
    if (!confirm("‘" + item.title + "’ 일정을 삭제하시겠습니까? 삭제하면 복구할 수 없습니다.")) return;
    const error = viewer.querySelector("[role=alert]");
    if (!navigator.onLine) {
      error.textContent = "인터넷 연결을 확인한 뒤 삭제해 주세요.";
      return;
    }
    edit.disabled = remove.disabled = true;
    try {
      await store.remove(item.id);
    } catch {
      error.textContent = "일정을 삭제하지 못했습니다. 연결 상태와 삭제 권한을 확인해 주세요.";
      edit.disabled = remove.disabled = false;
    }
  };
  actions.append(edit, remove);
  article.append(actions);
}

function showDay(key, events) {
  if (!viewer.open) viewer.querySelector("[role=alert]").textContent = "";
  viewedDay = key;
  viewer.querySelector("h2").textContent = key;
  const list = viewer.querySelector("#dayEvents");
  list.replaceChildren();
  for (const item of events) {
    const article = document.createElement("article");
    const heading = document.createElement("h3");
    heading.textContent = item.title;
    article.append(heading);
    const when = document.createElement("p");
    when.textContent = eventLabel(item);
    article.append(when);
    const placeUrl = mapUrl(item.mapLink);
    if (placeUrl) {
      const map = document.createElement("a");
      map.className = "event-map";
      map.href = placeUrl;
      map.target = "_blank";
      map.rel = "noopener noreferrer";
      map.textContent = item.location ? item.location + " · 네이버 지도 ↗" : "네이버 지도에서 장소 보기 ↗";
      article.append(map);
    } else if (item.location) {
      const place = document.createElement("p");
      place.textContent = "장소 · " + item.location;
      article.append(place);
    }
    if (item.description) {
      const description = document.createElement("p");
      description.textContent = item.description;
      article.append(description);
    }
    const href = publicLink(item.link);
    if (href) {
      const link = document.createElement("a");
      link.href = href;
      link.target = "_blank";
      link.rel = "noopener noreferrer";
      link.textContent = (item.link || href) + " ↗";
      article.append(link);
    }
    if (item.authorUid && store.user() === item.authorUid) addOwnerActions(article, item, key);
    list.append(article);
  }
  viewer.querySelector("#dayAdd").onclick = () => {
    viewer.close();
    openEditor(key);
  };
  if (!viewer.open) viewer.showModal();
}

function renderMonth() {
  const label = `${month.getFullYear()}년 ${month.getMonth() + 1}월`;
  if (title.textContent !== label) title.textContent = label;
  const rows = monthWeeks(month, new Date()).map(week => {
    const row = document.createElement("tr");
    for (const date of week) {
      const cell = row.insertCell();
      const start = dayStart(date.key);
      const events = items.filter(item => item.start < start + dayMs && item.end > start);
      const button = document.createElement("button");
      button.type = "button";
      button.className = "calendar-day";
      button.setAttribute("aria-label", date.key + (events.length ? " 일정 " + events.length + "개 보기" : " 일정 추가"));
      button.onclick = () => events.length ? showDay(date.key, events) : openEditor(date.key);
      const time = document.createElement("time");
      time.dateTime = date.key;
      time.textContent = date.day;
      cell.classList.toggle("calendar-outside", date.outside);
      if (date.today) {
        time.setAttribute("aria-current", "date");
        cell.classList.add("calendar-today");
      }
      button.append(time);
      for (const item of events.slice(0, 2)) {
        const tag = document.createElement("span");
        tag.textContent = eventLabel(item, true);
        button.append(tag);
      }
      if (events.length > 2) {
        const more = document.createElement("small");
        more.textContent = "+" + (events.length - 2);
        button.append(more);
      }
      cell.append(button);
    }
    return row;
  });
  body.replaceChildren(...rows);
}

function refreshCalendar() {
  clearTimeout(midnightTimer);
  unsubscribe?.();
  unsubscribe = null;
  if (panel.hidden || document.hidden) {
    if (panel.hidden) {
      editor.close();
      viewer.close();
    }
    return;
  }
  items = [];
  renderMonth();
  status.textContent = "";
  if (store) {
    const days = monthWeeks(month, new Date()).flat();
    unsubscribe = store.watch(dayStart(days[0].key), dayStart(days.at(-1).key) + dayMs, data => {
      items = data.sort((a, b) => a.start - b.start);
      status.textContent = "";
      renderMonth();
      if (viewer.open) {
        const start = dayStart(viewedDay);
        const events = items.filter(item => item.start < start + dayMs && item.end > start);
        if (events.length) showDay(viewedDay, events);
        else viewer.close();
      }
    }, () => { status.textContent = "공개 일정을 불러오지 못했습니다. 연결 상태와 읽기 권한을 확인해 주세요."; });
  }
  const next = new Date();
  next.setHours(24, 0, 0, 0);
  midnightTimer = setTimeout(refreshCalendar, next.getTime() - Date.now());
}

panel.querySelectorAll("[data-month-step]").forEach(button => {
  button.onclick = () => {
    const step = Number(button.dataset.monthStep);
    month = monthStart(step ? month : new Date(), step);
    refreshCalendar();
  };
});
new MutationObserver(refreshCalendar).observe(panel, { attributeFilter: ["hidden"] });
document.addEventListener("visibilitychange", refreshCalendar);
refreshCalendar();
