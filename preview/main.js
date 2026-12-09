const canvas = document.getElementById("view");
const ctx = canvas.getContext("2d", { alpha: true });
const stateEl = document.getElementById("state");
const hintEl = document.getElementById("hint");
const clockEl = document.getElementById("clock");

const IMGS = {};

function loadImg(src) {
  return new Promise((resolve, reject) => {
    const im = new Image();
    im.onload = () => resolve(im);
    im.onerror = reject;
    im.src = src;
  });
}

function resize() {
  canvas.width = innerWidth * devicePixelRatio;
  canvas.height = innerHeight * devicePixelRatio;
  canvas.style.width = innerWidth + "px";
  canvas.style.height = innerHeight + "px";
  ctx.setTransform(devicePixelRatio, 0, 0, devicePixelRatio, 0, 0);
}
addEventListener("resize", resize);
resize();

function wrapPi(a) {
  while (a > Math.PI) a -= Math.PI * 2;
  while (a < -Math.PI) a += Math.PI * 2;
  return a;
}

function ik2(origin, target, l1, l2, body) {
  let dx = target.x - origin.x, dy = target.y - origin.y;
  let d = Math.hypot(dx, dy);
  if (d < 0.001) { dx = 1; dy = 0; d = 1; }
  const minD = Math.abs(l1 - l2) + 1.5;
  const maxD = l1 + l2 - 1.2;
  if (d > maxD) { dx *= maxD / d; dy *= maxD / d; d = maxD; }
  else if (d < minD) { dx *= minD / d; dy *= minD / d; d = minD; }
  const foot = { x: origin.x + dx, y: origin.y + dy };
  const footAng = Math.atan2(dy, dx);
  const cosA = Math.max(-1, Math.min(1, (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)));
  const off = Math.acos(cosA);
  const kA = { x: origin.x + Math.cos(footAng - off) * l1, y: origin.y + Math.sin(footAng - off) * l1 };
  const kB = { x: origin.x + Math.cos(footAng + off) * l1, y: origin.y + Math.sin(footAng + off) * l1 };
  const dA = Math.hypot(kA.x - body.x, kA.y - body.y);
  const dB = Math.hypot(kB.x - body.x, kB.y - body.y);
  const knee = dB > dA ? kB : kA;
  return { origin, knee, foot };
}

function clampHip(origin, knee, l1, heading, side, hipMin, hipMax) {
  let rel = wrapPi(Math.atan2(knee.y - origin.y, knee.x - origin.x) - heading);
  if (side < 0) rel = Math.max(-hipMax, Math.min(-hipMin, rel));
  else rel = Math.max(hipMin, Math.min(hipMax, rel));
  return { x: origin.x + Math.cos(heading + rel) * l1, y: origin.y + Math.sin(heading + rel) * l1 };
}

function keepOutside(p, body, radius) {
  const dx = p.x - body.x, dy = p.y - body.y;
  const d = Math.hypot(dx, dy);
  if (d >= radius) return p;
  if (d < 0.01) return { x: body.x + radius, y: body.y };
  return { x: body.x + (dx / d) * radius, y: body.y + (dy / d) * radius };
}

function drawBone(img, ax, ay, bx, by, flip) {
  const ang = Math.atan2(by - ay, bx - ax);
  const len = Math.max(Math.hypot(bx - ax, by - ay), 0.5);
  const sc = len / img.width; // uniform scale from designed length
  ctx.save();
  ctx.translate(ax, ay);
  ctx.rotate(ang);
  if (flip) ctx.scale(1, -1);
  ctx.drawImage(img, 0, -img.height * 0.5 * sc, img.width * sc, img.height * sc);
  ctx.restore();
}

function drawSpritePivot(img, x, y, rot, scale, pu, pv) {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(rot);
  ctx.drawImage(img, -pu * img.width * scale, -pv * img.height * scale, img.width * scale, img.height * scale);
  ctx.restore();
}

let anatomy;
const spider = {
  x: 0, y: 0, heading: -Math.PI / 2, desired: -Math.PI / 2,
  vx: 0, vy: 0, look: 0, crouch: 0.12, gait: 0, breathe: 0,
  state: "explore", t: 0, target: { x: 0, y: 0 }, dragged: false, legs: [],
};
const fly = { x: 0, y: 0, t: 0, scale: 1 };
const silks = [];
const mouse = { x: 0, y: 0, spd: 0 };

