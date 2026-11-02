/* PONTE · laboratório: simula o mouse passando entre o notebook e o PC pelo empurrão na borda,
   com a mesma física do Lan Mouse com o empurrao.patch (33-ponte): na borda o cursor fica preso; o
   que se empurra para fora soma; parar ou recuar desiste; chegando à força, atravessa e entra pela
   borda oposta do outro aparelho, na mesma posição relativa. Os modelos de efeito e o ajuste fino
   ficam no painel de Refinamento (a primeira opção de cada variação é a proposta). */
import { criarRefinamento } from "../refinamento/painel.js";

const SECOES = [
  { n: "1", nome: "Efeito na borda", grupo: "Visual" },
  { n: "2", nome: "Sensação do empurrão", grupo: "Comportamento" },
  { n: "3", nome: "Chegada no outro aparelho", grupo: "Comportamento" },
];
const VARIANTES = {
  modelo: { secao: "1", rotulo: "Modelo", opcoes: [["fenda", "Fenda (Mac)"], ["gota", "Gota (iPhone)"], ["bolha", "Bolha de sabão"], ["balao", "Balão"], ["minimo", "Mínimo"]] },
  cor: { secao: "1", rotulo: "Cor", opcoes: [["azul", "Azul do sistema"], ["branco", "Branco"], ["arco", "Arco-íris"]] },
  nome: { secao: "1", rotulo: "Nome do outro aparelho", opcoes: [["fim", "Perto do fim"], ["sempre", "Desde o começo"], ["nunca", "Não mostra"]] },
  forca: { secao: "2", rotulo: "Força", opcoes: [["500", "Atual (500)"], ["300", "Leve (300)"], ["800", "Firme (800)"], ["1200", "Pesada (1200)"]] },
  curva: { secao: "2", rotulo: "Resistência", opcoes: [["endurece", "Endurece no fim"], ["linear", "Constante"], ["cede", "Cede no fim"]] },
  parado: { secao: "2", rotulo: "Desiste se parar por", opcoes: [["350", "0,35 s (atual)"], ["250", "0,25 s"], ["600", "0,6 s"]] },
  recuar: { secao: "2", rotulo: "Desiste se recuar", opcoes: [["4", "4 px (atual)"], ["20", "20 px"], ["60", "60 px"]] },
  recuo: { secao: "2", rotulo: "Cursor ao desistir", opcoes: [["fica", "Fica na borda"], ["10", "Volta 10 px"], ["28", "Volta 28 px"]] },
  chegada: { secao: "3", rotulo: "Efeito na chegada", opcoes: [["espelho", "O mesmo efeito, saindo"], ["onda", "Onda"], ["nenhum", "Nenhum"]] },
  som: { secao: "3", rotulo: "Som (toca ao escolher)", opcoes: [["nenhum", "Sem som"], ["toque", "Toque suave"], ["vidro", "Vidro"], ["gota", "Gota d'água"], ["sopro", "Sopro"], ["clique", "Clique grave"], ["duplo", "Duas notas"], ["passagem", "Passagem"]] },
};
const rf = criarRefinamento({ pagina: "ponte", secoes: SECOES, variantes: VARIANTES });
const forcadas = new Map();   // testes de navegador (ponteTeste.forcar)
const v = (k) => forcadas.get(k) ?? rf.variante(k);
rf.montar();

/* ---------------------------------------------------------------- aparelhos */
const telas = {
  notebook: { W: 1556, H: 1000, nome: "Notebook", outro: "desktop", fundo: ["#1b2a8f", "#3a1d8c", "#0b1240"], texto: "" },
  desktop: { W: 2560, H: 1440, nome: "PC", outro: "notebook", fundo: ["#5a0f1e", "#22080f", "#0d0d12"], texto: "" },
};
for (const [id, T] of Object.entries(telas)) {
  T.id = id;
  T.canvas = document.querySelector(`canvas[data-tela="${id}"]`);
  T.ctx = T.canvas.getContext("2d");
  T.sec = T.canvas.closest(".aparelho");
  T.fx = { modo: null, borda: "right", a: 0, alvo: 0, p: 0, vel: 0, pres: 0, e: 0, nomeA: 0 };
}
function medir() {
  const dpr = devicePixelRatio || 1;
  for (const T of Object.values(telas)) {
    const r = T.canvas.getBoundingClientRect();
    T.canvas.width = Math.round(r.width * dpr); T.canvas.height = Math.round(r.height * dpr);
    T.k = T.canvas.width / T.W;
    T.papel = null;
  }
}
addEventListener("resize", medir); medir();

