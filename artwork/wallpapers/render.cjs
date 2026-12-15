// Rebuild the three static backdrops using Node and @napi-rs/canvas 0.1.100.
// The desktop needs only the JPEGs. The same seed preserves the landscape across themes.
const {createCanvas} = require('@napi-rs/canvas');
const {writeFileSync} = require('node:fs');
const {join} = require('node:path');

const palettes = {
  Sunset: ['#2e51a6','#a793d7','#fc9898','#ffc887','#fff8c0','#b6749f','#725899','#423e85','#1f3069','#0d1945','#5084d3'],
  Alpine: ['#0072bc','#55c6e7','#f2efdd','#fff1bb','#ffffee','#82b2c7','#4086af','#196ea3','#105075','#062d4d','#149dac'],
  Midnight: ['#09122f','#213877','#695caa','#f796a5','#f5e1fc','#554d8e','#343777','#222759','#121e46','#080c24','#294d99']
};

function landscape(name, colors) {
  const width = 2560, height = 1440;
  const w = 1200, h = 675, horizon = 402;
  const canvas = createCanvas(width, height);
  const g = canvas.getContext('2d');
  g.scale(width / w, height / h);
  let seed = 415;
  const random = () => (seed = (Math.imul(1664525, seed) + 1013904223) >>> 0) / 4294967296;

  function gradient(top, bottom, stops) {
    const fill = g.createLinearGradient(0, top, 0, bottom);
    for (const [at, index] of stops) fill.addColorStop(at, colors[index]);
    return fill;
  }
  function rect(x, y, dx, dy, color) {
    g.fillStyle = color;
    g.fillRect(x, y, dx, dy);
  }
  function circle(x, y, radius, color) {
    g.fillStyle = color;
    g.beginPath();
    g.arc(x, y, radius, 0, 2 * Math.PI);
    g.fill();
  }

  rect(0, 0, w, horizon + 1, gradient(0, horizon, [[0,0],[.44,1],[.76,2],[1,3]]));
  const sx = 1006, sy = 288;
  const glow = g.createRadialGradient(sx, sy, 19, sx, sy, 325);
  glow.addColorStop(0, colors[4] + 'bf');
  glow.addColorStop(.4, colors[3] + '77');
  glow.addColorStop(1, colors[2] + '00');
  rect(0, 0, w, horizon, glow);
  for (let i = 0; i < 130; i++) {
    const y = random() * 218;
    const x = random() * w;
    const radius = .18 + .67 * random() ** 2;
    circle(x, y, radius, name === 'Midnight' ? '#ffffffbd' : '#ffffff67');
  }
  for (let i = 0; i < 44; i++) {
    const x = random() * w, y = 155 + random() * 224, z = 20 + 170 * random();
    g.beginPath();
    g.moveTo(x - z, y);
    g.quadraticCurveTo(x, y - 3 - random() * 12, x + z, y + 4);
    g.fillStyle = colors[4] + '20';
    g.fill();
  }
  circle(sx, sy, 32, colors[4]);

  rect(0, horizon, w, h - horizon, gradient(horizon, h, [[0,3],[.22,5],[.56,10],[1,8]]));
  for (let i = 0; i < 4900; i++) {
    const a = random(), y = horizon + 280 * a, x = random() * w;
    rect(x, y, random() * a * 63 + 3, random() * .9 + .35, random() > .55 ? '#ffffff24' : colors[8] + '21');
  }
  for (let i = 0; i < 1180; i++) {
    const a = random(), y = horizon + 260 * a;
    const x = sx + (random() + random() + random() - 1.5) * (29 + a * 115);
    g.globalAlpha = (1 - a) * .68;
    rect(x, y, 3 + random() * 25, .8 + random() * 1.6, colors[4]);
  }
  g.globalAlpha = 1;

  function pine(x, y, size, color) {
    g.fillStyle = color;
    g.beginPath();
    g.moveTo(x, y - size);
    for (let i = 1; i < 8; i++) {
      g.lineTo(x - size * i * .02 * (.4 + random() * .8), y - size + i * .15 * size);
      g.lineTo(x - size * i * .012, y - size + (i - .75) * .15 * size);
    }
    g.lineTo(x, y + 3);
    for (let i = 7; i > 0; i--) {
      g.lineTo(x + size * i * .02 * (.4 + random() * .8), y - size + i * .15 * size);
      g.lineTo(x + size * i * .012, y - size + (i - .75) * .15 * size);
    }
    g.fill();
  }

  function ridge(points, base, shade, roughness, trees = 0) {
    const edge = [];
    function segment(x, y, x2, y2, amplitude) {
      if (x2 - x < 1.6) {
        edge.push([x, y]);
        return;
      }
      const mx = (x + x2) / 2, my = (y + y2) / 2 + amplitude * (random() - .5);
      segment(x, y, mx, my, amplitude * .62);
      segment(mx, my, x2, y2, amplitude * .62);
    }
    for (let i = 1; i < points.length; i++) segment(...points[i-1], ...points[i], roughness);
    g.beginPath();
    g.moveTo(points[0][0], base);
    for (const [x, y] of edge) g.lineTo(x, Math.min(base, y));
    g.lineTo(...points.at(-1));
    g.lineTo(points.at(-1)[0], base);
    g.closePath();
    g.fillStyle = gradient(base - 190, base, [[0,shade],[1,shade-1]]);
    g.fill();
    for (const [x, y] of edge) {
      if (y > base) continue;
      if (base > horizon) {
        const reflection = (base - y) * .51;
        rect(x, base, 2, reflection, colors[shade] + '48');
        if (random() < .6) rect(x - random() * 8, base + random() * reflection, 3 + 25 * random(), random() * 2, colors[shade] + '55');
      }
      if (trees && random() < .65) {
        const size = trees * (.12 + random() ** 3) * Math.min(1, (base - y) / 45);
        if (size >= 1) pine(x, y, size, colors[shade]);
      }
    }
  }

  ridge([[0,201],[235,299],[340,264],[632,363],[814,307],[850,338],[888,312],[985,379],[1070,346],[1094,355],[1200,276]],402,6,25);
  ridge([[0,193],[74,236],[111,229],[211,315],[248,297],[375,371],[527,414]],420,7,23,9);
  ridge([[750,405],[865,381],[930,394],[1105,353],[1200,323]],412,7,11,6);
  ridge([[0,283],[49,290],[128,367],[193,373],[310,436],[458,455]],456,8,17,20);
  ridge([[1036,457],[1114,419],[1161,408],[1200,376]],458,8,10,19);
  ridge([[0,363],[45,389],[93,458],[207,506],[243,520],[392,556]],558,9,16,36);
  ridge([[936,680],[1004,626],[1103,606],[1130,584],[1200,546]],685,9,14,39);
  ridge([[0,510],[80,563],[177,594],[241,635],[388,679]],685,9,20,60);
  for (const [x, y, k] of [[85,172,8],[110,182,6],[129,156,10],[160,171,5]]) {
    g.strokeStyle = colors[8];
    g.lineWidth = 1.6;
    g.beginPath();
    g.moveTo(x - k, y - 3);
    g.quadraticCurveTo(x - 3, y - 3, x, y + 2);
    g.quadraticCurveTo(x + 3, y - 4, x + k, y - 4);
    g.stroke();
  }
  g.resetTransform();
  const pixels = g.getImageData(0, 0, width, height);
  for (let j = 0; j < pixels.data.length; j += 4) {
    const noise = (random() - .5) * 8;
    for (let i = 0; i < 3; i++) pixels.data[j + i] += noise;
  }
  g.putImageData(pixels, 0, 0);
  return canvas.toBuffer('image/jpeg', 96);
}

for (const [name, colors] of Object.entries(palettes)) {
  writeFileSync(join(__dirname, name + '.jpg'), landscape(name, colors));
}
