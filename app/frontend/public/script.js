async function fetchJSON(url) {
  const res = await fetch(url);
  const data = await res.json();
  return { ok: res.ok, data };
}

function render(elId, obj, ok) {
  const el = document.getElementById(elId);
  el.innerHTML = "";
  const pre = document.createElement("span");
  pre.className = ok ? "ok" : "err";
  pre.textContent = JSON.stringify(obj, null, 2);
  el.appendChild(pre);
}

async function refresh() {
  try {
    const status = await fetchJSON("/api/status");
    render("status", status.data, status.ok);
  } catch (e) {
    render("status", { error: e.message }, false);
  }

  try {
    const info = await fetchJSON("/api/info");
    render("info", info.data, info.ok);
  } catch (e) {
    render("info", { error: e.message }, false);
  }

  try {
    const health = await fetchJSON("/api/health");
    render("health", health.data, health.ok);
  } catch (e) {
    render("health", { error: e.message }, false);
  }
}

refresh();
setInterval(refresh, 5000);