/* ---------------------------------------------------------------- estado */
const cur = { tela: "desktop", x: 1280, y: 720 };
const empurrao = { ativo: false, borda: null, dist: 0, ultimo: 0 };
let travado = false;
const OPOSTA = { left: "right", right: "left", top: "bottom", bottom: "top" };
const ao = (T, borda, x, y) => (borda === "left" || borda === "right" ? y : x);   // posição ao longo da borda

/* ---------------------------------------------------------------- entrada */
for (const T of Object.values(telas)) {
  T.canvas.addEventListener("click", (e) => {
    if (travado) return;
    const r = T.canvas.getBoundingClientRect();
    cur.tela = T.id; cur.x = (e.clientX - r.left) / r.width * T.W; cur.y = (e.clientY - r.top) / r.height * T.H;
    document.body.requestPointerLock();
  });
}
document.addEventListener("pointerlockchange", () => { travado = document.pointerLockElement === document.body; if (!travado) desistir(false); });
document.addEventListener("mousemove", (e) => { if (travado) mover(e.movementX, e.movementY); });
document.addEventListener("mousedown", () => { if (travado && empurrao.ativo) desistir(true); });
// o teclado segue o mouse: digita na tela ativa (e não aciona os atalhos do painel)
addEventListener("keydown", (e) => {
  if (!travado) return;
  e.stopImmediatePropagation(); e.preventDefault();
  if (empurrao.ativo) desistir(true);
  const T = telas[cur.tela];
  if (e.key === "Backspace") T.texto = T.texto.slice(0, -1);
  else if (e.key === "Enter") T.texto += "\n";
  else if (e.key.length === 1) T.texto += e.key;
}, true);

function mover(dx, dy) {
  const T = telas[cur.tela];
  if (empurrao.ativo) {
    const b = empurrao.borda;
    const fora = b === "left" ? -dx : b === "right" ? dx : b === "top" ? -dy : dy;
    if (fora > 0) empurrao.ultimo = performance.now();
    empurrao.dist += fora;
    if (empurrao.dist < -Number(v("recuar"))) return desistir(true);
    empurrao.dist = Math.max(0, empurrao.dist);
    if (empurrao.dist >= Number(v("forca"))) return atravessar();
    T.fx.alvo = empurrao.dist / Number(v("forca"));
    return;
  }
  const nx = cur.x + dx, ny = cur.y + dy;
  // passou de uma borda: o cursor para nela e começa o empurrão (a que passou mais, nos cantos)
  const fora = [["left", -nx], ["right", nx - (T.W - 1)], ["top", -ny], ["bottom", ny - (T.H - 1)]].filter(([, d]) => d > 0).sort((a, b) => b[1] - a[1]);
  cur.x = Math.max(0, Math.min(T.W - 1, nx)); cur.y = Math.max(0, Math.min(T.H - 1, ny));
  if (fora.length) comecar(fora[0][0]);
}
function comecar(borda) {
  const T = telas[cur.tela];
  Object.assign(empurrao, { ativo: true, borda, dist: 0, ultimo: performance.now() });
  Object.assign(T.fx, { modo: "empurro", borda, a: ao(T, borda, cur.x, cur.y), alvo: 0, e: 0 });
  if (T.fx.pres < 0.01) { T.fx.p = 0; T.fx.vel = 0; }
}
function desistir(recuar) {
  if (!empurrao.ativo) return;
  const T = telas[cur.tela];
  empurrao.ativo = false; empurrao.dist = 0;
  T.fx.modo = "solta"; T.fx.alvo = 0;
  const r = v("recuo");
  if (recuar && r !== "fica") {
    const d = Number(r), b = empurrao.borda;
    if (b === "left") cur.x += d; else if (b === "right") cur.x -= d; else if (b === "top") cur.y += d; else cur.y -= d;
  }
}
function atravessar() {
  const A = telas[cur.tela], B = telas[A.outro], b = empurrao.borda, entra = OPOSTA[b];
  const rel = b === "left" || b === "right" ? cur.y / A.H : cur.x / A.W;
  empurrao.ativo = false; empurrao.dist = 0;
  Object.assign(A.fx, { modo: "estouro", alvo: 1, e: 0 });
  cur.tela = B.id;
  cur.x = entra === "left" ? 1 : entra === "right" ? B.W - 2 : rel * B.W;
  cur.y = entra === "top" ? 1 : entra === "bottom" ? B.H - 2 : rel * B.H;
  if (v("chegada") !== "nenhum") Object.assign(B.fx, { modo: "chegada", borda: entra, a: ao(B, entra, cur.x, cur.y), alvo: 0, p: 0, vel: 0, pres: 1, e: 0 });
  tocar(v("som"));
}

