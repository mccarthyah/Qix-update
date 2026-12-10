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
  let browser, observedPage;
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
      observedPage = page;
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
    async function state(p, expected, timeout = 8000) {
      await p
        .locator(`#status[data-state="${expected}"]`)
        .waitFor({ timeout });
    }
    async function view(p, chase) {
      await p.locator(`#camera[aria-pressed="${chase}"]`).waitFor();
      assert.equal(await p.locator("body").getAttribute("data-view"), chase ? "chase" : "overhead");
    }
    async function screenshot(p, name) {
      if (process.env.SCREENSHOTS)
        await p.screenshot({
          path: path.join(process.env.SCREENSHOTS, name),
          fullPage: true,
        });
    }
    async function scoreAfterBank(p) {
      await p.waitForFunction(
        () => Number(document.querySelector("#score").textContent) > 0,
        null,
        { timeout: 8000 },
      );
      return Number(await p.locator("#score").textContent());
    }
    async function reachLength(p, min) {
      const handle = await p.waitForFunction(
        (min) => {
          const status = document.querySelector("#status");
          if (status.dataset.state !== "playing")
            throw new Error(`Cut interrupted: ${status.textContent}: ${document.querySelector("#message-copy").textContent} at ${document.querySelector("#timer").textContent}`);
          const n = Number(status.dataset.edges);
          return n >= min && n;
        },
        min,
        { timeout: 8000 },
      );
      return handle.jsonValue();
    }
    // No synthetic game ticks or bridge callbacks. These taps end well before
    // the next turn; the exported model has to keep moving on its own.
    async function wakeCut(p, tapDirection, startInChase) {
      await tapDirection(startInChase ? "ArrowLeft" : "ArrowUp");
      let depth = await reachLength(p, 3);
      if (!startInChase) {
        await p.keyboard.press("c"); // switch in flight, not at a reset boundary
        const hud = await p.evaluate(() => ({
          chase: document.body.dataset.view === "chase",
          edges: Number(document.querySelector("#status").dataset.edges),
        }));
        assert.ok(hud.chase && hud.edges >= depth, "Camera switch preserves the live cut");
        depth = hud.edges;
      }
      // From north, turn left (west), then left again (south), regardless
      // of the screen position of those directions on the overhead map.
      await tapDirection("ArrowLeft");
      await reachLength(p, depth + 5);
      await tapDirection("ArrowLeft");
      const points = await scoreAfterBank(p);
      assert.equal(
        await p.locator("#level").innerText(),
        "01",
        "One Wake Run bank",
      );
      assert.equal(await p.locator("#status").innerText(), "ON RAIL");
      return points;
    }
    async function changeMode(p, mode, confirm, touch = false) {
      const click = touch ? "tap" : "click";
      await p.locator(`[data-mode-choice="${mode}"]`)[click]();
      if (confirm) {
        await state(p, "paused");
        await p
          .getByRole("button", { name: "Change mode", exact: true })
          [click]();
      }
      await state(p, "ready");
      assert.equal(await p.locator("body").getAttribute("data-mode"), mode);
      assert.equal(
        await p
          .locator(`[data-mode-choice="${mode}"]`)
          .getAttribute("aria-pressed"),
        "true",
      );
    }
    async function savedProfile(p, mode, recordedTracePoints, chase) {
      // waitForFunction polls a synchronous predicate; a Promise is itself
      // truthy. Await each read before deciding whether the flush is complete.
      const read = () =>
        p.evaluate(
          () =>
            new Promise((resolve, reject) => {
              const open = indexedDB.open("/userfs");
              open.onerror = () => reject(open.error);
              open.onsuccess = () => {
                const db = open.result;
                const req = db
                  .transaction("FILE_DATA")
                  .objectStore("FILE_DATA")
                  .get(
                    "/userfs/godot/app_userdata/Wakewright/vector_arcade.cfg",
                  );
                req.onsuccess = () => {
                  db.close();
                  resolve(new TextDecoder().decode(req.result?.contents));
                };
                req.onerror = () => {
                  db.close();
                  reject(req.error);
                };
              };
            }),
        );
      const deadline = Date.now() + 12000;
      do {
        const text = await read();
        const trace = text.split("[trace]")[1] || "";
        if (
          text.includes(`mode="${mode}"`) && text.includes(`chase=${chase}`) &&
          trace.includes(`"score": ${recordedTracePoints}`)
        )
          return;
        await wait(100);
      } while (Date.now() < deadline);
      assert.fail(
        `Godot did not flush the ${mode} selection and Free Trace score ${recordedTracePoints}`,
      );
    }
    await ready(page);
    assert.equal(await page.locator("#status").innerText(), "STANDBY");
    assert.equal(await page.locator("body").getAttribute("data-mode"), "wake");
    await view(page, false);
    assert.deepEqual(
      await page.locator("#field-key dt > span:last-child:visible").allTextContents(),
      ["Shuttle", "Ripple", "Sparks", "Wake", "Weave"],
      "Wake Run lists one rider and only the field and rim enemies",
    );
    await screenshot(page, "cabinet.png");
    await page.getByRole("button", { name: "Chase cam", exact: true }).click();
    await view(page, true);
    await screenshot(page, "chase.png");
    await page.keyboard.press("c");
    await view(page, false);
    await page
      .getByRole("button", { name: "How to play", exact: true })
      .click();
    assert.match(await page.getByRole("dialog").innerText(), /bank the area without the ripple/i);
    await page.getByRole("button", { name: "Got it" }).click();
    await page.locator("#primary").click();
    await state(page, "playing");
    const points = await wakeCut(page, (key) => page.keyboard.press(key), false);
    await page.keyboard.press("p");
    assert.equal(await page.locator("#status").innerText(), "PAUSED");
    const clock = await page.locator("#timer").textContent();
    await page.locator("#camera").click();
    await view(page, false);
    await state(page, "paused");
    assert.equal(Number(await page.locator("#score").innerText()), points, "Changing lens does not restart a run");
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
    // Just coast on the outer rail: this run must meet a real moving spark,
    // without any synthetic collision, input, or direct model mutation.
    await state(page, "life_lost", 35000);
    assert.match(await page.locator("#message-copy").innerText(), /spark.*rim/i);
    assert.equal(await page.locator("#lives").getAttribute("aria-label"), "2 lives remaining");
    await page.locator("#message-action").click();
    await state(page, "playing");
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
    await page.getByRole("button", { name: "Back to cabinet" }).click();
    await page.locator("#primary").click();
    await page.getByRole("button", { name: "Free Trace", exact: true }).click();
    await state(page, "paused");
    await page
      .getByRole("button", { name: "Keep playing", exact: true })
      .click();
    await state(page, "playing");
    assert.equal(
      await page.locator("body").getAttribute("data-mode"),
      "wake",
      "Cancelled switch resumes the same run",
    );
    await changeMode(page, "trace", true);
    assert.equal(
      Number(await page.locator("#best").textContent()),
      0,
      "No Wake Run scores in Free Trace",
    );
    await page
      .getByRole("button", { name: "How to play", exact: true })
      .click();
    assert.match(await page.getByRole("dialog").innerText(), /Precision draw/);
    await page.getByRole("button", { name: "Got it" }).click();
    await page.locator("#primary").click();
    await page.keyboard.down("Space");
    await page.keyboard.down("ArrowUp");
    const depth = await reachLength(page, 4);
    await page.keyboard.up("ArrowUp");
    await page.keyboard.down("ArrowLeft");
    await reachLength(page, depth + 6);
    await page.keyboard.up("ArrowLeft");
    await page.keyboard.down("ArrowDown");
    const tracePoints = await scoreAfterBank(page);
    await page.keyboard.up("ArrowDown");
    await page.keyboard.up("Space");
    await changeMode(page, "wake", true);
    assert.equal(
      Number(await page.locator("#best").textContent()),
      points,
      "Switching restores the Wake Run ledger",
    );
    // Both prior selections exist in the async filesystem at different times.
    // Observe the outgoing record and then the *new* selection, never an old
    // matching mode that's still on disk while the next frame flushes.
    await page.locator("#camera").click();
    await view(page, true);
    await savedProfile(page, "wake", tracePoints, true);
    await changeMode(page, "trace", false);
    await savedProfile(page, "trace", tracePoints, true);
    await ready(page);
    await view(page, true);
    assert.equal(
      await page.locator("body").getAttribute("data-mode"),
      "trace",
      "Preferred mode survives reload",
    );
    assert.equal(
      Number(await page.locator("#best").textContent()),
      tracePoints,
    );
    await page.getByRole("button", { name: "Records", exact: true }).click();
    assert.equal(
      await page.locator(".records-table tbody tr").count(),
      1,
      "Switching a run records it under the outgoing mode only",
    );
    assert.equal(
      Number(
        await page.locator(".records-table tbody tr td").nth(1).innerText(),
      ),
      tracePoints,
    );
    await context.close();
    console.log(
      "Desktop: changed cameras mid-cut, banked in chase, met a rim spark, banked in Free Trace and restored camera, mode and separate ledgers.",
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
    await screenshot(touch, "touch.png");
    assert.equal(
      await touch.locator(".touch-draw").isVisible(),
      false,
      "Auto-drive needs no draw button",
    );
    await touch.locator("#camera").tap();
    await view(touch, true);
    assert.ok(await touch.getByRole("button", { name: "Turn left", exact: true }).isVisible());
    assert.equal(await touch.locator('[data-key="ArrowUp"]').isVisible(), false, "Relative auto-drive offers two turns, not a compass pad");
    await screenshot(touch, "touch-chase.png");
    await touch.locator("#primary").tap();
    await state(touch, "playing");
    await wakeCut(touch, (key) => touch.locator(`[data-key="${key}"]`).tap(), true);
    assert.equal(
      await touch.locator(".held").count(),
      0,
      "A tap steers without sticking",
    );
    await changeMode(touch, "trace", true, true);
    await view(touch, true);
    assert.ok(await touch.locator(".touch-draw").isVisible());
    const cdp = await mobile.newCDPSession(touch);
    async function center(code, id) {
      const r = await touch.locator(`[data-key="${code}"]`).boundingBox();
      return { x: r.x + r.width / 2, y: r.y + r.height / 2, id };
    }
    // Locate both fingertips BEFORE launch. Resolving bounding boxes on each
    // leg leaves a stationary, exposed trail while the real ripple advances.
    // Left turns take east -> north -> west -> south; holding one must travel
    // straight, not spiral. Use precision draw to exercise its touch chord.
    const contacts = [await center("SlowDraw", 1), await center("ArrowLeft", 2)];
    await touch.locator("#primary").tap();
    for (let leg = 0; leg < 3; leg++) {
      const before = Number(await touch.locator("#status").getAttribute("data-edges"));
      await cdp.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: contacts });
      if (leg < 2) await reachLength(touch, before + 3);
      else await scoreAfterBank(touch);
      await cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
    }
    assert.equal(
      await touch.locator(".held").count(),
      0,
      "Touch controls release cleanly",
    );
    await mobile.close();
    assert.deepEqual(errors, [], "No script or renderer errors");
    console.log(
      "Touch: chase-camera turns banked with one finger in Wake Run and two in Free Trace. Real single-thread Godot web export OK.",
    );
  } catch (error) {
    // Keep a useful failure in the Actions check itself without retaining any
    // exported game, screenshot or trace artifact.
    if (process.env.GITHUB_ACTIONS) {
      const hud = await observedPage
        ?.evaluate(() => ({
          mode: document.body.dataset.mode,
          state: document.querySelector("#status")?.innerText,
          score: document.querySelector("#score")?.innerText,
          clock: document.querySelector("#timer")?.innerText,
          message: document.querySelector("#message-copy")?.innerText,
          dialog: document.querySelector("dialog[open] h2")?.innerText,
        }))
        .catch(() => null);
      const detail = `${error.stack || error}\nHUD: ${JSON.stringify(hud)}`;
      console.error(
        "::error title=Exported game playtest::" +
          detail
            .replaceAll("%", "%25")
            .replaceAll("\r", "%0D")
            .replaceAll("\n", "%0A"),
      );
    }
    throw error;
  } finally {
    if (browser) await browser.close();
    server.close();
  }
}
main().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
