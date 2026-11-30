/* The search engine is also usable from Node for repeatable comparisons. */
(function () {
  "use strict";

  const blueprint = [
    "#####################",
    "#H..www.....#......X#",
    "#.#.#####.#.#.###.#.#",
    "#.#.......#...#.....#",
    "#.####.######.#.#..##",
    "#..ww#..Km..#...#...#",
    "####w###.#..###m#.#.#",
    "#..ww#...#........#.#",
    "#.##.#.#.###.#.#.##.#",
    "#..#...#.....#....#.#",
    "#..###.#######.##.#.#",
    "#P....m..g....g.....#",
    "#####################",
  ];

  const algorithms = {
    astar: { name: "A*", order: "g + h" },
    bfs: { name: "BFS", order: "FIFO queue" },
    ucs: { name: "UCS", order: "g" },
    greedy: { name: "Greedy", order: "h" },
    dfs: { name: "DFS", order: "LIFO stack" },
  };
  const directions = [[0, -1], [1, 0], [0, 1], [-1, 0]];
  const costs = { m: 3, w: 5 };

  function makeMaze(rows) {
    const width = rows[0].length;
    if (rows.some(row => row.length !== width)) throw new Error("Invalid maze dimensions");
    const tiles = rows.join("");
    return {
      width,
      height: rows.length,
      tiles,
      player: tiles.indexOf("P"),
      hunter: tiles.indexOf("H"),
      key: tiles.indexOf("K"),
      exit: tiles.indexOf("X"),
    };
  }

  function step(maze, index, dx, dy) {
    const x = index % maze.width + dx;
    const y = Math.floor(index / maze.width) + dy;
    if (x < 0 || x >= maze.width || y < 0 || y >= maze.height) return -1;
    const next = y * maze.width + x;
    return maze.tiles[next] === "#" ? -1 : next;
  }

  function terrainCost(maze, index) {
    return costs[maze.tiles[index]] ?? 1;
  }

  function visibleCells(maze, origin, range) {
    const visible = new Set([origin]);
    for (const [dx, dy] of directions) {
      let current = origin;
      for (let i = 0; i < range; i++) {
        current = step(maze, current, dx, dy);
        if (current === -1) break;
        visible.add(current);
      }
    }
    return visible;
  }

  function manhattan(maze, from, to) {
    return Math.abs(from % maze.width - to % maze.width) +
      Math.abs(Math.floor(from / maze.width) - Math.floor(to / maze.width));
  }

  class MinQueue {
    items = [];

    push(entry) {
      const items = this.items;
      let index = items.length;
      items.push(entry);
      while (index > 0) {
        const parent = (index - 1) >> 1;
        if (!this.before(entry, items[parent])) break;
        items[index] = items[parent];
        index = parent;
      }
      items[index] = entry;
    }

    pop() {
      const items = this.items;
      const first = items[0];
      const last = items.pop();
      if (items.length === 0) return first;
      let index = 0;
      while (2 * index + 1 < items.length) {
        let child = 2 * index + 1;
        if (child + 1 < items.length && this.before(items[child + 1], items[child])) child++;
        if (!this.before(items[child], last)) break;
        items[index] = items[child];
        index = child;
      }
      items[index] = last;
      return first;
    }

    before(left, right) {
      return left.priority < right.priority ||
        (left.priority === right.priority && left.sequence < right.sequence);
    }
  }

  function search(maze, start, goal, algorithm) {
    const started = performance.now();
    const parent = new Int32Array(maze.tiles.length).fill(-1);
    const distance = new Float64Array(maze.tiles.length).fill(Infinity);
    const closed = new Set();
    const frontier = new Set([start]);
    const expanded = [];
    const weighted = algorithm === "astar" || algorithm === "ucs";
    const priorityQueue = weighted || algorithm === "greedy" ? new MinQueue() : null;
    const linear = [];
    let head = 0;
    let sequence = 0;
    distance[start] = 0;

    function enqueue(index, cost) {
      if (!priorityQueue) {
        linear.push(index);
        return;
      }
      const estimate = algorithm === "ucs" ? 0 : manhattan(maze, index, goal);
      priorityQueue.push({ index, cost, priority: (weighted ? cost : 0) + estimate, sequence: sequence++ });
    }

    enqueue(start, 0);
    const order = algorithm === "dfs" ? [...directions].reverse() : directions;
    while (frontier.size) {
      const entry = priorityQueue?.pop();
      const current = entry ? entry.index : algorithm === "dfs" ? linear.pop() : linear[head++];
      if (closed.has(current) || (entry && entry.cost !== distance[current])) continue;

      frontier.delete(current);
      closed.add(current);
      if (current === goal) {
        const path = [];
        for (let index = goal; index !== start; index = parent[index]) path.push(index);
        path.reverse();
        const cost = path.reduce((total, index) => total + terrainCost(maze, index), 0);
        return { found: true, path, cost, expanded, frontier, ms: performance.now() - started };
      }

      // Count only nodes whose successors were examined. The target is not expanded.
      expanded.push(current);
      for (const [dx, dy] of order) {
        const next = step(maze, current, dx, dy);
        if (next === -1 || closed.has(next)) continue;
        const cost = distance[current] + terrainCost(maze, next);
        if (weighted ? cost >= distance[next] : distance[next] !== Infinity) continue;
        parent[next] = current;
        distance[next] = cost;
        frontier.add(next);
        enqueue(next, cost);
      }
    }

    return { found: false, path: [], cost: null, expanded, frontier, ms: performance.now() - started };
  }

  const api = { algorithms, maze: makeMaze(blueprint), makeMaze, search, step, terrainCost, visibleCells };
  if (typeof module !== "undefined" && module.exports) module.exports = api;
  else window.ShadowSearch = api;
})();
