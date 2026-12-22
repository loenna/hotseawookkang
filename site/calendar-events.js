// Korean wall time, exclusive end (including all-day events).
const zone = "+09:00";
export const dayStart = key => Date.parse(key + "T00:00" + zone);
export const dayMs = 86400000;

function koreanTime(ms) {
  return new Date(ms + 9 * 3600000).toISOString().slice(0, 16);
}

export function publicLink(value) {
  if (!/^https?:\/\/[^\s/\\]/i.test(value)) return "";
  try {
    const url = new URL(value);
    if (url.username || url.password || url.href.length > 2048) return "";
    return url.href;
  } catch {
    return "";
  }
}

export function mapUrl(value) {
  const href = publicLink(value?.trim());
  if (!href) return "";
  const url = new URL(href);
  if (url.protocol !== "https:" || url.port || url.pathname === "/") return "";
  return ["naver.me", "map.naver.com", "m.map.naver.com", "place.naver.com", "m.place.naver.com"]
    .includes(url.hostname) ? href : "";
}

export function editorValues(item) {
  const from = koreanTime(item.start);
  const to = koreanTime(item.end - (item.allDay ? 1 : 0));
  return {
    title: item.title, location: item.location, mapLink: item.mapLink || "", description: item.description, link: item.link || "",
    startDate: from.slice(0, 10), endDate: to.slice(0, 10),
    startTime: item.allDay ? "09:00" : from.slice(11),
    endTime: item.allDay ? "10:00" : to.slice(11),
  };
}

export function eventFields(fields) {
  const title = fields.title.trim();
  if (!title) throw new Error("제목을 입력해 주세요.");
  const start = fields.allDay ? dayStart(fields.startDate) : Date.parse(fields.startDate + "T" + fields.startTime + zone);
  const end = fields.allDay ? dayStart(fields.endDate) + dayMs : Date.parse(fields.endDate + "T" + fields.endTime + zone);
  if (!Number.isFinite(start) || !Number.isFinite(end) || end <= start) {
    throw new Error(fields.allDay ? "종료일은 시작일과 같거나 이후여야 합니다." : "종료 시간을 시작 시간보다 늦게 설정해 주세요.");
  }
  const raw = fields.link?.trim();
  const link = publicLink(raw);
  if (raw && !link) throw new Error("http:// 또는 https://로 시작하는 올바른 공개 링크를 입력해 주세요.");
  const mapLink = mapUrl(fields.mapLink);
  if (fields.mapLink?.trim() && !mapLink) throw new Error("네이버 지도에서 복사한 https://naver.me/ 또는 네이버 지도 장소 링크를 입력해 주세요.");
  return { title, link, mapLink, start, end, allDay: fields.allDay, location: fields.location.trim(), description: fields.description.trim() };
}

export function eventLabel(item, compact = false) {
  const from = koreanTime(item.start);
  const to = koreanTime(item.end - (item.allDay ? 1 : 0));
  if (compact) return (item.allDay ? "" : from.slice(11) + " ") + item.title;
  const same = from.slice(0, 10) === to.slice(0, 10);
  if (item.allDay) return from.slice(0, 10) + (same ? "" : " ~ " + to.slice(0, 10)) + " · 종일";
  return from.replace("T", " ") + " ~ " + (same ? to.slice(11) : to.replace("T", " ")) + " (한국 시간)";
}
