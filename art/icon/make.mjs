// Dark liquid-glass app icon generator: writes 1024x1024 SVGs next to this file.
// Copy into the project (art/variations/make.mjs), replace the VARIANTS section, then:
//   bun art/variations/make.mjs && bash ~/.claude/skills/svg-app-icon/scripts/render.sh art/variations
// The KIT section is the recipe that worked (EMOM timer icon, 2026-11-13); keep its numbers
// unless a render shows a problem.
import { writeFileSync } from "node:fs";
const out = new URL(".", import.meta.url).pathname;

// ───────────────────────── KIT ─────────────────────────
// Coordinates: 1024 canvas, centre 512,512. Keep the mark inside ~150..874 (iOS rounds the
// corners and the home screen shrinks it; anything near the edge gets cut or feels cramped).

// Lightning bolt, tuned once after review (taller, sharper than the first draft).

const BOLT = "M594 118 L288 592 L484 592 L428 906 L736 416 L542 416 Z";
const scaleBolt = (s, cx = 512, cy = 512, dx = 0, dy = 0) =>
  `<path d="${BOLT}" transform="translate(${cx + dx} ${cy + dy}) scale(${s}) translate(-513 -512)"/>`;

const ring = (cx, cy, r1, r2) =>
  `<path fill-rule="evenodd" d="M${cx - r2} ${cy} a${r2} ${r2} 0 1 0 ${2 * r2} 0 a${r2} ${r2} 0 1 0 ${-2 * r2} 0 Z M${cx - r1} ${cy} a${r1} ${r1} 0 1 1 ${2 * r1} 0 a${r1} ${r1} 0 1 1 ${-2 * r1} 0 Z"/>`;

const pt = (cx, cy, r, deg) => {
  const a = ((deg - 90) * Math.PI) / 180;
  return [cx + r * Math.cos(a), cy + r * Math.sin(a)].map((n) => n.toFixed(1));
};
// annular arc from a0 to a1 degrees (0 = 12 o'clock, clockwise), rounded caps
const arc = (cx, cy, r, w, a0, a1) => {
  const [x0, y0] = pt(cx, cy, r, a0), [x1, y1] = pt(cx, cy, r, a1);
  const big = a1 - a0 > 180 ? 1 : 0;
  return `<path d="M${x0} ${y0} A${r} ${r} 0 ${big} 1 ${x1} ${y1}" fill="none" stroke-width="${w}" stroke-linecap="round"/>`;
};

const bg = (id, glow = "#ffffff", glowOpacity = 0.10) => `
  <radialGradient id="${id}-bg" cx="0.5" cy="0.28" r="0.85">
    <stop offset="0" stop-color="#2a2a2e"/><stop offset="0.55" stop-color="#0d0d0f"/><stop offset="1" stop-color="#000"/>
  </radialGradient>
  <radialGradient id="${id}-amb" cx="0.5" cy="0.5" r="0.5">
    <stop offset="0" stop-color="${glow}" stop-opacity="${glowOpacity}"/><stop offset="1" stop-color="${glow}" stop-opacity="0"/>
  </radialGradient>`;
const bgRect = (id) => `<rect width="1024" height="1024" fill="url(#${id}-bg)"/>
  <circle cx="512" cy="540" r="470" fill="url(#${id}-amb)"/>`;

