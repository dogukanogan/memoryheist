/* The editor hands an independent map snapshot to the existing search algorithms. */
(function () {
  "use strict";

  const { algorithms, maze, search } = window.MazeSearch;
  const $ = (id) => document.getElementById(id);
  const grid = $("sandbox-grid");
  const tools = document.querySelectorAll("[data-tool]");
  const terrain = {
    "#": { name: "Wall", className: "wall" },
    ".": { name: "Floor", className: "floor" },
    g: { name: "Grass", className: "grass" },
    m: { name: "Mud", className: "mud" },
    w: { name: "Water", className: "water" },
  };
  const directions = {
    ArrowUp: [0, -1], ArrowDown: [0, 1], ArrowLeft: [-1, 0], ArrowRight: [1, 0],
  };
  const { width, height } = maze;
  const facility = maze.tiles.replace(/[HPKX]/g, ".");
  const tiles = [];
  let draft;
  let tool = "#";
  let cursor = maze.hunter;
  let selected = "astar";
  let results = null;

  grid.style.setProperty("--columns", width);
  for (let y = 0; y < height; y++) {
    const row = document.createElement("div");
    row.className = "sandbox-row";
    row.setAttribute("role", "row");
    for (let x = 0; x < width; x++) {
      const index = y * width + x;
      const cell = document.createElement("div");
      cell.setAttribute("role", "gridcell");
      const button = document.createElement("button");
      button.type = "button";
      button.tabIndex = index === cursor ? 0 : -1;
      button.addEventListener("focus", () => setCursor(index));
      button.addEventListener("click", () => {
        setCursor(index);
        useTool(index);
      });
      button.addEventListener("keydown", (event) => {
        const direction = directions[event.key];
        if (!direction || event.altKey || event.ctrlKey || event.metaKey) return;
        event.preventDefault();
        const [dx, dy] = direction;
        const nextX = Math.max(0, Math.min(width - 1, x + dx));
        const nextY = Math.max(0, Math.min(height - 1, y + dy));
        tiles[nextY * width + nextX].button.focus();
      });
      const marker = document.createElement("span");
      marker.className = "sandbox-marker";
      marker.setAttribute("aria-hidden", "true");
      button.append(marker);
      cell.append(button);
      row.append(cell);
      tiles.push({ button, marker });
    }
    grid.append(row);
  }

  function setCursor(index) {
    tiles[cursor].button.tabIndex = -1;
    cursor = index;
    tiles[cursor].button.tabIndex = 0;
  }

  function coordinates(index) {
    return (index % width + 1) + ", " + (Math.floor(index / width) + 1);
  }

  function renderMap() {
    const preview = results?.[selected];
    const expanded = new Set(preview?.expanded);
    const path = new Set(preview?.path);
    tiles.forEach(({ button, marker }, index) => {
      const material = terrain[draft.tiles[index]];
      const start = index === draft.start;
      const goal = index === draft.goal;
      const endpoint = start && goal ? "both" : start ? "start" : goal ? "goal" : "";
      button.className = "cell " + material.className;
      button.classList.toggle("expanded", expanded.has(index));
      button.classList.toggle("frontier", Boolean(preview?.frontier.has(index)));
      button.classList.toggle("route", path.has(index));
      button.dataset.endpoint = endpoint;
      marker.textContent = start && goal ? "S/G" : start ? "S" : goal ? "G" : "";
      button.setAttribute("aria-label", coordinates(index) + " · " + material.name +
        (start ? " · Start" : "") + (goal ? " · Goal" : ""));
    });
    $("sandbox-coords").textContent = "Start (" + coordinates(draft.start) + ") · Goal (" + coordinates(draft.goal) + ")";
  }

  function invalidate(message) {
    results = null;
    $("sandbox-comparison").hidden = true;
    $("sandbox-rows").replaceChildren();
    $("sandbox-status").textContent = message;
    renderMap();
  }

  function useTool(index) {
    if (tool === "start" || tool === "goal") {
      if (draft.tiles[index] === "#") {
        $("sandbox-status").textContent = "Choose a walkable tile for the " + tool + ".";
        return;
      }
      if (draft[tool] === index) return;
      draft[tool] = index;
    } else {
      if (tool === "#" && (index === draft.start || index === draft.goal)) {
        $("sandbox-status").textContent = "Move the endpoint before placing a wall there.";
        return;
      }
      if (draft.tiles[index] === tool) return;
      draft.tiles[index] = tool;
    }
    invalidate("Map updated. Run all five searches to compare this layout.");
  }

  function loadPreset(blank = false) {
    draft = { tiles: [...(blank ? ".".repeat(width * height) : facility)], start: maze.hunter, goal: maze.player };
    setCursor(draft.start);
    invalidate(blank ? "Blank grid ready." : "Facility layout ready.");
  }

  function showPreview(id) {
    selected = id;
    for (const row of $("sandbox-rows").rows) {
      const active = row.dataset.algorithm === id;
      row.classList.toggle("active", active);
      row.querySelector("button").setAttribute("aria-pressed", active);
    }
    const result = results[id];
    $("sandbox-preview").textContent = algorithms[id].name + " preview · " + (result.found ?
      result.path.length + " steps · cost " + result.cost : "No route to goal");
    renderMap();
  }

  function runComparison() {
    const { start, goal } = draft;
    const snapshot = { width, height, tiles: draft.tiles.join("") };
    results = {};
    const rows = Object.entries(algorithms).map(([id, algorithm]) => {
      const result = search(snapshot, start, goal, id);
      results[id] = result;
      const row = document.createElement("tr");
      row.dataset.algorithm = id;
      const header = document.createElement("th");
      header.scope = "row";
      const button = document.createElement("button");
      button.type = "button";
      button.textContent = algorithm.name;
      button.addEventListener("click", () => showPreview(id));
      header.append(button);
      row.append(header);
      row.insertCell().textContent = result.expanded.length;
      if (result.found) {
        row.insertCell().textContent = result.path.length;
        row.insertCell().textContent = result.cost;
      } else {
        const noRoute = row.insertCell();
        noRoute.colSpan = 2;
        noRoute.textContent = "No route";
      }
      return row;
    });
    $("sandbox-rows").replaceChildren(...rows);
    $("sandbox-comparison").hidden = false;
    $("sandbox-status").textContent = "Comparison complete. Select an algorithm to preview its search.";
    showPreview(selected);
  }

  for (const button of tools) {
    button.addEventListener("click", () => {
      tool = button.dataset.tool;
      for (const option of tools) option.setAttribute("aria-pressed", option === button);
    });
  }
  $("sandbox-blank").addEventListener("click", () => loadPreset(true));
  $("sandbox-facility").addEventListener("click", () => loadPreset());
  $("sandbox-run").addEventListener("click", runComparison);
  loadPreset();
})();
