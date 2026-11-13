/* ===== وقار | Waqar — App Logic ===== */
(function () {
  "use strict";

  var $ = function (s, r) { return (r || document).querySelector(s); };
  var $$ = function (s, r) { return Array.prototype.slice.call((r || document).querySelectorAll(s)); };
  var el = function (t, c, h) { var e = document.createElement(t); if (c) e.className = c; if (h != null) e.innerHTML = h; return e; };

  // Arabic-Indic digits
  var AR = ["٠","١","٢","٣","٤","٥","٦","٧","٨","٩"];
  function ar(n) { return String(n).replace(/[0-9]/g, function (d) { return AR[+d]; }); }

  // ---------- Storage ----------
  var LS = window.localStorage;
  function get(k, d) { try { var v = LS.getItem("waqar." + k); return v == null ? d : JSON.parse(v); } catch (e) { return d; } }
  function set(k, v) { try { LS.setItem("waqar." + k, JSON.stringify(v)); } catch (e) {} }

  var METHODS = [
    ["UmmAlQura", "أم القرى — السعودية"],
    ["MuslimWorldLeague", "رابطة العالم الإسلامي"],
    ["Egyptian", "الهيئة المصرية العامة"],
    ["Karachi", "جامعة كراتشي"],
    ["Dubai", "دبي"],
    ["Qatar", "قطر"],
    ["Kuwait", "الكويت"],
    ["Singapore", "سنغافورة"],
    ["Turkey", "تركيا (ديانت)"],
    ["Tehran", "طهران"],
    ["NorthAmerica", "أمريكا الشمالية (ISNA)"]
  ];
  var PRAYERS = [
    ["fajr", "الفجر"], ["sunrise", "الشروق"], ["dhuhr", "الظهر"],
    ["asr", "العصر"], ["maghrib", "المغرب"], ["isha", "العشاء"]
  ];
  var PRAYER_AR = { fajr: "الفجر", sunrise: "الشروق", dhuhr: "الظهر", asr: "العصر", maghrib: "المغرب", isha: "العشاء", none: "الفجر" };

  // ---------- State ----------
  var state = {
    city: get("city", { name: "الزلفي", region: "منطقة الرياض", lat: 26.2994, lng: 44.8139, auto: false }),
    method: get("method", "UmmAlQura"),
    madhab: get("madhab", "Shafi"),
    theme: get("theme", "auto"),
    hijriOffset: get("hijriOffset", 0),
    quranSize: get("quranSize", 27)
  };
  var cities = [], surahs = [], adhkarData = null, verses = [];

  // ---------- Theme ----------
  function applyTheme() {
    var t = state.theme;
    if (t === "auto") document.documentElement.removeAttribute("data-theme");
    else document.documentElement.setAttribute("data-theme", t);
  }
  applyTheme();

  // ---------- Date helpers ----------
  function hijriDate(d) {
    var x = new Date(d.getTime() + state.hijriOffset * 86400000);
    return new Intl.DateTimeFormat("ar-SA-u-ca-islamic-umalqura-nu-arab", { day: "numeric", month: "long", year: "numeric" }).format(x) + " هـ";
  }
  function gregDate(d) {
    return new Intl.DateTimeFormat("ar-u-nu-arab", { weekday: "long", day: "numeric", month: "long" }).format(d);
  }
  function fmtTime(d) { if (!d) return "—"; var H = d.getHours(), M = d.getMinutes(); var h = ((H + 11) % 12) + 1; return h + ":" + (M < 10 ? "0" : "") + M; }
  function pad2(n) { return (n < 10 ? "0" : "") + n; }
  var WEEKDAYS = ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"];
  function homeHijri(d) {
    var p = hijriParts(d);
    var x = new Date(d.getTime() + state.hijriOffset * 86400000);
    return WEEKDAYS[x.getDay()] + " " + p.d + " " + HIJRI_MONTHS[p.m - 1] + " " + p.y + " هـ";
  }

  // ---------- Prayer computation ----------
  function params() {
    var p = adhan.CalculationMethod[state.method] ? adhan.CalculationMethod[state.method]() : adhan.CalculationMethod.UmmAlQura();
    p.madhab = state.madhab === "Hanafi" ? adhan.Madhab.Hanafi : adhan.Madhab.Shafi;
    return p;
  }
  function timesFor(date) {
    var c = new adhan.Coordinates(state.city.lat, state.city.lng);
    return new adhan.PrayerTimes(c, date, params());
  }
  // returns {name, time, countdownMs}
  function nextPrayerInfo() {
    var now = new Date();
    var pt = timesFor(now);
    var order = ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"];
    for (var i = 0; i < order.length; i++) {
      if (pt[order[i]] > now) return { key: order[i], time: pt[order[i]] };
    }
    // after isha -> tomorrow fajr
    var tm = new Date(now.getTime() + 86400000);
    var ptm = timesFor(tm);
    return { key: "fajr", time: ptm.fajr, tomorrow: true };
  }
  function currentNextKey() {
    var now = new Date(), pt = timesFor(now);
    var order = ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"];
    for (var i = 0; i < order.length; i++) if (pt[order[i]] > now) return order[i];
    return "fajr";
  }

  // ---------- Toast ----------
  var toastT;
  function toast(msg) {
    var t = $("#toast"); t.textContent = msg; t.classList.add("show");
    clearTimeout(toastT); toastT = setTimeout(function () { t.classList.remove("show"); }, 2200);
  }

  // ---------- Bottom sheet ----------
  function openSheet(title, body) {
    var s = $("#sheet");
    s.innerHTML = "";
    s.appendChild(el("div", "grab"));
    if (title) s.appendChild(el("h3", null, title));
    s.appendChild(body);
    $("#sheet-bg").classList.add("show");
    s.classList.add("show");
  }
  function closeSheet() { $("#sheet-bg").classList.remove("show"); $("#sheet").classList.remove("show"); }
  $("#sheet-bg").addEventListener("click", closeSheet);

  // ---------- Navigation ----------
  var current = "home";
  function showTab(tab) {
    if (current === "qibla" && tab !== "qibla") detachOrient();
    current = tab;
    $$(".screen").forEach(function (s) { s.classList.remove("active"); });
    $("#s-" + tab).classList.add("active");
    $$(".tab").forEach(function (b) { b.classList.toggle("active", b.dataset.tab === tab); });
    // reset to root subview
    var scr = $("#s-" + tab);
    $$(".subview", scr).forEach(function (v, i) { v.classList.toggle("active", i === 0); });
    window.scrollTo(0, 0);
    if (tab === "prayer") renderPrayer();
    if (tab === "qibla") openQibla();
    if (tab === "more") renderMore();
  }
  function subview(screen, id) {
    var scr = $("#s-" + screen);
    $$(".subview", scr).forEach(function (v) { v.classList.toggle("active", v.id === id); });
    window.scrollTo(0, 0);
  }
  $$(".tab").forEach(function (b) { b.addEventListener("click", function () { showTab(b.dataset.tab); }); });
  $$("[data-go]").forEach(function (b) {
    b.addEventListener("click", function () {
      var g = b.dataset.go;
      if (g === "mosques") { toast("المساجد القريبة — قريبًا بإذن الله"); return; }
      showTab(g);
    });
  });
  // home header + strip
  $("#btn-loc").addEventListener("click", openCityPicker);
  $("#btn-bell").addEventListener("click", function () { toast("لا توجد إشعارات جديدة"); });
  $("#home-strip").addEventListener("click", function () { showTab("prayer"); });

  // ==================================================
  //  HOME
  // ==================================================
  function renderHome() {
    var now = new Date();
    $("#home-city").textContent = state.city.name;
    $("#home-date").textContent = homeHijri(now);

    var strip = $("#home-strip"); strip.innerHTML = "";
    var pt = timesFor(now);
    var nextKey = currentNextKey();
    PRAYERS.forEach(function (p) {
      var d = el("div", "ps-cell" + (p[0] === nextKey ? " next" : ""));
      d.innerHTML = '<div class="ps-n">' + p[1] + '</div><div class="ps-t">' + fmtTime(pt[p[0]]) + "</div>";
      strip.appendChild(d);
    });

    updateHero();

    // verse of day (stable per day)
    var vi = dayIndex() % verses.length;
    var v = verses[vi];
    $("#verse-text").innerHTML = v.t + ' <span class="anum">' + ar(v.a) + "</span>";
    $("#verse-src").textContent = "سورة " + v.name + " · الآية " + v.a;
    $("#verse-read").onclick = function () { showTab("quran"); openSurah(v.s); };

    // resume reading
    var last = get("quranLast", null);
    if (last) {
      $("#resume-name").textContent = "سورة " + last.name;
      $("#resume-sub").textContent = "اضغط لمتابعة القراءة";
      var meta = surahs.filter(function (s) { return s.id === last.id; })[0];
      $("#resume-bar").style.width = "22%";
      $("#home-resume").onclick = function () { showTab("quran"); openSurah(last.id); };
    } else {
      $("#resume-name").textContent = "القرآن الكريم";
      $("#resume-sub").textContent = "ابدأ القراءة الآن";
      $("#resume-bar").style.width = "2%";
      $("#home-resume").onclick = function () { showTab("quran"); };
    }

    // khatma ring
    var kh = get("khatma", { pages: 0 });
    var pct = Math.round(kh.pages / 604 * 100);
    $("#khatma-ring").style.setProperty("--p", pct);
    $("#khatma-pct").textContent = pct + "%";
    $("#khatma-sub").textContent = kh.pages + " من 604";
    $("#home-khatma").onclick = function () { showTab("quran"); };

    // adhkar stat based on time of day
    var h = now.getHours();
    var isEvening = h >= 15 || h < 4;
    var catKey = isEvening ? "evening" : "morning";
    $("#dhikr-title").textContent = isEvening ? "أذكار المساء" : "أذكار الصباح";
    $("#dhikr-ic").innerHTML = '<svg><use href="#' + (isEvening ? "i-moon" : "i-sun") + '"/></svg>';
    if (adhkarData) {
      var cat = adhkarData[catKey];
      var st = catCounts(catKey), done = 0;
      cat.items.forEach(function (it, i) { if ((st.counts[i] || 0) >= it.count) done++; });
      $("#dhikr-sub").textContent = done + " من " + cat.items.length;
    }
    $("#home-dhikr").onclick = function () { showTab("adhkar"); openCategory(catKey); };
  }

  function updateHero() {
    var np = nextPrayerInfo();
    $("#hero-name").textContent = PRAYER_AR[np.key];
    var ms = np.time - new Date();
    if (ms < 0) ms = 0;
    var totalSec = Math.floor(ms / 1000);
    var hh = Math.floor(totalSec / 3600), mm = Math.floor(totalSec / 60) % 60, ss = totalSec % 60;
    $("#hero-count").textContent = pad2(hh) + ":" + pad2(mm) + ":" + pad2(ss);
  }

  function dayIndex() {
    var n = new Date();
    return Math.floor(Date.UTC(n.getFullYear(), n.getMonth(), n.getDate()) / 86400000);
  }

  // ==================================================
  //  QURAN
  // ==================================================
  function renderSurahList(filter) {
    var list = $("#surah-list"); list.innerHTML = "";
    var f = (filter || "").trim();
    var shown = surahs.filter(function (s) {
      if (!f) return true;
      return s.name.indexOf(f) >= 0 || String(s.id) === f || ar(s.id) === f || (s.translit && s.translit.toLowerCase().indexOf(f.toLowerCase()) >= 0);
    });
    if (!shown.length) { list.appendChild(el("div", "empty", "لا توجد نتيجة")); return; }
    shown.forEach(function (s) {
      var r = el("button", "row");
      r.innerHTML =
        '<div class="num"><svg viewBox="0 0 40 40" fill="none" stroke="currentColor" stroke-width="1.5"><path d="M20 3l4.5 4.5H31l1.5 6.5L37 20l-4.5 5.5L31 32h-6.5L20 37l-4.5-5H9l-1.5-6.5L3 20l4.5-5.5L9 8h6.5z"/></svg><span>' + ar(s.id) + "</span></div>" +
        '<div class="rt"><b>' + s.name + "</b><small>" + (s.type === "meccan" ? "مكية" : "مدنية") + " · " + ar(s.verses) + " آية</small></div>" +
        '<div class="meta"><span class="ar">' + s.name + "</span></div>";
      r.onclick = function () { openSurah(s.id); };
      list.appendChild(r);
    });
  }

  function renderResume() {
    var rc = $("#resume-card");
    var last = get("quranLast", null);
    if (!last) { rc.style.display = "none"; return; }
    rc.style.display = "block";
    rc.innerHTML =
      '<div style="display:flex;align-items:center;gap:12px">' +
      '<span style="width:44px;height:44px;border-radius:13px;background:var(--sage-soft);color:var(--brand);display:grid;place-items:center;flex:none"><svg width="24" height="24"><use href="#i-book"/></svg></span>' +
      '<div style="flex:1"><small style="color:var(--on-surface-2);font-size:12px">متابعة القراءة</small><b style="display:block;font-size:16px">سورة ' + last.name + "</b></div>" +
      '<span style="color:var(--sage)"><svg width="22" height="22"><use href="#i-chev"/></svg></span></div>';
    rc.onclick = function () { openSurah(last.id); };
  }

  function openSurah(id) {
    var box = $("#quran-reader");
    box.innerHTML = '<div class="reader-head"><button class="back-btn" id="q-back"><svg><use href="#i-chevl"/></svg></button><div class="rh-title"><b>جارٍ التحميل…</b></div><span style="width:42px"></span></div><div class="spin"></div>';
    subview("quran", "quran-reader");
    $("#q-back").onclick = function () { subview("quran", "quran-list"); };

    fetch("data/quran/" + id + ".json").then(function (r) { return r.json(); }).then(function (s) {
      set("quranLast", { id: s.id, name: s.name });
      var html =
        '<div class="reader-head">' +
        '<button class="back-btn" id="q-back2"><svg><use href="#i-chevl"/></svg></button>' +
        '<div class="rh-title"><b>سورة ' + s.name + '</b><small>' + (s.type === "meccan" ? "مكية" : "مدنية") + " · " + ar(s.verses.length) + " آية</small></div>" +
        '<span style="width:42px"></span></div>';
      html += '<div class="fontbar"><button id="f-minus">−</button><span>حجم الخط</span><button id="f-plus">+</button></div>';
      if (id !== 1 && id !== 9) html += '<div class="basmala">بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ</div>';
      var inner = "";
      s.verses.forEach(function (v) {
        inner += '<span class="ayah">' + v.t + ' <span class="anum">' + ar(v.n) + "</span> </span>";
      });
      html += '<div class="mushaf" id="mushaf" style="--quran-size:' + state.quranSize + 'px">' + inner + "</div>";
      html += '<div class="footer-note">النص: مصحف المدينة برواية حفص عن عاصم</div>';
      box.innerHTML = html;
      $("#q-back2").onclick = function () { subview("quran", "quran-list"); renderResume(); };
      $("#f-plus").onclick = function () { changeFont(2); };
      $("#f-minus").onclick = function () { changeFont(-2); };
      window.scrollTo(0, 0);
    }).catch(function () {
      box.innerHTML = '<div class="reader-head"><button class="back-btn" id="q-back3"><svg><use href="#i-chevl"/></svg></button><div class="rh-title"><b>تعذّر التحميل</b></div><span style="width:42px"></span></div><div class="empty"><svg><use href="#i-book"/></svg><div>تعذّر تحميل السورة. تأكد من الاتصال بالإنترنت لأول مرة.</div></div>';
      $("#q-back3").onclick = function () { subview("quran", "quran-list"); };
    });
  }
  function changeFont(d) {
    state.quranSize = Math.max(19, Math.min(44, state.quranSize + d));
    set("quranSize", state.quranSize);
    var m = $("#mushaf"); if (m) m.style.setProperty("--quran-size", state.quranSize + "px");
  }

  $("#surah-search").addEventListener("input", function (e) { renderSurahList(e.target.value); });

  // ==================================================
  //  ADHKAR
  // ==================================================
  var CAT_ICON = { morning: "i-sun", evening: "i-moon", after_prayer: "i-pray", sleep: "i-moon" };
  function renderCats() {
    var g = $("#cat-grid"); g.innerHTML = "";
    ["morning", "evening", "after_prayer", "sleep"].forEach(function (key) {
      var c = adhkarData[key];
      var b = el("button", "cat");
      b.innerHTML = '<span class="cic"><svg><use href="#' + CAT_ICON[key] + '"/></svg></span><b>' + c.title + "</b><small>" + c.subtitle + "</small>";
      b.onclick = function () { openCategory(key); };
      g.appendChild(b);
    });
  }

  function todayKey() {
    var n = new Date();
    return n.getFullYear() + "-" + (n.getMonth() + 1) + "-" + n.getDate();
  }
  function catCounts(key) {
    var all = get("adhkarCounts", {});
    var dk = todayKey();
    if (!all[dk]) all[dk] = {};
    if (!all[dk][key]) all[dk][key] = {};
    return { all: all, dk: dk, counts: all[dk][key] };
  }
  function saveCounts(all) {
    // keep only today's to avoid growth
    var dk = todayKey(), trimmed = {}; trimmed[dk] = all[dk];
    set("adhkarCounts", trimmed);
  }

  function openCategory(key) {
    var c = adhkarData[key];
    var box = $("#adhkar-reader");
    var st = catCounts(key);
    var counts = st.counts;

    var html = '<div class="reader-head"><button class="back-btn" id="a-back"><svg><use href="#i-chevl"/></svg></button><div class="rh-title"><b>' + c.title + '</b><small>' + c.subtitle + '</small></div><button class="back-btn" id="a-reset" aria-label="تصفير"><svg><use href="#i-reset"/></svg></button></div>';
    html += '<div class="dprogress" style="margin:0 2px 14px"><i id="cat-prog"></i></div>';
    html += '<div id="dhikr-list"></div>';
    html += '<div class="footer-note">تُعاد الأذكار تلقائيًا كل يوم. المصدر: حصن المسلم.</div>';
    box.innerHTML = html;
    subview("adhkar", "adhkar-reader");

    var listEl = $("#dhikr-list");
    c.items.forEach(function (item, idx) {
      var cur = counts[idx] || 0;
      var done = cur >= item.count;
      var d = el("div", "dhikr" + (done ? " done" : ""));
      d.innerHTML =
        '<div class="dtext">' + item.text + "</div>" +
        (item.note ? '<div class="dnote">' + item.note + "</div>" : "") +
        '<div class="dctrl"><button class="counter"><span>' + (done ? "تم" : "اضغط للعدّ") + '</span><span class="c">' + ar(cur) + " / " + ar(item.count) + '</span></button>' +
        '<button class="reset" aria-label="تصفير"><svg><use href="#i-reset"/></svg></button></div>';
      var counterBtn = $(".counter", d), resetBtn = $(".reset", d), cEl = $(".c", d), label = $(".counter span", d);
      counterBtn.onclick = function () {
        var st2 = catCounts(key); var cc = st2.counts;
        var val = (cc[idx] || 0) + 1;
        if (val > item.count) val = item.count;
        cc[idx] = val; saveCounts(st2.all);
        cEl.textContent = ar(val) + " / " + ar(item.count);
        if (navigator.vibrate) navigator.vibrate(12);
        if (val >= item.count) { d.classList.add("done"); label.textContent = "تم"; }
        updateCatProgress(key, c);
      };
      resetBtn.onclick = function () {
        var st2 = catCounts(key); st2.counts[idx] = 0; saveCounts(st2.all);
        cEl.textContent = ar(0) + " / " + ar(item.count); d.classList.remove("done"); label.textContent = "اضغط للعدّ";
        updateCatProgress(key, c);
      };
      listEl.appendChild(d);
    });
    updateCatProgress(key, c);

    $("#a-back").onclick = function () { subview("adhkar", "adhkar-cats"); };
    $("#a-reset").onclick = function () {
      var st2 = catCounts(key); st2.all[st2.dk][key] = {}; saveCounts(st2.all);
      openCategory(key); toast("تم تصفير العدّاد");
    };
  }
  function updateCatProgress(key, c) {
    var st = catCounts(key), cc = st.counts, done = 0;
    c.items.forEach(function (it, i) { if ((cc[i] || 0) >= it.count) done++; });
    var pct = Math.round(done / c.items.length * 100);
    var bar = $("#cat-prog"); if (bar) bar.style.width = pct + "%";
  }

  // ==================================================
  //  PRAYER SCREEN
  // ==================================================
  function renderPrayer() {
    var now = new Date();
    $("#prayer-sub").textContent = state.city.name + " · " + hijriDate(now);
    var methodName = (METHODS.filter(function (m) { return m[0] === state.method; })[0] || METHODS[0])[1];
    $("#prayset-sub").textContent = methodName + " · " + (state.madhab === "Hanafi" ? "الحنفي" : "الجمهور");
    var pt = timesFor(now);
    var nextKey = currentNextKey();
    var t = $("#prayer-table"); t.innerHTML = "";
    PRAYERS.forEach(function (p) {
      var isNext = p[0] === nextKey;
      var row = el("div", "pr" + (isNext ? " next" : ""));
      row.innerHTML = '<div class="l"><span class="dot"></span>' + p[1] + (isNext ? '<span class="badge">القادمة</span>' : "") + '</div><div class="t">' + fmtTime(pt[p[0]]) + "</div>";
      t.appendChild(row);
    });
  }
  $("#go-prayset").addEventListener("click", openPraySettings);

  function openPraySettings() {
    var body = el("div");
    var b1 = el("button", "opt"); b1.innerHTML = "<span>المدينة / الموقع</span><span class='val'>" + (state.city.auto ? "تلقائي" : state.city.name) + "</span>";
    b1.onclick = openCityPicker;
    var b2 = el("button", "opt"); b2.innerHTML = "<span>طريقة الحساب</span><span class='val'>" + (METHODS.filter(function (m) { return m[0] === state.method; })[0] || METHODS[0])[1] + "</span>";
    b2.onclick = openMethodPicker;
    var b3 = el("button", "opt"); b3.innerHTML = "<span>مذهب حساب العصر</span><span class='val'>" + (state.madhab === "Hanafi" ? "الحنفي" : "الجمهور") + "</span>";
    b3.onclick = openMadhabPicker;
    [b1, b2, b3].forEach(function (b) { b.style.width = "100%"; b.style.background = "transparent"; b.style.border = "0"; b.style.borderBottom = "1px solid var(--divider)"; body.appendChild(b); });
    openSheet("إعدادات المواقيت", body);
  }

  function openCityPicker() {
    var body = el("div");
    var auto = el("button", "opt" + (state.city.auto ? " sel" : ""));
    auto.innerHTML = '<span><svg width="16" height="16" style="vertical-align:-2px;margin-left:6px"><use href="#i-pin"/></svg>تحديد موقعي تلقائيًا (GPS)</span><span class="ck"><svg width="20" height="20"><use href="#i-check"/></svg></span>';
    auto.onclick = function () { closeSheet(); useGPS(); };
    auto.style.cssText = "width:100%;background:transparent;border:0;border-bottom:1px solid var(--divider)";
    body.appendChild(auto);
    cities.forEach(function (ct) {
      var o = el("button", "opt" + (!state.city.auto && state.city.name === ct.name ? " sel" : ""));
      o.innerHTML = "<span>" + ct.name + ' <small style="color:var(--on-surface-2)">· ' + ct.region + '</small></span><span class="ck"><svg width="20" height="20"><use href="#i-check"/></svg></span>';
      o.onclick = function () {
        state.city = { name: ct.name, region: ct.region, lat: ct.lat, lng: ct.lng, auto: false };
        set("city", state.city); closeSheet(); refreshAll(); toast("تم اختيار " + ct.name);
      };
      o.style.cssText = "width:100%;background:transparent;border:0;border-bottom:1px solid var(--divider)";
      body.appendChild(o);
    });
    openSheet("اختر المدينة", body);
  }
  function useGPS() {
    if (!navigator.geolocation) { toast("تحديد الموقع غير مدعوم"); return; }
    toast("جارٍ تحديد موقعك…");
    navigator.geolocation.getCurrentPosition(function (pos) {
      var la = pos.coords.latitude, lo = pos.coords.longitude;
      // nearest known city name
      var best = null, bd = 1e9;
      cities.forEach(function (c) { var dx = c.lat - la, dy = c.lng - lo, dd = dx * dx + dy * dy; if (dd < bd) { bd = dd; best = c; } });
      var name = (best && bd < 1.2) ? best.name : "موقعي الحالي";
      state.city = { name: name, region: best ? best.region : "", lat: la, lng: lo, auto: true };
      set("city", state.city); refreshAll(); toast("تم تحديد موقعك");
    }, function () { toast("تعذّر تحديد الموقع. فعّلي صلاحية الموقع."); }, { enableHighAccuracy: false, timeout: 10000, maximumAge: 600000 });
  }
  function openMethodPicker() {
    var body = el("div");
    METHODS.forEach(function (m) {
      var o = el("button", "opt" + (state.method === m[0] ? " sel" : ""));
      o.innerHTML = "<span>" + m[1] + '</span><span class="ck"><svg width="20" height="20"><use href="#i-check"/></svg></span>';
      o.onclick = function () { state.method = m[0]; set("method", m[0]); closeSheet(); refreshAll(); };
      o.style.cssText = "width:100%;background:transparent;border:0;border-bottom:1px solid var(--divider)";
      body.appendChild(o);
    });
    openSheet("طريقة حساب المواقيت", body);
  }
  function openMadhabPicker() {
    var body = el("div");
    [["Shafi", "الجمهور (الشافعي/المالكي/الحنبلي)"], ["Hanafi", "الحنفي"]].forEach(function (m) {
      var o = el("button", "opt" + (state.madhab === m[0] ? " sel" : ""));
      o.innerHTML = "<span>" + m[1] + '</span><span class="ck"><svg width="20" height="20"><use href="#i-check"/></svg></span>';
      o.onclick = function () { state.madhab = m[0]; set("madhab", m[0]); closeSheet(); refreshAll(); };
      o.style.cssText = "width:100%;background:transparent;border:0;border-bottom:1px solid var(--divider)";
      body.appendChild(o);
    });
    openSheet("حساب وقت العصر", body);
  }

  // ==================================================
  //  QIBLA
  // ==================================================
  var orientHandler = null;
  function openQibla() {
    var box = $("#qibla-view");
    var qb = adhan.Qibla(new adhan.Coordinates(state.city.lat, state.city.lng));
    box.innerHTML =
      '<div class="page-head"><h1>اتجاه القبلة</h1><p>' + state.city.name + ' · ' + (state.city.region || "") + '</p></div>' +
      '<div class="qibla-wrap">' +
        '<div class="compass" id="compass">' +
          '<div class="dial" id="q-dial"><span class="mark n">ش</span><span class="mark e">شرق</span><span class="mark w">غرب</span><span class="mark s">ج</span></div>' +
          '<div class="needle" id="q-needle"><div class="line"></div><div class="kaaba"><svg><use href="#i-kaaba"/></svg></div></div>' +
          '<div class="hub"></div>' +
        "</div>" +
        '<div class="qibla-deg" id="q-deg">' + ar(Math.round(qb)) + "°</div>" +
        '<div class="qibla-info">اتجاه القبلة</div>' +
        '<div id="q-status" class="qibla-info"></div>' +
        '<button class="btn-primary" id="q-enable" style="max-width:260px;margin:14px auto 0">تفعيل البوصلة</button>' +
        '<div class="hint">وجّهي أعلى الجوال نحو الرمز الذهبي (الكعبة). للحصول على اتجاه دقيق، ابتعدي عن المعادن وعايري الجهاز بتحريكه على شكل ٨.</div>' +
      "</div>";

    // point needle to qibla bearing initially (no heading)
    var needle = $("#q-needle"), dial = $("#q-dial"), status = $("#q-status");
    needle.style.transform = "rotate(" + qb + "deg)";

    function handle(e) {
      var heading = null;
      if (typeof e.webkitCompassHeading === "number") heading = e.webkitCompassHeading; // iOS, from north clockwise
      else if (e.absolute && typeof e.alpha === "number") heading = 360 - e.alpha;
      else if (typeof e.alpha === "number") heading = 360 - e.alpha;
      if (heading == null || isNaN(heading)) return;
      dial.style.transform = "rotate(" + (-heading) + "deg)";
      needle.style.transform = "rotate(" + (qb - heading) + "deg)";
      var diff = Math.abs(((qb - heading) % 360 + 360) % 360);
      if (diff > 180) diff = 360 - diff;
      status.innerHTML = diff < 8 ? '<b style="color:var(--brand)">أنتِ باتجاه القبلة ✓</b>' : "استديري حتى يتجه السهم للأعلى";
    }
    orientHandler = handle;

    $("#q-enable").onclick = function () {
      if (typeof DeviceOrientationEvent !== "undefined" && typeof DeviceOrientationEvent.requestPermission === "function") {
        DeviceOrientationEvent.requestPermission().then(function (res) {
          if (res === "granted") { attachOrient(); $("#q-enable").style.display = "none"; }
          else toast("لم يتم السماح باستخدام البوصلة");
        }).catch(function () { toast("تعذّر تفعيل البوصلة"); });
      } else {
        attachOrient(); $("#q-enable").style.display = "none";
      }
    };
    // auto-attempt on non-iOS
    if (!(typeof DeviceOrientationEvent !== "undefined" && typeof DeviceOrientationEvent.requestPermission === "function")) {
      attachOrient();
    }
  }
  function attachOrient() {
    if (!orientHandler) return;
    window.addEventListener("deviceorientationabsolute", orientHandler, true);
    window.addEventListener("deviceorientation", orientHandler, true);
  }
  function detachOrient() {
    if (orientHandler) {
      window.removeEventListener("deviceorientationabsolute", orientHandler, true);
      window.removeEventListener("deviceorientation", orientHandler, true);
      orientHandler = null;
    }
  }
  $("#go-qibla").addEventListener("click", function () { showTab("qibla"); });

  // ==================================================
  //  MORE
  // ==================================================
  function renderMore() {
    var box = $("#more-list"); box.innerHTML = "";
    function row(icon, title, sub, val, onclick) {
      var b = el("button", "set-row");
      b.innerHTML = '<span class="sic"><svg><use href="#' + icon + '"/></svg></span><span class="st"><b>' + title + "</b>" + (sub ? "<small>" + sub + "</small>" : "") + "</span>" + (val ? '<span class="val">' + val + "</span>" : "") + '<span class="chev"><svg width="20" height="20"><use href="#i-chev"/></svg></span>';
      b.onclick = onclick; return b;
    }
    box.appendChild(row("i-cal", "التقويم الهجري", "أم القرى", "", openCalendar));
    box.appendChild(row("i-pin", "المدينة", state.city.auto ? "تحديد تلقائي" : state.city.region, state.city.name, openCityPicker));
    box.appendChild(row("i-clock", "طريقة حساب المواقيت", "", (METHODS.filter(function (m) { return m[0] === state.method; })[0] || METHODS[0])[1].split("—")[0], openMethodPicker));
    var themeVal = state.theme === "auto" ? "تلقائي" : (state.theme === "dark" ? "داكن" : "فاتح");
    box.appendChild(row("i-palette", "المظهر", "فاتح / داكن / تلقائي", themeVal, openThemePicker));
    box.appendChild(row("i-cal", "تعديل التاريخ الهجري", "±٢ يوم", (state.hijriOffset > 0 ? "+" : "") + ar(state.hijriOffset) + " يوم", openHijriOffset));
    box.appendChild(row("i-info", "عن وقار", "", "", openAbout));

    $("#about-note").innerHTML = "وقار · نسخة الويب ١.٠<br>مجاني · بلا إعلانات · بلا تسجيل · يعمل بدون إنترنت";
  }
  function openThemePicker() {
    var body = el("div");
    [["auto", "تلقائي (حسب الجهاز)"], ["light", "فاتح"], ["dark", "داكن"]].forEach(function (t) {
      var o = el("button", "opt" + (state.theme === t[0] ? " sel" : ""));
      o.innerHTML = "<span>" + t[1] + '</span><span class="ck"><svg width="20" height="20"><use href="#i-check"/></svg></span>';
      o.onclick = function () { state.theme = t[0]; set("theme", t[0]); applyTheme(); updateThemeColor(); closeSheet(); renderMore(); };
      o.style.cssText = "width:100%;background:transparent;border:0;border-bottom:1px solid var(--divider)";
      body.appendChild(o);
    });
    openSheet("المظهر", body);
  }
  function openHijriOffset() {
    var body = el("div");
    var p = el("p", null, "إذا كان التاريخ الهجري يختلف عن التقويم الرسمي بيوم، عدّليه هنا.");
    p.style.cssText = "color:var(--on-surface-2);font-size:13.5px;margin:0 2px 10px";
    body.appendChild(p);
    [-2, -1, 0, 1, 2].forEach(function (v) {
      var o = el("button", "opt" + (state.hijriOffset === v ? " sel" : ""));
      o.innerHTML = "<span>" + (v > 0 ? "+" : "") + ar(v) + " يوم" + (v === 0 ? " (بدون تعديل)" : "") + '</span><span class="ck"><svg width="20" height="20"><use href="#i-check"/></svg></span>';
      o.onclick = function () { state.hijriOffset = v; set("hijriOffset", v); closeSheet(); refreshAll(); renderMore(); };
      o.style.cssText = "width:100%;background:transparent;border:0;border-bottom:1px solid var(--divider)";
      body.appendChild(o);
    });
    openSheet("تعديل التاريخ الهجري", body);
  }
  function openAbout() {
    var body = el("div");
    body.innerHTML =
      '<div style="text-align:center;padding:6px 0 10px">' +
      '<img src="icons/icon.svg" width="88" height="88" style="border-radius:22px;border:1px solid var(--divider)" alt="وقار">' +
      '<h3 style="margin:12px 0 2px">وقار</h3>' +
      '<p style="color:var(--on-surface-2);margin:0;font-size:14px">رفيقك في العبادة اليومية</p></div>' +
      '<p style="font-size:14px;line-height:1.9;color:var(--on-surface)">تطبيق إسلامي بسيط وهادئ يجمع مواقيت الصلاة، والقرآن الكريم برواية حفص، والأذكار الصحيحة، واتجاه القبلة، والتقويم الهجري.</p>' +
      '<p style="font-size:13px;color:var(--on-surface-2);line-height:1.9">• مجاني بالكامل بلا إعلانات ولا تسجيل.<br>• كل بياناتك محفوظة على جهازك فقط.<br>• يعمل بدون إنترنت بعد أول فتح.<br>• نص القرآن: مجمع الملك فهد (حفص عن عاصم).<br>• الأذكار: حصن المسلم والأذكار الصحيحة.<br>• المواقيت: مكتبة Adhan مفتوحة المصدر.</p>' +
      '<p style="font-size:12px;color:var(--on-surface-2);text-align:center;margin-top:16px">يُرجى التحقق من المواقيت محليًا عند أول استخدام.</p>';
    openSheet("عن وقار", body);
  }

  // Hijri calendar
  var calYM = null; // {y, m} in hijri
  function hijriParts(d) {
    var x = new Date(d.getTime() + state.hijriOffset * 86400000);
    var f = new Intl.DateTimeFormat("en-US-u-ca-islamic-umalqura", { day: "numeric", month: "numeric", year: "numeric" });
    var parts = f.formatToParts(x), o = {};
    parts.forEach(function (p) { if (p.type === "day") o.d = +p.value; if (p.type === "month") o.m = +p.value; if (p.type === "year") o.y = +p.value; });
    return o;
  }
  var HIJRI_MONTHS = ["محرم", "صفر", "ربيع الأول", "ربيع الآخر", "جمادى الأولى", "جمادى الآخرة", "رجب", "شعبان", "رمضان", "شوال", "ذو القعدة", "ذو الحجة"];
  function openCalendar() {
    var today = hijriParts(new Date());
    calYM = { y: today.y, m: today.m };
    subview("more", "more-calendar");
    drawCalendar();
  }
  function drawCalendar() {
    var box = $("#more-calendar");
    var todayH = hijriParts(new Date());
    var html = '<div class="reader-head"><button class="back-btn" id="cal-back"><svg><use href="#i-chevl"/></svg></button><div class="rh-title"><b>التقويم الهجري</b></div><span style="width:42px"></span></div>';
    html += '<div class="cal-head"><button id="cal-prev"><svg width="20" height="20"><use href="#i-chev"/></svg></button><b>' + HIJRI_MONTHS[calYM.m - 1] + " " + ar(calYM.y) + ' هـ</b><button id="cal-next"><svg width="20" height="20"><use href="#i-chevl"/></svg></button></div>';
    html += '<div class="cal-grid">';
    ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"].forEach(function (d) { html += '<div class="dow">' + d.slice(0, 3) + "</div>"; });
    // find gregorian date of hijri day 1
    var first = findGregForHijri(calYM.y, calYM.m, 1);
    if (first) {
      var startDow = first.getDay(); // 0=Sunday
      for (var i = 0; i < startDow; i++) html += '<div class="d muted"></div>';
      var dim = daysInHijriMonth(calYM.y, calYM.m);
      for (var day = 1; day <= dim; day++) {
        var g = new Date(first.getTime() + (day - 1) * 86400000);
        var isToday = todayH.y === calYM.y && todayH.m === calYM.m && todayH.d === day;
        html += '<div class="d' + (isToday ? " today" : "") + '">' + ar(day) + '<span class="g">' + ar(g.getDate()) + "</span></div>";
      }
    }
    html += "</div>";
    html += '<div class="footer-note">الأرقام الصغيرة = التاريخ الميلادي المقابل</div>';
    box.innerHTML = html;
    $("#cal-back").onclick = function () { subview("more", "more-main"); };
    $("#cal-prev").onclick = function () { calYM.m--; if (calYM.m < 1) { calYM.m = 12; calYM.y--; } drawCalendar(); };
    $("#cal-next").onclick = function () { calYM.m++; if (calYM.m > 12) { calYM.m = 1; calYM.y++; } drawCalendar(); };
  }
  function findGregForHijri(hy, hm, hd) {
    // binary-ish search around estimate
    var est = new Date();
    // approximate: hijri epoch ~ 622-07-16; 1 hijri year ~ 354.367 days
    var approxDays = (hy - 1) * 354.367 + (hm - 1) * 29.53 + hd;
    est = new Date(Date.UTC(622, 6, 16) + approxDays * 86400000);
    // adjust day by day (max ~40 iterations)
    for (var i = 0; i < 60; i++) {
      var p = hijriParts(est);
      if (p.y === hy && p.m === hm && p.d === hd) return new Date(est.getFullYear(), est.getMonth(), est.getDate());
      var cmp = (p.y - hy) * 400 + (p.m - hm) * 31 + (p.d - hd);
      est = new Date(est.getTime() - Math.sign(cmp) * 86400000);
    }
    return new Date(est.getFullYear(), est.getMonth(), est.getDate());
  }
  function daysInHijriMonth(hy, hm) {
    var f = findGregForHijri(hy, hm, 1);
    for (var d = 31; d >= 28; d--) {
      var test = new Date(f.getTime() + (d - 1) * 86400000);
      var p = hijriParts(test);
      if (p.y === hy && p.m === hm && p.d === d) return d;
    }
    return 30;
  }

  // ==================================================
  //  Theme color meta
  // ==================================================
  function updateThemeColor() {
    var dark = state.theme === "dark" || (state.theme === "auto" && window.matchMedia("(prefers-color-scheme: dark)").matches);
    $$('meta[name="theme-color"]').forEach(function (m) { m.setAttribute("content", dark ? "#1B3127" : "#F2EBDF"); });
  }

  // ==================================================
  //  Refresh / timers
  // ==================================================
  function refreshAll() {
    renderHome();
    if (current === "prayer") renderPrayer();
  }
  var lastDay = todayKey();
  setInterval(function () {
    updateHero();
    if (todayKey() !== lastDay) { lastDay = todayKey(); refreshAll(); } // midnight rollover
    if (current === "home") {
      // keep strip "next" highlight fresh occasionally handled by refresh below
    }
  }, 1000);
  setInterval(function () { if (current === "home") renderHome(); if (current === "prayer") renderPrayer(); }, 60000);

  // ==================================================
  //  Boot
  // ==================================================
  Promise.all([
    fetch("data/cities.json").then(function (r) { return r.json(); }),
    fetch("data/surahs.json").then(function (r) { return r.json(); }),
    fetch("data/adhkar.json").then(function (r) { return r.json(); }),
    fetch("data/verses.json").then(function (r) { return r.json(); })
  ]).then(function (res) {
    cities = res[0]; surahs = res[1]; adhkarData = res[2]; verses = res[3];
    renderHome(); renderSurahList(""); renderResume(); renderCats();
    updateThemeColor();
    // deep-link via ?go= (PWA shortcuts)
    try {
      var go = new URLSearchParams(location.search).get("go");
      if (go && $("#s-" + go)) showTab(go);
    } catch (e) {}
  }).catch(function (e) {
    $("#home-hero").innerHTML = '<div class="label">تعذّر تحميل البيانات</div><div class="pname" style="font-size:18px">تأكد من الاتصال بالإنترنت</div>';
  });

  // Service worker
  if ("serviceWorker" in navigator) {
    window.addEventListener("load", function () {
      navigator.serviceWorker.register("sw.js").catch(function () {});
    });
  }
})();
