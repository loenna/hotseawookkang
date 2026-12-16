(() => {
  const current = document.querySelector('meta[name="site-version"]').content;
  if (current === "local") return;

  const notice = document.querySelector("#updateNotice");
  let latest = current;
  let dismissed = "";
  let checking = false;
  let interacted = false;
  const markActive = () => { interacted = true; };
  for (const type of ["pointerdown", "keydown", "input", "click"]) {
    window.addEventListener(type, markActive, { once: true, capture: true });
  }

  function update() {
    const url = new URL(location.href);
    url.searchParams.set("v", latest);
    location.replace(url.href);
  }

  document.querySelector("#updateNow").addEventListener("click", update);
  document.querySelector("#updateLater").addEventListener("click", () => {
    dismissed = latest;
    notice.hidden = true;
  });

  async function check(initial = false) {
    if (checking || document.hidden) return;
    checking = true;
    try {
      const response = await fetch("./version.json?t=" + Date.now(), { cache: "no-store" });
      if (!response.ok) return;
      const { version } = await response.json();
      if (!/^[a-f0-9]{16}$/.test(version)) return;
      latest = version;
      notice.hidden = latest === current || latest === dismissed;
      if (notice.hidden) return;
      // Only refresh automatically on a fresh, untouched visit. Avoid redirect loops.
      if (initial && !interacted && document.querySelector("#gamePlayer").hidden &&
          !new URL(location.href).searchParams.has("v") &&
          performance.getEntriesByType("navigation")[0]?.type === "navigate") {
        update();
      }
    } catch {
      // Keep the game running offline and retry on the next check.
    } finally {
      checking = false;
    }
  }

  check(true);
  setInterval(() => check(), 5 * 60 * 1000);
  document.addEventListener("visibilitychange", () => {
    if (!document.hidden) check();
  });
  window.addEventListener("pageshow", event => {
    if (event.persisted) check();
  });
})();