function worldAttach(leg) {
  const c = Math.cos(spider.heading), s = Math.sin(spider.heading);
  return {
    x: spider.x + leg.attach[0] * c - leg.attach[1] * s,
    y: spider.y + leg.attach[0] * s + leg.attach[1] * c,
  };
}
function home(leg) {
  const a = spider.heading + leg.yaw;
  const o = worldAttach(leg);
  return keepOutside(
    { x: o.x + Math.cos(a) * leg.reach, y: o.y + Math.sin(a) * leg.reach },
    spider, anatomy.body_radius
  );
}
function clampDesk(x, y) {
  return {
    x: Math.max(70, Math.min(innerWidth - 70, x)),
    y: Math.max(64, Math.min(innerHeight - 64, y)),
  };
}
function wander() {
  spider.target = {
    x: 90 + Math.random() * (innerWidth - 180),
    y: 90 + Math.random() * (innerHeight - 180),
  };
}
function setState(s) {
  spider.state = s;
  spider.t = 0;
  const labels = {
    idle: "parada", explore: "explorando", look: "observando o cursor",
    hunt: "caçando", stalk: "aproximação", pounce: "salto",
    eat: "alimentando-se", startle: "susto", flee: "fuga",
    groom: "limpeza", dragged: "agarrada", climb: "escalada",
  };
  stateEl.textContent = labels[s] || s;
}

let demo = null;

function runDemo(name) {
  demo = name;
  spider.dragged = false;
  spider.look = 0;
  spider.crouch = 0.12;
  if (name === "idle") {
    spider.vx = 0; spider.vy = 0;
    setState("idle");
    hintEl.textContent = "teste 1 · idle";
  } else if (name === "left") {
    spider.target = { x: 90, y: spider.y };
    setState("explore");
    hintEl.textContent = "teste 2 · andar esquerda";
  } else if (name === "right") {
    spider.target = { x: innerWidth - 90, y: spider.y };
    setState("explore");
    hintEl.textContent = "teste 3 · andar direita";
  } else if (name === "turn") {
    spider.desired = spider.heading + Math.PI;
    spider.vx = 0; spider.vy = 0;
    setState("look");
    hintEl.textContent = "teste 4 · giro no lugar";
  } else if (name === "run") {
    const a = spider.heading;
    spider.target = clampDesk(spider.x + Math.cos(a) * 420, spider.y + Math.sin(a) * 420);
    fly.x = spider.target.x; fly.y = spider.target.y; fly.scale = 1;
    setState("hunt");
    hintEl.textContent = "teste 5 · correr";
  } else if (name === "pounce") {
    fly.x = spider.x + Math.cos(spider.heading) * 90;
    fly.y = spider.y + Math.sin(spider.heading) * 90;
    fly.scale = 1;
    setState("pounce");
    hintEl.textContent = "teste 6 · salto";
  } else if (name === "drag") {
    spider.dragged = true;
    setState("dragged");
    hintEl.textContent = "teste 7 · arrasto (pernas moles)";
  } else if (name === "climb") {
    spider.target = { x: spider.x, y: 70 };
    setState("climb");
    hintEl.textContent = "teste 8 · subir";
  }
}

addEventListener("keydown", (e) => {
  const map = {
    Digit1: "idle", Digit2: "left", Digit3: "right", Digit4: "turn",
    Digit5: "run", Digit6: "pounce", Digit7: "drag", Digit8: "climb",
    Numpad1: "idle", Numpad2: "left", Numpad3: "right", Numpad4: "turn",
    Numpad5: "run", Numpad6: "pounce", Numpad7: "drag", Numpad8: "climb",
  };
  if (map[e.code]) {
    runDemo(map[e.code]);
    e.preventDefault();
  }
});

