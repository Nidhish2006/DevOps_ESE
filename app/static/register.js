"use strict";

const byId = (id) => document.getElementById(id);
const form = byId("add-student");
let connected = false;

async function request(path, options) {
  const response = await fetch(path, { cache: "no-store", ...options });
  if (!response.ok) {
    const body = await response.json().catch(() => ({}));
    throw new Error(body.error || `Request failed (HTTP ${response.status}).`);
  }
  return response.status === 204 ? null : response.json();
}

function renderRows(students) {
  const rows = byId("rows");
  rows.replaceChildren();
  for (const student of students) {
    const row = rows.insertRow();
    row.insertCell().textContent = student.roll_number;
    row.insertCell().textContent = student.name;
    const button = document.createElement("button");
    button.type = "button";
    button.className = "delete";
    button.textContent = "Delete";
    button.setAttribute("aria-label", `Delete ${student.name}`);
    button.addEventListener("click", () => run(async () => {
      await request(`/api/students/${student.id}`, { method: "DELETE" });
      byId("feedback").textContent = `Deleted ${student.roll_number}.`;
    }));
    row.insertCell().append(button);
  }
  byId("count").textContent = `(${students.length})`;
  document.querySelector("table").hidden = students.length === 0;
  byId("empty").hidden = students.length > 0;
  byId("empty").textContent = "No students registered.";
}

async function loadStudents() {
  try {
    const data = await request("/api/students");
    renderRows(data.students);
    connected = true;
    byId("database").textContent = "Connected";
  } catch {
    connected = false;
    renderRows([]);
    byId("count").textContent = "";
    byId("database").textContent = "Unavailable";
    byId("empty").textContent = "Could not load student records. Use Refresh to retry.";
  }
}

async function loadVersion() {
  try {
    const data = await request("/health");
    byId("environment").textContent = data.environment;
    byId("version").textContent = data.version.slice(0, 12);
    byId("version").title = data.version;
  } catch {
    byId("environment").textContent = "Unavailable";
    byId("version").textContent = "Unavailable";
  }
}

async function run(action) {
  if (byId("refresh").disabled) return;
  document.querySelectorAll("button").forEach(button => { button.disabled = true; });
  byId("feedback").textContent = "";
  try {
    if (action) await action();
  } catch (error) {
    byId("feedback").textContent = error.message;
  } finally {
    await Promise.all([loadStudents(), loadVersion()]);
    byId("submit").disabled = !connected;
    byId("refresh").disabled = false;
  }
}

form.addEventListener("submit", event => {
  event.preventDefault();
  run(async () => {
    const data = Object.fromEntries(new FormData(form));
    await request("/api/students", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify(data),
    });
    byId("feedback").textContent = `Added ${data.roll_number.trim()}.`;
    form.reset();
    form.elements.roll_number.focus();
  });
});
byId("refresh").addEventListener("click", () => run());
run();