/* ---------------------------------------------------------------- som */
let audio;
// uma nota: frequência de/para, volume, ataque e queda (segundos), a partir de t
function nota(t, de, para, vol, ataque, queda, tipo = "sine") {
  const o = audio.createOscillator(), g = audio.createGain();
  o.type = tipo; o.frequency.setValueAtTime(de, t); o.frequency.exponentialRampToValueAtTime(para, t + ataque + queda);
  g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + ataque); g.gain.exponentialRampToValueAtTime(0.0001, t + ataque + queda);
  o.connect(g).connect(audio.destination); o.start(t); o.stop(t + ataque + queda + 0.02);
}
// ruído filtrado: filtro de/para, volume, ataque e queda
function sopro(t, de, para, vol, ataque, queda) {
  const n = Math.ceil(audio.sampleRate * (ataque + queda)), b = audio.createBuffer(1, n, audio.sampleRate), d = b.getChannelData(0);
  for (let i = 0; i < n; i++) d[i] = Math.random() * 2 - 1;
  const f = audio.createBufferSource(), filtro = audio.createBiquadFilter(), g = audio.createGain();
  f.buffer = b; filtro.type = "bandpass"; filtro.Q.value = 1.1;
  filtro.frequency.setValueAtTime(de, t); filtro.frequency.exponentialRampToValueAtTime(para, t + ataque + queda);
  g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(vol, t + ataque); g.gain.exponentialRampToValueAtTime(0.0001, t + ataque + queda);
  f.connect(filtro).connect(g).connect(audio.destination); f.start(t);
}
const SONS = {
  toque(t) { nota(t, 740, 1480, 0.12, 0.01, 0.21); },
  vidro(t) { nota(t, 2093, 2093, 0.07, 0.002, 0.28); nota(t, 3136, 3136, 0.035, 0.002, 0.18); nota(t + 0.002, 5274, 5274, 0.012, 0.001, 0.09); },
  gota(t) { nota(t, 420, 1250, 0.16, 0.004, 0.10); nota(t + 0.05, 900, 1700, 0.05, 0.004, 0.07); },
  sopro(t) { sopro(t, 500, 2600, 0.16, 0.09, 0.2); },
  clique(t) { nota(t, 180, 95, 0.28, 0.002, 0.07); sopro(t, 2400, 1800, 0.03, 0.001, 0.02); },
  duplo(t) { nota(t, 880, 880, 0.09, 0.006, 0.14); nota(t + 0.09, 1318.5, 1318.5, 0.09, 0.006, 0.24); },
  passagem(t) { sopro(t, 900, 3200, 0.09, 0.06, 0.16); nota(t + 0.1, 1046.5, 1568, 0.07, 0.008, 0.2); },
};
function tocar(som) {
  if (!SONS[som]) return;
  audio ??= new AudioContext();
  audio.resume();
  SONS[som](audio.currentTime + 0.005);
}
rf.aoMudar("som", tocar);

