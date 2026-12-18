// Generates the 12 illustrated nail-art cards shared by web and mobile.
// Usage: npm run designs  (from apps/web)
import sharp from 'sharp';
import { mkdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, resolve } from 'node:path';

const __dirname = dirname(fileURLToPath(import.meta.url));
const OUT = resolve(__dirname, '../public/images/designs');
const OUT_MOBILE = resolve(__dirname, '../../mobile/assets/designs');
mkdirSync(OUT, { recursive: true });
mkdirSync(OUT_MOBILE, { recursive: true });

const W = 900;
const H = 1125;
const CX = 450;
const BASE_Y = 742;
const NAIL_X = [-198, -99, 0, 99, 198];
const NAIL_ROT = [-19, -9.5, 0, 9.5, 19];
const ORDER = [0, 4, 1, 3, 2];

const SHAPE_PATH = {
  almond: 'M 0,-304 C 28,-270 48,-202 50,-122 C 51,-70 47,-20 38,10 L -38,10 C -47,-20 -51,-70 -50,-122 C -48,-202 -28,-270 0,-304 Z',
  coffin: 'M -28,-304 L 28,-304 C 39,-244 48,-162 50,-82 C 51,-40 46,-10 38,10 L -38,10 C -46,-10 -51,-40 -50,-82 C -48,-162 -39,-244 -28,-304 Z',
  square: 'M -36,-304 L 36,-304 C 46,-304 49,-297 49,-284 C 51,-184 51,-82 45,-10 L 38,10 L -38,10 L -45,-10 C -51,-82 -51,-184 -49,-284 C -49,-297 -46,-304 -36,-304 Z',
  oval: 'M 0,-302 C 44,-302 55,-238 55,-152 C 55,-52 46,10 0,10 C -46,10 -55,-52 -55,-152 C -55,-238 -44,-302 0,-302 Z',
};