function tickAI(dt) {
  spider.t += dt;
  const md = Math.hypot(mouse.x - spider.x, mouse.y - spider.y);
  if (demo === "turn") {
    spider.vx = 0; spider.vy = 0;
    spider.look = 1;
    if (Math.abs(wrapPi(spider.desired - spider.heading)) < 0.08) {
      spider.desired = spider.heading + Math.PI;
    }
    return;
  }
  if (spider.dragged) {
    spider.x = mouse.x; spider.y = mouse.y;
    spider.vx = 0; spider.vy = 0;
    hintEl.textContent = "pernas sem apoio";
    return;
  }
  if (mouse.spd > 26 && md < 88 && spider.state !== "pounce" && spider.state !== "eat") {
    setState("startle");
    hintEl.textContent = "movimento brusco";
  }
  switch (spider.state) {
    case "idle": {
      spider.vx *= 1 - dt * 5; spider.vy *= 1 - dt * 5;
      if (spider.t > 1.15) {
        if (md < 100 && mouse.spd < 6) setState("look");
        else if (Math.hypot(fly.x - spider.x, fly.y - spider.y) < 240 && fly.scale > 0.2) setState("hunt");
        else if (Math.random() < 0.14) setState("groom");
        else { wander(); setState("explore"); }
      }
      break;
    }
    case "look": {
      spider.vx *= 1 - dt * 6; spider.vy *= 1 - dt * 6;
      spider.desired = Math.atan2(mouse.y - spider.y, mouse.x - spider.x);
      spider.look = 1;
      hintEl.textContent = "ela está olhando para você";
      if (md > 170 || spider.t > 4) setState("idle");
      else if (md < 64 && mouse.spd > 2 && mouse.spd < 10) setState("stalk");
      break;
    }
    case "explore": {
      const dx = spider.target.x - spider.x, dy = spider.target.y - spider.y;
      spider.desired = Math.atan2(dy, dx);
      const sp = spider.nearEdge() ? 48 : 70;
      spider.vx += (Math.cos(spider.heading) * sp - spider.vx) * dt * 3;
      spider.vy += (Math.sin(spider.heading) * sp - spider.vy) * dt * 3;
      if (Math.hypot(dx, dy) < 26 || spider.t > 6.5) setState("idle");
      if (md < 88 && mouse.spd < 4) setState("look");
      break;
    }
    case "hunt":
    case "stalk": {
      const prey = fly.scale > 0.2 ? fly : mouse;
      const dx = prey.x - spider.x, dy = prey.y - spider.y;
      const dist = Math.hypot(dx, dy);
      spider.desired = Math.atan2(dy, dx);
      const sp = spider.state === "hunt" && dist > 90 ? 140 : 28;
      spider.crouch = spider.state === "stalk" ? 0.45 : 0.16;
      spider.vx += (Math.cos(spider.heading) * sp - spider.vx) * dt * 3;
      spider.vy += (Math.sin(spider.heading) * sp - spider.vy) * dt * 3;
      hintEl.textContent = "presa à vista";
      if (dist < 46 && spider.t > 0.4) setState("pounce");
      if (dist > 280) setState("idle");
      if (spider.state === "hunt" && dist < 90) setState("stalk");
      break;
    }
    case "pounce": {
      if (spider.t < 0.05) {
        const dx = fly.x - spider.x, dy = fly.y - spider.y;
        const L = Math.max(Math.hypot(dx, dy), 1);
        spider.vx = (dx / L) * 380;
        spider.vy = (dy / L) * 380;
      }
      spider.vx *= 1 - dt * 3; spider.vy *= 1 - dt * 3;
      if (spider.t > 0.4) {
        if (Math.hypot(fly.x - spider.x, fly.y - spider.y) < 52) setState("eat");
        else setState("idle");
      }
      break;
    }
    case "eat": {
      spider.vx = 0; spider.vy = 0;
      fly.x += (spider.x - fly.x) * dt * 6;
      fly.y += (spider.y - fly.y) * dt * 6;
      fly.scale = Math.max(0.05, 1 - spider.t / 4);
      if (spider.t > 4.2) {
        fly.scale = 1;
        const p = clampDesk(70 + Math.random() * (innerWidth - 140), 70 + Math.random() * (innerHeight - 140));
        fly.x = p.x; fly.y = p.y;
        setState("idle");
        hintEl.textContent = "captura concluída";
      }
      break;
    }
    case "startle": {
      spider.vx = 0; spider.vy = 0;
      if (spider.t > 0.16) {
        const dx = spider.x - mouse.x, dy = spider.y - mouse.y;
        const L = Math.max(Math.hypot(dx, dy), 1);
        spider.target = clampDesk(spider.x + (dx / L) * 170, spider.y + (dy / L) * 170);
        setState("flee");
      }
      break;
    }
    case "flee": {
      const dx = spider.target.x - spider.x, dy = spider.target.y - spider.y;
      spider.desired = Math.atan2(dy, dx);
      spider.vx += (Math.cos(spider.heading) * 180 - spider.vx) * dt * 5;
      spider.vy += (Math.sin(spider.heading) * 180 - spider.vy) * dt * 5;
      if (Math.hypot(dx, dy) < 24 || spider.t > 1.5) setState("idle");
      break;
    }
    case "groom": {
      spider.vx *= 1 - dt * 6; spider.vy *= 1 - dt * 6;
      hintEl.textContent = "pedipalpos limpando as quelíceras";
      if (spider.t > 2.5) setState("idle");
      break;
    }
    case "climb": {
      const dx = spider.target.x - spider.x, dy = spider.target.y - spider.y;
      spider.desired = Math.atan2(dy, dx);
      spider.vx += (Math.cos(spider.heading) * 46 - spider.vx) * dt * 3;
      spider.vy += (Math.sin(spider.heading) * 46 - spider.vy) * dt * 3;
      if (spider.t > 3.2) setState("idle");
      break;
    }
  }
  if (spider.state !== "look") spider.look *= 1 - dt * 3;
  if (spider.state !== "stalk") spider.crouch += (0.12 - spider.crouch) * dt * 3;
}

