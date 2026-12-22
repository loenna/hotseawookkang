import { monthStart, monthWeeks } from "./calendar-dates.js";

const panel = document.querySelector("#panel-calendar");
const title = panel.querySelector("#calendarMonth");
const body = panel.querySelector("tbody");
let month = monthStart(new Date());
let midnightTimer;

function renderMonth() {
  const label = `${month.getFullYear()}년 ${month.getMonth() + 1}월`;
  if (title.textContent !== label) title.textContent = label;
  const rows = monthWeeks(month, new Date()).map((week) => {
    const row = document.createElement("tr");
    for (const date of week) {
      const cell = row.insertCell();
      const time = document.createElement("time");
      time.dateTime = date.key;
      time.textContent = date.day;
      cell.classList.toggle("calendar-outside", date.outside);
      if (date.today) {
        time.setAttribute("aria-current", "date");
        cell.classList.add("calendar-today");
      }
      cell.append(time);
    }
    return row;
  });
  body.replaceChildren(...rows);
}

function refreshCalendar() {
  clearTimeout(midnightTimer);
  if (panel.hidden || document.hidden) return;
  renderMonth();
  const next = new Date();
  next.setHours(24, 0, 0, 0);
  midnightTimer = setTimeout(refreshCalendar, next.getTime() - Date.now());
}

panel.querySelectorAll("[data-month-step]").forEach((button) => {
  button.addEventListener("click", () => {
    const step = Number(button.dataset.monthStep);
    month = monthStart(step ? month : new Date(), step);
    renderMonth();
  });
});

new MutationObserver(refreshCalendar).observe(panel, { attributeFilter: ["hidden"] });
document.addEventListener("visibilitychange", refreshCalendar);
refreshCalendar();
