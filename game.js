(function () {
  "use strict";

  const { algorithms, maze, search, step, terrainCost, visibleCells } = window.ShadowSearch;
  const $ = (id) => document.getElementById(id);
  const board = $("board");
  const terrain = { "#": "wall", g: "grass", m: "mud", w: "water" };
  const labels = {
    astar: "A* uses terrain cost so far plus Manhattan distance.",
    bfs: "BFS explores in order of step count.",
    ucs: "UCS explores in order of total terrain cost.",
    greedy: "Greedy prioritizes the smallest Manhattan distance.",
    dfs: "DFS explores the newest branch first.",
  };
  const moves = {
    arrowup: [0, -1], w: [0, -1],
    arrowright: [1, 0], d: [1, 0],
    arrowdown: [0, 1], s: [0, 1],
    arrowleft: [-1, 0], a: [-1, 0],
  };
  const statusText = {
    ready: "Move to start the run",
    playing: "Recover the lab key",
    paused: "Paused",
    won: "Escaped the facility",
    lost: "The hunter caught you",
  };

  board.style.setProperty("--columns", maze.width);
  board.style.setProperty("--rows", maze.height);
  const cells = [...maze.tiles].map((tile) => {
    const cell = document.createElement("div");
    cell.className = "cell " + (terrain[tile] ?? "floor");
    board.append(cell);
    return cell;
  });

  const tokens = {};
  for (const [kind, symbol, title] of [
    ["player", "P", "Player"], ["hunter", "H", "Hunter"], ["key", "K", "Key"], ["exit", "E", "Exit"],
    ["reinforcement", "R", "Reinforcement"],
  ]) {
    const token = document.createElement("span");
    token.className = "token " + kind;
    token.title = title;
    const glyph = document.createElement("span");
    glyph.textContent = symbol;
    token.append(glyph);
    tokens[kind] = token;
  }

  const buttons = {};
  for (const [id, algorithm] of Object.entries(algorithms)) {
    const button = document.createElement("button");
    button.type = "button";
    button.textContent = algorithm.name;
    button.title = algorithm.order;
    button.addEventListener("click", () => selectAlgorithm(id));
    $("algorithms").append(button);
    buttons[id] = button;
  }

  let state;
  let snapshot;
  let movementTimer;
  let sprintHeld = false;
  let overlayChosen = false;
  const heldDirections = new Map();
  const sprintBudget = 8;
  const walkInterval = 155;
  const sprintInterval = 80;
  const pursuitInterval = 266;
  const alarmInterval = 150;
  const cellAt = (x, y) => y * maze.width + x;
  const patrol = [[6, 5], [11, 7], [14, 9], [19, 5]].map(([x, y]) => cellAt(x, y));
  const exitPatrol = [[17, 3], [15, 5], [14, 7]].map(([x, y]) => cellAt(x, y));
  const lowerPatrol = [[17, 9], [14, 9], [18, 11]].map(([x, y]) => cellAt(x, y));
  const hunterModes = { patrol: "Patrol", chase: "Chase", memory: "Last seen" };
  const ms = (duration) => duration === 0 ? "—" : duration.toFixed(4);
  const coordinates = (index) => "(" + (index % maze.width + 1) + ", " + (Math.floor(index / maze.width) + 1) + ")";
  const snapshotMatches = () => snapshot.hunter === state.hunters[0].position && snapshot.player === state.player;
  const canPlay = () => state.phase === "ready" || state.phase === "playing";
  const wantsSprint = () => sprintHeld || state.sprintToggled;

  function renderSprint() {
    $("stamina-meter").value = state.sprintLeft;
    $("stamina-count").textContent = state.sprintLeft + " / " + sprintBudget + " steps";
    const available = canPlay() && state.sprintLeft > 0;
    $("sprint").setAttribute("aria-pressed", available && wantsSprint());
    $("sprint").disabled = !available;
  }

  function planRoute(hunter) {
    hunter.route = search(maze, hunter.position, hunter.target, state.algorithm);
    hunter.nextStep = 0;
  }

  function makeHunter(position, reinforcement = false) {
    return { position, reinforcement, patrolIndex: 0, lastSeen: null };
  }

  function updateHunter(hunter) {
    const range = hunter.reinforcement ? 5 : state.hasKey ? 8 : 6;
    hunter.sight = visibleCells(maze, hunter.position, range);
    let target;
    if (hunter.sight.has(state.player)) {
      hunter.lastSeen = state.player;
      hunter.mode = "chase";
      target = state.player;
    } else if (hunter.lastSeen !== null && hunter.lastSeen !== hunter.position) {
      hunter.mode = "memory";
      target = hunter.lastSeen;
    } else {
      hunter.lastSeen = null;
      hunter.mode = "patrol";
      const waypoints = hunter.reinforcement ? lowerPatrol : state.hasKey ? exitPatrol : patrol;
      if (hunter.position === waypoints[hunter.patrolIndex]) {
        hunter.patrolIndex = (hunter.patrolIndex + 1) % waypoints.length;
      }
      target = waypoints[hunter.patrolIndex];
    }
    // Keep following a plan until perception changes the goal, including for DFS.
    if (target !== hunter.target) {
      hunter.target = target;
      planRoute(hunter);
    }
  }

  function render() {
    const { player, hunters, hasKey, phase, algorithm, locked, preview } = state;
    const [primary, reserve] = hunters;
    const { position, mode, sight, target } = primary;
    const route = preview ? snapshot.results[preview] : primary.route;
    const show = Boolean(preview) || $("overlay").checked;
    const expanded = new Set(route.expanded);
    const path = new Set(route.path.slice(preview ? 0 : primary.nextStep));
    cells.forEach((cell, index) => {
      cell.classList.toggle("expanded", show && expanded.has(index));
      cell.classList.toggle("frontier", show && route.frontier.has(index));
      cell.classList.toggle("route", show && path.has(index));
      cell.classList.toggle("sight", show && !preview && sight.has(index));
      cell.classList.toggle("reserve-sight", show && !preview && Boolean(reserve?.sight.has(index)));
      cell.classList.toggle("goal", show && !preview && mode === "memory" && index === target);
    });
    cells[maze.exit].append(tokens.exit);
    if (hasKey) tokens.key.remove();
    else cells[maze.key].append(tokens.key);
    cells[player].append(tokens.player);
    cells[position].append(tokens.hunter);
    if (reserve) cells[reserve.position].append(tokens.reinforcement);
    else tokens.reinforcement.remove();
    tokens.exit.classList.toggle("open", hasKey);
    tokens.exit.title = hasKey ? "Exit unlocked" : "Exit locked";
    const reservePosition = reserve ? ", reinforcement " + coordinates(reserve.position) : "";
    board.setAttribute("aria-label", "Player " + coordinates(player) + ", hunter " + coordinates(position) + reservePosition +
      ", key " + (hasKey ? "collected" : coordinates(maze.key)) + ", exit " + coordinates(maze.exit));
    const near = phase === "playing" && hunters.some(({ position }) =>
      Math.abs(player % maze.width - position % maze.width) +
      Math.abs(Math.floor(player / maze.width) - Math.floor(position / maze.width)) <= 4);
    $("threat").hidden = !near;
    board.dataset.threat = near ? "near" : hasKey && phase === "playing" ? "alarm" : "";
    $("key-status").textContent = hasKey ? "ALARM / EXIT OPEN" : "FIND THE KEY";
    $("key-status").classList.toggle("collected", hasKey);
    $("hunter-mode").textContent = (reserve ? "H " : "") + hunterModes[mode].toUpperCase();
    $("hunter-mode").dataset.mode = mode;
    $("reserve-mode").hidden = !reserve;
    $("reserve-mode").textContent = reserve ? "R " + hunterModes[reserve.mode].toUpperCase() : "";
    const status = locked ? "Exit locked. Find the key." :
      phase === "ready" && state.drill ? "Sight demo. Down twice, then right." :
      phase === "playing" && reserve ? "Reinforcement active. Get to the exit." :
      phase === "playing" && hasKey ? "Alarm active. Get to the exit." : statusText[phase];
    if ($("status").textContent !== status) $("status").textContent = status;
    $("status").parentElement.dataset.state = locked ? "locked" : phase;
    $("pause").textContent = phase === "paused" ? "Resume" : "Pause";
    $("pause").disabled = phase !== "playing" && phase !== "paused";
    document.querySelectorAll("[data-move]").forEach((button) => {
      button.disabled = !canPlay();
    });
    renderSprint();
    const ended = phase === "won" || phase === "lost";
    $("run-summary").hidden = !ended;
    if (ended) {
      $("run-summary").dataset.outcome = phase;
      $("run-title").textContent = phase === "won" ? "Facility escaped" :
        state.caughtByReinforcement ? "Caught by reinforcement" : "Caught by the hunter";
      $("run-detail").textContent = (hasKey ? "Key recovered" : "Key still in the lab") +
        " / " + state.steps + " steps taken";
    }
    for (const [id, button] of Object.entries(buttons)) {
      button.setAttribute("aria-pressed", id === algorithm);
    }
    $("algorithm-rule").textContent = labels[algorithm];
    $("search-heading").textContent = preview ? algorithms[preview].name + " preview" : reserve ? "H route" : "Hunter route";
    $("hunter-goal").textContent = preview ? "Preview from hunter to player" :
      hunterModes[mode] + " target " + coordinates(target);
    $("expanded").textContent = route.expanded.length;
    $("steps").textContent = route.found ? route.path.length : "—";
    $("cost").textContent = route.found ? route.cost : "—";
    $("time").textContent = route.ms === 0 ? "—" : ms(route.ms) + " ms";
    $("time").title = route.ms === 0 ? "Below timer resolution" : "Single search runtime";
    $("result").textContent = route.found ? "Route found" : "No route found";
    renderComparisonState();
  }

  function renderComparisonState() {
    const same = snapshotMatches();
    $("compare").textContent = state.phase === "playing" ? "Pause & compare" : "Compare current positions";
    $("snapshot").textContent = "Measured from hunter " + coordinates(snapshot.hunter) + " to player " +
      coordinates(snapshot.player) + (same ? "" : " / Earlier positions. Compare again to update.");
    for (const row of $("comparison-rows").rows) {
      const active = same && row.dataset.algorithm === state.preview;
      row.classList.toggle("active", active);
      row.querySelector("button").setAttribute("aria-pressed", active);
    }
  }

  function compare() {
    if (state.phase === "playing") togglePause();
    state.preview = null;
    snapshot = { hunter: state.hunters[0].position, player: state.player, results: {} };
    const rows = [];
    for (const [id, algorithm] of Object.entries(algorithms)) {
      const run = () => search(maze, snapshot.hunter, snapshot.player, id);
      for (let i = 0; i < 20; i++) run();
      const result = run();
      snapshot.results[id] = result;
      // Time batches to keep the median above the browser timer resolution.
      const batchSize = 512;
      const averages = Array.from({ length: 11 }, () => {
        const start = performance.now();
        for (let i = 0; i < batchSize; i++) run();
        return (performance.now() - start) / batchSize;
      });
      const median = averages.sort((a, b) => a - b)[5];
      const row = document.createElement("tr");
      row.dataset.algorithm = id;
      const header = document.createElement("th");
      header.scope = "row";
      const button = document.createElement("button");
      button.type = "button";
      button.textContent = algorithm.name;
      button.addEventListener("click", () => {
        if (!snapshotMatches()) {
          compare();
          $("comparison-rows").querySelector('[data-algorithm="' + id + '"] button').focus();
        } else if (state.phase === "playing") {
          togglePause();
        }
        state.preview = id;
        render();
      });
      header.append(button);
      row.append(header);
      for (const value of [result.expanded.length, result.found ? result.path.length : "—",
        result.cost ?? "—", ms(median), result.found ? "Found" : "No route"]) {
        row.insertCell().textContent = value;
      }
      rows.push(row);
    }
    $("comparison-rows").replaceChildren(...rows);
    renderComparisonState();
  }

  function selectAlgorithm(id) {
    state.algorithm = id;
    state.preview = null;
    state.hunters.forEach(planRoute);
    render();
  }

  function scheduleHunter(hunter, delay) {
    hunter.due = performance.now() + delay;
    hunter.timer = setTimeout(() => {
      const next = hunter.route.path[hunter.nextStep];
      if (next !== undefined) {
        hunter.position = next;
        hunter.nextStep++;
      }
      if (hunter.position === state.player) {
        finish("lost", hunter);
      } else {
        updateHunter(hunter);
        const delay = hunter.reinforcement ? (hunter.mode === "patrol" ? 490 : 310) :
          state.hasKey ? alarmInterval : hunter.mode === "patrol" ? 430 : pursuitInterval;
        scheduleHunter(hunter, delay + 55 * (terrainCost(maze, hunter.position) - 1));
      }
      render();
    }, delay);
  }

  function finish(phase, hunter) {
    for (const hunter of state.hunters) clearTimeout(hunter.timer);
    releaseMovement();
    state.phase = phase;
    state.caughtByReinforcement = hunter?.reinforcement ?? false;
  }

  function move(dx, dy) {
    if (!canPlay()) return;
    const now = performance.now();
    if (now < state.canMoveAt) return;
    const next = step(maze, state.player, dx, dy);
    if (next === -1) return;
    if (next === maze.exit && !state.hasKey) {
      state.locked = true;
      render();
      return;
    }

    state.locked = false;
    state.preview = null;
    state.player = next;
    state.steps++;
    const sprint = wantsSprint() && state.sprintLeft > 0;
    if (sprint) state.sprintLeft--;
    state.canMoveAt = now + (sprint ? sprintInterval : walkInterval) + 65 * (terrainCost(maze, next) - 1);
    const pickedUpKey = next === maze.key && !state.hasKey;
    const primary = state.hunters[0];
    if (pickedUpKey) {
      state.hasKey = true;
      primary.patrolIndex = 0;
    }
    const catcher = state.hunters.find((hunter) => next === hunter.position);
    if (catcher) finish("lost", catcher);
    else if (next === maze.exit) finish("won");
    else if (state.phase === "ready") {
      state.phase = "playing";
      if (!overlayChosen) $("overlay").checked = false;
      scheduleHunter(primary, 420);
    } else if (pickedUpKey) {
      clearTimeout(primary.timer);
      scheduleHunter(primary, Math.max(0, primary.due - now - (pursuitInterval - alarmInterval)));
      const reserve = makeHunter(cellAt(18, 11), true);
      state.hunters.push(reserve);
      scheduleHunter(reserve, 1_100);
    }
    if (canPlay()) state.hunters.forEach(updateHunter);
    render();
  }

  function driveMovement() {
    clearTimeout(movementTimer);
    if (!heldDirections.size || !canPlay()) return;
    const direction = [...heldDirections.values()].at(-1);
    const untilReady = state.canMoveAt - performance.now();
    if (untilReady > 0) {
      movementTimer = setTimeout(driveMovement, Math.ceil(untilReady));
      return;
    }
    move(...direction);
    if (heldDirections.size && canPlay()) {
      const nextMove = Math.ceil(state.canMoveAt - performance.now());
      movementTimer = setTimeout(driveMovement, nextMove > 0 ? nextMove : 80);
    }
  }

  function holdDirection(id, direction) {
    if (heldDirections.has(id) || !canPlay()) return;
    heldDirections.set(id, direction);
    driveMovement();
  }

  function releaseDirection(id) {
    if (heldDirections.delete(id)) driveMovement();
  }

  function releaseMovement() {
    clearTimeout(movementTimer);
    heldDirections.clear();
    sprintHeld = false;
  }

  function togglePause() {
    if (state.phase === "playing") {
      const now = performance.now();
      for (const hunter of state.hunters) {
        hunter.remaining = Math.max(0, hunter.due - now);
        clearTimeout(hunter.timer);
      }
      releaseMovement();
      state.phase = "paused";
    } else if (state.phase === "paused") {
      state.preview = null;
      state.phase = "playing";
      for (const hunter of state.hunters) scheduleHunter(hunter, hunter.remaining);
    }
    state.locked = false;
    render();
  }

  function reset(drill = false) {
    for (const hunter of state?.hunters ?? []) clearTimeout(hunter.timer);
    releaseMovement();
    overlayChosen = drill;
    $("overlay").checked = drill;
    state = {
      phase: "ready", drill,
      player: drill ? cellAt(14, 7) : maze.player,
      hunters: [makeHunter(drill ? cellAt(11, 7) : maze.hunter)],
      hasKey: false, locked: false, canMoveAt: 0,
      algorithm: drill ? "astar" : state?.algorithm ?? "astar",
      sprintLeft: sprintBudget, sprintToggled: false, steps: 0,
      preview: null,
    };
    compare();
    updateHunter(state.hunters[0]);
    render();
  }

  $("overlay").addEventListener("change", () => {
    state.preview = null;
    overlayChosen = true;
    render();
  });
  $("restart").addEventListener("click", () => reset());
  $("sight-demo").addEventListener("click", () => reset(true));
  $("retry").addEventListener("click", () => {
    reset();
    $("restart").focus();
  });
  $("pause").addEventListener("click", togglePause);
  $("sprint").addEventListener("click", () => {
    state.sprintToggled = !state.sprintToggled;
    renderSprint();
  });
  $("compare").addEventListener("click", () => {
    compare();
    render();
  });
  document.querySelectorAll("[data-move]").forEach((button) => {
    const direction = button.dataset.move.split(",").map(Number);
    const pointerKey = (event) => "pointer:" + event.pointerId;
    button.addEventListener("pointerdown", (event) => {
      if (event.button !== 0) return;
      button.setPointerCapture(event.pointerId);
      holdDirection(pointerKey(event), direction);
    });
    for (const eventName of ["pointerup", "pointercancel", "lostpointercapture"]) {
      button.addEventListener(eventName, (event) => releaseDirection(pointerKey(event)));
    }
    button.addEventListener("click", (event) => {
      if (event.detail === 0) move(...direction);
    });
  });
  document.addEventListener("keydown", (event) => {
    if (event.altKey || event.ctrlKey || event.metaKey || event.defaultPrevented) return;
    const key = event.key.toLowerCase();
    if (moves[key]) {
      event.preventDefault();
      if (!event.repeat) holdDirection(key, moves[key]);
    } else if (key === "shift") {
      sprintHeld = true;
      renderSprint();
    } else if (!event.repeat && key === "p") {
      togglePause();
    } else if (!event.repeat && key === "r") {
      reset();
    }
  });
  document.addEventListener("keyup", (event) => {
    const key = event.key.toLowerCase();
    releaseDirection(key);
    if (key === "shift" && !event.getModifierState("Shift")) {
      sprintHeld = false;
      renderSprint();
    }
  });
  window.addEventListener("blur", () => {
    if (state.phase === "playing") togglePause();
    else {
      releaseMovement();
      renderSprint();
    }
  });

  reset();
})();