spider.nearEdge = function () {
  return this.x < 90 || this.x > innerWidth - 90 || this.y < 80 || this.y > innerHeight - 80;
};

function tickGait(dt) {
  if (spider.dragged) return;
  let dh = wrapPi(spider.desired - spider.heading);
  spider.heading += Math.max(-4.2 * dt, Math.min(4.2 * dt, dh));
  spider.x += spider.vx * dt;
  spider.y += spider.vy * dt;
  const c = clampDesk(spider.x, spider.y);
  spider.x = c.x; spider.y = c.y;
  const speed = Math.hypot(spider.vx, spider.vy);
  const predict = { x: spider.vx * 0.1, y: spider.vy * 0.1 };
  const run = speed > 110;
  const stepTime = Math.max(0.1, 0.22 - speed * 0.00035);
  const lift = run ? 7 : 5.2;
  if (speed > 7) spider.gait = (spider.gait + dt / (stepTime * 2)) % 1;
  const windowA = spider.gait < 0.5;
  spider.legs.forEach((leg) => {
    const inW = (leg.groupA && windowA) || (!leg.groupA && !windowA);
    const origin = worldAttach(leg);
    if (speed > 7 && inW && !leg.stepping) {
      const h = home(leg);
      const hx = h.x + predict.x, hy = h.y + predict.y;
      const err = Math.hypot(leg.foot.x - hx, leg.foot.y - hy);
      if (err > 7) {
        leg.stepping = true;
        leg.stepT = 0;
        leg.from = { ...leg.foot };
        leg.to = keepOutside({ x: hx, y: hy }, spider, anatomy.body_radius);
        leg.dur = stepTime;
        leg.lift = lift;
      }
    }
    if (leg.stepping) {
      leg.stepT += dt / leg.dur;
      const t = Math.min(leg.stepT, 1);
      const s = t * t * (3 - 2 * t);
      const mid = {
        x: leg.from.x + (leg.to.x - leg.from.x) * s,
        y: leg.from.y + (leg.to.y - leg.from.y) * s,
      };
      const ix = origin.x - mid.x, iy = origin.y - mid.y;
      const il = Math.hypot(ix, iy) || 1;
      mid.x += (ix / il) * Math.sin(t * Math.PI) * leg.lift;
      mid.y += (iy / il) * Math.sin(t * Math.PI) * leg.lift;
      leg.foot = keepOutside(mid, spider, anatomy.body_radius);
      if (t >= 1) { leg.stepping = false; leg.foot = { ...leg.to }; }
    } else {
      leg.idle += dt;
      const h = home(leg);
      const k = speed < 8 ? 0.28 : 0.1;
      leg.foot.x += (h.x - leg.foot.x) * dt * k;
      leg.foot.y += (h.y - leg.foot.y) * dt * k;
      if (speed < 8) {
        const tang = spider.heading + leg.yaw + Math.PI * 0.5;
        leg.foot.x += Math.cos(tang) * Math.sin(leg.idle * 1.35) * 0.32;
        leg.foot.y += Math.sin(tang) * Math.sin(leg.idle * 1.35) * 0.32;
      }
    }
  });
}