/* ---------------------------------------------------------------- desenho */
// fundo de cada tela (papel de parede, barra, Dock e uma janela de notas), feito uma vez por tamanho
function papel(T) {
  if (T.papel) return T.papel;
  const c = document.createElement("canvas"); c.width = T.canvas.width; c.height = T.canvas.height;
  const g = c.getContext("2d"); g.scale(T.k, T.k);
  const f = g.createLinearGradient(0, 0, T.W, T.H);
  f.addColorStop(0, T.fundo[0]); f.addColorStop(0.55, T.fundo[1]); f.addColorStop(1, T.fundo[2]);
  g.fillStyle = f; g.fillRect(0, 0, T.W, T.H);
  const brilho = g.createRadialGradient(T.W * 0.7, T.H * 0.25, 0, T.W * 0.7, T.H * 0.25, T.W * 0.6);
  brilho.addColorStop(0, "rgb(255 255 255 / .12)"); brilho.addColorStop(1, "rgb(255 255 255 / 0)");
  g.fillStyle = brilho; g.fillRect(0, 0, T.W, T.H);
  const barra = T.H * 0.03;
  g.fillStyle = "rgb(0 0 0 / .35)"; g.fillRect(0, 0, T.W, barra);
  g.fillStyle = "rgb(0 0 0 / .32)"; g.beginPath(); g.roundRect(T.W * 0.3, T.H - T.H * 0.085, T.W * 0.4, T.H * 0.07, T.H * 0.025); g.fill();
  T.papel = c;
  return c;
}
function janela(g, T) {
  const x = T.W * 0.12, y = T.H * 0.16, w = T.W * 0.34, h = T.H * 0.34, s = T.H / 1000;
  g.fillStyle = "rgb(24 24 28 / .92)"; g.beginPath(); g.roundRect(x, y, w, h, 14 * s); g.fill();
  g.fillStyle = "rgb(255 255 255 / .06)"; g.fillRect(x, y + 34 * s, w, 1);
  ["#ff5f57", "#febc2e", "#28c840"].forEach((c, i) => { g.fillStyle = c; g.beginPath(); g.arc(x + (20 + i * 20) * s, y + 17 * s, 6 * s, 0, 7); g.fill(); });
  g.fillStyle = "rgb(255 255 255 / .85)"; g.font = `${17 * s}px system-ui`;
  const linhas = (T.texto + (cur.tela === T.id && travado && performance.now() % 1000 < 520 ? "▏" : "")).split("\n").slice(-8);
  linhas.forEach((l, i) => g.fillText(l, x + 18 * s, y + (64 + i * 24) * s, w - 36 * s));
}
function cursor(g, T) {
  const s = Math.max(1, T.H / 1000) * 1.15;
  g.save(); g.translate(cur.x, cur.y); g.scale(s, s);
  g.beginPath(); g.moveTo(0, 0); g.lineTo(0, 22); g.lineTo(5.5, 17); g.lineTo(9.5, 26); g.lineTo(13, 24.5); g.lineTo(9, 15.8); g.lineTo(16, 15.8); g.closePath();
  g.fillStyle = "#000"; g.fill(); g.lineWidth = 1.6; g.strokeStyle = "#fff"; g.stroke();
  g.restore();
}

// quadro canônico: a borda vira x = 0, para dentro é x > 0, ao longo da borda é y
function canon(g, T, borda) {
  if (borda === "right") g.transform(-1, 0, 0, 1, T.W, 0);
  else if (borda === "top") g.transform(0, 1, 1, 0, 0, 0);
  else if (borda === "bottom") g.transform(0, -1, 1, 0, 0, T.H);
}
function tinta(g, a, alcance, alfa, claro = 0) {
  const c = v("cor");
  if (c === "azul") return `hsl(212 100% ${62 + claro * 28}% / ${alfa})`;
  if (c === "branco") return `hsl(220 20% ${90 + claro * 10}% / ${alfa})`;
  const gr = g.createLinearGradient(0, a - alcance, 0, a + alcance);
  [280, 330, 28, 190, 255].forEach((h, i, l) => gr.addColorStop(i / (l.length - 1), `hsl(${h} 95% ${64 + claro * 20}% / ${alfa})`));
  return gr;
}
const curvas = { endurece: (p) => (1 - Math.exp(-3 * p)) / (1 - Math.exp(-3)), linear: (p) => p, cede: (p) => p * p };