const DESIGNS = [
  {
    id: 'aurora-bloom', title: 'Aurora Bloom', subtitle: 'Orquídea lila & chrome', number: '01',
    bg: ['#F5EBFF', '#FAD4E6'], dark: false, bgDot: '#B58BFF', colors: ['#C7A6FF', '#F79AC8', '#FFF3FB', '#8C5CF6'],
    base: ['#D9C8FF', '#A678FF', '#F6C9FF', '#FDF2FF'], shape: 'almond', accent: 'gold', art: 'bloom',
  },
  {
    id: 'glazed-muse', title: 'Glazed Muse', subtitle: 'Glaseado lechoso & french sutil', number: '02',
    bg: ['#FFF4EF', '#F9DAE0'], dark: false, bgDot: '#EE9FB6', colors: ['#FFE2E4', '#F6B4C4', '#FFFFFF', '#EBC8B8'],
    base: ['#FFF6F0', '#F5D2D7', '#FFEBEE', '#FFFFFF'], shape: 'oval', accent: 'white', art: 'glazed',
  },
  {
    id: 'berry-chrome', title: 'Berry Chrome', subtitle: 'Ojo de gato magenta', number: '03',
    bg: ['#190820', '#4A103F'], dark: true, bgDot: '#FF3EA5', colors: ['#7A1B55', '#FF3EA5', '#B23AFF', '#2B0A24'],
    base: ['#26081F', '#7C1A5C', '#E23A93', '#FF9AD5'], shape: 'coffin', accent: 'pink', art: 'cateye',
  },
  {
    id: 'mariposa-lila', title: 'Mariposa Lila', subtitle: 'Mariposas & cristales', number: '04',
    bg: ['#F2E9FF', '#FAD2E8'], dark: false, bgDot: '#C09BFF', colors: ['#D8C4FF', '#FF9AC8', '#FFD36E', '#FFF6FB'],
    base: ['#EDE2FF', '#C7A8FF', '#FBD8FF', '#FFF0F8'], shape: 'almond', accent: 'gold', art: 'butterfly',
  },
  {
    id: 'cafe-tortuga', title: 'Café Tortuga', subtitle: 'Tortuga & acento oro', number: '05',
    bg: ['#F8ECE2', '#E8CBB6'], dark: false, bgDot: '#B9784A', colors: ['#4B2A1E', '#B9784A', '#E4B98C', '#E9C46A'],
    base: ['#EAC4A2', '#C08556', '#6B3E2B', '#F4DAC4'], shape: 'square', accent: 'gold', art: 'tortoise',
  },
  {
    id: 'blanc-de-lune', title: 'Blanc de Lune', subtitle: 'Novia perla & cristal', number: '06',
    bg: ['#FFF9F5', '#F1E2E6'], dark: false, bgDot: '#E7BCC5', colors: ['#FFF8F3', '#F2D7D9', '#E8D9FF', '#E8C27A'],
    base: ['#FFFDF9', '#F3DEDD', '#E9DCFF', '#FFFFFF'], shape: 'almond', accent: 'white', art: 'lune',
  },
  {
    id: 'solar-coral', title: 'Solar Coral', subtitle: 'Coral & flor de mango', number: '07',
    bg: ['#FFF0E4', '#FFCFBA'], dark: false, bgDot: '#FF8B6E', colors: ['#FF6B57', '#FFB347', '#FFE3A3', '#FF9FB2'],
    base: ['#FF7660', '#FF9B7B', '#FFC36B', '#FF8E72'], shape: 'square', accent: 'yellow', art: 'solar',
  },
  {
    id: 'jardin-secreto', title: 'Jardín Secreto', subtitle: 'Hojas tropicales & lila', number: '08',
    bg: ['#EEE5FF', '#FBD5E8'], dark: false, bgDot: '#B48BFF', colors: ['#B78CFF', '#FF74B7', '#37C9A8', '#F9E8FF'],
    base: ['#CFB0FF', '#A67BFF', '#FF86BE', '#F7C6E6'], shape: 'oval', accent: 'mint', art: 'jardin',
  },
  {
    id: 'noir-or', title: 'Noir & Or', subtitle: 'Brillo espejo & línea dorada', number: '09',
    bg: ['#17121B', '#352534'], dark: true, bgDot: '#E9C46A', colors: ['#17121B', '#3A2B40', '#E9C46A', '#FFF1CC'],
    base: ['#151018', '#2B2032', '#493858', '#19131F'], shape: 'coffin', accent: 'gold', art: 'noir',
  },
  {
    id: 'brisa-nude', title: 'Brisa Nude', subtitle: 'French cremoso de pies', number: '10',
    bg: ['#FFF5ED', '#F2D9CB'], dark: false, bgDot: '#E3B59C', colors: ['#F3D4C4', '#FFEDE3', '#FFFFFF', '#E7B79C'],
    base: ['#FFEEE2', '#F2CBB5', '#F9DACB', '#FBE4D8'], shape: 'oval', accent: 'white', art: 'brisa',
  },
  {
    id: 'candy-pop', title: 'Candy Pop', subtitle: 'Mármol vibrante & glitter', number: '11',
    bg: ['#FFF0F6', '#DDF7F4'], dark: false, bgDot: '#FF7FB5', colors: ['#FF5FA2', '#3DD6D0', '#FFD447', '#8B5CF6'],
    base: ['#FF6FAE', '#3AD7CF', '#FFD447', '#9B7BFF'], shape: 'coffin', accent: 'pink', art: 'candy',
  },
  {
    id: 'luna-berry', title: 'Luna Berry', subtitle: 'Berry estrellado & oro', number: '12',
    bg: ['#220B20', '#4C153F'], dark: true, bgDot: '#E24A9E', colors: ['#5B1647', '#C0267A', '#FF86C8', '#F6D27A'],
    base: ['#3B0E32', '#861B60', '#DA4599', '#FF97CF'], shape: 'oval', accent: 'gold', art: 'luna',
  },
];

function rng(seed) {
  let s = seed >>> 0;
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 4294967296;
  };
}

function star(cx, cy, r, fill, opacity = 1) {
  const q = r * 0.28;
  return `<path d="M ${cx} ${cy - r} Q ${cx + q} ${cy - q} ${cx + r} ${cy} Q ${cx + q} ${cy + q} ${cx} ${cy + r} Q ${cx - q} ${cy + q} ${cx - r} ${cy} Q ${cx - q} ${cy - q} ${cx} ${cy - r} Z" fill="${fill}" opacity="${opacity}"/>`;
}

function flower(cx, cy, r, petal, center, petals = 5, rot = 0, opacity = 1) {
  let out = `<g transform="translate(${cx} ${cy}) rotate(${rot})" opacity="${opacity}">`;
  for (let p = 0; p < petals; p++) {
    out += `<ellipse cx="0" cy="${-r * 0.62}" rx="${r * 0.36}" ry="${r * 0.68}" fill="${petal}" transform="rotate(${(360 / petals) * p})"/>`;
  }
  out += `<circle r="${r * 0.24}" fill="${center}"/></g>`;
  return out;
}

