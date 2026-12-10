/* Exercise the exported WASM game, not a JavaScript mock. CHROME_BIN can point to Chromium. */
const { chromium } = require("playwright-core");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const http = require("node:http");
const root = path.resolve(__dirname, "../../build/web");
const mime = {
  ".html": "text/html",
  ".js": "text/javascript",
  ".css": "text/css",
  ".svg": "image/svg+xml",
  ".wasm": "application/wasm",
  ".woff2": "font/woff2",
};
// Deliberately serve under a subpath without cross-origin isolation, like project Pages.
const mount = "/arcade-under-test/";
const server = http.createServer((req, res) => {
  const name = new URL(req.url, "http://test.invalid").pathname;
  const file = path.resolve(root, name.slice(mount.length) || "index.html");
  if (
    !name.startsWith(mount) ||
    !file.startsWith(root + path.sep) ||
    !fs.existsSync(file) ||
    !fs.statSync(file).isFile()
  ) {
    res.writeHead(404);
    res.end();
    return;
  }
  res.writeHead(200, {
    "Content-Type": mime[path.extname(file)] || "application/octet-stream",
    "Content-Length": fs.statSync(file).size,
  });
  fs.createReadStream(file).pipe(res);
});
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
async function main() {
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const base = `http://127.0.0.1:${server.address().port}${mount}`;
  let browser;
  try {
    browser = await chromium.launch({
      headless: true,
      executablePath: process.env.CHROME_BIN || undefined,
      args: [
        "--no-sandbox",
        "--disable-dev-shm-usage",
        "--use-gl=angle",
        "--use-angle=swiftshader",
        "--enable-unsafe-swiftshader",
      ],
    });
    const errors = [];
    const observe = (page) => {
      page.on("pageerror", (e) => errors.push(e.message));
      page.on("console", (m) => {
        if (m.type() === "error") errors.push(m.text());
        if (m.text().startsWith("Build configuration:")) console.log(m.text());
      });
    };
    const context = await browser.newContext({
      viewport: { width: 1280, height: 800 },
    });
    const page = await context.newPage();
    observe(page);
    async function ready(p) {
      await p.goto(base);
      await p.waitForFunction(
        () =>
          document.querySelector("#poster").hidden ||
          !document.querySelector("#boot-error").hidden,
        null,
        { timeout: 45000 },
      );
      assert.equal(
        await p.locator("#boot-error").textContent(),
        "",
        "No engine startup errors",
      );
      assert.equal(
        await p.evaluate(() => crossOriginIsolated),
        false,
        "No COOP/COEP needed",
      );
    }
    await ready(page);
    assert.equal(await page.locator("#status").innerText(), "STANDBY");
    if (process.env.SCREENSHOTS)
      await page.screenshot({
        path: path.join(process.env.SCREENSHOTS, "cabinet.png"),
        fullPage: true,
      });
    await page
      .getByRole("button", { name: "How to play", exact: true })
      .click();
    assert.ok(await page.getByRole("dialog").isVisible());
    await page.getByRole("button", { name: "Got it" }).click();
    await page.locator("#primary").click();
    await page.waitForFunction(
      () => document.querySelector("#status").dataset.state === "playing",
    );
    // A small U cut on the bottom edge, far from the first enemy spawn.
    await page.keyboard.down("Space");
    for (const [key, duration] of [
      ["ArrowUp", 300],
      ["ArrowLeft", 400],
      ["ArrowDown", 650],
    ]) {
      await page.keyboard.down(key);
      await wait(duration);
      await page.keyboard.up(key);
    }
    await page.keyboard.up("Space");
    await page.waitForFunction(
      () => Number(document.querySelector("#score").textContent) > 0,
    );
    const points = Number(await page.locator("#score").textContent());
    await page.keyboard.press("p");
    assert.equal(await page.locator("#status").innerText(), "PAUSED");
    const clock = await page.locator("#timer").textContent();
    await wait(1100);
    assert.equal(
      await page.locator("#timer").textContent(),
      clock,
      "Pause freezes time",
    );
    await page.locator("#sound").click();
    assert.equal(await page.locator("#sound-label").textContent(), "Sound off");
    await page.locator("#restart").click();
    await page
      .getByRole("button", { name: "Restart run", exact: true })
      .last()
      .click();
    await page.waitForFunction(
      () => document.querySelector("#status").dataset.state === "playing",
    );
    await page.getByRole("button", { name: "Records", exact: true }).click();
    assert.equal(await page.locator(".records-table tbody tr").count(), 1);
    assert.equal(
      Number(
        await page.locator(".records-table tbody tr td").nth(1).textContent(),
      ),
      points,
    );
    await page.keyboard.press("Escape");
    await page.waitForFunction(() => !document.querySelector("dialog").open);
    await page.locator("#expand").click();
    await page.waitForFunction(
      () =>
        !!document.fullscreenElement ||
        document.querySelector(".cabinet.expanded"),
    );
    await page.locator("#expand").click();
    await page.waitForFunction(
      () =>
        !document.fullscreenElement &&
        !document.querySelector(".cabinet.expanded"),
    );
    await page.evaluate(() => window.dispatchEvent(new Event("blur")));
    assert.equal(await page.locator("#status").innerText(), "PAUSED");
    await ready(page);
    assert.equal(
      Number(await page.locator("#best").textContent()),
      points,
      "High score survives reload",
    );
    assert.equal(
      await page.locator("#sound-label").textContent(),
      "Sound off",
      "Preference survives reload",
    );
    await page.getByRole("button", { name: "Records", exact: true }).click();
    assert.equal(
      await page.locator(".records-table tbody tr").count(),
      1,
      "Run history survives reload",
    );
    await context.close();
    console.log(
      "Desktop: capture, pause, audio, records, restart, fullscreen, blur, and persistence passed.",
    );

    const mobile = await browser.newContext({
      viewport: { width: 390, height: 844 },
      deviceScaleFactor: 1,
      isMobile: true,
      hasTouch: true,
    });
    const touch = await mobile.newPage();
    observe(touch);
    await ready(touch);
    assert.ok(await touch.locator(".touch-controls").isVisible());
    assert.ok(
      await touch.evaluate(
        () => document.documentElement.scrollWidth <= innerWidth,
      ),
      "No horizontal overflow",
    );
    if (process.env.SCREENSHOTS)
      await touch.screenshot({
        path: path.join(process.env.SCREENSHOTS, "touch.png"),
        fullPage: true,
      });
    await touch.locator("#primary").tap();
    const cdp = await mobile.newCDPSession(touch);
    async function center(code, id) {
      const r = await touch.locator(`[data-key="${code}"]`).boundingBox();
      return { x: r.x + r.width / 2, y: r.y + r.height / 2, id };
    }
    // Real simultaneous touch contacts on Draw + D-pad, including pointer release.
    for (const [key, duration] of [
      ["ArrowUp", 300],
      ["ArrowRight", 430],
      ["ArrowDown", 750],
    ]) {
      await cdp.send("Input.dispatchTouchEvent", {
        type: "touchStart",
        touchPoints: [await center("Space", 1), await center(key, 2)],
      });
      await wait(duration);
      await cdp.send("Input.dispatchTouchEvent", {
        type: "touchEnd",
        touchPoints: [],
      });
    }
    await touch.waitForFunction(
      () => Number(document.querySelector("#score").textContent) > 0,
    );
    assert.equal(
      await touch.locator(".held").count(),
      0,
      "Touch controls release cleanly",
    );
    await mobile.close();
    assert.deepEqual(errors, [], "No script or renderer errors");
    console.log(
      "Touch: two-finger territory capture passed. Real single-thread Godot web export OK.",
    );
  } finally {
    if (browser) await browser.close();
    server.close();
  }
}
main().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