const MODELOS = {
  // Fenda: uma linha de luz na borda que cresce e brilha; no limite se abre e o cursor passa por ela
  fenda(g, f, t, e, chegando) {
    const comp = (40 + 260 * t) * f.pres, larg = 3 + 5 * t;
    g.shadowColor = typeof tinta(g, f.a, 1, 1) === "string" ? tinta(g, f.a, 1, 0.9) : "hsl(300 90% 70% / .9)";
    if (!e) {
      g.shadowBlur = 10 + 34 * t;
      g.fillStyle = tinta(g, f.a, comp / 2, 0.55 + 0.45 * t, 0.3 + 0.5 * t);
      g.beginPath(); g.roundRect(0, f.a - comp / 2, larg, comp, larg / 2); g.fill();
      g.shadowBlur = 0;
      return;
    }
    const k = chegando ? 1 - e : Math.sin(Math.PI * Math.min(1, e * 1.3));
    const rx = 30 * k, ry = (chegando ? 260 : comp) / 2 * (1 - 0.25 * e);
    g.globalAlpha = 1 - e;
    g.shadowBlur = 40;
    g.fillStyle = tinta(g, f.a, ry, 0.35, 0.2);
    g.beginPath(); g.ellipse(0, f.a, rx + 2, ry, 0, -Math.PI / 2, Math.PI / 2); g.fill();
    g.lineWidth = 3; g.strokeStyle = tinta(g, f.a, ry, 1, 0.9); g.stroke();
    g.shadowBlur = 0; g.globalAlpha = 1;
  },
  // Gota: um líquido sai da borda e envolve o cursor (como o NameDrop); no limite ele é engolido
  gota(g, f, t, e, chegando) {
    const onda = Math.sin(performance.now() / 90) * 2 * t;
    let rx = (12 + 62 * t + onda) * f.pres, ry = (30 + 78 * t) * f.pres;
    if (e) { const k = chegando ? Math.sin(Math.PI * e) : Math.pow(1 - e, 2); rx = (chegando ? 70 : rx) * k; ry = (chegando ? 110 : ry) * (chegando ? k : 1 - 0.4 * e); }
    if (rx < 0.5) return;
    const gr = g.createRadialGradient(0, f.a, 0, 0, f.a, Math.max(rx, ry));
    const c = v("cor");
    const tom = c === "branco" ? [220, 15] : c === "azul" ? [212, 100] : [290, 90];
    gr.addColorStop(0, `hsl(${tom[0]} ${tom[1]}% 92% / .95)`); gr.addColorStop(0.6, `hsl(${tom[0]} ${tom[1]}% 68% / .75)`); gr.addColorStop(1, `hsl(${tom[0] + (c === "arco" ? 80 : 0)} ${tom[1]}% 55% / .35)`);
    g.fillStyle = gr;
    g.beginPath(); g.moveTo(0, f.a - ry * 1.25);
    g.bezierCurveTo(0, f.a - ry * 0.75, rx, f.a - ry * 0.85, rx, f.a);
    g.bezierCurveTo(rx, f.a + ry * 0.85, 0, f.a + ry * 0.75, 0, f.a + ry * 1.25);
    g.closePath(); g.fill();
    g.fillStyle = "rgb(255 255 255 / .55)"; g.beginPath(); g.ellipse(rx * 0.45, f.a - ry * 0.35, rx * 0.16, ry * 0.12, 0, 0, 7); g.fill();
    if (e && !chegando) for (let i = 0; i < 4; i++) { const ang = -0.9 + i * 0.6; g.fillStyle = `hsl(${tom[0]} ${tom[1]}% 80% / ${1 - e})`; g.beginPath(); g.arc(Math.cos(ang) * 90 * e, f.a + Math.sin(ang) * 90 * e, 4 * (1 - e), 0, 7); g.fill(); }
  },
  // Bolha: uma película iridescente estufa da borda e se apoia no cursor; no limite estoura
  bolha(g, f, t, e, chegando) {
    const R = 80 + 70 * t, h = (10 + 52 * t) * f.pres;
    if (e) {
      g.lineWidth = 2;
      for (let i = 0; i < 7; i++) {
        const a0 = -1.4 + i * 0.42, r = (R * 0.5 + 60 * e);
        g.strokeStyle = tinta(g, f.a, R, 0.9 * (1 - e), 0.6);
        g.beginPath(); g.arc(-R + h + 10, f.a, r, a0, a0 + 0.22); g.stroke();
      }
      return;
    }
    g.beginPath(); g.moveTo(0, f.a - R);
    for (let y = -R; y <= R; y += 4) {
      const d = Math.max(0, Math.sqrt(Math.max(0, R * R - y * y)) - (R - h)) - h * 0.9 * Math.exp(-(y * y) / (2 * (10 + 8 * t) ** 2));
      g.lineTo(Math.max(0, d), f.a + y);
    }
    g.lineTo(0, f.a + R); g.closePath();
    g.fillStyle = tinta(g, f.a, R, 0.10 + 0.14 * t, 0.7); g.fill();
    g.lineWidth = 2 + 1.5 * t; g.strokeStyle = tinta(g, f.a, R, 0.7 + 0.3 * t, 0.6); g.stroke();
  },
  // Balão: a membrana se curva dos dois lados do cursor, estica e estoura
  balao(g, f, t, e, chegando) {
    const esp = (26 + 44 * t) * f.pres * (1 - (e || 0)), s = 64 + 26 * t, sd = 16 + 10 * t, sep = (e || 0) * 120;
    if (esp < 0.5) return;
    g.beginPath(); g.moveTo(0, f.a - 3 * s - sep);
    for (let y = -3 * s; y <= 3 * s; y += 4) {
      const yy = y < 0 ? y + sep : y - sep, z = yy / s, zd = yy / sd;
      const d = Math.max(0, esp * Math.exp(-z * z / 2) - esp * Math.exp(-zd * zd / 2));
      g.lineTo(d, f.a + y + (y < 0 ? -sep : sep));
    }
    g.lineTo(0, f.a + 3 * s + sep); g.closePath();
    const gr = g.createLinearGradient(0, 0, esp, 0);
    gr.addColorStop(0, tinta(g, f.a, s, 0.95, 0.8) ); gr.addColorStop(1, tinta(g, f.a, s, 0.3, 0.2));
    g.fillStyle = gr; g.fill();
    g.lineWidth = 1.2 + t; g.strokeStyle = `rgb(255 255 255 / ${0.4 + 0.5 * t})`; g.stroke();
  },
  // Mínimo: só um brilho suave na borda, que se acende ao atravessar
  minimo(g, f, t, e, chegando) {
    const alfa = e ? (chegando ? 0.5 : 0.9) * (1 - e) : (0.12 + 0.4 * t) * f.pres;
    const rx = 40 + 110 * t + (e ? 40 * e : 0), ry = 80 + 170 * t;
    const gr = g.createRadialGradient(0, f.a, 0, 0, f.a, ry);
    gr.addColorStop(0, tinta(g, f.a, ry, alfa, 0.6)); gr.addColorStop(1, tinta(g, f.a, ry, 0, 0.6));
    g.save(); g.scale(rx / ry, 1); g.fillStyle = gr; g.beginPath(); g.arc(0, f.a, ry, -Math.PI / 2, Math.PI / 2); g.fill(); g.restore();
  },
};
function onda(g, f, e) {
  for (let i = 0; i < 3; i++) {
    const k = Math.max(0, Math.min(1, e * 1.4 - i * 0.18));
    if (k <= 0 || k >= 1) continue;
    g.lineWidth = 2.5 * (1 - k); g.strokeStyle = tinta(g, f.a, 200, 0.8 * (1 - k), 0.7);
    g.beginPath(); g.arc(0, f.a, 20 + 180 * k, -Math.PI / 2, Math.PI / 2); g.stroke();
  }
}
function etiqueta(g, T, f, alfa) {
  if (alfa <= 0.01) return;
  const O = telas[T.outro], s = T.H / 1000, texto = O.nome;
  g.font = `600 ${15 * s}px system-ui`;
  const w = g.measureText(texto).width + 44 * s, h = 32 * s, dentro = 90 * s;
  let x, y;
  if (f.borda === "left") { x = dentro; y = f.a - h / 2; } else if (f.borda === "right") { x = T.W - dentro - w; y = f.a - h / 2; }
  else if (f.borda === "top") { x = f.a - w / 2; y = dentro; } else { x = f.a - w / 2; y = T.H - dentro - h; }
  x = Math.max(8, Math.min(T.W - w - 8, x)); y = Math.max(8, Math.min(T.H - h - 8, y));
  g.globalAlpha = alfa;
  g.fillStyle = "rgb(20 20 24 / .9)"; g.beginPath(); g.roundRect(x, y, w, h, h / 2); g.fill();
  g.strokeStyle = "rgb(255 255 255 / .14)"; g.lineWidth = 1; g.stroke();
  g.strokeStyle = "#fff"; g.lineWidth = 1.6 * s;   // ícone: notebook ou monitor
  if (O.id === "notebook") { g.strokeRect(x + 12 * s, y + 10 * s, 15 * s, 10 * s); g.beginPath(); g.moveTo(x + 9 * s, y + 23 * s); g.lineTo(x + 30 * s, y + 23 * s); g.stroke(); }
  else { g.strokeRect(x + 11 * s, y + 9 * s, 17 * s, 11 * s); g.beginPath(); g.moveTo(x + 19.5 * s, y + 20 * s); g.lineTo(x + 19.5 * s, y + 24 * s); g.stroke(); }
  g.fillStyle = "#fff"; g.fillText(texto, x + 36 * s, y + h / 2 + 5.5 * s);
  g.globalAlpha = 1;
}

