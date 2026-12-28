/* Orthographic Canvas renderer. Maze coordinates and movement remain owned by the game. */
(function () {
  "use strict";

  const materials = {
    ".": ["#11272e", "#193039", "#33505a"],
    g: ["#15382f", "#214a3b", "#499779"],
    m: ["#493226", "#533c2e", "#a47f59"],
    w: ["#13354e", "#174664", "#328eb3"],
  };

  const actors = {
    player: { color: "#6dfbe2", body: "#237e84", symbol: "P" },
    hunter: { color: "#d5a2ff", body: "#6f4cb4", symbol: "H" },
    reinforcement: { color: "#ffab79", body: "#a44b38", symbol: "R" },
  };

  function createFacilityScene(canvas, maze, reducedMotion) {
    const context = canvas.getContext("2d");
    if (!context) return null;
    const deck = document.createElement("canvas");
    const ground = deck.getContext("2d");
    if (!ground) return null;

    const cos = Math.cos(0.28);
    const sin = Math.sin(0.28);
    const elevation = Math.PI * 0.265;
    const pitch = Math.sin(elevation);
    const rise = Math.cos(elevation);
    let scale, originX, originY;
    let frame, data, active = false;
    let alarmStarted = -Infinity;
    let lastPaint = -Infinity;
    let follow = false;
    let cameraZoom = 1;
    let cameraX = 0;
    let cameraY = 0;
    const movement = new Map();
    const tiles = [...maze.tiles].map((tile, index) => ({
      tile, x: index % maze.width, y: Math.floor(index / maze.width),
    }));
    const walls = tiles.filter(({ tile }) => tile === "#");
    const emergencyLights = walls.filter(({ x, y }) => (x + y * 3) % 19 === 1);

    function project(x, y, z = 0) {
      return [originX + scale * (x * cos + y * sin),
        originY + scale * ((y * cos - x * sin) * pitch - z * rise)];
    }

    function polygon(ctx, points, color, line, width = 1) {
      ctx.beginPath();
      points.forEach((point, index) => {
        const [x, y] = project(...point);
        if (index === 0) ctx.moveTo(x, y);
        else ctx.lineTo(x, y);
      });
      ctx.closePath();
      ctx.fillStyle = color;
      ctx.fill();
      if (line) {
        ctx.strokeStyle = line;
        ctx.lineWidth = width;
        ctx.stroke();
      }
    }

    function square(ctx, x, y, size, z, color, line) {
      const right = x + size;
      const bottom = y + size;
      polygon(ctx, [[x, y, z], [right, y, z], [right, bottom, z], [x, bottom, z]], color, line);
    }

    function block(ctx, x, y, w, d, low, high, colors, edge) {
      const right = x + w;
      const bottom = y + d;
      polygon(ctx, [[x, y, low], [x, bottom, low], [x, bottom, high], [x, y, high]], colors[1]);
      polygon(ctx, [[x, bottom, low], [right, bottom, low], [right, bottom, high], [x, bottom, high]], colors[2]);
      polygon(ctx, [[x, y, high], [right, y, high], [right, bottom, high], [x, bottom, high]], colors[0], edge);
    }

    function paintDeck() {
      ground.clearRect(0, 0, deck.width, deck.height);
      const w = maze.width;
      const h = maze.height;
      polygon(ground, [[0, 0], [0, h], [0, h, -.78], [0, 0, -.78]], "#0b1926", "#29435b");
      polygon(ground, [[0, h], [w, h], [w, h, -.78], [0, h, -.78]], "#0d1b28", "#29435b");
      polygon(ground, [[0, h, -.17], [w, h, -.17], [w, h, -.23], [0, h, -.23]], "#214858");
      polygon(ground, [[0, h, -.47], [w, h, -.47], [w, h, -.51], [0, h, -.51]], "#183846");
      for (let x = .35; x < w - .4; x += 1.35) {
        polygon(ground, [[x, h, -.47], [x + .36, h, -.47], [x + .29, h, -.60], [x, h, -.60]], "#438c90");
      }
      for (const { tile, x, y } of tiles) {
        const [base, alternate, edge] = materials[tile] ?? materials["."];
        square(ground, x, y, 1, 0, (x + y) % 2 ? base : alternate, "#0e1b27");
        if (tile === "#") continue;
        square(ground, x + .093, y + .093, .814, .01, (x + y) % 2 ? base : alternate, edge + "60");
        if (tile === "w" || tile === "g" || tile === "m") {
          polygon(ground, [[x + .22, y + .65], [x + .78, y + .65], [x + .78, y + .69], [x + .22, y + .69]], edge + "85");
        } else {
          square(ground, x + .13, y + .13, .06, .015, "#507186");
          square(ground, x + .81, y + .81, .06, .015, "#324b5e");
        }
      }
    }

    function resize() {
      if (!active || !canvas.clientWidth || !canvas.clientHeight) return;
      const ratio = Math.min(window.devicePixelRatio || 1, 2);
      const width = Math.round(canvas.clientWidth * ratio);
      const height = Math.round(canvas.clientHeight * ratio);
      if (canvas.width === width && canvas.height === height && scale) return;
      canvas.width = deck.width = width;
      canvas.height = deck.height = height;
      const worldWidth = maze.width * cos + maze.height * sin;
      const worldHeight = (maze.width * sin + maze.height * cos) * pitch + 1.35;
      scale = Math.min(width * .94 / worldWidth, height * .94 / worldHeight);
      originX = (width - worldWidth * scale) / 2;
      originY = (height - worldHeight * scale) / 2 + (maze.width * sin * pitch + .65) * scale;
      paintDeck();
      requestDraw();
    }

    function drawWall({ x, y }, alarm, pulse) {
      const cap = (x * 5 + y * 3) % 7;
      const top = cap === 0 ? .72 : .53;
      block(context, x + .022, y + .022, .956, .956, 0, top - .12,
        ["#344550", "#0d1e2c", "#182b35"]);
      block(context, x + .04, y + .04, .92, .92, top - .12, top,
        ["#465963", "#1f3340", "#2f444c"], "#6d858b");
      square(context, x + .12, y + .12, .76, top, cap < 3 ? "#384c56" : "#30434e", "#7b969c73");
      polygon(context, [[x + .14, y + .16, top], [x + .86, y + .16, top],
        [x + .86, y + .20, top], [x + .14, y + .20, top]], "#7d96a1a0");
      if (cap === 0 || cap === 3) {
        const color = alarm ? "#ff684a" : "#70e6d5";
        context.globalAlpha = alarm ? .48 + pulse * .52 : .74;
        context.shadowColor = color;
        context.shadowBlur = scale * .30;
        polygon(context, [[x + .25, y + .98, .26], [x + .75, y + .98, .26],
          [x + .75, y + .98, .32], [x + .25, y + .98, .32]], color);
        context.shadowBlur = 0;
        context.globalAlpha = 1;
      }
      if (cap === 1) {
        for (let i = 0; i < 3; i++) {
          const vent = x + .26 + i * .18;
          polygon(context, [[vent, y + .32, top], [vent + .07, y + .32, top],
            [vent + .07, y + .74, top], [vent, y + .74, top]], "#192c38");
        }
      }
    }

    function glow(x, y, radius, color) {
      const [px, py] = project(x, y);
      const light = context.createRadialGradient(px, py, 0, px, py, radius * scale);
      light.addColorStop(0, color + "68");
      light.addColorStop(1, color + "00");
      context.fillStyle = light;
      context.fillRect(px - radius * scale, py - radius * scale, radius * scale * 2, radius * scale * 2);
    }

    function badge(x, y, z, value, color) {
      const [px, py] = project(x, y, z);
      context.font = "bold " + Math.max(8, scale * .33) + "px monospace";
      context.textAlign = "center";
      context.textBaseline = "middle";
      context.fillStyle = "#0a1420";
      context.fillRect(px - scale * .17, py - scale * .17, scale * .34, scale * .34);
      context.fillStyle = color;
      context.fillText(value, px, py);
    }

    function drawActor(x, y, kind, bob, now, moving) {
      const { color, body, symbol } = actors[kind];
      const [px, py] = project(x, y);
      context.beginPath();
      context.ellipse(px + scale * .07, py + scale * .09, scale * .39, scale * .24, 0, 0, Math.PI * 2);
      context.fillStyle = "#03101bbd";
      context.fill();
      const surfaces = [body, "#122334", body];
      square(context, x - .36, y - .36, .72, .012, color + "25", color + "a0");
      if (kind === "player") {
        const stride = moving ? Math.sin(now / 16) * .14 : 0;
        block(context, x - .22, y - .16 + stride, .15, .34, .04, .34, surfaces);
        block(context, x + .07, y - .16 - stride, .15, .34, .04, .34, surfaces);
        block(context, x - .27, y - .19, .54, .38, .32 + bob, .62 + bob, ["#5be1c9", "#164f59", "#267e84"], color);
        block(context, x - .17, y - .15, .34, .30, .61 + bob, .79 + bob, ["#c9fff3", "#246b73", "#4abdab"], color);
        polygon(context, [[x - .13, y + .152, .68 + bob], [x + .13, y + .152, .68 + bob],
          [x + .11, y + .152, .74 + bob], [x - .11, y + .152, .74 + bob]], "#091b25");
      } else {
        const lift = kind === "hunter" ? .08 : .04;
        block(context, x - .32, y - .21, .64, .42, .29 + bob + lift, .52 + bob + lift, surfaces, color);
        block(context, x - .16, y - .19, .32, .38, .51 + bob + lift, .69 + bob + lift, [color, body, body], color);
        block(context, x - .39, y - .13, .13, .28, .22 + bob, .48 + bob, surfaces, color);
        block(context, x + .26, y - .13, .13, .28, .22 + bob, .48 + bob, surfaces, color);
        const [px, py] = project(x, y + .222, .45 + bob + lift);
        context.beginPath();
        context.arc(px, py, scale * .08, 0, Math.PI * 2);
        context.fillStyle = data.detectors.includes(kind) ? "#ff7259" : color;
        context.fill();
      }
      if (kind === "player") badge(x, y + .02, .84 + bob, symbol, color);
      else badge(x, y + .35, .07, symbol, color);
    }

    function drawFixture(x, y, kind, unlocked, bob) {
      const open = kind === "exit" && unlocked;
      const color = kind === "key" ? "#ffdb77" : open ? "#6dfbe2" : "#9cb7d0";
      square(context, x - .36, y - .36, .72, .03, color + "28", color);
      if (kind === "key") {
        polygon(context, [[x, y - .25, .30 + bob], [x + .22, y, .30 + bob],
          [x, y + .25, .30 + bob], [x - .22, y, .30 + bob]], color);
        badge(x, y, .33 + bob, "K", color);
        return;
      }
      const sides = ["#658599", "#203848", "#2e495c"];
      if (open) {
        polygon(context, [[x - .23, y - .12, .03], [x + .23, y - .12, .03],
          [x + .23, y - .12, .62], [x - .23, y - .12, .62]], "#48dbc446");
        for (let z = .09; z < .6; z += .10) {
          polygon(context, [[x - .22, y - .11, z], [x + .22, y - .11, z],
            [x + .22, y - .11, z + .016], [x - .22, y - .11, z + .016]], "#9afdf0a0");
        }
      }
      block(context, x - .34, y - .27, .13, .36, 0, .71, sides, color);
      block(context, x + .21, y - .27, .13, .36, 0, .71, sides, color);
      block(context, x - .34, y - .27, .68, .36, .61, .71, sides, color);
      if (!open) block(context, x - .2, y - .23, .4, .22, 0, .60, sides, color);
      badge(x, y + .13, .32, "E", color);
    }

    function markCells(indices, size, color, edge) {
      for (const index of indices) {
        const { x, y } = tiles[index];
        const margin = (1 - size) / 2;
        square(context, x + margin, y + margin, size, .025, color, edge);
      }
    }

    function drawSearch() {
      const { expanded, frontier, sight, reserveSight, path, routeStart, goal, recent } = data;
      markCells(expanded, .93, "#51aeff39", "#60aeeb92");
      markCells(frontier, .79, "#ffdb7730", "#ffd884");
      markCells(sight, .87, "#a271fa35", "#bc93f7a0");
      markCells(reserveSight, .71, "#ff976d33", "#ff976db0");
      if (recent !== null) markCells([recent], .67, "#80edff67", "#b5f8ff");
      if (path.length) {
        context.beginPath();
        [routeStart, ...path].forEach((index, sequence) => {
          const { x, y } = tiles[index];
          const point = project(x + .5, y + .5, .035);
          if (sequence === 0) context.moveTo(...point);
          else context.lineTo(...point);
        });
        context.lineCap = "round";
        context.lineJoin = "round";
        context.strokeStyle = "#412333";
        context.lineWidth = scale * .22;
        context.stroke();
        context.strokeStyle = "#ff7ca7";
        context.lineWidth = scale * .085;
        context.stroke();
        markCells(path, .13, "#ffb4cd");
      }
      if (goal !== null) markCells([goal], .6, "#ffcf7044", "#ffcf70");
    }

    function location(track, now) {
      const t = track.duration ? Math.max(0, Math.min(1, (now - track.started) / track.duration)) : 1;
      const eased = 1 - (1 - t) * (1 - t);
      return { x: track.fromX + (track.x - track.fromX) * eased,
        y: track.fromY + (track.y - track.fromY) * eased, moving: t < 1 };
    }

    function drawAtmosphere(now, animate) {
      const t = animate ? now * .000014 : 0;
      for (let i = 0; i < 26; i++) {
        const x = ((i * .618 + t * (1 + i % 3)) % 1) * canvas.width;
        const y = ((i * .357 + t) % 1) * canvas.height;
        context.fillStyle = i % 6 === 0 ? "#a7f6e384" : "#bad6e048";
        const size = Math.max(1, scale * (i % 6 === 0 ? .045 : .025));
        context.fillRect(x, y, size * 1.3, size);
      }
    }

    function drawDetection(positions) {
      const player = positions.find(({ kind }) => kind === "player");
      for (const detector of positions.filter(({ kind }) => data.detectors.includes(kind))) {
        const dx = player.x - detector.x;
        const dy = player.y - detector.y;
        const spread = .20 / Math.max(1, Math.hypot(dx, dy));
        polygon(context, [[detector.x + .5, detector.y + .5, .14],
          [player.x + .5 - dy * spread, player.y + .5 + dx * spread, .06],
          [player.x + .5 + dy * spread, player.y + .5 - dx * spread, .06]], "#ff4e5540", "#ff646879");
      }
    }

    function aimCamera(player, animate, kick) {
      const w = canvas.width;
      const h = canvas.height;
      const target = follow ? 1.7 : 1;
      const smoothing = animate ? .24 : 1;
      cameraZoom = Math.abs(target - cameraZoom) < .002 ? target : cameraZoom + (target - cameraZoom) * smoothing;
      const [px, py] = project(player.x + .5, player.y + .5);
      const x = Math.max(0, Math.min(w * (cameraZoom - 1), px * cameraZoom - w / 2));
      const y = Math.max(0, Math.min(h * (cameraZoom - 1), py * cameraZoom - h / 2));
      cameraX = cameraZoom === 1 ? 0 : cameraX + (x - cameraX) * smoothing;
      cameraY = cameraZoom === 1 ? 0 : cameraY + (y - cameraY) * smoothing;
      const impact = 1 + kick * .038;
      const zoom = cameraZoom * impact;
      context.setTransform(zoom, 0, 0, zoom, -cameraX * impact + (1 - impact) * w / 2,
        -cameraY * impact + (1 - impact) * h / 2);
    }

    function draw(now) {
      frame = undefined;
      if (!data || !active || !scale) return;
      const animate = !reducedMotion.matches && data.phase !== "paused" &&
        data.phase !== "won" && data.phase !== "lost" && !data.preview;
      if (animate && now - lastPaint < 1000 / 42) {
        requestDraw();
        return;
      }
      lastPaint = now;
      context.clearRect(0, 0, canvas.width, canvas.height);
      drawAtmosphere(now, animate);
      const alarmAge = now - alarmStarted;
      const pulse = animate ? (1 + Math.sin(now / 330)) / 2 : .55;
      const kick = animate && alarmAge >= 0 && alarmAge < 850 ? Math.sin(Math.PI * alarmAge / 850) : 0;
      const positions = [...movement].map(([kind, track]) => ({ kind, ...location(track, now) }));
      aimCamera(positions.find(({ kind }) => kind === "player"), animate, kick);
      context.drawImage(deck, 0, 0);
      const fixtures = [
        { ...tiles[maze.exit], kind: "exit" },
        ...(!data.hasKey ? [{ ...tiles[maze.key], kind: "key" }] : []),
      ];
      for (const { x, y, kind } of positions) glow(x + .5, y + .5, 1.18, actors[kind].color);
      if (data.hasKey) {
        for (const { x, y } of emergencyLights) {
          glow(x + .5, y + .6, 1.35 + pulse * .55, "#fd583c");
        }
      }
      if (!data.hasKey) glow(tiles[maze.key].x + .5, tiles[maze.key].y + .5, .78, "#ffdb77");
      if (data.hasKey) glow(tiles[maze.exit].x + .5, tiles[maze.exit].y + .5, 1.1, "#6dfbe2");
      if (data.show) drawSearch();
      else if (data.detectors.length) drawDetection(positions);

      const depth = ({ x, y }) => x * sin - y * cos;
      const objects = [...walls, ...fixtures, ...positions].sort((a, b) => depth(b) - depth(a));
      for (const { x, y, kind, moving } of objects) {
        const bob = animate ? Math.sin(now / 235 + x * .27) * (kind === "player" ? .025 : .063) : 0;
        if (!kind) drawWall({ x, y }, data.hasKey, pulse);
        else if (actors[kind]) drawActor(x + .5, y + .5, kind, bob, now, moving);
        else drawFixture(x + .5, y + .5, kind, data.hasKey, bob);
      }
      context.resetTransform();
      if (animate || positions.some(({ moving }) => moving)) requestDraw();
    }

    function requestDraw() {
      if (active && frame === undefined) frame = requestAnimationFrame(draw);
    }

    function update(view, durations) {
      const now = performance.now();
      if (view.hasKey && !data?.hasKey) alarmStarted = now;
      data = view;
      for (const [kind, index] of Object.entries(view.positions)) {
        if (index === undefined) {
          movement.delete(kind);
          continue;
        }
        const { x, y } = tiles[index];
        const prior = movement.get(kind);
        const duration = reducedMotion.matches ? 0 : durations[kind];
        if (duration && prior?.x === x && prior.y === y) continue;
        const from = duration && prior ? location(prior, now) : { x, y };
        movement.set(kind, { x, y, fromX: from.x, fromY: from.y, started: now,
          duration: from.x === x && from.y === y ? 0 : duration });
      }
      requestDraw();
    }

    function setActive(value) {
      active = value;
      if (active) {
        resize();
        requestDraw();
      } else if (frame !== undefined) {
        cancelAnimationFrame(frame);
        frame = undefined;
      }
    }

    function setFollow(value) {
      follow = value;
      requestDraw();
    }

    new ResizeObserver(resize).observe(canvas);
    reducedMotion.addEventListener("change", () => {
      if (reducedMotion.matches) {
        for (const track of movement.values()) track.duration = 0;
      }
      requestDraw();
    });
    return { update, setActive, setFollow };
  }

  window.createFacilityScene = createFacilityScene;
})();
