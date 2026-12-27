import { spawn } from "node:child_process";
import { mkdtemp, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const chrome = process.env.CHROME ?? "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome";
const docs = fileURLToPath(new URL("../../docs/", import.meta.url));
const pictures = [
  { file: "media/bento/name.webp", page: "name.html", theme: "light", width: 950, height: 580 },
  { file: "media/bento/name-dark.webp", page: "name.html", theme: "dark", width: 950, height: 580 },
  { file: "media/bento/name-tall.webp", page: "name.html", theme: "light", width: 430, height: 500 },
  { file: "media/bento/name-tall-dark.webp", page: "name.html", theme: "dark", width: 430, height: 500 },
  { file: "media/bento/name-wide-light.webp", page: "name.html", theme: "light", width: 496, height: 223 },
  { file: "media/bento/name-wide-dark.webp", page: "name.html", theme: "dark", width: 496, height: 223 },
  { file: "media/bento/cover-flow-wide.webp", page: "cover-flow.html", theme: "light", width: 1100, height: 430 },
  { file: "media/bento/cover-flow-wide-dark.webp", page: "cover-flow.html", theme: "dark", width: 1100, height: 430 },
  { file: "media/bento/cover-flow-light.webp", page: "cover-flow.html", theme: "light", width: 860, height: 400 },
  { file: "media/bento/cover-flow-dark.webp", page: "cover-flow.html", theme: "dark", width: 860, height: 400 },
  { file: "overview-light.webp", page: "overview.html", theme: "light", width: 1256, height: 694 },
  { file: "overview-dark.webp", page: "overview.html", theme: "dark", width: 1256, height: 694 },
];
const scale = 2;
const quality = 90;

const profile = await mkdtemp(join(tmpdir(), "overview-"));
const browser = spawn(chrome, [
  "--headless=new",
  "--remote-debugging-port=0",
  `--user-data-dir=${profile}`,
  "--no-first-run",
  "--allow-file-access-from-files",
  "about:blank",
], { stdio: ["ignore", "ignore", "pipe"] });
const closed = new Promise((resolve) => browser.once("close", resolve));

try {
  const endpoint = await new Promise((resolve, reject) => {
    let log = "";
    browser.once("error", reject);
    browser.once("close", () => reject(new Error(`Chrome did not start: ${log}`)));
    browser.stderr.on("data", (chunk) => {
      log += chunk;
      const match = log.match(/ws:\/\/\S+/);
      if (match) resolve(match[0]);
    });
  });
  const { host } = new URL(endpoint);
  const targets = await (await fetch(`http://${host}/json/list`)).json();
  const socket = new WebSocket(targets.find((target) => target.type === "page").webSocketDebuggerUrl);
  await new Promise((resolve, reject) => {
    socket.onopen = resolve;
    socket.onerror = reject;
  });

  let lastId = 0;
  const replies = new Map();
  const events = new Map();
  socket.onmessage = ({ data }) => {
    const message = JSON.parse(data);
    if (message.id) {
      const { resolve, reject } = replies.get(message.id);
      replies.delete(message.id);
      message.error ? reject(new Error(message.error.message)) : resolve(message.result);
    } else {
      events.get(message.method)?.();
    }
  };
  const send = (method, params = {}) => new Promise((resolve, reject) => {
    replies.set(++lastId, { resolve, reject });
    socket.send(JSON.stringify({ id: lastId, method, params }));
  });
  const event = (method) => new Promise((resolve) => events.set(method, resolve));

  await send("Page.enable");
  await send("Network.setCacheDisabled", { cacheDisabled: true });
  await send("Emulation.setDefaultBackgroundColorOverride", { color: { r: 0, g: 0, b: 0, a: 0 } });

  for (const { file, width, height, page, theme } of pictures) {
    await send("Emulation.setDeviceMetricsOverride", { width, height, deviceScaleFactor: scale, mobile: false });
    await send("Emulation.setEmulatedMedia", { features: [{ name: "prefers-color-scheme", value: theme }] });
    const loaded = event("Page.loadEventFired");
    await send("Page.navigate", { url: new URL(page, import.meta.url).href });
    await loaded;
    const { result } = await send("Runtime.evaluate", {
      expression: `Promise.all([document.fonts.ready, ...[...document.images].map((image) => image.decode())])
        .then(() => "ready", () => "missing")`,
      awaitPromise: true,
      returnByValue: true,
    });
    if (result.value !== "ready") throw new Error("A picture is missing");
    const { data } = await send("Page.captureScreenshot", { format: "webp", quality });
    await writeFile(join(docs, file), Buffer.from(data, "base64"));
    console.log(`docs/${file}`);
  }
  socket.close();
} finally {
  browser.kill();
  await closed;
  await rm(profile, { recursive: true, force: true, maxRetries: 5 });
}