// A liquid-glass body for any shape markup (without fill attributes).
function glass(id, shape, { tint = "#ffffff", body = 0.16, rim = 1, spec = 0.42, shadow = true } = {}) {
  const defs = `
  <clipPath id="${id}-clip">${shape}</clipPath>
  <linearGradient id="${id}-fill" x1="0" y1="0" x2="0.3" y2="1">
    <stop offset="0" stop-color="${tint}" stop-opacity="${body + 0.10}"/>
    <stop offset="0.45" stop-color="${tint}" stop-opacity="${body * 0.12}"/>
    <stop offset="1" stop-color="${tint}" stop-opacity="${body * 0.6}"/>
  </linearGradient>
  <linearGradient id="${id}-rim" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#fff" stop-opacity="${rim}"/>
    <stop offset="0.35" stop-color="#fff" stop-opacity="${rim * 0.25}"/>
    <stop offset="0.6" stop-color="#fff" stop-opacity="${rim * 0.06}"/>
    <stop offset="1" stop-color="#fff" stop-opacity="${rim * 0.7}"/>
  </linearGradient>
  <filter id="${id}-b8" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="8"/></filter>
  <filter id="${id}-b22" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="22"/></filter>
  <filter id="${id}-drop" x="-30%" y="-30%" width="160%" height="170%">
    <feGaussianBlur in="SourceAlpha" stdDeviation="26"/><feOffset dy="30"/>
    <feComponentTransfer><feFuncA type="linear" slope="0.75"/></feComponentTransfer>
    <feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge>
  </filter>`;
  const body_ = `
  <g ${shadow ? `filter="url(#${id}-drop)"` : ""}><g fill="url(#${id}-fill)">${shape}</g></g>
  <g clip-path="url(#${id}-clip)">
    <g fill="none" stroke="#000" stroke-opacity="0.55" stroke-width="44" filter="url(#${id}-b22)" transform="translate(0 14)">${shape}</g>
    <g fill="none" stroke="#fff" stroke-opacity="0.7" stroke-width="18" filter="url(#${id}-b8)" transform="translate(-3 5)">${shape}</g>
    <g fill="none" stroke="#fff" stroke-opacity="0.35" stroke-width="10" filter="url(#${id}-b8)" transform="translate(4 -8)">${shape}</g>
    <g fill="#fff" fill-opacity="${spec}" filter="url(#${id}-b22)" transform="translate(-10 -46)">${shape}</g>
  </g>
  <g fill="none" stroke="url(#${id}-rim)" stroke-width="5" stroke-linejoin="round">${shape}</g>`;
  return { defs, body: body_ };
}

const svg = (defs, body) => `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
<defs>${defs}</defs>
${body}
</svg>
`;

const glowFilter = (id, sd = 30) =>
  `<filter id="${id}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="${sd}"/></filter>`;

// ─────────────────────── THE ICON ───────────────────────
// Placeholder for the starter: a clear glass speech bubble (chat) with a solid white sparkle
// (generative). Replace it with your app's own icon: edit this, run `make icon`.
const variants = {};

const sparkle = (cx, cy, r) => {
  // A four-point star with concave sides.
  const k = r * 0.22;
  return `M${cx} ${cy - r} C${cx + k * 0.4} ${cy - k} ${cx + k} ${cy - k * 0.4} ${cx + r} ${cy}
    C${cx + k} ${cy + k * 0.4} ${cx + k * 0.4} ${cy + k} ${cx} ${cy + r}
    C${cx - k * 0.4} ${cy + k} ${cx - k} ${cy + k * 0.4} ${cx - r} ${cy}
    C${cx - k} ${cy - k * 0.4} ${cx - k * 0.4} ${cy - k} ${cx} ${cy - r} Z`;
};

{
  const bubble = `<path d="M262 236 H762 A110 110 0 0 1 872 346 V626 A110 110 0 0 1 762 736 H470 L330 852 L350 736 H262 A110 110 0 0 1 152 626 V346 A110 110 0 0 1 262 236 Z"/>`;
  const g = glass("p", bubble, { body: 0.05, spec: 0.28 });
  const star = `<path d="${sparkle(512, 486, 168)}" fill="#fff"/>
    <path d="${sparkle(668, 340, 58)}" fill="#fff" opacity="0.9"/>`;
  variants["AppIcon"] = svg(bg("p") + g.defs + glowFilter("pglow", 28),
    bgRect("p") + g.body + `<g filter="url(#pglow)" opacity="0.55">${star}</g>` + star);
}

for (const [name, s] of Object.entries(variants)) writeFileSync(`${out}${name}.svg`, s);
console.log(Object.keys(variants).join("\n"));
