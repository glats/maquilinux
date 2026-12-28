// Boot a staged console release in headless Chromium with the v86_64 emulator of
// the browser demo, then run basic commands on the serial console.
//
// Usage: node console-boot-test.mjs <assets-dir> <release-dir> <iso-name> <label> <version>
// Environment: MQL_BOOT_TEST_TIMEOUT, seconds (default 900).
// Exit status: 0 passed, 1 failed.

import { spawn } from "node:child_process";
import fs from "node:fs";
import http from "node:http";
import os from "node:os";
import path from "node:path";

const [assets, release, isoName, label, version] = process.argv.slice(2);
const timeout = Number(process.env.MQL_BOOT_TEST_TIMEOUT || 900) * 1000;

function guestPage(isoSize) {
  const config = { isoName, isoSize, label };
  const expected = {
    arch: "^x86_64$",
    openrc: "^openrc-[0-9]",
    dnf5: "dnf5 version [0-9]",
    runlevel: "^default$",
    version: `^VERSION=${version.replaceAll(".", "\\.")}$`,
  };
  return `<!doctype html><meta charset="utf-8"><link rel="icon" href="data:,"><script src="libv86.js"></script>
<script>(${runGuest})(${JSON.stringify(config)}, ${JSON.stringify(expected)});</script>`;
}

function runGuest({ isoName, isoSize, label }, expected) {
  let done = false;
  let commandsSent = false;
  let output = "";
  const finish = (ok, reason) => {
    if (done) return;
    done = true;
    fetch("/result", { method: "POST", body: JSON.stringify({ ok, reason, output }) });
  };
  addEventListener("error", (event) => finish(false, "page error: " + event.message));
  addEventListener("unhandledrejection", (event) => finish(false, "page error: " + event.reason));
  const emulator = new V86({
    wasm_path: "v86.wasm",
    memory_size: 1024 * 1024 * 1024,
    vga_memory_size: 8 * 1024 * 1024,
    bios: { url: "seabios.bin" },
    vga_bios: { url: "vgabios.bin" },
    cdrom: { url: "guest/" + isoName, async: true, size: isoSize },
    fdc: { fda: { drive_type: 0 }, fdb: { drive_type: 0 } },
    acpi: true,
    net_device: { type: "none" },
    disable_keyboard: true,
    disable_mouse: true,
    disable_speaker: true,
    bzimage: { url: "guest/vmlinuz" },
    initrd: { url: "guest/initramfs.img" },
    cmdline: "root=live:CDLABEL=" + label + " rd.live.image rd.retry=600 console=ttyS0,115200",
    autostart: true,
  });
  emulator.add_listener("download-error", () => finish(false, "download error"));
  emulator.add_listener("serial0-output-byte", (byte) => {
    if (done) return;
    output += String.fromCharCode(byte);
    if (byte !== 10 && byte !== 32) return;
    const tail = output.slice(-200).replace(/\x1b\[[0-9;?]*[ -/]*[@-~]/g, "").replace(/\r/g, "");
    if (/Kernel panic|Entering emergency mode/.test(tail)) return finish(false, "guest failed to boot");
    if (!commandsSent) {
      if (!/bash-\d+(\.\d+)*# $/.test(tail)) return;
      commandsSent = true;
      output = "";
      emulator.serial0_send(
        "uname -m; rpm -q openrc; dnf5 --version; rc-status -r; . /etc/os-release; echo VERSION=$VERSION_ID; echo DONE_$((40+2))\n",
      );
      return;
    }
    const text = output.replace(/\x1b\[[0-9;?]*[ -/]*[@-~]/g, "").replace(/\r/g, "");
    if (!/^DONE_42$/m.test(text)) return;
    const failed = Object.keys(expected).filter((name) => !new RegExp(expected[name], "m").test(text));
    finish(failed.length === 0, failed.length ? "failed checks: " + failed.join(", ") : "all checks passed");
  });
}

const types = { ".js": "text/javascript", ".wasm": "application/wasm" };
const page = guestPage(fs.statSync(path.join(release, isoName)).size);
let report;
const result = new Promise((resolve) => (report = resolve));

const server = http.createServer(async (req, res) => {
  if (req.method === "POST") {
    const chunks = [];
    for await (const chunk of req) chunks.push(chunk);
    res.writeHead(204).end();
    return report(JSON.parse(Buffer.concat(chunks).toString()));
  }
  const { pathname } = new URL(req.url, "http://localhost");
  if (pathname === "/") return res.writeHead(200, { "Content-Type": "text/html" }).end(page);
  const root = pathname.startsWith("/guest/") ? release : assets;
  const file = path.join(root, path.basename(pathname));
  const stat = fs.statSync(file, { throwIfNoEntry: false });
  if (!stat?.isFile()) return res.writeHead(404).end();
  const range = /^bytes=(\d+)-(\d*)$/.exec(req.headers.range ?? "");
  const start = range ? Number(range[1]) : 0;
  const end = range?.[2] ? Math.min(Number(range[2]), stat.size - 1) : stat.size - 1;
  if (start > end) return res.writeHead(416, { "Content-Range": `bytes */${stat.size}` }).end();
  const headers = {
    "Content-Type": types[path.extname(file)] ?? "application/octet-stream",
    "Content-Length": end - start + 1,
    "Accept-Ranges": "bytes",
  };
  if (range) headers["Content-Range"] = `bytes ${start}-${end}/${stat.size}`;
  res.writeHead(range ? 206 : 200, headers);
  if (req.method === "HEAD") return res.end();
  const stream = fs.createReadStream(file, { start, end });
  res.on("close", () => stream.destroy());
  stream.pipe(res);
});

await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
const profile = fs.mkdtempSync(path.join(os.tmpdir(), "mql-boot."));
const browser = spawn(
  "chromium",
  [
    "--headless=new",
    `--user-data-dir=${profile}`,
    "--no-first-run",
    "--disable-background-timer-throttling",
    "--disable-renderer-backgrounding",
    `http://127.0.0.1:${server.address().port}/`,
  ],
  { detached: true, stdio: "ignore" },
);
const exited = new Promise((resolve) => {
  browser.on("error", (error) => resolve({ ok: false, reason: error.message }));
  browser.on("exit", () => resolve({ ok: false, reason: "chromium exited" }));
});
const deadline = new Promise((resolve) => setTimeout(resolve, timeout, { ok: false, reason: "timeout" }).unref());

const stopBrowser = () => {
  try {
    process.kill(-browser.pid, "SIGKILL");
  } catch {}
  fs.rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 500 });
};
for (const signal of ["SIGINT", "SIGTERM"]) {
  process.on(signal, () => {
    stopBrowser();
    process.exit(1);
  });
}

const { ok, reason, output = "" } = await Promise.race([result, exited, deadline]);
stopBrowser();
if (!ok) process.stderr.write(output.slice(-4000));
console.error(`boot test: ${reason}`);
process.exit(ok ? 0 : 1);