function solveLeg(leg) {
  const origin = worldAttach(leg);
  const l1 = anatomy.femur;
  const l2 = anatomy.tibia + anatomy.tarsus;
  if (spider.dragged) {
    const sway = Math.sin(performance.now() * 0.008 + leg.yaw) * 10;
    const target = { x: origin.x + Math.cos(spider.heading + leg.yaw) * 18 + sway, y: origin.y + 34 };
    let s = ik2(origin, target, l1, l2, spider);
    s.knee = clampHip(origin, s.knee, l1, spider.heading, leg.side, anatomy.hip_min, anatomy.hip_max);
    return { origin, knee: s.knee, foot: s.foot };
  }
  let s = ik2(origin, leg.foot, l1, l2, spider);
  s.knee = clampHip(origin, s.knee, l1, spider.heading, leg.side, anatomy.hip_min, anatomy.hip_max);
  const lx = leg.foot.x - s.knee.x, ly = leg.foot.y - s.knee.y;
  const ll = Math.hypot(lx, ly) || 1;
  const cl = Math.min(ll, l2);
  s.foot = { x: s.knee.x + (lx / ll) * cl, y: s.knee.y + (ly / ll) * cl };
  return { origin, knee: s.knee, foot: s.foot };
}

function drawLegs() {
  const l1 = anatomy.femur;
  const tibia = anatomy.tibia;
  spider.legs.forEach((leg) => {
    const s = solveLeg(leg);
    const dx = s.foot.x - s.knee.x, dy = s.foot.y - s.knee.y;
    const ll = Math.hypot(dx, dy) || 1;
    const mid = { x: s.knee.x + (dx / ll) * tibia, y: s.knee.y + (dy / ll) * tibia };
    const flip = leg.side < 0;
    drawBone(IMGS.upper, s.origin.x, s.origin.y, s.knee.x, s.knee.y, flip);
    drawBone(IMGS.mid, s.knee.x, s.knee.y, mid.x, mid.y, flip);
    drawBone(IMGS.tip, mid.x, mid.y, s.foot.x, s.foot.y, flip);
    ctx.beginPath();
    ctx.fillStyle = "rgba(62,38,22,0.85)";
    ctx.arc(s.knee.x, s.knee.y, 2.1, 0, Math.PI * 2);
    ctx.fill();
  });
}

function drawBody() {
  const pulse = 1 + Math.sin(spider.breathe) * 0.012;
  const sc = (anatomy.body_display_width / IMGS.body.width) * pulse;
  const look = spider.look * 0.28;
  if (IMGS.shadow) {
    ctx.save();
    ctx.globalAlpha = 0.38;
    drawSpritePivot(IMGS.shadow, spider.x - 2, spider.y + 7, spider.heading, 0.38, 0.5, 0.5);
    ctx.restore();
  }
  drawSpritePivot(IMGS.body, spider.x, spider.y, spider.heading + look, sc, anatomy.body.pivot_u, anatomy.body.pivot_v);
  const groom = spider.state === "groom" || spider.state === "eat";
  for (const side of [-1, 1]) {
    ctx.save();
    ctx.translate(spider.x, spider.y);
    ctx.rotate(spider.heading + look);
    ctx.translate(18, side * 9);
    ctx.rotate(side * (0.32 + Math.sin(spider.breathe * 3 + side) * (groom ? 0.4 : 0.08)));
    const psc = 14 / IMGS.palp.width;
    if (side < 0) ctx.scale(1, -1);
    ctx.drawImage(IMGS.palp, 0, -IMGS.palp.height * 0.5 * psc, IMGS.palp.width * psc, IMGS.palp.height * psc);
    ctx.restore();
  }
}

function drawSilk() {
  ctx.save();
  ctx.strokeStyle = "rgba(236,228,210,0.38)";
  ctx.lineWidth = 1.05;
  ctx.lineCap = "round";
  silks.forEach((s) => {
    const mx = (s.ax + s.bx) * 0.5, my = (s.ay + s.by) * 0.5;
    const d = Math.hypot(mouse.x - mx, mouse.y - my);
    let px = 0, py = 0;
    if (d < 28) { px = (mouse.x - mx) * 0.35; py = (mouse.y - my) * 0.35; }
    ctx.beginPath();
    ctx.moveTo(s.ax, s.ay);
    ctx.quadraticCurveTo(mx + px, my + py, s.bx, s.by);
    ctx.stroke();
  });
  ctx.restore();
}

