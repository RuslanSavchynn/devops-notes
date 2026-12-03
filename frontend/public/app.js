const API = "/api";
const list = document.getElementById("notes");
const statusEl = document.getElementById("status");

async function api(path, opts = {}) {
  const res = await fetch(API + path, { headers: { "Content-Type": "application/json" }, ...opts });
  if (!res.ok && res.status !== 204) throw new Error(`${res.status} ${res.statusText}`);
  return res.status === 204 ? null : res.json();
}

async function checkHealth() {
  try {
    const h = await api("/health");
    statusEl.textContent = "online";
    statusEl.className = "badge ok";
    document.getElementById("version").textContent = h.version;
  } catch {
    statusEl.textContent = "offline";
    statusEl.className = "badge bad";
  }
}

function render(notes) {
  list.replaceChildren(...notes.map((n) => {
    const li = document.createElement("li");
    li.className = n.done ? "done" : "";
    const cb = document.createElement("input");
    cb.type = "checkbox";
    cb.checked = n.done;
    cb.onchange = () => api(`/notes/${n.id}`, { method: "PUT", body: JSON.stringify({ ...n, done: cb.checked }) }).then(load);
    const text = document.createElement("span");
    text.textContent = n.title;
    const del = document.createElement("button");
    del.textContent = "✕";
    del.title = "Видалити";
    del.onclick = () => api(`/notes/${n.id}`, { method: "DELETE" }).then(load);
    li.append(cb, text, del);
    return li;
  }));
}

async function load() {
  try { render(await api("/notes")); } catch (e) { console.error(e); }
}

document.getElementById("new-note").onsubmit = async (e) => {
  e.preventDefault();
  const input = document.getElementById("title");
  await api("/notes", { method: "POST", body: JSON.stringify({ title: input.value }) });
  input.value = "";
  load();
};

checkHealth();
load();
setInterval(checkHealth, 10000);
