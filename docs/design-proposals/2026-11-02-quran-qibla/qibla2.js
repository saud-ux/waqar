// Qibla proposals, round 2 (after the owner turned down round 1). Uses WaqarQibla from qibla.js.
(function () {
  const Q = window.WaqarQibla, ar = Q.ar;
  const rad = (d) => (d * Math.PI) / 180;
  const kaaba = (x, y, s, glow) => `
    <g transform="translate(${x} ${y}) scale(${s})">
      ${glow ? `<circle r="34" fill="#ffd98a" opacity=".35"/><circle r="24" fill="#ffd98a" opacity=".35"/>` : ""}
      <path d="M-16 -12 L0 -20 L16 -12 L16 14 L0 22 L-16 14 Z" fill="#141a19" stroke="#d8bd84" stroke-width="1.2"/>
      <path d="M-16 -12 L0 -4 L16 -12" fill="none" stroke="#d8bd84" stroke-width="1"/>
      <path d="M0 -4 V22" stroke="#d8bd84" stroke-opacity=".5"/>
      <path d="M-16 -6 L0 2 L16 -6 L16 -2 L0 6 L-16 -2 Z" fill="#c9a45c"/>
    </g>`;

  // D: spotlight. The phone casts a beam forward; turn until the beam lands on the Kaaba.
  function beam(heading, qibla) {
    const dev = Q.shortest(qibla, heading), g = Q.guidance(dev);
    const s = 320, c = s / 2, r = 140;
    const half = 9, w1 = rad(-half), w2 = rad(half);
    const tip = (a, rr) => [c + Math.sin(a) * rr, c - Math.cos(a) * rr];
    const [x1, y1] = tip(w1, r), [x2, y2] = tip(w2, r);
    let rings = "";
    for (const k of [0.35, 0.6, 0.85]) rings += `<circle cx="${c}" cy="${c}" r="${r * k}" fill="none" stroke="#cfe6ff" stroke-opacity=".08"/>`;
    const card = [["شمال", 0], ["شرق", 90], ["جنوب", 180], ["غرب", 270]].map(([n, d]) => {
      const [x, y] = tip(rad(d - heading), r + 2);
      return `<text x="${x}" y="${y}" text-anchor="middle" dominant-baseline="middle" font-size="11" fill="${d === 0 ? "#f0c674" : "#cfe6ff"}" fill-opacity="${d === 0 ? 1 : .55}">${n}</text>`;
    }).join("");
    const [kx, ky] = tip(rad(dev), r * 0.72);
    return `<svg viewBox="0 0 ${s} ${s}" width="100%" role="img" aria-label="شعاع القبلة">
      <defs>
        <radialGradient id="bg2" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#16384a"/><stop offset="1" stop-color="#0b1d27"/></radialGradient>
        <linearGradient id="beam" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="${g.aligned ? "#ffd98a" : "#ffffff"}" stop-opacity=".55"/><stop offset="1" stop-color="${g.aligned ? "#ffd98a" : "#ffffff"}" stop-opacity="0"/></linearGradient>
      </defs>
      <circle cx="${c}" cy="${c}" r="${r + 16}" fill="url(#bg2)"/>
      ${rings}${card}
      <path d="M ${c} ${c} L ${x1} ${y1} A ${r} ${r} 0 0 1 ${x2} ${y2} Z" fill="url(#beam)"/>
      ${kaaba(kx, ky, 1, g.aligned)}
      <circle cx="${c}" cy="${c}" r="9" fill="#fff"/><circle cx="${c}" cy="${c}" r="15" fill="none" stroke="#fff" stroke-opacity=".4"/>
    </svg>`;
  }

  // E: camera. The live camera view with the Kaaba marker floating in its direction.
  function camera(heading, qibla, w = 358, h = 470) {
    const dev = Q.shortest(qibla, heading), g = Q.guidance(dev);
    const pxPerDeg = w / 60, cx = w / 2, horizon = h * 0.52;
    const raw = cx + dev * pxPerDeg, off = raw < 40 || raw > w - 40;
    const kx = Math.max(70, Math.min(w - 70, raw));
    let floor = "";
    for (let i = -6; i <= 6; i++) floor += `<line x1="${cx + i * 18}" y1="${horizon}" x2="${cx + i * 150}" y2="${h}" stroke="#fff" stroke-opacity=".08"/>`;
    const tag = `<g transform="translate(${kx} ${horizon - 70})">
        <rect x="-62" y="-30" width="124" height="60" rx="16" fill="#fff" fill-opacity=".92"/>
        ${kaaba(-34, 0, 0.75, false)}
        <text x="18" y="-4" text-anchor="middle" font-size="13" font-weight="700" fill="#16302A">الكعبة</text>
        <text x="18" y="14" text-anchor="middle" font-size="11" fill="#526C65">مكة · ٧٤٠ كم</text>
        <path d="M -8 30 L 8 30 L 0 42 Z" fill="#fff" fill-opacity=".92"/>
      </g>`;
    const edge = off ? `<g transform="translate(${dev > 0 ? w - 22 : 22} ${horizon})"><circle r="18" fill="#fff" fill-opacity=".9"/><text y="6" text-anchor="middle" font-size="18" fill="#2C6A5B">${dev > 0 ? "›" : "‹"}</text></g>` : "";
    return `<svg viewBox="0 0 ${w} ${h}" width="100%" role="img" aria-label="القبلة بالكاميرا">
      <defs><linearGradient id="cam" x1="0" y1="0" x2="0" y2="1">
        <stop offset="0" stop-color="#9cb8c9"/><stop offset=".5" stop-color="#d9d4c4"/><stop offset=".52" stop-color="#8d8a78"/><stop offset="1" stop-color="#4f5246"/></linearGradient></defs>
      <rect width="${w}" height="${h}" rx="22" fill="url(#cam)"/>
      <rect x="${w * 0.08}" y="${horizon - 120}" width="70" height="120" fill="#7d8a8f" opacity=".35"/>
      <rect x="${w * 0.7}" y="${horizon - 160}" width="90" height="160" fill="#6f7b80" opacity=".35"/>
      ${floor}
      <line x1="0" y1="${horizon}" x2="${w}" y2="${horizon}" stroke="#fff" stroke-opacity=".35" stroke-dasharray="4 6"/>
      <circle cx="${cx}" cy="${horizon}" r="26" fill="none" stroke="${g.aligned ? "#ffd98a" : "#fff"}" stroke-width="2.5"/>
      <line x1="${cx}" y1="${horizon - 36}" x2="${cx}" y2="${horizon - 18}" stroke="#fff" stroke-width="2"/>
      ${off ? "" : tag}${edge}
    </svg>`;
  }

  // G: mihrab. A prayer niche frames the direction; the Kaaba slides into it.
  function mihrab(heading, qibla) {
    const dev = Q.shortest(qibla, heading), g = Q.guidance(dev);
    const s = 300, c = s / 2;
    const kx = Math.max(24, Math.min(s - 24, c + dev * 3.2));
    const arch = `M ${c - 78} 270 L ${c - 78} 120 Q ${c - 78} 40 ${c} 18 Q ${c + 78} 40 ${c + 78} 120 L ${c + 78} 270`;
    return `<svg viewBox="0 0 ${s} 290" width="100%" role="img" aria-label="محراب القبلة">
      <path d="${arch} Z" fill="${g.aligned ? "#2C6A5B" : "#ffffff"}" stroke="#B5873F" stroke-width="2.5"/>
      <path d="M ${c - 62} 270 L ${c - 62} 124 Q ${c - 62} 58 ${c} 38 Q ${c + 62} 58 ${c + 62} 124 L ${c + 62} 270" fill="none" stroke="#B5873F" stroke-opacity=".45"/>
      <line x1="${c}" y1="60" x2="${c}" y2="262" stroke="${g.aligned ? "#ffe3a3" : "#B5873F"}" stroke-width="1.5" stroke-dasharray="3 6"/>
      ${kaaba(kx, 150, 1.6, g.aligned)}
      <line x1="10" y1="272" x2="${s - 10}" y2="272" stroke="#B5873F" stroke-width="2"/>
    </svg>`;
  }

  window.WaqarQibla2 = { beam, camera, mihrab };
})();