function drawFly() {
  if (fly.scale < 0.06 || !IMGS.fly) return;
  const flap = 1 + Math.sin(fly.t * 68) * 0.03;
  const sc = 0.046 * fly.scale * flap;
  ctx.save();
  ctx.globalAlpha = Math.min(1, fly.scale);
  ctx.translate(fly.x, fly.y);
  ctx.rotate(Math.sin(fly.t * 2) * 0.18);
  ctx.drawImage(IMGS.fly, -IMGS.fly.width * 0.5 * sc, -IMGS.fly.height * 0.5 * sc, IMGS.fly.width * sc, IMGS.fly.height * sc);
  ctx.restore();
}

function drawCursor() {
  ctx.save();
  ctx.translate(mouse.x, mouse.y);
  ctx.strokeStyle = "rgba(232,220,200,.9)";
  ctx.lineWidth = 1.3;
  ctx.beginPath();
  ctx.moveTo(0, 0); ctx.lineTo(0, 15); ctx.lineTo(5, 11); ctx.closePath();
  ctx.stroke();
  ctx.restore();
}

function seedWeb() {
  const hx = 48, hy = 48;
  for (let i = 0; i < 7; i++) {
    const a = (i / 6) * Math.PI * 0.5;
    silks.push({ ax: hx, ay: hy, bx: hx + Math.cos(a) * (40 + i * 18), by: hy + Math.sin(a) * (30 + i * 14) });
  }
}

canvas.addEventListener("pointermove", (e) => {
  mouse.spd = Math.hypot(e.clientX - mouse.x, e.clientY - mouse.y);
  mouse.x = e.clientX; mouse.y = e.clientY;
});
canvas.addEventListener("pointerdown", (e) => {
  if (Math.hypot(e.clientX - spider.x, e.clientY - spider.y) < 58) {
    spider.dragged = true;
    setState("dragged");
  }
});
addEventListener("pointerup", () => {
  if (spider.dragged) {
    spider.dragged = false;
    demo = null;
    spider.legs.forEach((leg) => { leg.foot = home(leg); leg.stepping = false; });
    setState("idle");
  }
});

let last = performance.now();
function frame(now) {
  const dt = Math.min(0.033, (now - last) / 1000);
  last = now;
  mouse.spd *= 1 - dt * 6;
  spider.breathe += dt * (spider.state === "startle" ? 4.5 : 1.5);
  fly.t += dt;
  if (spider.state !== "eat") {
    fly.x += Math.sin(fly.t * 0.65) * 16 * dt + Math.sin(fly.t * 4.5) * 7 * dt;
    fly.y += Math.cos(fly.t * 0.48) * 13 * dt;
    const f = clampDesk(fly.x, fly.y);
    fly.x = f.x; fly.y = f.y;
  }
  tickAI(dt);
  tickGait(dt);
  ctx.clearRect(0, 0, innerWidth, innerHeight);
  drawSilk();
  drawFly();
  drawLegs();
  drawBody();
  drawCursor();
  requestAnimationFrame(frame);
}

function tickClock() {
  clockEl.textContent = new Date().toLocaleTimeString("pt-BR", { hour: "2-digit", minute: "2-digit" });
}
tickClock();
setInterval(tickClock, 10000);

(async function boot() {
  anatomy = await fetch("./anatomy.json").then((r) => r.json());
  const pack = {
    body: "./sprites/body.png",
    upper: "./sprites/leg_upper.png",
    mid: "./sprites/leg_mid.png",
    tip: "./sprites/leg_tip.png",
    palp: "./sprites/palp.png",
    shadow: "./sprites/shadow.png",
    fly: "./sprites/insect_vineta.png",
  };
  await Promise.all(Object.entries(pack).map(async ([k, src]) => {
    try { IMGS[k] = await loadImg(src); } catch (e) { console.warn(k, e); }
  }));
  if (!IMGS.body || !IMGS.upper) {
    stateEl.textContent = "png em falta";
    return;
  }
  spider.x = innerWidth * 0.52;
  spider.y = innerHeight * 0.58;
  fly.x = innerWidth * 0.7;
  fly.y = innerHeight * 0.34;
  mouse.x = spider.x; mouse.y = spider.y;
  const reach = (anatomy.femur + anatomy.tibia + anatomy.tarsus) * anatomy.reach_mul;
  spider.legs = anatomy.legs.map((L, i) => ({
    ...L,
    groupA: L.group === "A",
    reach,
    foot: { x: 0, y: 0 },
    stepping: false,
    idle: i * 0.7,
  }));
  spider.legs.forEach((leg) => { leg.foot = home(leg); });
  seedWeb();
  wander();
  setState("explore");
  requestAnimationFrame(frame);
})();