function leaf(cx, cy, scale, rot, fill, vein = '#ffffff') {
  return `<g transform="translate(${cx} ${cy}) rotate(${rot}) scale(${scale})">
    <path d="M0,0 C 20,-30 58,-30 86,0 C 58,30 20,30 0,0 Z" fill="${fill}"/>
    <path d="M6,0 C 28,-6 54,-5 80,0" stroke="${vein}" stroke-opacity=".45" stroke-width="3" fill="none" stroke-linecap="round"/>
  </g>`;
}

function butterfly(cx, cy, scale, rot, color, accent) {
  return `<g transform="translate(${cx} ${cy}) rotate(${rot}) scale(${scale})">
    <ellipse cx="-22" cy="-14" rx="24" ry="17" fill="${color}" transform="rotate(-28 -22 -14)"/>
    <ellipse cx="22" cy="-14" rx="24" ry="17" fill="${color}" transform="rotate(28 22 -14)"/>
    <ellipse cx="-17" cy="14" rx="17" ry="12" fill="${accent}" transform="rotate(24 -17 14)"/>
    <ellipse cx="17" cy="14" rx="17" ry="12" fill="${accent}" transform="rotate(-24 17 14)"/>
    <circle cx="-22" cy="-15" r="5" fill="#fff" opacity=".55"/><circle cx="22" cy="-15" r="5" fill="#fff" opacity=".55"/>
    <rect x="-3" y="-24" width="6" height="48" rx="3" fill="#4B2A55"/>
    <path d="M -2,-24 Q -10,-36 -16,-38 M 2,-24 Q 10,-36 16,-38" stroke="#4B2A55" stroke-width="2.4" fill="none" stroke-linecap="round"/>
  </g>`;
}

function crescent(cx, cy, r, fill) {
  return `<path d="M ${cx + r * 0.15} ${cy - r} A ${r} ${r} 0 1 0 ${cx + r * 0.55} ${cy + r * 0.82} A ${r * 0.82} ${r * 0.82} 0 1 1 ${cx + r * 0.15} ${cy - r} Z" fill="${fill}"/>`;
}

