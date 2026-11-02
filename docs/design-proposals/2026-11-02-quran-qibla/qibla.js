// Qibla proposal drawings (shared by mockups.html and the review page).
// Geometry is plain SVG (always left-to-right), bearing from the same great-circle formula as the app.
(function () {
  const KAABA = { lat: 21.422487, lon: 39.826206 };
  const rad = (d) => (d * Math.PI) / 180;
  const deg = (r) => (r * 180) / Math.PI;
  const norm = (d) => ((d % 360) + 360) % 360;
  const AR = "٠١٢٣٤٥٦٧٨٩";
  const ar = (n) => String(n).replace(/\d/g, (c) => AR[+c]);

  function bearing(lat, lon) {
    const f1 = rad(lat), f2 = rad(KAABA.lat), dl = rad(KAABA.lon - lon);
    const y = Math.sin(dl) * Math.cos(f2);
    const x = Math.cos(f1) * Math.sin(f2) - Math.sin(f1) * Math.cos(f2) * Math.cos(dl);
    return norm(deg(Math.atan2(y, x)));
  }
  function distanceKm(lat, lon) {
    const f1 = rad(lat), f2 = rad(KAABA.lat), df = f2 - f1, dl = rad(KAABA.lon - lon);
    const a = Math.sin(df / 2) ** 2 + Math.cos(f1) * Math.cos(f2) * Math.sin(dl / 2) ** 2;
    return 6371 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  }
  function shortest(target, heading) {
    const a = norm(target - heading);
    return a > 180 ? a - 360 : a;
  }
  function guidance(dev) {
    const d = Math.round(Math.abs(dev));
    if (d <= 5) return { aligned: true, text: "أنت الآن باتجاه القبلة", turn: "" };
    return { aligned: false, text: dev > 0 ? "استدر يمينًا" : "استدر يسارًا", turn: "\u2066" + ar(d) + "°\u2069" };
  }

  const KAABA_SVG = (x, y, s) => `
    <g transform="translate(${x} ${y}) scale(${s})">
      <rect x="-15" y="-16" width="30" height="32" rx="4" fill="#121c1a" stroke="#c9b58a" stroke-opacity=".7"/>
      <rect x="-15" y="-9" width="30" height="5" fill="#c9a96e"/>
      <rect x="-3.5" y="3" width="7" height="12" rx="1.5" fill="#d4ba84"/>
    </g>`;

  // A: corrected compass (current visual identity, dial in true orientation + turn guidance)
  function compass(heading, qibla, opts = {}) {
    const size = 320, c = size / 2, r = 150;
    const dev = shortest(qibla, heading);
    const g = guidance(dev);
    const ring = g.aligned ? "#a6e3b8" : "#9fcfae";
    let ticks = "";
    for (let i = 0; i < 72; i++) {
      const major = i % 9 === 0;
      const a = i * 5 - heading;
      ticks += `<line x1="${c}" y1="${c - r + 18}" x2="${c}" y2="${c - r + (major ? 30 : 24)}" stroke="#f4f4e6" stroke-opacity="${major ? 0.6 : 0.25}" stroke-width="${major ? 2 : 1}" transform="rotate(${a} ${c} ${c})"/>`;
    }
    const labels = [["ش", 0, "شمال"], ["ق", 90, "شرق"], ["ج", 180, "جنوب"], ["غ", 270, "غرب"]].map(([, d, n]) => {
      const a = rad(d - heading);
      const x = c + Math.sin(a) * r * 0.66, y = c - Math.cos(a) * r * 0.66;
      const isN = d === 0;
      return `<text x="${x}" y="${y}" text-anchor="middle" dominant-baseline="middle" font-size="${isN ? 15 : 13}" font-weight="${isN ? 700 : 500}" fill="${isN ? "#e9b872" : "#f4f4e6"}" fill-opacity="${isN ? 1 : 0.8}">${n}</text>`;
    }).join("");
    const kx = c + Math.sin(rad(dev)) * r * 0.62, ky = c - Math.cos(rad(dev)) * r * 0.62;
    return `<svg viewBox="0 0 ${size} ${size}" width="100%" role="img" aria-label="بوصلة القبلة">
      <circle cx="${c}" cy="${c}" r="${r}" fill="#0f2a22" fill-opacity=".45" stroke="${ring}" stroke-opacity="${g.aligned ? 0.95 : 0.55}" stroke-width="${g.aligned ? 3 : 2}"/>
      ${g.aligned ? `<circle cx="${c}" cy="${c}" r="${r + 4}" fill="none" stroke="#a6e3b8" stroke-opacity=".25" stroke-width="8"/>` : ""}
      <circle cx="${c}" cy="${c}" r="${r - 22}" fill="none" stroke="#9fcfae" stroke-opacity=".15"/>
      ${ticks}${labels}
      <path d="M ${c} ${c} L ${kx} ${ky}" stroke="${ring}" stroke-width="3.5" stroke-linecap="round"/>
      ${opts.arc && !g.aligned ? `<path d="${arcPath(c, c, r - 40, 0, dev)}" fill="none" stroke="#e9b872" stroke-width="3" stroke-dasharray="2 6" stroke-linecap="round"/>` : ""}
      ${KAABA_SVG(kx, ky, 1.15)}
      <circle cx="${c}" cy="${c}" r="22" fill="#1b4536" stroke="#f4f4e6" stroke-opacity=".12"/>
      <circle cx="${c}" cy="${c}" r="6" fill="${ring}"/>
      <path d="M ${c - 9} 4 L ${c + 9} 4 L ${c} 20 Z" fill="${ring}"/>
    </svg>`;
  }
  function arcPath(cx, cy, r, from, to) {
    const p = (d) => [cx + Math.sin(rad(d)) * r, cy - Math.cos(rad(d)) * r];
    const [x1, y1] = p(from), [x2, y2] = p(to);
    return `M ${x1} ${y1} A ${r} ${r} 0 ${Math.abs(to - from) > 180 ? 1 : 0} ${to > from ? 1 : 0} ${x2} ${y2}`;
  }

  // B: single guiding arrow (largest, simplest; for elderly users and quick checks)
  function arrow(heading, qibla) {
    const dev = shortest(qibla, heading);
    const g = guidance(dev);
    const s = 300, c = s / 2;
    return `<svg viewBox="0 0 ${s} ${s}" width="100%" role="img" aria-label="سهم القبلة">
      <circle cx="${c}" cy="${c}" r="136" fill="${g.aligned ? "#2c6a5b" : "#ffffff"}" stroke="${g.aligned ? "#2c6a5b" : "#d5e4de"}" stroke-width="2"/>
      <circle cx="${c}" cy="${c}" r="112" fill="none" stroke="${g.aligned ? "#fff9ec" : "#e0eee9"}" stroke-opacity="${g.aligned ? 0.35 : 1}" stroke-width="16"/>
      <path d="M ${c - 5} 20 L ${c + 5} 20 L ${c + 5} 40 L ${c - 5} 40 Z" fill="${g.aligned ? "#fff9ec" : "#b5873f"}"/>
      <g transform="rotate(${dev} ${c} ${c})">
        <path d="M ${c} 60 L ${c + 46} 128 L ${c + 16} 120 L ${c + 16} ${c + 70} L ${c - 16} ${c + 70} L ${c - 16} 120 L ${c - 46} 128 Z"
          fill="${g.aligned ? "#fff9ec" : "#2c6a5b"}"/>
        ${KAABA_SVG(c, 36, 0.7)}
      </g>
    </svg>`;
  }

  // C: horizon tape (heading strip like an aircraft heading tape over the Home «أُفق» scene)
  function tape(heading, qibla, width = 358) {
    const dev = shortest(qibla, heading);
    const g = guidance(dev);
    const pxPerDeg = 4.2, mid = width / 2, h = 96;
    let marks = "";
    for (let d = Math.floor(heading - 45); d <= heading + 45; d++) {
      const x = mid + (d - heading) * pxPerDeg;
      const dn = norm(d);
      if (dn % 5 !== 0) continue;
      const major = dn % 15 === 0;
      marks += `<line x1="${x}" y1="${h - 30}" x2="${x}" y2="${h - (major ? 46 : 38)}" stroke="#fff" stroke-opacity="${major ? 0.85 : 0.45}" stroke-width="${major ? 2 : 1}"/>`;
      const card = { 0: "شمال", 90: "شرق", 180: "جنوب", 270: "غرب" }[dn];
      if (card) marks += `<text x="${x}" y="${h - 56}" text-anchor="middle" font-size="13" font-weight="700" fill="#fff">${card}</text>`;
      else if (major) marks += `<text x="${x}" y="${h - 54}" text-anchor="middle" font-size="11" fill="#fff" fill-opacity=".75">${ar(dn)}</text>`;
    }
    const kx = Math.max(16, Math.min(width - 16, mid + dev * pxPerDeg));
    const off = Math.abs(dev) * pxPerDeg > mid - 16;
    return `<svg viewBox="0 0 ${width} ${h + 20}" width="100%" role="img" aria-label="شريط الاتجاه">
      <rect x="0" y="${h - 70}" width="${width}" height="60" rx="16" fill="#0b2a24" fill-opacity=".28"/>
      ${marks}
      <line x1="${mid}" y1="${h - 76}" x2="${mid}" y2="${h - 4}" stroke="${g.aligned ? "#ffe3a3" : "#fff"}" stroke-width="3" stroke-linecap="round"/>
      <path d="M ${mid - 8} ${h + 4} L ${mid + 8} ${h + 4} L ${mid} ${h - 6} Z" fill="#fff"/>
      ${KAABA_SVG(kx, h - 92 + 6, 0.8)}
      ${off ? `<text x="${kx + (dev > 0 ? -24 : 24)}" y="${h - 80}" text-anchor="middle" font-size="18" fill="#ffe3a3">${dev > 0 ? "→" : "←"}</text>` : ""}
    </svg>`;
  }

  window.WaqarQibla = { bearing, distanceKm, shortest, guidance, compass, arrow, tape, ar };
})();