/* ---------------------------------------------------------------- quadro a quadro */
let antes = performance.now();
function quadro(agora) {
  const dt = Math.min(0.05, (agora - antes) / 1000); antes = agora;
  if (empurrao.ativo && agora - empurrao.ultimo > Number(v("parado"))) desistir(true);
  for (const T of Object.values(telas)) {
    const f = T.fx;
    // mola do progresso (subamortecida: ao soltar, balança)
    const k = 260, c = 2 * Math.sqrt(k) * 0.32;
    f.vel += (k * (f.alvo - f.p) - c * f.vel) * dt; f.p += f.vel * dt;
    if (f.modo === "empurro") f.pres = Math.min(1, f.pres + dt / 0.14);
    else if (f.modo === "solta") { if (Math.abs(f.p) < 0.01 && Math.abs(f.vel) < 0.05) f.pres = Math.max(0, f.pres - dt / 0.2); if (f.pres <= 0) f.modo = null; }
    else if (f.modo === "estouro" || f.modo === "chegada") { f.e = Math.min(1, f.e + dt / (f.modo === "estouro" ? 0.32 : 0.45)); if (f.e >= 1) { f.modo = null; f.pres = 0; f.p = 0; f.vel = 0; } }

    if (!T.canvas.width || !T.canvas.height) continue;   // tela escondida (folha, painel fechado)
    const g = T.ctx;
    g.setTransform(1, 0, 0, 1, 0, 0);
    g.drawImage(papel(T), 0, 0);
    g.setTransform(T.k, 0, 0, T.k, 0, 0);
    janela(g, T);
    if (f.modo) {
      const t = Math.max(0, curvas[v("curva")](Math.max(0, Math.min(1.1, f.p))));
      g.save(); canon(g, T, f.borda);
      const modelo = MODELOS[v("modelo")];
      if (f.modo === "chegada") { if (v("chegada") === "onda") onda(g, f, f.e); else modelo(g, f, 0.6, f.e, true); }
      else modelo(g, f, t, f.modo === "estouro" ? f.e : 0, false);
      g.restore();
      const n = v("nome");
      const alfa = f.modo === "chegada" ? 0 : n === "nunca" ? 0 : (n === "sempre" ? f.pres : Math.max(0, Math.min(1, (f.p - 0.35) / 0.25)) * f.pres) * (f.modo === "estouro" ? Math.max(0, 1 - 3 * f.e) : 1);
      etiqueta(g, T, f, alfa);
    }
    if (travado && cur.tela === T.id) cursor(g, T);
    T.sec.classList.toggle("ativo", travado && cur.tela === T.id);
  }
  const forca = Number(v("forca"));
  document.querySelector("[data-medidor] i").style.width = `${Math.min(100, empurrao.dist / forca * 100)}%`;
  document.querySelector("[data-numero]").textContent = empurrao.ativo ? `${Math.round(empurrao.dist)} / ${forca}` : travado ? telas[cur.tela].nome : "";
  document.querySelector("[data-dica]").textContent = travado ? "Esc solta o mouse" : "Clique numa tela para usar o mouse nela";
  requestAnimationFrame(quadro);
}
requestAnimationFrame(quadro);

