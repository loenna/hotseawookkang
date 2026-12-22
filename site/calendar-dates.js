// Calendar dates use the visitor's local time. Keep date keys independent of UTC offsets.
export function dateKey(date) {
  return [String(date.getFullYear()).padStart(4, "0"), date.getMonth() + 1, date.getDate()]
    .map((part) => String(part).padStart(2, "0")).join("-");
}

export function monthStart(date, offset = 0) {
  const first = new Date(date);
  first.setHours(12, 0, 0, 0);
  first.setMonth(first.getMonth() + offset, 1);
  return first;
}

export function monthWeeks(month, today) {
  const first = monthStart(month);
  const cursor = new Date(first);
  cursor.setDate(1 - first.getDay());
  const todayKey = dateKey(today);
  const weeks = [];
  do {
    const week = [];
    for (let index = 0; index < 7; index++) {
      const key = dateKey(cursor);
      week.push({
        key,
        day: cursor.getDate(),
        outside: cursor.getMonth() !== first.getMonth(),
        today: key === todayKey,
      });
      cursor.setDate(cursor.getDate() + 1);
    }
    weeks.push(week);
  } while (cursor.getMonth() === first.getMonth());
  return weeks;
}
