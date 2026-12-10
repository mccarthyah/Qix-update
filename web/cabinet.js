/* Browser chrome only. Movement, collision, capture, audio, and saves all live in Godot. */
(() => {
  "use strict";
  document.documentElement.classList.toggle(
    "touch-device",
    navigator.maxTouchPoints > 0 || matchMedia("(pointer: coarse)").matches,
  );
  const $ = (id) => document.getElementById(id);
  const canvas = $("canvas"),
    screen = $("screen"),
    cabinet = $("cabinet"),
    dialog = $("dialog");
  const pad = (value, width = 2) => String(value).padStart(width, "0");
  const time = (seconds) =>
    `${pad(Math.floor(seconds / 60))}:${pad(seconds % 60)}`;
  const icon = (name) =>
    `<svg class="icon" aria-hidden="true"><use href="#i-${name}"/></svg>`;
  const labels = {
    victory: ["LOOM SECURED", "New duel", "to replay"],
    ready: ["STANDBY", "Start game", "to start"],
    playing: ["IN PLAY", "Pause game", "to pause"],
    paused: ["PAUSED", "Resume game", "to resume"],
    life_lost: ["SIGNAL LOST", "Continue", "to continue"],
    sector_clear: ["SECTOR CLEAR", "Next sector", "to advance"],
    game_over: ["GAME OVER", "Play again", "to restart"],
  };
  let model = {
    mode: "wake",
    banks: 0,
    state: "ready",
    score: 0,
    best: 0,
    level: 1,
    lives: 3,
    coverage: 0,
    elapsed: 0,
    records: [],
    muted: false,
    chase: false,
  };
  let send = null,
    startQueued = false,
    failed = false,
    connected = false,
    muteQueued = false;
  let resumeOnClose = false,
    dialogKind = "",
    pendingDialogAction = "",
    loadPercent = 0;
  const pressed = new Map();
  const dirs = {
    KeyW: "up",
    ArrowUp: "up",
    KeyS: "down",
    ArrowDown: "down",
    KeyA: "left",
    ArrowLeft: "left",
    KeyD: "right",
    ArrowRight: "right",
  };

  const modeNames = { wake: "Wake Duel", trace: "Free Trace" };
  const keysByMode = {
    wake: [
      ["shuttle", "Shuttle", "Your rider", "player"],
      ["rival", "Rival", "Opposing rider", "rival"],
      ["wake", "Wake", "Live hazard", "filament"],
      ["weave", "Weave", "Banked ground", "territory"],
      ["ripple", "Ripple", "Cuts live wakes", "ripple"],
      ["spark", "Sparks", "Patrol the rim", "spark"],
    ],
    trace: [
      ["player", "Tracer", "Your cursor", "player"],
      ["ripple", "Ripple", "Roaming threat", "ripple"],
      ["spark", "Spark", "Boundary patrol", "spark"],
      ["territory", "Territory", "Captured area", "territory"],
    ],
  };
  let drawnMode = null,
    switchTo = null;
  const terminal = (state) => ["ready", "game_over", "victory"].includes(state);
  function renderMode(mode) {
    drawnMode = mode;
    const duel = mode === "wake";
    document.body.dataset.mode = mode;
    document.querySelectorAll("[data-mode-choice]").forEach((button) => {
      button.setAttribute(
        "aria-pressed",
        String(button.dataset.modeChoice === mode),
      );
    });
    $("game-subtitle").textContent = duel
      ? "Ride the rail. Weave a wake. Bring it home."
      : "Draw at your own pace. Bring the line back to safety.";
    $("metric-label").textContent = duel ? "BANKS" : "LEVEL";
    $("arena-title").textContent = duel ? "Loom arena" : "Trace field";
    $("goal-hint").innerHTML = duel
      ? "Bank <b>75%</b> to win the duel."
      : "Capture <b>75%</b> to advance.";
    [...$("field-key").children].forEach((row, i) => {
      row.hidden = !keysByMode[mode][i];
      if (row.hidden) return;
      const [symbol, name, caption, cls] = keysByMode[mode][i];
      const wrap = row.querySelector(".legend-icon");
      wrap.className = `legend-icon ${cls}`;
      wrap.firstElementChild.src = `art/key-${symbol}.svg`;
      row.querySelector("dt").lastElementChild.textContent = name;
      row.querySelector("dd").textContent = caption;
    });
  }

  function renderControls(duel, chase) {
    document.body.dataset.view = chase ? "chase" : "overhead";
    $("camera").setAttribute("aria-pressed", String(chase));
    $("camera").title = chase ? "Return to overhead view (C)" : "Switch to chase camera (C)";
    $("move-description").textContent = chase ? (duel ? "Turn" : "Drive") : duel ? "Steer" : "Move";
    const steer = chase
      ? (duel ? "Tap left or right to turn." : "Hold up or down to move forward or back. Hold left or right to turn and move.")
      : (duel ? "Tap WASD or arrows to steer." : "Move with WASD or arrows.");
    canvas.setAttribute("aria-label", `${modeNames[model.mode]}, ${chase ? "chase" : "overhead"} view. ${steer} ${duel ? "Return to a rail to bank." : "Hold Space to draw."} C changes camera. P pauses.`);
    const names = chase ? ["Turn left", "Forward", "Back", "Turn right"] : ["Move left", "Move up", "Move down", "Move right"];
    const symbols = chase ? ["↶", "↑", "↓", "↷"] : ["←", "↑", "↓", "→"];
    document.querySelectorAll(".dpad button").forEach((b, i) => {
      b.setAttribute("aria-label", names[i]);
      b.textContent = symbols[i];
    });
  }

  function render(next) {
    const before = model;
    model = next;
    const modeChanged = drawnMode !== model.mode;
    if (modeChanged) renderMode(model.mode);
    if (modeChanged || before.chase !== model.chase) renderControls(model.mode === "wake", model.chase);
    const duel = model.mode === "wake";
    const [stateLabel, defaultAction, hint] = labels[model.state];
    const action =
      duel && model.state === "ready" ? "Launch duel" : defaultAction;
    $("score").textContent = pad(model.score, 6);
    $("best").textContent = pad(model.best, 6);
    $("level").textContent = pad(duel ? model.banks : model.level);
    document.querySelector(".field-number").textContent =
      `/ ${pad(model.level)}`;
    $("timer").textContent = time(model.elapsed);
    $("full-stats").textContent =
      `${pad(model.score, 6)} PTS   /   ${model.coverage}%   /   ${model.lives} ♥`;
    $("coverage").replaceChildren(
      String(model.coverage),
      Object.assign(document.createElement("span"), { textContent: "%" }),
    );
    $("track").setAttribute("aria-valuenow", model.coverage);
    $("meter").style.width = `${model.coverage}%`;
    $("lives").setAttribute("aria-label", `${model.lives} lives remaining`);
    [...$("lives").children].forEach((heart, i) =>
      heart.classList.toggle("empty", i >= model.lives),
    );
    $("status").dataset.state = model.state;
    const driving = duel && model.state === "playing";
    $("status").lastElementChild.textContent = stateLabel;
    filament(model.edges || 0);
    $("touch-hint").textContent = driving
      ? model.edges > 0
        ? "Steer back to a rail"
        : model.chase ? "Turn off the rail to cut" : "Turn inward to start a cut"
      : model.chase ? "Tap left or right to turn" : "Tap a direction to steer";
    $("primary-label").textContent = action;
    $("primary-use").setAttribute(
      "href",
      model.state === "playing" ? "#i-pause" : "#i-play",
    );
    $("enter-hint").textContent =
      model.state === "playing"
        ? duel
          ? model.edges > 0
            ? "steer back to a rail"
            : "turn inward to cut"
          : "hold to draw"
        : hint;
    $("hint-key").textContent =
      model.state === "playing" ? (duel ? (model.chase ? "A/D" : "WASD") : "Space") : "Enter";
    $("hint-icon").style.display = model.state === "playing" ? "none" : "";
    $("restart").hidden = terminal(model.state);
    $("sound-label").textContent = model.muted ? "Sound off" : "Sound on";
    $("sound-use").setAttribute("href", model.muted ? "#i-off" : "#i-on");
    $("sound").setAttribute("aria-pressed", String(!model.muted));
    $("field-message").hidden = ["ready", "playing"].includes(model.state);
    if (!$("field-message").hidden) {
      const msg = {
        victory: [
          "DUEL COMPLETE",
          "Loom secured",
          `${model.coverage}% banked in ${model.banks} cuts. +500 finish bonus.`,
        ],
        paused: [
          "SYSTEM IDLE",
          "Game paused",
          "Your field is safe. Resume when you’re ready.",
        ],
        life_lost: [
          duel ? "SHUTTLE INTERRUPTED" : "TRACER INTERRUPTED",
          "Signal lost",
          `${model.reason} ${model.lives} ${model.lives === 1 ? "life" : "lives"} left.`,
        ],
        sector_clear: [
          `SECTOR ${pad(model.level)} COMPLETE`,
          "Field secured",
          `${model.coverage}% captured. +${model.level * 500} sector bonus.`,
        ],
        game_over: [
          "END OF RUN",
          "Game over",
          `${pad(model.score, 6)} points · ${duel ? `${model.banks} banks` : `Sector ${pad(model.level)}`} · ${time(model.elapsed)}`,
        ],
      }[model.state];
      $("message-kicker").textContent = msg[0];
      $("message-title").textContent = msg[1];
      $("message-copy").textContent = msg[2];
      $("message-action").textContent = action;
    }
    if (model.state !== before.state || model.lives !== before.lives) {
      $("announcement").textContent =
        `${stateLabel}. Score ${model.score}. ${model.lives} lives. ${model.coverage}% captured.`;
    } else if (model.coverage !== before.coverage) {
      $("announcement").textContent =
        `${model.coverage}% captured. Score ${model.score}.`;
    }
    if (
      dialog.open &&
      dialogKind === "records" &&
      JSON.stringify(before.records) !== JSON.stringify(model.records)
    )
      fillDialog("records");
  }

  function filament(edges) {
    const chip = $("status");
    chip.dataset.edges = String(edges);
    chip.dataset.live = String(model.state === "playing" && edges > 0);
    if (model.state !== "playing") return;
    const duel = model.mode === "wake";
    chip.lastElementChild.textContent = edges
      ? `${duel ? "WAKE" : "LINE"} ${pad(edges)}`
      : duel
        ? "ON RAIL"
        : "IN PLAY";
  }

  // This object is the small, explicit JavaScriptBridge contract used by main.gd.
  window.VectorCabinet = {
    filament,
    reducedMotion: matchMedia("(prefers-reduced-motion: reduce)").matches,
    attach(callback) {
      send = callback;
    },
    sync(json) {
      render(JSON.parse(json));
      if (!connected) {
        connected = true;
        document
          .querySelectorAll("[data-mode-choice]")
          .forEach((button) => (button.disabled = false));
        $("primary").disabled = false;
        $("camera").disabled = false;
        // Keep the poster until the renderer has presented its first frame.
        requestAnimationFrame(() =>
          requestAnimationFrame(() => {
            $("poster").hidden = true;
          }),
        );
        setTimeout(() => {
          if (muteQueued) send("mute");
          if (startQueued && !dialog.open && !document.hidden) {
            startQueued = false;
            primary();
          }
        }, 0);
      }
    },
  };

  function resizeCanvas() {
    const rect = screen.getBoundingClientRect();
    const dpr = Math.min(2, window.devicePixelRatio || 1);
    const w = Math.max(1, Math.round(rect.width * dpr)),
      h = Math.max(1, Math.round(rect.height * dpr));
    if (canvas.width !== w) canvas.width = w;
    if (canvas.height !== h) canvas.height = h;
  }
  new ResizeObserver(resizeCanvas).observe(screen);
  resizeCanvas();
  function bootError(message) {
    failed = true;
    $("boot-error").textContent = message;
    $("boot-error").hidden = false;
    $("primary").disabled = false;
    $("primary-label").textContent = "Retry loading";
    $("announcement").textContent = message;
  }
  async function boot() {
    try {
      await new Promise((resolve, reject) => {
        const script = document.createElement("script");
        script.src = "engine/index.js";
        script.onload = resolve;
        script.onerror = () =>
          reject(
            new Error(
              "The game files did not load. Check your connection, then retry.",
            ),
          );
        document.head.append(script);
      });
      const missing = Engine.getMissingFeatures({ threads: false });
      if (missing.length)
        throw new Error(
          `This cabinet needs ${missing.join(", ")}. Use an up-to-date browser with hardware acceleration enabled.`,
        );
      const engine = new Engine({
        canvas,
        canvasResizePolicy: 0,
        focusCanvas: false,
        executable: "engine/index",
        experimentalVK: false,
        ensureCrossOriginIsolationHeaders: false,
        onProgress(loaded, total) {
          if (total > 0)
            loadPercent = Math.min(99, Math.round((loaded / total) * 100));
          if (startQueued && !connected)
            $("primary-label").textContent = loadPercent
              ? `Loading ${loadPercent}%`
              : "Powering up…";
        },
        onExit(code) {
          if (code !== 0)
            bootError("The engine stopped. Retry to power up a fresh cabinet.");
        },
      });
      // Keep the virtual filesystem path independent of GitHub Pages' /repo/ URL.
      await Promise.all([
        engine.init("engine/index"),
        engine.preloadFile("engine/index.pck", "game.pck"),
      ]);
      await engine.start({ args: ["--main-pack", "game.pck"] });
      setTimeout(() => {
        if (!connected && !failed)
          bootError(
            "The playfield could not initialize. Check WebGL 2 support and retry.",
          );
      }, 12000);
    } catch (err) {
      bootError(
        err.message ||
          "The game could not load. Check your connection and retry.",
      );
    }
  }

  function publishInput() {
    const codes = [...pressed.values()];
    const direction =
      codes
        .map((c) => dirs[c])
        .filter(Boolean)
        .at(-1) || "";
    const slow = codes.some((c) => c === "SlowDraw" || c.startsWith("Shift"));
    send?.(
      "input",
      direction,
      codes.includes("Space") || codes.includes("SlowDraw"),
      slow,
    );
  }
  function clearInput() {
    pressed.clear();
    document
      .querySelectorAll(".touch-controls .held")
      .forEach((b) => b.classList.remove("held"));
    publishInput();
  }
  function primary() {
    if (failed) {
      location.reload();
      return;
    }
    if (!connected) {
      startQueued = true;
      $("primary-label").textContent = "Powering up…";
      $("primary").disabled = true;
      return;
    }
    clearInput();
    send("primary");
    canvas.focus({ preventScroll: true });
  }
  function toggleSound() {
    if (send) send("mute");
    else {
      muteQueued = !muteQueued;
      render({ ...model, muted: !model.muted });
    }
  }
  $("primary").addEventListener("click", primary);
  $("message-action").addEventListener("click", primary);
  $("sound").addEventListener("click", toggleSound);
  function toggleCamera() {
    if (!connected) return;
    send("camera");
    canvas.focus({ preventScroll: true });
  }
  $("camera").addEventListener("click", toggleCamera);
  $("restart").addEventListener("click", () => openDialog("restart"));
  $("nav-game").addEventListener("click", () => {
    canvas.focus({ preventScroll: true });
    cabinet.scrollIntoView({ block: "nearest" });
  });

  const dialogCopy = {
    trace: `<h2 id="dialog-title">How to play</h2><p class="dialog-intro">Claim at least 75% of the field to clear a sector.</p>
      <ol class="guide-steps"><li><span class="step-number">01</span><div><strong>Move your tracer</strong><p>Use the arrow keys or WASD to travel along the rim and your captured territory. On touchscreens, use the direction pad.</p></div></li>
      <li><span class="step-number">02</span><div><strong>Close a loop</strong><p>Hold Space or the Draw button as you leave the rim. Steer back to safety to claim the area that doesn’t contain the ripple.</p></div></li>
      <li><span class="step-number">03</span><div><strong>Protect your trail</strong><p>The ripple can cut any exposed line. Don’t cross your own trail, and watch for amber sparks patrolling the rim. You have three lives.</p></div></li></ol>
      <div class="dialog-note"><b>Precision draw:</b> hold Shift + Space (or 2× draw on touch) for the entire line. Move slower and earn double points.</div>
      <p class="guide-camera"><b>Chase cam (C):</b> hold ↑/↓ to go forward/back, or ←/→ to turn once and move. The corner map stays north-up. Tap Chase cam again for overhead.</p>
      <div class="dialog-actions"><button class="primary" data-close>Got it ${icon("chev")}</button></div>`,
    wake: `<h2 id="dialog-title">How to play</h2><p class="dialog-intro">Wake Duel · one shuttle, one rival, one field. Bank 75% to win.</p>
      <ol class="guide-steps"><li><span class="step-number">01</span><div><strong>Steer, don’t stop</strong><p>Your shuttle moves on its own and follows the rail around corners. Tap an arrow, WASD, or the touch pad to choose a direction at the next junction. No U-turns.</p></div></li>
      <li><span class="step-number">02</span><div><strong>Turn your wake into a rail</strong><p>Steer into open space. Return to a different point on a safe rail to bank the area without the rival. The new border is yours to ride.</p></div></li>
      <li><span class="step-number">03</span><div><strong>Watch the moving threats</strong><p>The pink ripple can cut any exposed segment. Two gold sparks patrol the outer rim in opposite directions. Avoid the rival and both live wakes. A rival that hits a wake stalls; its broken strands stay solid until they vanish.</p></div></li></ol>
      <div class="dialog-note"><b>First cut:</b> from the bottom rail, tap ↑, wait a moment, tap ←, then ↓. Your shuttle keeps going between taps.</div>
      <p class="guide-camera"><b>Chase cam (C):</b> tap A/D or ←/→ to turn left/right from the shuttle’s seat. For that same first cut, make three spaced left turns. The corner map stays north-up.</p>
      <div class="dialog-actions"><button class="primary" data-close>Got it ${icon("chev")}</button></div>`,
    restart: `<h2 id="dialog-title">Restart this run?</h2><p class="dialog-body">Your current score will be recorded. A new run starts with three lives and a fresh field.</p><div class="dialog-actions"><button class="secondary" data-close>Keep playing</button><button class="primary" data-action="restart">Restart run</button></div>`,
  };
  function fillDialog(kind) {
    const content = $("dialog-content");
    if (kind !== "records") {
      if (kind === "switch")
        content.innerHTML = `<h2 id="dialog-title">Change to ${modeNames[switchTo]}?</h2><p class="dialog-body">Your current run ends here. Any earned score stays in the ${modeNames[model.mode]} records. The other mode will open in standby.</p><div class="dialog-actions"><button class="secondary" data-close>Keep playing</button><button class="primary" data-action="switch">Change mode</button></div>`;
      else content.innerHTML = dialogCopy[kind === "guide" ? model.mode : kind];
      return;
    }
    content.innerHTML = `<h2 id="dialog-title">Local records</h2><p class="dialog-intro">${modeNames[model.mode]} · your five best runs on this device.</p><div class="dialog-stat"><span class="micro-label">PERSONAL BEST</span><b>${pad(Number(model.best), 6)}</b></div>`;
    if (model.records.length) {
      const table = document.createElement("table");
      table.className = "records-table";
      table.innerHTML = `<thead><tr><th>Rank</th><th>Score</th><th>${model.mode === "wake" ? "Banks" : "Sector"}</th><th>Time</th></tr></thead>`;
      const body = table.createTBody();
      model.records.forEach((record, index) => {
        const row = body.insertRow();
        [
          pad(index + 1),
          pad(record.score, 6),
          pad(model.mode === "wake" ? record.banks : record.level),
          time(record.seconds),
        ].forEach((val) => {
          row.insertCell().textContent = val;
        });
      });
      content.append(table);
    } else {
      content.insertAdjacentHTML(
        "beforeend",
        `<div class="empty-records">${icon("trophy")}<strong>No runs recorded yet</strong><p>Finish a run to put your score on the board.</p></div>`,
      );
    }
    const ready = terminal(model.state);
    content.insertAdjacentHTML(
      "beforeend",
      `<div class="dialog-actions"><button class="${ready ? "secondary" : "primary"}" data-close>Back to cabinet</button>${ready ? '<button class="primary" data-action="start">Start game</button>' : ""}</div>`,
    );
  }
  function openDialog(kind) {
    if (dialog.open) return;
    if (kind === "restart" && terminal(model.state)) return;
    startQueued = false;
    resumeOnClose = model.state === "playing";
    clearInput();
    send?.("suspend");
    dialogKind = kind;
    pendingDialogAction = "";
    fillDialog(kind);
    // A fullscreen element must contain its own dialogs to stay visible.
    (document.fullscreenElement || document.body).append(dialog);
    dialog.showModal();
    document.body.classList.add("modal-open");
    document
      .querySelectorAll(".nav-item")
      .forEach((b) =>
        b.classList.toggle("selected", b.dataset.dialog === kind),
      );
  }
  document.querySelectorAll("[data-mode-choice]").forEach((button) =>
    button.addEventListener("click", () => {
      const target = button.dataset.modeChoice;
      if (!connected || target === model.mode) return;
      if (terminal(model.state)) {
        clearInput();
        send(`mode_${target}`);
        canvas.focus({ preventScroll: true });
      } else {
        switchTo = target;
        openDialog("switch");
      }
    }),
  );
  document
    .querySelectorAll("[data-dialog]")
    .forEach((b) =>
      b.addEventListener("click", () => openDialog(b.dataset.dialog)),
    );
  $("close").addEventListener("click", () => dialog.close());
  dialog.addEventListener("click", (event) => {
    const btn = event.target.closest("button");
    if (btn?.hasAttribute("data-close")) dialog.close();
    else if (btn?.dataset.action) {
      pendingDialogAction = btn.dataset.action;
      dialog.close();
    } else if (event.target === dialog) {
      const r = dialog.getBoundingClientRect();
      if (
        event.clientX < r.left ||
        event.clientX > r.right ||
        event.clientY < r.top ||
        event.clientY > r.bottom
      )
        dialog.close();
    }
  });
  dialog.addEventListener("close", () => {
    document.body.classList.remove("modal-open");
    document
      .querySelectorAll(".nav-item")
      .forEach((b) => b.classList.toggle("selected", b.id === "nav-game"));
    if (pendingDialogAction === "switch" && switchTo) {
      send?.(`mode_${switchTo}`);
      canvas.focus({ preventScroll: true });
    } else if (pendingDialogAction === "restart") send?.("restart");
    else if (pendingDialogAction === "start") primary();
    else if (resumeOnClose && model.state === "paused" && !document.hidden)
      send?.("pause");
    if (model.state === "playing") canvas.focus({ preventScroll: true });
    pendingDialogAction = "";
    resumeOnClose = false;
    dialogKind = "";
    switchTo = null;
  });

  function expanded() {
    return (
      !!document.fullscreenElement || cabinet.classList.contains("expanded")
    );
  }
  function expandLabel() {
    $("expand-use").setAttribute(
      "href",
      expanded() ? "#i-minimize" : "#i-expand",
    );
    $("expand").setAttribute(
      "aria-label",
      expanded() ? "Exit fullscreen" : "Enter fullscreen",
    );
    $("expand").title = expanded() ? "Exit fullscreen (F)" : "Fullscreen (F)";
    resizeCanvas();
  }
  async function expand() {
    if (document.fullscreenElement) await document.exitFullscreen();
    else if (cabinet.classList.contains("expanded")) {
      cabinet.classList.remove("expanded");
      document.body.classList.remove("expand-open");
    } else {
      try {
        if (!cabinet.requestFullscreen) throw new Error("Inline fullscreen");
        await cabinet.requestFullscreen();
      } catch {
        // Embeds and iOS may not permit the Fullscreen API.
        cabinet.classList.add("expanded");
        document.body.classList.add("expand-open");
      }
    }
    expandLabel();
    canvas.focus({ preventScroll: true });
  }
  $("expand").addEventListener("click", expand);
  document.addEventListener("fullscreenchange", expandLabel);

  function suspend() {
    clearInput();
    resumeOnClose = false;
    send?.("suspend");
  }
  window.addEventListener("blur", suspend);
  document.addEventListener("visibilitychange", () => {
    if (document.hidden) suspend();
  });
  window.addEventListener(
    "keydown",
    (e) => {
      if (dialog.open || e.ctrlKey || e.metaKey || e.altKey) return;
      // Preserve standard keyboard activation when navigating the chrome with Tab.
      if (
        (e.code === "Enter" || e.code === "Space") &&
        e.target.closest?.("button,a")
      )
        return;
      const movement =
        dirs[e.code] || ["Space", "ShiftLeft", "ShiftRight"].includes(e.code);
      if (movement) {
        if (model.state !== "playing") return;
        e.preventDefault();
        e.stopImmediatePropagation();
        if (!pressed.has(e.code)) {
          pressed.set(e.code, e.code);
          if (dirs[e.code] && model.mode === "wake")
            send?.("turn", dirs[e.code]);
          publishInput();
        }
        return;
      }
      const actions = {
        Enter: primary,
        NumpadEnter: primary,
        KeyP: () => send?.("pause"),
        Escape: () => (expanded() ? expand() : send?.("pause")),
        KeyM: toggleSound,
        KeyC: toggleCamera,
        KeyF: expand,
        KeyR: () => openDialog("restart"),
      };
      if (actions[e.code]) {
        e.preventDefault();
        e.stopImmediatePropagation();
        if (!e.repeat) {
          if (e.code !== "KeyC") clearInput();
          actions[e.code]();
        }
      }
    },
    true,
  );
  window.addEventListener(
    "keyup",
    (e) => {
      if (!pressed.has(e.code)) return;
      e.preventDefault();
      e.stopImmediatePropagation();
      pressed.delete(e.code);
      publishInput();
    },
    true,
  );
  document.querySelectorAll("[data-key]").forEach((btn) => {
    btn.addEventListener("pointerdown", (e) => {
      e.preventDefault();
      if (model.state !== "playing") return;
      btn.setPointerCapture(e.pointerId);
      pressed.set(`touch-${e.pointerId}`, btn.dataset.key);
      btn.classList.add("held");
      if (dirs[btn.dataset.key] && model.mode === "wake")
        send?.("turn", dirs[btn.dataset.key]);
      publishInput();
    });
    const release = (e) => {
      pressed.delete(`touch-${e.pointerId}`);
      btn.classList.remove("held");
      publishInput();
    };
    btn.addEventListener("lostpointercapture", release);
    btn.addEventListener("pointercancel", release);
    btn.addEventListener("contextmenu", (e) => e.preventDefault());
  });
  boot();
})();