/* ---------------------------------------------------------------- folha de modelos (#folha)
   Todos os modelos lado a lado, parados em fases do empurrão e do estouro, para comparar. */
function folha() {
  const c = document.createElement("canvas"); c.className = "folha"; document.body.append(c);
  const fases = [["começo", 0.15, 0], ["meio", 0.55, 0], ["quase", 0.95, 0], ["estouro", 1, 0.35], ["chegada", 0.6, 0.3]];
  const nomes = Object.fromEntries(VARIANTES.modelo.opcoes);
  function desenhar() {
    const dpr = devicePixelRatio || 1, W = innerWidth, H = innerHeight;
    c.width = W * dpr; c.height = H * dpr;
    const g = c.getContext("2d"); g.scale(dpr, dpr);
    g.fillStyle = "#0b0b0d"; g.fillRect(0, 0, W, H);
    const ms = Object.keys(MODELOS), topo = 26, esq = 90, cw = (W - esq) / fases.length, ch = (H - topo) / ms.length;
    g.fillStyle = "#a8a59d"; g.font = "12px system-ui";
    fases.forEach(([n], i) => g.fillText(n, esq + i * cw + 8, 17));
    ms.forEach((m, j) => {
      g.fillStyle = "#ecebe6"; g.fillText(nomes[m], 8, topo + j * ch + ch / 2);
      fases.forEach(([, t, e], i) => {
        const x = esq + i * cw, y = topo + j * ch;
        g.save(); g.beginPath(); g.rect(x + 3, y + 3, cw - 6, ch - 6); g.clip();
        const fundo = g.createLinearGradient(x, y, x + cw, y + ch); fundo.addColorStop(0, "#3a1d8c"); fundo.addColorStop(1, "#0b1240");
        g.fillStyle = fundo; g.fillRect(x, y, cw, ch);
        const k = (ch - 6) / 300;                 // 300 px lógicos de borda cabem na célula
        g.translate(x + cw - 3, y + 3); g.scale(k, k);
        const f = { borda: "right", a: 150, pres: 1 };
        g.save(); g.transform(-1, 0, 0, 1, 0, 0);
        const chegando = i === 4;
        MODELOS[m](g, f, curvas[v("curva")](t), e, chegando);
        g.restore();
        // cursor parado na borda (no estouro e na chegada, já do lado de dentro)
        g.save(); g.translate(chegando ? -18 : -1, 150); g.scale(1.3, 1.3);
        g.beginPath(); g.moveTo(0, 0); g.lineTo(0, 22); g.lineTo(5.5, 17); g.lineTo(9.5, 26); g.lineTo(13, 24.5); g.lineTo(9, 15.8); g.lineTo(16, 15.8); g.closePath();
        g.fillStyle = "#000"; g.fill(); g.lineWidth = 1.4; g.strokeStyle = "#fff"; g.stroke(); g.restore();
        g.restore();
      });
    });
    if (location.hash === "#folha") requestAnimationFrame(desenhar);
  }
  desenhar();
}
if (location.hash === "#folha") { document.body.classList.add("com-folha"); folha(); }
addEventListener("hashchange", () => location.reload());

// para testes de navegador: põe o mouse numa tela sem o bloqueio do ponteiro e move
window.ponteTeste = {
  entrar(tela, x, y) { Object.assign(cur, { tela, x, y }); travado = true; },
  forcar: (k, valor) => forcadas.set(k, valor), tocar, sons: () => Object.keys(SONS),
  mover, estado: () => ({ ...cur, empurrao: { ...empurrao }, fx: Object.fromEntries(Object.entries(telas).map(([k, T]) => [k, { ...T.fx }])) }),
};
