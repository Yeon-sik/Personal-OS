import assert from "node:assert/strict";
import { setTimeout as pause } from "node:timers/promises";

const [port, step] = process.argv.slice(2);
if (!["memo", "task", "verify"].includes(step)) throw Error("Expected memo, task or verify");
const deadline = Date.now() + 60000;
async function until(check, description) {
  while (Date.now() < deadline) {
    const value = await check();
    if (value) return value;
    await pause(100);
  }
  throw Error(description);
}
const target = await until(async () => {
  try {
    const pages = await (await fetch("http://127.0.0.1:" + port + "/json/list")).json();
    return pages.find(page => page.type === "page" && /tauri\.localhost|tauri:\/\/localhost/.test(page.url));
  } catch { return null; }
}, "Application WebView did not start");
const socket = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((resolve, reject) => {
  socket.addEventListener("open", resolve, { once: true });
  socket.addEventListener("error", reject, { once: true });
});
let serial = 0;
function evaluate(expression) {
  const id = ++serial;
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => { socket.removeEventListener("message", listener); reject(Error("WebView timed out")); }, 10000);
    function listener(event) {
      const msg = JSON.parse(event.data);
      if (msg.id !== id) return;
      clearTimeout(timer);
      socket.removeEventListener("message", listener);
      if (msg.error || msg.result.exceptionDetails) reject(Error(JSON.stringify(msg.error || msg.result.exceptionDetails)));
      else resolve(msg.result.result.value);
    }
    socket.addEventListener("message", listener);
    socket.send(JSON.stringify({ id, method: "Runtime.evaluate", params: { expression, returnByValue: true, awaitPromise: true } }));
  });
}
try {
  await until(() => evaluate('Boolean(document.querySelector("[aria-label=\'빠른 입력 열기\']"))'), "Missing home screen");
  if (step === "verify") {
    const data = await evaluate('JSON.parse(localStorage.getItem("localsyncmemo:snapshot:v2")).snapshot');
    const notes = data.notes.filter(n => (n.title + n.content).includes("Local smoke memo"));
    const tasks = data.tasks.filter(t => t.text === "Local smoke task");
    assert.equal(notes.length, 1);
    assert.equal(tasks.length, 1);
    assert.ok(notes[0].id && tasks[0].id && notes[0].deviceId);
    assert.equal(notes[0].deviceId, tasks[0].deviceId);
    console.log("Verified the same local note, task and device after cold starts.");
  } else {
    await evaluate('document.querySelector("[aria-label=\'빠른 입력 열기\']").click()');
    await until(() => evaluate('Boolean(document.querySelector("[aria-label=\'빠른 입력\'] textarea"))'), "Quick capture failed to open");
    if (step === "memo") await evaluate('[...document.querySelectorAll("[role=dialog] button")].find(b => b.textContent.trim() === "메모").click()');
    const content = JSON.stringify("Local smoke " + step);
    await until(() => evaluate('[...document.querySelectorAll("[role=dialog] button")].some(b => b.textContent.trim() === "저장" && !b.disabled)'), "Local store did not become ready");
    await evaluate('(function(){const e=document.querySelector("[role=dialog] textarea"); Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype,"value").set.call(e,' + content + '); e.dispatchEvent(new Event("input",{bubbles:true}));})()');
    await evaluate('[...document.querySelectorAll("[role=dialog] button")].find(b => b.textContent.trim() === "저장").click()');
    await until(async () => {
      const message = await evaluate('document.querySelector("[role=dialog] [role=alert]")?.textContent');
      if (message) throw Error("Quick capture: " + message);
      return evaluate('!document.querySelector("[aria-label=\'빠른 입력\']")');
    }, "Quick capture did not commit");
  }
} catch (error) {
  const ui = await evaluate('({target:window.__PERSONAL_OS_TARGET__,device:!!localStorage.getItem("localsyncmemo:device:v1"),stored:!!localStorage.getItem("localsyncmemo:snapshot:v2"),dialog:document.querySelector("[role=dialog]")?.innerText,alerts:[...document.querySelectorAll("[role=alert]")].map(e=>e.textContent)})');
  console.error(ui);
  throw error;
} finally { socket.close(); }