function nailOverlay(d, i) {
  const { id, art } = d;
  const c = d.colors;
  const gold = '#E8BD6B';
  const clip = `clip-${id}-${i}`;
  const r = rng((id.length * 977 + i * 131 + 17) >>> 0);
  const addGlitter = (count, colors, yMin = -290, yMax = -5) => {
    let g = '';
    for (let k = 0; k < count; k++) {
      const x = -48 + r() * 96;
      const y = yMin + r() * (yMax - yMin);
      const rad = 1.2 + r() * 2.4;
      const col = colors[Math.floor(r() * colors.length)];
      g += `<circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="${rad.toFixed(1)}" fill="${col}" opacity="${(0.45 + r() * 0.5).toFixed(2)}"/>`;
    }
    return `<g clip-path="url(#${clip})">${g}</g>`;
  };
  const chromeBand = (color = '#ffffff', op = 0.55) =>
    `<g clip-path="url(#${clip})"><rect x="-75" y="-330" width="150" height="360" fill="url(#${id}-${i}-sheen)" opacity="${op}"/><path d="M -40,-280 C -28,-240 -34,-140 -38,-70" stroke="${color}" stroke-width="9" stroke-linecap="round" fill="none" opacity="${op}"/></g>`;
  const frenchTip = (color, curve = -238) =>
    `<g clip-path="url(#${clip})"><path d="M -70,-320 L 70,-320 L 70,${curve} C 30,${curve - 14} -30,${curve - 14} -70,${curve + 6} Z" fill="${color}"/></g>`;
  const bandAcross = (y, height, color, op = 0.9) =>
    `<g clip-path="url(#${clip})"><rect x="-70" y="${y}" width="140" height="${height}" fill="${color}" opacity="${op}"/></g>`;

  let out = '';
  switch (art) {
    case 'bloom':
      if (i % 2 === 0) {
        out += `<g clip-path="url(#${clip})">
          ${leaf(-6, 20, 0.72, -118, '#7CC7AE')}${leaf(20, -40, 0.62, -38, '#A8DDC7')}
          ${flower(-8, -92, 54 - i * 2, i === 2 ? '#FFEAF7' : '#F2B7E8', gold, 5, 12 + i * 14)}
          ${flower(26, -34, 32, '#C7A4FF', '#FFE08A', 5, 30)}
          ${flower(-30, -160, 24, '#FFF2FB', gold, 4, 0)}
          <circle cx="-26" cy="-96" r="4" fill="#fff" opacity=".8"/><circle cx="18" cy="-110" r="3" fill="#fff" opacity=".7"/>
        </g>`;
        out += addGlitter(10, ['#FFF6D8', gold, '#FFFFFF'], -260, -30);
      } else {
        out += chromeBand('#FFFFFF', 0.62);
        out += addGlitter(14, ['#FFFFFF', '#FFE6FA', gold], -280, -20);
      }
      break;
    case 'glazed':
      out += frenchTip(i === 4 ? '#F7C7D6' : '#FFFFFF', -236);
      out += `<g clip-path="url(#${clip})"><path d="M -42,-272 C -24,-225 -32,-150 -38,-86" stroke="#FFFFFF" stroke-width="14" stroke-linecap="round" fill="none" opacity=".7"/>
        <ellipse cx="14" cy="-150" rx="24" ry="70" fill="url(#${id}-${i}-glaze)" opacity=".55"/></g>`;
      if (i === 1 || i === 3) {
        out += `<g clip-path="url(#${clip})"><circle cx="0" cy="-120" r="6" fill="#fff" opacity=".85"/><circle cx="-22" cy="-176" r="3.5" fill="#fff" opacity=".8"/><circle cx="20" cy="-58" r="3" fill="#fff" opacity=".8"/></g>`;
      }
      break;
    case 'cateye':
      if (i === 4) {
        out += `<g clip-path="url(#${clip})"><rect x="-70" y="-320" width="140" height="360" fill="url(#${id}-${i}-glitterg)"/></g>`;
        out += addGlitter(46, ['#FFD1EC', '#FFFFFF', '#FF8AD0'], -295, -10);
      } else {
        out += `<g clip-path="url(#${clip})"><rect x="-80" y="-330" width="160" height="360" fill="url(#${id}-${i}-cateye)" transform="rotate(${i % 2 === 0 ? 24 : -22} 0 -140)"/></g>`;
        out += `<g clip-path="url(#${clip})"><path d="M -38,-282 C -26,-232 -34,-142 -38,-72" stroke="#FFE3F7" stroke-width="7" stroke-linecap="round" fill="none" opacity=".55"/></g>`;
        out += addGlitter(8, ['#FFD1EC', '#FFFFFF'], -270, -40);
      }
      break;
    case 'butterfly':
      if (i === 4) {
        out += `<g clip-path="url(#${clip})">
          <path d="M -52,-244 C -20,-262 22,-254 52,-228" stroke="${gold}" stroke-width="6" fill="none" stroke-linecap="round" opacity=".9"/>
          ${star(0, -150, 20, '#fff', 0.95)}${star(20, -86, 10, gold, 0.9)}${star(-22, -62, 8, '#fff', 0.85)}
        </g>`;
      } else {
        out += `<g clip-path="url(#${clip})">
          ${butterfly(i === 2 ? 0 : (i < 2 ? -12 : 12), -160, i === 2 ? 1.25 : 0.86, i === 2 ? -6 : (i < 2 ? -16 : 16), i % 2 === 0 ? '#9B6BFF' : '#F48FC2', '#FFE08A')}
          ${i === 2 ? star(0, -52, 13, gold) : ''}
        </g>`;
        out += addGlitter(12, ['#FFFFFF', '#FFE9A8', gold], -270, -20);
      }
      break;
    case 'tortoise':
      if (i === 2) {
        out += `<g clip-path="url(#${clip})"><rect x="-70" y="-330" width="140" height="360" fill="url(#${id}-gold)"/><path d="M -40,-280 C -28,-230 -34,-140 -38,-74" stroke="#FFF6DC" stroke-width="8" stroke-linecap="round" fill="none" opacity=".65"/></g>`;
      } else {
        let blobs = '';
        for (let k = 0; k < 7; k++) {
          const bx = -38 + r() * 76;
          const by = -275 + r() * 250;
          const rx = 13 + r() * 18;
          const ry = 9 + r() * 14;
          const fill = ['#5B3322', '#8B5636', '#D39A62', '#4A2A1D'][Math.floor(r() * 4)];
          blobs += `<ellipse cx="${bx.toFixed(1)}" cy="${by.toFixed(1)}" rx="${rx.toFixed(1)}" ry="${ry.toFixed(1)}" fill="${fill}" opacity=".82" transform="rotate(${(r() * 90 - 45).toFixed(0)} ${bx.toFixed(1)} ${by.toFixed(1)})"/>`;
        }
        out += `<g clip-path="url(#${clip})">${blobs}<path d="M -38,-282 C -26,-232 -34,-142 -38,-72" stroke="#FFF2E0" stroke-width="8" stroke-linecap="round" fill="none" opacity=".5"/></g>`;
      }
      break;
    case 'lune':
      out += frenchTip(i % 2 === 0 ? '#FFFFFF' : '#E9D9FF', -228);
      if (i === 2) {
        out += `<g clip-path="url(#${clip})">
          <path d="M -48,-188 C -16,-204 16,-204 48,-188" stroke="${gold}" stroke-width="5" fill="none" stroke-linecap="round" opacity=".85"/>
          ${star(0, -128, 18, '#FFFFFF', 0.95)}${star(18, -66, 8, gold, 0.95)}
          ${flower(0, -244, 17, '#FFFFFF', gold, 5, 0)}
        </g>`;
      }
      out += addGlitter(10, ['#FFFFFF', '#FFE9AE', gold], -250, -30);
      out += `<g clip-path="url(#${clip})"><path d="M -38,-280 C -26,-232 -34,-142 -38,-74" stroke="#FFFFFF" stroke-width="8" stroke-linecap="round" fill="none" opacity=".65"/></g>`;
      break;
    case 'solar':
      out += `<g clip-path="url(#${clip})"><rect x="-80" y="-330" width="160" height="360" fill="url(#${id}-${i}-gloss)" opacity=".55"/></g>`;
      if (i === 2) {
        out += `<g clip-path="url(#${clip})">${flower(2, -170, 48, '#FFF5DC', '#FFB347', 6, 10)}${flower(-10, -66, 20, '#FFE4B8', '#FF8E72', 5, 25)}</g>`;
      } else if (i === 3) {
        out += `<g clip-path="url(#${clip})">${flower(0, -230, 20, '#FFF3E0', '#FFC857', 5, 0)}${star(6, -98, 12, '#FFF3D0', 0.9)}</g>`;
      }
      out += `<g clip-path="url(#${clip})"><path d="M -38,-280 C -26,-232 -34,-142 -38,-74" stroke="#FFFFFF" stroke-width="9" stroke-linecap="round" fill="none" opacity=".55"/></g>`;
      out += addGlitter(12, ['#FFF0C9', '#FFFFFF'], -270, -30);
      break;
    case 'jardin':
      if (i === 2) {
        out += `<g clip-path="url(#${clip})">
          ${leaf(2, 40, 0.78, -128, '#2FBF9F')}${leaf(-4, -24, 0.78, -48, '#53D4B7')}${leaf(12, -112, 0.7, -78, '#239F86')}
          ${flower(18, -208, 28, '#FFEAF7', '#FFC857', 5, 10)}
        </g>`;
      } else {
        let leaves = '';
        for (let k = 0; k < 3; k++) {
          const ly = -70 - k * 72 + (i % 2) * 26;
          leaves += leaf(-8 + (k % 2) * 12, ly, 0.62, k % 2 === 0 ? -54 : -124, k % 2 === 0 ? '#2FBF9F' : '#6ADBC3');
        }
        out += `<g clip-path="url(#${clip})">${leaves}${flower(i % 2 === 0 ? 10 : -6, -150 + (i % 2) * 34, 24, '#FFF0FA', '#FFD36E', 5, 15)}</g>`;
      }
      out += addGlitter(10, ['#FFFFFF', '#FFE9AE'], -270, -20);
      out += `<g clip-path="url(#${clip})"><path d="M -38,-280 C -26,-232 -34,-142 -38,-74" stroke="#FFFFFF" stroke-width="7" stroke-linecap="round" fill="none" opacity=".4"/></g>`;
      break;
    case 'noir':
      if (i === 2) {
        out += `<g clip-path="url(#${clip})">${bandAcross(-304, 66, 'url(#gold)')}<rect x="-42" y="-226" width="84" height="5" fill="${gold}" opacity=".9"/><path d="M -40,-78 L 28,-92 L 44,-72" stroke="${gold}" stroke-width="5" fill="none" opacity=".85"/></g>`;
      }
      out += `<g clip-path="url(#${clip})"><rect x="-80" y="-330" width="160" height="360" fill="url(#${id}-${i}-sheen)" opacity=".5"/><path d="M -38,-280 C -26,-232 -34,-142 -38,-74" stroke="#F4E8FF" stroke-width="8" stroke-linecap="round" fill="none" opacity=".45"/></g>`;
      out += addGlitter(9, ['#F6D27A', '#FFF1CC'], -250, -40);
      break;
    case 'brisa':
      out += frenchTip(i === 4 ? gold : '#FFFFFF', -232);
      out += `<g clip-path="url(#${clip})"><rect x="-80" y="-330" width="160" height="360" fill="url(#${id}-${i}-gloss)" opacity=".5"/><path d="M -38,-280 C -26,-232 -34,-142 -38,-74" stroke="#FFFFFF" stroke-width="8" stroke-linecap="round" fill="none" opacity=".6"/></g>`;
      if (i === 2) out += `<g clip-path="url(#${clip})"><circle cx="0" cy="-150" r="6" fill="${gold}"/><circle cx="0" cy="-150" r="11" fill="none" stroke="${gold}" stroke-width="1.6" opacity=".7"/></g>`;
      break;
    case 'candy': {
      const cols = ['#FFF3FA', '#FFFFFF', '#2ED3C6', '#FFD447'];
      let swirls = '';
      for (let k = 0; k < 4; k++) {
        const y = -270 + k * 68 + (i % 2) * 18;
        swirls += `<path d="M -60,${y} C -26,${y - 36} 10,${y + 34} 60,${y - 8}" stroke="${cols[(k + i) % cols.length]}" stroke-width="${14 - k * 2}" fill="none" stroke-linecap="round" opacity=".9"/>`;
      }
      out += `<g clip-path="url(#${clip})">${swirls}</g>`;
      out += addGlitter(18, ['#FFFFFF', '#FFE27A'], -280, -20);
      out += `<g clip-path="url(#${clip})"><path d="M -38,-280 C -26,-232 -34,-142 -38,-74" stroke="#FFFFFF" stroke-width="8" stroke-linecap="round" fill="none" opacity=".65"/></g>`;
      break;
    }
    case 'luna':
      out += `<g clip-path="url(#${clip})"><rect x="-80" y="-330" width="160" height="360" fill="url(#${id}-${i}-cateye)" opacity=".85" transform="rotate(${i % 2 === 0 ? 22 : -20} 0 -140)"/></g>`;
      if (i === 2) {
        out += `<g clip-path="url(#${clip})">${crescent(0, -160, 42, '#F6D27A')}${star(26, -228, 14, '#FFF3D0')}${star(-26, -80, 10, '#FFE3F4')}${star(22, -46, 7, '#F6D27A')}</g>`;
      } else if (i === 0 || i === 4) {
        out += `<g clip-path="url(#${clip})">${star(8, -190, 15, '#F6D27A', 0.95)}${star(-16, -96, 8, '#FFE3F4', 0.9)}</g>`;
      }
      out += addGlitter(14, ['#FFE3F4', '#F6D27A', '#FFFFFF'], -280, -20);
      out += `<g clip-path="url(#${clip})"><path d="M -38,-280 C -26,-232 -34,-142 -38,-74" stroke="#FFE3F4" stroke-width="7" stroke-linecap="round" fill="none" opacity=".5"/></g>`;
      break;
  }
  return out;
}

function buildSvg(d, index) {
  const { id, dark } = d;
  const ink = dark ? '#FFF6FB' : '#2A1720';
  const soft = dark ? 'rgba(255,246,251,.68)' : 'rgba(42,23,32,.64)';
  const shape = SHAPE_PATH[d.shape];

  // background defs + decorations
  let defs = `
    <linearGradient id="${id}-bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="${d.bg[0]}"/><stop offset="1" stop-color="${d.bg[1]}"/>
    </linearGradient>
    <radialGradient id="${id}-b1" cx=".5" cy=".5" r=".5">
      <stop offset="0" stop-color="${d.bgDot}" stop-opacity=".55"/><stop offset="1" stop-color="${d.bgDot}" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="${id}-b2" cx=".5" cy=".5" r=".5">
      <stop offset="0" stop-color="${d.colors[2]}" stop-opacity=".5"/><stop offset="1" stop-color="${d.colors[2]}" stop-opacity="0"/>
    </radialGradient>
    <pattern id="${id}-dots" width="18" height="18" patternUnits="userSpaceOnUse">
      <circle cx="3" cy="3" r="1.7" fill="${d.bgDot}" opacity="${dark ? 0.34 : 0.3}"/>
    </pattern>
    <pattern id="${id}-grid" width="36" height="36" patternUnits="userSpaceOnUse">
      <path d="M 36 0 L 0 0 0 36" fill="none" stroke="${d.bgDot}" stroke-opacity=".16" stroke-width="1"/>
    </pattern>
    <linearGradient id="gold" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0" stop-color="#FFF0C2"/><stop offset=".45" stop-color="#E8BD6B"/><stop offset="1" stop-color="#B77B36"/>
    </linearGradient>
    <filter id="${id}-shadow" x="-60%" y="-30%" width="220%" height="170%">
      <feDropShadow dx="0" dy="16" stdDeviation="16" flood-color="${dark ? '#000000' : '#7A2E55'}" flood-opacity="${dark ? 0.45 : 0.22}"/>
    </filter>
  `;

  let nailDefs = '';
  for (let i = 0; i < 5; i++) {
    const b = d.base;
    nailDefs += `
      <clipPath id="clip-${id}-${i}"><path d="${shape}"/></clipPath>
      <linearGradient id="${id}-${i}-base" x1="0.1" y1="0" x2="0.85" y2="1">
        <stop offset="0" stop-color="${b[(i + 0) % b.length]}"/>
        <stop offset=".42" stop-color="${b[(i + 1) % b.length]}"/>
        <stop offset=".74" stop-color="${b[(i + 2) % b.length]}"/>
        <stop offset="1" stop-color="${b[(i + 3) % b.length]}"/>
      </linearGradient>
      <linearGradient id="${id}-${i}-sheen" x1="0" y1="0" x2="1" y2=".2">
        <stop offset="0" stop-color="#FFFFFF" stop-opacity="0"/>
        <stop offset=".28" stop-color="#FFFFFF" stop-opacity=".2"/>
        <stop offset=".45" stop-color="#FFFFFF" stop-opacity=".95"/>
        <stop offset=".55" stop-color="#FFFFFF" stop-opacity=".15"/>
        <stop offset=".78" stop-color="#FFFFFF" stop-opacity=".6"/>
        <stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
      </linearGradient>
      <linearGradient id="${id}-${i}-cateye" x1="0" y1="0" x2="1" y2="0">
        <stop offset="0" stop-color="#FFFFFF" stop-opacity="0"/>
        <stop offset=".36" stop-color="#FFFFFF" stop-opacity=".08"/>
        <stop offset=".5" stop-color="#FFD6F2" stop-opacity=".92"/>
        <stop offset=".62" stop-color="#FFFFFF" stop-opacity=".14"/>
        <stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
      </linearGradient>
      <radialGradient id="${id}-${i}-glaze" cx=".5" cy=".35" r=".7">
        <stop offset="0" stop-color="#FFFFFF" stop-opacity=".95"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
      </radialGradient>
      <radialGradient id="${id}-${i}-glitterg" cx=".42" cy=".3" r=".85">
        <stop offset="0" stop-color="#FFD1EC"/><stop offset=".45" stop-color="#C22E8A"/><stop offset="1" stop-color="#430E34"/>
      </radialGradient>
      <radialGradient id="${id}-${i}-gloss" cx=".35" cy=".22" r=".9">
        <stop offset="0" stop-color="#FFFFFF" stop-opacity=".9"/><stop offset=".5" stop-color="#FFFFFF" stop-opacity=".12"/><stop offset="1" stop-color="#000000" stop-opacity=".12"/>
      </radialGradient>
      <linearGradient id="${id}-gold" x1="0" y1="0" x2=".8" y2="1">
        <stop offset="0" stop-color="#FFF3C9"/><stop offset=".35" stop-color="#E8BD6B"/><stop offset=".65" stop-color="#B77B36"/><stop offset="1" stop-color="#F6D48C"/>
      </linearGradient>
    `;
  }
  defs += nailDefs;

  let nails = '';
  for (const i of ORDER) {
    const x = CX + NAIL_X[i];
    const rot = NAIL_ROT[i];
    nails += `<g transform="translate(${x} ${BASE_Y}) rotate(${rot})" filter="url(#${id}-shadow)">
      <path d="${shape}" fill="url(#${id}-${i}-base)"/>
      ${nailOverlay(d, i)}
      <path d="${shape}" fill="none" stroke="${dark ? 'rgba(255,255,255,.32)' : 'rgba(255,255,255,.7)'}" stroke-width="2.5"/>
    </g>`;
  }

  // petal / sparkle decorations around the fan
  const decor = `
    <g opacity="${dark ? 0.85 : 0.9}">
      ${star(118, 242, 17, '#FFFFFF', 0.8)}${star(790, 332, 13, '#FFFFFF', 0.85)}${star(108, 742, 11, d.colors[2], 0.9)}${star(796, 706, 16, d.colors[2], 0.85)}
      <path d="M 62 520 C 130 430 150 360 142 270" stroke="${d.bgDot}" stroke-width="3" fill="none" opacity=".5" stroke-linecap="round"/>
      <path d="M 838 560 C 790 480 770 410 776 336" stroke="${d.bgDot}" stroke-width="3" fill="none" opacity=".5" stroke-linecap="round"/>
    </g>`;

  return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">
    <defs>${defs}</defs>
    <rect width="${W}" height="${H}" fill="url(#${id}-bg)"/>
    <rect width="${W}" height="${H}" fill="url(#${id}-grid)" opacity=".55"/>
    <circle cx="140" cy="170" r="360" fill="url(#${id}-b1)"/>
    <circle cx="790" cy="820" r="350" fill="url(#${id}-b2)"/>
    <circle cx="760" cy="120" r="240" fill="url(#${id}-b1)" opacity=".8"/>
    <rect x="520" y="150" width="380" height="620" fill="url(#${id}-dots)" opacity=".55" transform="rotate(8 520 150)"/>
    <circle cx="450" cy="520" r="332" fill="none" stroke="${dark ? 'rgba(255,255,255,.12)' : 'rgba(255,255,255,.65)'}" stroke-width="2"/>
    <circle cx="450" cy="520" r="392" fill="none" stroke="${d.bgDot}" stroke-opacity=".28" stroke-width="2" stroke-dasharray="3 14" stroke-linecap="round"/>
    <ellipse cx="450" cy="752" rx="320" ry="34" fill="${dark ? '#000000' : '#7C355B'}" opacity="${dark ? 0.28 : 0.1}"/>
    ${decor}
    ${nails}
    <!-- header -->
    <text x="58" y="72" font-family="Manrope, Arial, sans-serif" font-size="17" font-weight="700" letter-spacing="4.2" fill="${ink}">LADY'S SPA</text>
    <text x="842" y="72" text-anchor="end" font-family="Manrope, Arial, sans-serif" font-size="14" font-weight="600" letter-spacing="2.4" fill="${soft}">STYLE FINDER · N° ${d.number}</text>
    <line x1="58" y1="96" x2="842" y2="96" stroke="${dark ? 'rgba(255,255,255,.2)' : 'rgba(42,23,32,.14)'}" stroke-width="1.5"/>
    <!-- footer -->
    <text x="58" y="900" font-family="'Cormorant Garamond', Georgia, serif" font-size="76" font-weight="500" letter-spacing="-1.5" fill="${ink}">${d.title.replace(/&/g, '&amp;')}</text>
    <text x="60" y="946" font-family="Manrope, Arial, sans-serif" font-size="23" font-weight="500" fill="${soft}">${d.subtitle.replace(/&/g, '&amp;')}</text>
    <g transform="translate(60 1004)">
      ${d.colors.map((c, k) => `<circle cx="${k * 36}" cy="0" r="14" fill="${c}" stroke="${dark ? 'rgba(255,255,255,.55)' : 'rgba(42,23,32,.18)'}" stroke-width="2"/>`).join('')}
      <text x="${d.colors.length * 36 + 16}" y="7" font-family="Manrope, Arial, sans-serif" font-size="15" font-weight="700" letter-spacing="2.6" fill="${soft}">LOOK ${d.number} / 12</text>
    </g>
    <rect x="22" y="22" width="${W - 44}" height="${H - 44}" rx="34" fill="none" stroke="${dark ? 'rgba(255,255,255,.16)' : 'rgba(255,255,255,.7)'}" stroke-width="2"/>
  </svg>`;
}

let ok = 0;
for (let i = 0; i < DESIGNS.length; i++) {
  const d = DESIGNS[i];
  const svg = buildSvg(d, i);
  const svgPath = resolve(OUT, `${d.id}.svg`);
  const pngPath = resolve(OUT, `${d.id}.png`);
  const { writeFileSync } = await import('node:fs');
  writeFileSync(svgPath, svg);
  await sharp(Buffer.from(svg)).png({ compressionLevel: 9 }).toFile(pngPath);
  await sharp(Buffer.from(svg)).png({ compressionLevel: 9 }).toFile(resolve(OUT_MOBILE, `${d.id}.png`));
  // small thumbnail for gallery / quiz
  await sharp(Buffer.from(svg)).resize(450, 563).webp({ quality: 86 }).toFile(resolve(OUT, `${d.id}.webp`));
  ok++;
  console.log('rendered', d.id);
}
console.log(`Done: ${ok} design cards.`);
