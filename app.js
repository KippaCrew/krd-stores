/* =====================================================================
   Kippa Crew — Kippa Ring Depot crew app
   Single-page app, no build step. Hash routes, TRACKS styling.
   ===================================================================== */
(function () {
  'use strict';

  var api = window.KRDApi;
  var APP_VERSION = '1.4';
  // Changes in this version of the app, offered when writing a "What's New" update.
  var APP_CHANGES = [
    'Uniform orders: when the uniform store sends your order to Kippa Ring, you\'ll get a notification as soon as it arrives',
    'See your uniform orders any time under Me → My uniform orders, and tap "I\'ve picked it up" when you collect it',
    'TOI on duty: the home screen shows when your TOI is on duty, with a Call TOI button to ring them',
    'Report a fault: the orange button on the home screen opens the QR Building Faults page',
    'Suggestion box: share ideas or concerns anonymously under Me → Suggestion box. Your name is never saved with it',
    'Bulletin Board: replaces chat. Post a bulletin under a category (For sale, Shift swaps, Social & events and more), then comment, like, search and filter. Find it on the Board tab',
    'Chat and group chats have been removed, along with the union (RTBU / AFULE) option. TOI Broadcasts are still under Board → Broadcasts',
    'Stronger sign-in: 3 wrong PINs locks your account until your manager resets your PIN. Signing in now lasts 30 days between uses',
    'Lost a phone? Me → Sign out of all devices signs you out everywhere'
  ];
  var $app = document.getElementById('app');
  var $nav = document.getElementById('bottomNav');
  var $topRight = document.getElementById('topRight');
  var $sheetHost = document.getElementById('sheetHost');
  var $toastHost = document.getElementById('toastHost');

  // ------------------------------------------------------------------
  //  State & storage
  // ------------------------------------------------------------------
  var LS = {
    get: function (k, d) { try { var v = localStorage.getItem('krd_' + k); return v == null ? d : JSON.parse(v); } catch (_) { return d; } },
    set: function (k, v) { try { localStorage.setItem('krd_' + k, JSON.stringify(v)); } catch (_) {} },
    del: function (k) { try { localStorage.removeItem('krd_' + k); } catch (_) {} }
  };
  var S = {
    token: LS.get('token', null),
    me: LS.get('me', null),
    cart: {},                 // itemId -> qty
    items: [],                // last loaded item list
    pulse: { board_new: 0, low: 0, broadcasts: 0, urgent: [] },
    urgentShown: {},          // urgent broadcast ids already popped up this session
    fileCache: {},            // attachment id -> blob URL
    viewCleanup: null,
    defaultPin: '0000'
  };
  var isAdmin = function () { return S.me && S.me.role === 'admin'; };            // Manager
  var isAdministrator = function () { return S.me && S.me.role === 'administrator'; };
  var isOffice = function () { return isAdmin() || isAdministrator(); };          // Manager or Administrator
  function roleLabel(r) { return r === 'admin' ? 'Manager' : r === 'administrator' ? 'Administrator' : 'Staff'; }
  function sendLabel() { return S.me && S.me.broadcast_kind === 'depot' ? 'Depot Announcement' : 'TOI Broadcast'; }

  // ------------------------------------------------------------------
  //  Helpers
  // ------------------------------------------------------------------
  function esc(s) { return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]; }); }
  function initials(n) { return String(n || '?').replace(/[^\p{L}\p{N}\s]/gu, ' ').split(/\s+/).filter(Boolean).slice(0, 2).map(function (w) { return w[0].toUpperCase(); }).join(''); }
  function plural(n, w, p) { return n + ' ' + (n === 1 ? w : (p || w + 's')); }
  function int(v) { var n = parseInt(v, 10); return isNaN(n) ? null : n; }
  var TZ = 'Australia/Brisbane';
  function fmtTime(iso) { return new Date(iso).toLocaleTimeString('en-AU', { hour: 'numeric', minute: '2-digit', timeZone: TZ }); }
  function fmtDay(iso) { return new Date(iso).toLocaleDateString('en-AU', { weekday: 'short', day: 'numeric', month: 'short', timeZone: TZ }); }
  function fmtDate(iso) { return new Date(iso).toLocaleDateString('en-AU', { day: '2-digit', month: '2-digit', year: 'numeric', timeZone: TZ }); }
  function dayKey(iso) { return new Date(iso).toLocaleDateString('en-CA', { timeZone: TZ }); }
  function todayKey() { return dayKey(new Date().toISOString()); }
  function addDays(key, n) { var d = new Date(key + 'T12:00:00+10:00'); d.setUTCDate(d.getUTCDate() + n); return dayKey(d.toISOString()); }
  function when(iso) {
    var k = dayKey(iso), t = todayKey();
    if (k === t) return 'Today ' + fmtTime(iso);
    if (k === addDays(t, -1)) return 'Yesterday ' + fmtTime(iso);
    return fmtDay(iso) + ' ' + fmtTime(iso);
  }
  function ago(iso) {
    var s = (Date.now() - new Date(iso)) / 1000;
    if (s < 60) return 'just now'; if (s < 3600) return Math.floor(s / 60) + ' min ago';
    if (s < 86400) return Math.floor(s / 3600) + ' h ago'; return fmtDay(iso);
  }
  function debounce(fn, ms) { var t; return function () { var a = arguments, c = this; clearTimeout(t); t = setTimeout(function () { fn.apply(c, a); }, ms); }; }
  function qs(sel, root) { return (root || document).querySelector(sel); }
  function qsa(sel, root) { return Array.prototype.slice.call((root || document).querySelectorAll(sel)); }
  function on(root, ev, sel, fn) {
    root.addEventListener(ev, function (e) { var t = e.target.closest(sel); if (t && root.contains(t)) fn(e, t); });
  }

  function toast(msg, isError) {
    var d = document.createElement('div');
    d.className = 'toast-msg' + (isError ? ' error' : '');
    d.textContent = msg;
    $toastHost.appendChild(d);
    setTimeout(function () { d.remove(); }, isError ? 5000 : 2800);
  }

  async function call(fn, args, opts) {
    args = args || {};
    if (S.token && !('p_token' in args) && !(opts && opts.noToken)) args.p_token = S.token;
    // A screen's request that finishes after the user has moved to another
    // screen throws 'stale', which quietly stops that old screen from drawing.
    // Background work (polling, uploads, offline sync) passes {bg:true} and always completes.
    var started = routeSeq, bg = !!(opts && opts.bg);
    function stale() { var x = new Error('stale view'); x.kind = 'stale'; return x; }
    try {
      var out = await api.rpc(fn, args);
    } catch (e) {
      if (e.kind === 'session') { signOutLocal(); toast(e.message, true); route(); }
      if (e.kind === 'pin' && S.me) { S.me.must_change_pin = true; LS.set('me', S.me); route(); }
      if (!bg && started !== routeSeq && e.kind !== 'session' && e.kind !== 'pin') throw stale();
      throw e;
    }
    if (!bg && started !== routeSeq) throw stale();
    return out;
  }
  window.addEventListener('unhandledrejection', function (ev) { if (ev.reason && ev.reason.kind === 'stale') ev.preventDefault(); });
  function errToast(e) { if (e && e.kind !== 'session' && e.kind !== 'stale' && e.kind !== 'pin') toast(e.message || String(e), true); }

  function csvCell(v) { var s = String(v == null ? '' : v); return /[",\n\r]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s; }
  function toCsv(rows) { return rows.map(function (r) { return r.map(csvCell).join(','); }).join('\r\n'); }
  function download(name, text, type) {
    var blob = new Blob(['﻿' + text], { type: type || 'text/csv;charset=utf-8' });
    var a = document.createElement('a'); a.href = URL.createObjectURL(blob); a.download = name;
    document.body.appendChild(a); a.click(); setTimeout(function () { URL.revokeObjectURL(a.href); a.remove(); }, 500);
  }
  async function copyText(text) {
    try { await navigator.clipboard.writeText(text); toast('Copied — paste it where you need it'); }
    catch (_) {
      var ta = document.createElement('textarea'); ta.value = text; document.body.appendChild(ta); ta.select();
      try { document.execCommand('copy'); toast('Copied'); } catch (__) { toast('Could not copy on this device', true); }
      ta.remove();
    }
  }

  // ------------------------------------------------------------------
  //  Icons (simple stroke icons)
  // ------------------------------------------------------------------
  function ico(p) { return '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + p + '</svg>'; }
  var I = {
    take: ico('<path d="M5 8h14l-1.5 11a2 2 0 0 1-2 1.7h-7a2 2 0 0 1-2-1.7z"/><path d="M9 8V6a3 3 0 0 1 6 0v2"/>'),
    history: ico('<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>'),
    board: ico('<rect x="4" y="3" width="16" height="18" rx="2"/><path d="M8 8h8"/><path d="M8 12h8"/><path d="M8 16h5"/>'),
    me: ico('<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>'),
    home: ico('<path d="M3 11l9-7 9 7"/><path d="M5 10v10h14V10"/>'),
    stock: ico('<path d="M21 8l-9-5-9 5 9 5 9-5z"/><path d="M3 8v8l9 5 9-5V8"/><path d="M12 13v8"/>'),
    count: ico('<rect x="5" y="4" width="14" height="17" rx="2"/><path d="M9 4V3h6v1"/><path d="M9 11l2 2 4-4"/><path d="M9 17h6"/>'),
    more: ico('<circle cx="5" cy="12" r="1.5"/><circle cx="12" cy="12" r="1.5"/><circle cx="19" cy="12" r="1.5"/>'),
    truck: ico('<path d="M3 6h11v10H3z"/><path d="M14 10h4l3 3v3h-7"/><circle cx="7" cy="18" r="2"/><circle cx="17" cy="18" r="2"/>'),
    chart: ico('<path d="M4 20V10"/><path d="M10 20V4"/><path d="M16 20v-7"/><path d="M22 20H2"/>'),
    export: ico('<path d="M14 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V9z"/><path d="M14 3v6h6"/><path d="M12 18v-6"/><path d="M9 15l3-3 3 3"/>'),
    users: ico('<circle cx="9" cy="8" r="3.5"/><path d="M2 20a7 7 0 0 1 14 0"/><path d="M16 4.5a3.5 3.5 0 0 1 0 7"/><path d="M18 14a6 6 0 0 1 4 6"/>'),
    gear: ico('<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z"/>'),
    upload: ico('<path d="M12 16V4"/><path d="M7 9l5-5 5 5"/><path d="M4 20h16"/>'),
    check: ico('<path d="M5 12l5 5 9-10"/>'),
    alert: ico('<path d="M12 3l10 18H2z"/><path d="M12 10v4"/><path d="M12 18h.01"/>'),
    back: ico('<path d="M15 18l-6-6 6-6"/>'),
    send: ico('<path d="M22 2L11 13"/><path d="M22 2l-7 20-4-9-9-4z"/>'),
    search: ico('<circle cx="11" cy="11" r="7"/><path d="M21 21l-4.3-4.3"/>'),
    plus: ico('<path d="M12 5v14"/><path d="M5 12h14"/>'),
    print: ico('<path d="M6 9V3h12v6"/><rect x="3" y="9" width="18" height="8" rx="2"/><path d="M6 14h12v7H6z"/>'),
    copy: ico('<rect x="9" y="9" width="12" height="12" rx="2"/><path d="M5 15V5a2 2 0 0 1 2-2h10"/>'),
    download: ico('<path d="M12 4v12"/><path d="M7 11l5 5 5-5"/><path d="M4 20h16"/>'),
    megaphone: ico('<path d="M3 11v2a1 1 0 0 0 1 1h2l5 4V6L6 10H4a1 1 0 0 0-1 1z"/><path d="M15.5 8.5a5 5 0 0 1 0 7"/><path d="M18.5 5.5a9 9 0 0 1 0 13"/>'),
    clip: ico('<path d="M21 11.5l-8.5 8.5a5 5 0 0 1-7-7L14 4.5a3.3 3.3 0 0 1 4.7 4.7L10.2 17.7a1.7 1.7 0 0 1-2.4-2.4L15.5 7.6"/>'),
    pdf: ico('<path d="M14 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V9z"/><path d="M14 3v6h6"/><path d="M8 15h1.5a1.5 1.5 0 0 0 0-3H8v5"/><path d="M13 12v5h1a2 2 0 0 0 2-2v-1a2 2 0 0 0-2-2z"/>'),
    phone: ico('<path d="M22 16.9v3a2 2 0 0 1-2.2 2 19.8 19.8 0 0 1-8.6-3.1 19.5 19.5 0 0 1-6-6A19.8 19.8 0 0 1 2.1 4.2 2 2 0 0 1 4.1 2h3a2 2 0 0 1 2 1.7c.1.9.4 1.8.7 2.7a2 2 0 0 1-.5 2.1L8 9.8a16 16 0 0 0 6 6l1.3-1.3a2 2 0 0 1 2.1-.4c.9.3 1.8.6 2.7.7a2 2 0 0 1 1.7 2z"/>'),
    wrench: ico('<path d="M14.7 6.3a1 1 0 0 0 0 1.4l1.6 1.6a1 1 0 0 0 1.4 0l3.8-3.8a6 6 0 0 1-7.9 7.9l-6.9 6.9a2.1 2.1 0 0 1-3-3l6.9-6.9a6 6 0 0 1 7.9-7.9z"/>'),
    bulb: ico('<path d="M9 18h6"/><path d="M10 22h4"/><path d="M12 2a7 7 0 0 0-4 12.7c.6.5 1 1.3 1 2.3h6c0-1 .4-1.8 1-2.3A7 7 0 0 0 12 2z"/>'),
    shirt: ico('<path d="M8 3L3 6l2 4 3-1v12h8V9l3 1 2-4-5-3a4 4 0 0 1-8 0z"/>'),
    camera: ico('<path d="M4 8h3l2-3h6l2 3h3v11H4z"/><circle cx="12" cy="13" r="3.5"/>')
  };

  // ------------------------------------------------------------------
  //  Sheets (bottom modals)
  // ------------------------------------------------------------------
  function sheet(opts) {
    closeSheet();
    var wrap = document.createElement('div');
    wrap.innerHTML =
      '<div class="sheet-backdrop"' + (opts.locked ? '' : ' data-close') + '></div>' +
      '<div class="sheet' + (opts.locked ? ' is-locked' : '') + '" role="dialog" aria-modal="true" aria-labelledby="sheetTitle">' +
        '<div class="sheet-head"><h5 id="sheetTitle">' + esc(opts.title) + '</h5>' +
          (opts.locked ? '' : '<button type="button" class="btn-close" data-close aria-label="Close"></button>') + '</div>' +
        '<div class="sheet-body">' + (opts.body || '') + '</div>' +
        (opts.foot ? '<div class="sheet-foot">' + opts.foot + '</div>' : '') +
      '</div>';
    $sheetHost.appendChild(wrap);
    document.body.style.overflow = 'hidden';
    on(wrap, 'click', '[data-close]', function () { closeSheet(); if (opts.onClose) opts.onClose(); });
    var first = wrap.querySelector('[autofocus]');
    if (first) setTimeout(function () { first.focus(); }, 60);
    if (opts.onOpen) opts.onOpen(wrap);
    return wrap;
  }
  function closeSheet() { $sheetHost.innerHTML = ''; document.body.style.overflow = ''; }
  function confirmSheet(title, html, okLabel, danger) {
    return new Promise(function (resolve) {
      var w = sheet({ title: title, body: html,
        foot: '<button class="btn btn-outline-secondary" data-close>Cancel</button><button class="btn ' + (danger ? 'btn-danger' : 'btn-primary') + '" id="cfOk">' + esc(okLabel || 'OK') + '</button>',
        onClose: function () { resolve(false); } });
      qs('#cfOk', w).addEventListener('click', function () { closeSheet(); resolve(true); });
    });
  }
  document.addEventListener('keydown', function (e) { if (e.key === 'Escape' && $sheetHost.innerHTML && !qs('.sheet.is-locked')) closeSheet(); });

  // ------------------------------------------------------------------
  //  Offline outbox for takes (so no-signal never means no record)
  // ------------------------------------------------------------------
  function outbox() { return LS.get('outbox', []); }
  function updateOfflineBanner() {
    var b = document.getElementById('offlineBanner'), n = outbox().length;
    if (!navigator.onLine) { b.textContent = 'No connection — takes will be saved on this phone and sent automatically.'; b.classList.remove('d-none'); }
    else if (n) { b.textContent = plural(n, 'take') + ' waiting to send… '; b.classList.remove('d-none'); }
    else b.classList.add('d-none');
  }
  var flushing = false;
  async function flushOutbox() {
    if (flushing || !S.token) return;
    var box = outbox(); if (!box.length) { updateOfflineBanner(); return; }
    flushing = true;
    try {
      while (box.length) {
        var job = box[0];
        if (job.staff_id !== (S.me && S.me.id)) { box.shift(); LS.set('outbox', box); continue; } // signed in as someone else
        try {
          await call('take_items', { p_lines: job.lines, p_note: job.note }, { bg: true });
        } catch (e) {
          if (e.kind === 'network') break;
          toast('A saved take could not be sent: ' + e.message, true);
        }
        box.shift(); LS.set('outbox', box);
        toast('Saved take sent ✓');
      }
    } finally { flushing = false; updateOfflineBanner(); }
  }
  window.addEventListener('online', function () { updateOfflineBanner(); flushOutbox(); });
  window.addEventListener('offline', updateOfflineBanner);

  // ------------------------------------------------------------------
  //  Heartbeat (new board posts, broadcasts, low stock)
  // ------------------------------------------------------------------
  async function pulse() {
    if (!S.token || document.hidden) return;
    try { S.pulse = await call('heartbeat', null, { bg: true }); renderNav(); flushOutbox(); maybeUrgentPopup(); maybeWhatsNew(); paintBroadcastBanner(); paintToiCard(); } catch (_) {}
  }
  setInterval(pulse, 25000);
  document.addEventListener('visibilitychange', function () { if (!document.hidden) pulse(); });

  // ------------------------------------------------------------------
  //  Chrome: top bar & bottom nav
  // ------------------------------------------------------------------
  function navItems() {
    if (!S.me) return [];
    if (isAdmin()) return [
      { href: '#/', label: 'Home', icon: I.home, match: /^#\/?$/ },
      { href: '#/take', label: 'Take', icon: I.take, match: /^#\/take/ },
      { href: '#/stock', label: 'Stock', icon: I.stock, match: /^#\/(stock|import)/, dot: S.pulse.low },
      { href: '#/count', label: 'Count', icon: I.count, match: /^#\/count/ },
      { href: '#/board', label: 'Board', icon: I.board, match: /^#\/(board|chat|messages|broadcast)/, dot: (S.pulse.board_new || 0) + (S.pulse.broadcasts || 0) },
      { href: '#/more', label: 'More', icon: I.more, match: /^#\/(more|receive|reports|tracks|staff|settings|share|me|history|whatsnew|uniforms|my-uniforms|suggest|faults|shifts|secondary)/, dot: S.pulse.suggestions_new }
    ];
    if (isAdministrator()) return [
      { href: '#/', label: 'Home', icon: I.home, match: /^#\/?$/ },
      { href: '#/take', label: 'Take', icon: I.take, match: /^#\/take/ },
      { href: '#/count', label: 'Count', icon: I.count, match: /^#\/count/ },
      { href: '#/board', label: 'Board', icon: I.board, match: /^#\/(board|chat|messages|broadcast)/, dot: (S.pulse.board_new || 0) + (S.pulse.broadcasts || 0) },
      { href: '#/more', label: 'More', icon: I.more, match: /^#\/(more|receive|staff|share|me|history|whatsnew|uniforms|my-uniforms|suggest|faults|shifts)/ }
    ];
    return [
      { href: '#/take', label: 'Take', icon: I.take, match: /^#\/(take)?\/?$/ },
      { href: '#/history', label: 'My history', icon: I.history, match: /^#\/history/ },
      { href: '#/board', label: 'Board', icon: I.board, match: /^#\/(board|chat|messages|broadcast)/, dot: (S.pulse.board_new || 0) + (S.pulse.broadcasts || 0) },
      { href: '#/me', label: 'Me', icon: I.me, match: /^#\/(me|whatsnew|my-uniforms|suggest|faults|shifts)/, dot: S.pulse.uniforms_ready }
    ];
  }
  function renderNav() {
    var items = (S.me && S.me.must_change_pin) ? [] : navItems(), h = location.hash || '#/';
    if (!items.length) { $nav.classList.add('d-none'); $topRight.innerHTML = ''; return; }
    $nav.classList.remove('d-none');
    $nav.innerHTML = items.map(function (n) {
      var act = n.match.test(h);
      return '<a href="' + n.href + '"' + (act ? ' class="active" aria-current="page"' : '') + '>' + n.icon +
             '<span>' + esc(n.label) + '</span>' + (n.dot ? '<span class="dot">' + (n.dot > 99 ? '99+' : n.dot) + '</span>' : '') + '</a>';
    }).join('');
    $topRight.innerHTML = '<a class="btn btn-link d-flex align-items-center gap-2" href="#/me" title="My account">' +
      '<span class="avatar' + (isAdmin() ? ' admin' : '') + '" style="width:1.9rem;height:1.9rem;border:2px solid #fff">' + esc(initials(S.me.name)) + '</span>' +
      '<span class="top-user d-none d-sm-inline">' + esc(S.me.name) + '</span></a>';
  }

  // ------------------------------------------------------------------
  //  Router
  // ------------------------------------------------------------------
  var ROUTES = [
    [/^#\/?$/, function () { return isAdmin() ? viewHome() : isAdministrator() ? viewOfficeHome() : viewTake(); }],
    [/^#\/take$/, function () { return viewTake(); }],
    [/^#\/history$/, function () { return viewHistory(); }],
    [/^#\/messages$/, function () { location.replace(S.pulse.broadcasts ? '#/broadcasts' : '#/board'); }],
    [/^#\/board$/, function () { return viewBoard(); }],
    [/^#\/board\/(\d+)$/, function (m) { return viewBoardPost(+m[1]); }],
    [/^#\/broadcasts$/, function () { return viewBroadcasts(); }],
    [/^#\/broadcasts\/new$/, function () { return viewNewBroadcast(); }],
    [/^#\/broadcast\/(\d+)$/, function (m) { return viewBroadcast(+m[1]); }],
    [/^#\/chat(\/.*)?$/, function () { location.replace('#/board'); }],   // old chat links and notifications land on the board
    [/^#\/me$/, function () { return viewMe(); }],
    [/^#\/whatsnew$/, function () { return viewWhatsNew(); }],
    [/^#\/more$/, function () { return officeOnly(viewMore); }],
    [/^#\/share$/, function () { return officeOnly(viewShare); }],
    [/^#\/stock(?:\?(low))?$/, function (m) { return adminOnly(function () { return viewStock(m[1]); }); }],
    [/^#\/import$/, function () { return adminOnly(viewImport); }],
    [/^#\/receive$/, function () { return officeOnly(viewReceive); }],
    [/^#\/secondary$/, function () { return adminOnly(viewSecondary); }],
    [/^#\/secondary\/(receive|count)$/, function (m) { return adminOnly(function () { return viewSecondaryBulk(m[1]); }); }],
    [/^#\/count$/, function () { return officeOnly(viewCount); }],
    [/^#\/count\/(.+)$/, function (m) { return officeOnly(function () { return viewCountReport(m[1]); }); }],
    [/^#\/reports$/, function () { return adminOnly(viewReports); }],
    [/^#\/tracks$/, function () { return adminOnly(viewTracks); }],
    [/^#\/staff$/, function () { return officeOnly(viewStaff); }],
    [/^#\/settings(?:#tracks)?$/, function () { return adminOnly(viewSettings); }],
    [/^#\/uniforms(\/done)?$/, function (m) { return officeOnly(function () { return viewUniforms(!!m[1]); }); }],
    [/^#\/my-uniforms$/, function () { return viewMyUniforms(); }],
    [/^#\/suggest$/, function () { return viewSuggest(); }],
    [/^#\/faults$/, function () { return viewFaults(); }],
    [/^#\/shifts$/, function () { return adminOnly(viewShifts); }],
    [/^#\/suggestions(\/done)?$/, function (m) { return adminOnly(function () { return viewSuggestions(!!m[1]); }); }]
  ];
  function adminOnly(fn) { if (!isAdmin()) { location.hash = isOffice() ? '#/' : '#/take'; return; } return fn(); }
  function officeOnly(fn) { if (!isOffice()) { location.hash = '#/take'; return; } return fn(); }

  var routeSeq = 0;
  async function route() {
    var seq = ++routeSeq;
    if (S.viewCleanup) { try { S.viewCleanup(); } catch (_) {} S.viewCleanup = null; }
    if (!qs('.sheet.is-locked')) closeSheet();
    renderNav();
    if (!/^#\/board/.test(location.hash || '')) BOARD.prev = null;   // so "New" marks reset each time you come back to the board
    if (!S.token || !S.me) { try { await viewSignIn(); } catch (e) { if (e.kind !== 'stale') errToast(e); } return; }
    if (S.me.must_change_pin) { $nav.classList.add('d-none'); viewSetOwnPin(); return; }
    setTimeout(maybeWhatsNew, 600);
    var h = location.hash || '#/';
    for (var i = 0; i < ROUTES.length; i++) {
      var m = h.match(ROUTES[i][0]);
      if (m) {
        try { await ROUTES[i][1](m); }
        catch (e) { if (seq === routeSeq && e.kind !== 'stale') { errToast(e); if (e.kind === 'network') $app.innerHTML = offlineView(); } }
        if (seq === routeSeq) window.scrollTo(0, 0);
        return;
      }
    }
    location.hash = '#/';
  }
  window.addEventListener('hashchange', route);
  // Buttons that used inline onclick="" (not allowed by the app's Content-Security-Policy)
  document.addEventListener('click', function (e) {
    var b = e.target.closest && e.target.closest('[data-act]'); if (!b) return;
    var a = b.getAttribute('data-act');
    if (a === 'reload') location.reload(); else if (a === 'print') window.print();
  });
  // No form in the app submits to a server; Enter in a field must never reload the page
  document.addEventListener('submit', function (e) { e.preventDefault(); });
  // Each render swaps in a fresh <main> so event handlers from the previous
  // screen can never pile up, and stops any timers that screen left running.
  function render(html) {
    if (S.viewCleanup) { var c = S.viewCleanup; S.viewCleanup = null; try { c(); } catch (_) {} }
    var fresh = $app.cloneNode(false);
    fresh.innerHTML = html;
    $app.parentNode.replaceChild(fresh, $app);
    $app = fresh;
  }
  function offlineView() {
    return '<div class="empty"><div class="mb-2" style="width:48px;margin:0 auto;color:var(--qr-orange)">' + I.alert + '</div>' +
      '<h5>No connection</h5><p>Check your signal, then try again.</p><button class="btn btn-primary" data-act="reload">Try again</button></div>';
  }
  function loading() { render('<div class="empty">Loading…</div>'); }

  // ------------------------------------------------------------------
  //  SIGN IN / SETUP
  // ------------------------------------------------------------------
  function signOutLocal() {
    S.token = null; S.me = null; S.cart = {}; LS.del('token'); LS.del('me');
    BOARD.prev = null; BOARD.cat = null; BOARD.q = ''; BOARD.sorted = false; renderNav();
  }
  function setSession(r) {
    S.token = r.token; S.me = r.me; LS.set('token', r.token); LS.set('me', r.me); LS.set('lastPerson', r.me.id);
  }

  async function viewSignIn() {
    $nav.classList.add('d-none');
    loading();
    var st;
    try { st = await api.rpc('app_status', {}); }
    catch (e) { render(offlineView() + '<p class="text-center small text-muted">' + esc(e.message) + '</p>'); return; }
    if (st && st.needs_setup) return viewSetup();
    var people = await api.rpc('list_people', {});
    var last = LS.get('lastPerson', null);
    var lastP = people.find(function (p) { return p.id === last; });
    if (lastP) return viewPin(lastP, people);
    viewPeople(people);
  }

  function viewPeople(people) {
    var demo = api.isDemo ? '<div class="alert alert-warning small">Demo PINs — Manager (demo): <b>1234</b> · Pat Admin (demo): <b>3333</b> · Sam Smith: <b>1111</b> · Alex Brown: <b>2222</b>. <button type="button" class="btn btn-link btn-sm p-0 align-baseline" id="demoReset">Locked out? Reset the demo</button></div>' : '';
    render('<div class="signin-wrap">' +
      '<h4 class="mb-1">Who are you?</h4><p class="text-muted mb-3">Tap your name to sign in.</p>' + demo +
      (people.length > 8 ? '<input class="form-control mb-3" id="pSearch" type="search" placeholder="Search names…" autocomplete="off">' : '') +
      '<div class="people" id="people">' + peopleHtml(people) + '</div>' +
      (people.length ? '' : '<div class="alert alert-info">No one has been added yet. Ask the manager to add you.</div>') +
      '</div>');
    var dr = qs('#demoReset'); if (dr) dr.addEventListener('click', function () { window.KRDDemo.reset(); signOutLocal(); LS.del('lastPerson'); location.reload(); });
    var s = qs('#pSearch');
    if (s) s.addEventListener('input', function () {
      var q = s.value.toLowerCase();
      qs('#people').innerHTML = peopleHtml(people.filter(function (p) { return p.name.toLowerCase().indexOf(q) >= 0; }));
    });
    on($app, 'click', '[data-person]', function (e, b) {
      var p = people.find(function (x) { return x.id === b.getAttribute('data-person'); });
      if (p) viewPin(p, people);
    });
  }
  function peopleHtml(list) {
    return list.map(function (p) {
      return '<button type="button" class="person" data-person="' + esc(p.id) + '"><span class="avatar">' + esc(initials(p.name)) + '</span><span>' + esc(p.name) + '</span></button>';
    }).join('');
  }

  // Shown after 3 wrong PINs: the keypad is gone until a manager resets the PIN
  function viewLocked(person, people, msg) {
    render('<div class="signin-wrap text-center">' +
      '<span class="avatar mb-2" style="width:3.4rem;height:3.4rem;font-size:1.2rem">' + esc(initials(person.name)) + '</span>' +
      '<h4 class="mb-2 text-center">Account locked</h4>' +
      '<div class="alert alert-danger text-start">' + esc(msg) + '</div>' +
      '<p class="text-muted small">This keeps your account safe if someone is guessing your PIN. Once your PIN is reset you\'ll choose a new one when you sign in.</p>' +
      '<button type="button" class="btn btn-outline-primary w-100" id="lkBack">Back to the names</button></div>');
    qs('#lkBack').addEventListener('click', function () { viewPeople(people); });
  }

  function viewPin(person, people) {
    var pin = '', busy = false;
    render('<div class="signin-wrap text-center">' +
      '<span class="avatar mb-2" style="width:3.4rem;height:3.4rem;font-size:1.2rem">' + esc(initials(person.name)) + '</span>' +
      '<h4 class="mb-0 text-center">Hi, ' + esc(person.name.split(' ')[0]) + '</h4>' +
      '<p class="text-muted text-center mb-0">Enter your 4-digit PIN <span class="d-block small">3 wrong tries locks your account</span></p>' +
      '<div class="pin-dots" id="dots" aria-live="polite"><span></span><span></span><span></span><span></span></div>' +
      '<div class="small text-danger mb-2 text-center" id="pinErr" role="alert" style="min-height:1.4em"></div>' +
      '<div class="keypad">' +
        [1, 2, 3, 4, 5, 6, 7, 8, 9].map(function (n) { return '<button type="button" data-k="' + n + '">' + n + '</button>'; }).join('') +
        '<button type="button" class="k-fn" id="notMe">Not ' + esc(person.name.split(' ')[0]) + '?</button>' +
        '<button type="button" data-k="0">0</button>' +
        '<button type="button" class="k-fn" data-k="del" aria-label="Delete">⌫</button>' +
      '</div>' +
      (api.isDemo ? '<p class="small text-muted mt-3 text-center">Demo PINs: Manager 1234 · Pat Admin 3333 · Sam 1111 · Alex 2222</p>' : '') +
      '<input type="tel" id="pinKb" inputmode="numeric" autocomplete="one-time-code" aria-label="PIN" style="position:absolute;opacity:0;width:1px;height:1px">' +
      '</div>');
    function paint() { qsa('#dots span').forEach(function (d, i) { d.classList.toggle('on', i < pin.length); }); }
    async function submit() {
      busy = true;
      try {
        var r = await api.rpc('login', { p_staff_id: person.id, p_pin: pin });
        if (r && r.error) throw new Error(r.error);
        setSession(r); toast('Signed in as ' + r.me.name);
        location.hash = isOffice() ? '#/' : '#/take';
        route(); flushOutbox(); pulse(); syncPush();
      } catch (e) {
        if (/^LOCKED:/.test(e.message)) { LS.del('lastPerson'); return viewLocked(person, people, e.message.replace(/^LOCKED:\s*/, '')); }
        qs('#pinErr').textContent = e.message;
        var d = qs('#dots'); d.classList.remove('shake'); void d.offsetWidth; d.classList.add('shake');
        pin = ''; paint();
      } finally { busy = false; }
    }
    function press(k) {
      if (busy) return;
      qs('#pinErr').textContent = '';
      if (k === 'del') pin = pin.slice(0, -1);
      else if (pin.length < 4) pin += k;
      paint();
      if (pin.length === 4) submit();
    }
    on($app, 'click', '[data-k]', function (e, b) { press(b.getAttribute('data-k')); });
    qs('#notMe').addEventListener('click', function () { LS.del('lastPerson'); viewPeople(people); });
    var kbHandler = function (e) {
      if (!qs('#dots')) { document.removeEventListener('keydown', kbHandler); return; }
      if (/^[0-9]$/.test(e.key)) press(e.key); else if (e.key === 'Backspace') press('del');
    };
    document.addEventListener('keydown', kbHandler);
    S.viewCleanup = function () { document.removeEventListener('keydown', kbHandler); };
  }

  // First sign-in / after a reset: choose your own PIN (keypad, entered twice)
  function viewSetOwnPin() {
    var first = null, pin = '', busy = false;
    function screen() {
      render('<div class="signin-wrap text-center">' +
        '<span class="avatar mb-2" style="width:3.4rem;height:3.4rem;font-size:1.2rem">' + esc(initials(S.me.name)) + '</span>' +
        '<h4 class="mb-0 text-center">' + (first ? 'Enter it again' : 'Welcome, ' + esc(S.me.name.split(' ')[0]) + '!') + '</h4>' +
        '<p class="text-muted text-center mb-0">' + (first ? 'Type your new PIN once more to confirm' : 'Choose your own 4-digit PIN. You\'ll use it every time you sign in.') + '</p>' +
        '<div class="pin-dots" id="dots"><span></span><span></span><span></span><span></span></div>' +
        '<div class="small text-danger mb-2 text-center" id="pinErr" role="alert" style="min-height:1.4em"></div>' +
        '<div class="keypad">' + [1, 2, 3, 4, 5, 6, 7, 8, 9].map(function (n) { return '<button type="button" data-k="' + n + '">' + n + '</button>'; }).join('') +
          '<button type="button" class="k-fn" id="spCancel">' + (first ? 'Start again' : 'Sign out') + '</button><button type="button" data-k="0">0</button>' +
          '<button type="button" class="k-fn" data-k="del" aria-label="Delete">⌫</button></div>' +
        '<p class="small text-muted mt-3 text-center">Don\'t use 1234, 0000 or your temporary PIN.</p></div>');
      pin = '';
      on($app, 'click', '[data-k]', function (e, b) { press(b.getAttribute('data-k')); });
      qs('#spCancel').addEventListener('click', async function () {
        if (first) { first = null; screen(); return; }
        try { await call('logout'); } catch (_) {}
        signOutLocal(); route();
      });
    }
    function paint() { qsa('#dots span').forEach(function (d, i) { d.classList.toggle('on', i < pin.length); }); }
    function shake(msg) {
      qs('#pinErr').textContent = msg; var d = qs('#dots'); d.classList.remove('shake'); void d.offsetWidth; d.classList.add('shake'); pin = ''; paint();
    }
    async function press(k) {
      if (busy) return;
      qs('#pinErr').textContent = '';
      if (k === 'del') pin = pin.slice(0, -1); else if (pin.length < 4) pin += k;
      paint();
      if (pin.length < 4) return;
      if (!first) { first = pin; screen(); return; }
      if (pin !== first) { first = null; screen(); qs('#pinErr').textContent = 'Those didn\'t match. Let\'s try again.'; return; }
      busy = true;
      try {
        S.me = await call('set_own_pin', { p_new: pin }); LS.set('me', S.me);
        toast('PIN set — welcome aboard!');
        location.hash = isOffice() ? '#/' : '#/take'; route(); pulse();
      } catch (e) { first = null; screen(); qs('#pinErr').textContent = e.message; }
      finally { busy = false; }
    }
    var kb = function (e) {
      if (!qs('#dots')) { document.removeEventListener('keydown', kb); return; }
      if (/^[0-9]$/.test(e.key)) press(e.key); else if (e.key === 'Backspace') press('del');
    };
    screen();
    document.addEventListener('keydown', kb);
    S.viewCleanup = function () { document.removeEventListener('keydown', kb); };
  }

  function viewSetup() {
    render('<div class="signin-wrap">' +
      '<h4>Welcome to Kippa Crew</h4>' +
      '<p>Let\'s set up the first manager account. This is a one-time step.</p>' +
      '<form id="setupForm" class="card"><div class="card-body">' +
        '<div class="mb-3"><label class="form-label" for="suName">Your name</label><input class="form-control" id="suName" required autocomplete="name"></div>' +
        '<div class="mb-3"><label class="form-label" for="suPin">Choose a 4-digit PIN</label><input class="form-control" id="suPin" inputmode="numeric" pattern="[0-9]{4}" maxlength="4" required type="password"></div>' +
        '<div class="mb-3"><label class="form-label" for="suPin2">PIN again</label><input class="form-control" id="suPin2" inputmode="numeric" pattern="[0-9]{4}" maxlength="4" required type="password"></div>' +
        '<button class="btn btn-primary btn-lg w-100">Create manager account</button>' +
      '</div></form></div>');
    qs('#setupForm').addEventListener('submit', async function (e) {
      e.preventDefault();
      var p = qs('#suPin').value;
      if (!/^\d{4}$/.test(p)) return toast('PIN must be 4 digits', true);
      if (p !== qs('#suPin2').value) return toast('PINs do not match', true);
      try {
        var r = await api.rpc('setup_first_admin', { p_name: qs('#suName').value, p_pin: p });
        setSession(r); location.hash = '#/settings'; toast('Account created. Next: set up email alerts.'); route();
      } catch (err) { errToast(err); }
    });
  }

  // ------------------------------------------------------------------
  //  ITEM PHOTOS — cached on the phone (Cache Storage) after first load
  // ------------------------------------------------------------------
  var IMG = {};   // itemId -> { ver, url }
  var IMG_CACHE = 'krd-item-photos-v1';
  function imgKey(id, ver) { return location.origin + '/__krd_img/' + id + '/' + ver; }
  function b64ToBlob(b64, mime) {
    var bin = atob(b64), bytes = new Uint8Array(bin.length);
    for (var i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    return new Blob([bytes], { type: mime });
  }
  function setImg(id, ver, blob) {
    if (IMG[id] && IMG[id].url) URL.revokeObjectURL(IMG[id].url);
    IMG[id] = { ver: ver, url: URL.createObjectURL(blob) };
  }
  function thumbHtml(i, anyImg) {
    if (!i.img) return anyImg ? '<span class="thumb thumb-empty" aria-hidden="true">' + I.stock + '</span>' : '';
    var have = IMG[i.id] && IMG[i.id].ver === i.img;
    return '<button type="button" class="thumb" data-zoom="' + i.id + '" data-img="' + i.id + '" aria-label="Photo of ' + esc(i.name) + '">' +
      (have ? '<img src="' + IMG[i.id].url + '" alt="">' : '') + '</button>';
  }
  function paintThumbs() {
    qsa('[data-img]').forEach(function (el) {
      var id = el.getAttribute('data-img');
      if (IMG[id] && !el.querySelector('img')) el.innerHTML = '<img src="' + IMG[id].url + '" alt="">';
    });
  }
  async function loadThumbs(items) {
    var need = items.filter(function (i) { return i.img && !(IMG[i.id] && IMG[i.id].ver === i.img); });
    if (!need.length) return;
    var cache = null;
    try { cache = await caches.open(IMG_CACHE); } catch (_) { cache = null; }
    var missing = [];
    for (var k = 0; k < need.length; k++) {
      var it = need[k], hit = null;
      try { hit = cache && await cache.match(imgKey(it.id, it.img)); } catch (_) {}
      if (hit) setImg(it.id, it.img, await hit.blob()); else missing.push(it);
    }
    paintThumbs();
    for (var c = 0; c < missing.length; c += 30) {
      var chunk = missing.slice(c, c + 30);
      try {
        var rows = await call('item_images', { p_ids: chunk.map(function (i) { return i.id; }) }, { bg: true });
        rows.forEach(function (r) {
          var blob = b64ToBlob(r.data, r.mime);
          setImg(r.id, r.ver, blob);
          if (cache) { try { cache.put(imgKey(r.id, r.ver), new Response(blob, { headers: { 'Content-Type': r.mime } })); } catch (_) {} }
        });
        paintThumbs();
      } catch (_) { break; }
    }
  }
  function zoomPhoto(item) {
    if (!item || !IMG[item.id]) return;
    sheet({ title: item.name, body: '<img src="' + IMG[item.id].url + '" alt="' + esc(item.name) + '" style="width:100%;height:auto;border-radius:.5rem">' +
      '<p class="text-muted mt-2 mb-0">' + esc(item.unit) + (item.category ? ' · ' + esc(item.category) : '') + '</p>',
      foot: '<button class="btn btn-primary" data-close>Close</button>' });
  }
  // Resize a phone photo to a small, sharp JPEG for an item
  function itemPhotoBlob(file) {
    return new Promise(function (resolve, reject) {
      var url = URL.createObjectURL(file), img = new Image();
      img.onload = function () {
        var max = 800, w = img.naturalWidth, h = img.naturalHeight, k = Math.min(1, max / Math.max(w, h));
        var cv = document.createElement('canvas'); cv.width = Math.round(w * k); cv.height = Math.round(h * k);
        var ctx = cv.getContext('2d'); ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, cv.width, cv.height); ctx.drawImage(img, 0, 0, cv.width, cv.height);
        URL.revokeObjectURL(url);
        cv.toBlob(function (b) { b ? resolve(b) : reject(new Error('Could not read that photo')); }, 'image/jpeg', 0.8);
      };
      img.onerror = function () { URL.revokeObjectURL(url); reject(new Error('That file is not a photo this phone can read.')); };
      img.src = url;
    });
  }
  async function uploadItemPhoto(itemId, file) {
    var blob = await itemPhotoBlob(file);
    var ver = await call('set_item_image', { p_item_id: itemId, p_mime: 'image/jpeg', p_data: await toBase64(blob) }, { bg: true });
    setImg(itemId, ver, blob);
    try { var cache = await caches.open(IMG_CACHE); cache.put(imgKey(itemId, ver), new Response(blob, { headers: { 'Content-Type': 'image/jpeg' } })); } catch (_) {}
    return ver;
  }

  // ------------------------------------------------------------------
  //  TAKE ITEMS
  // ------------------------------------------------------------------
  var takeFilter = { q: '', cat: '' };
  async function viewTake() {
    loading();
    S.items = await call('list_items');
    S.anyImg = S.items.some(function (i) { return i.img; });
    var cats = Array.from(new Set(S.items.map(function (i) { return i.category; })));
    if (takeFilter.cat && cats.indexOf(takeFilter.cat) < 0) takeFilter.cat = '';
    // drop cart lines for items that no longer exist
    Object.keys(S.cart).forEach(function (id) { if (!S.items.some(function (i) { return i.id === id; })) delete S.cart[id]; });

    render(
      '<div id="bcBanner"></div><div id="pushPrompt"></div>' + (isOffice() ? '' : '<div id="toiCard"></div>') +
      '<div class="page-title"><h4>Take items</h4>' + (isAdmin() ? '' : '<a href="#/history" class="small">My history</a>') + '</div>' +
      '<p class="text-muted mb-1" style="margin-top:-.5rem">Tap <b>+</b> for each thing you take, then press <b>Review</b>.</p>' +
      '<div class="search-bar">' +
        '<input class="form-control mb-2" id="tSearch" type="search" placeholder="Search items…" autocomplete="off" value="' + esc(takeFilter.q) + '">' +
        (cats.length > 1 ? '<div class="chips" role="tablist"><button class="chip' + (!takeFilter.cat ? ' active' : '') + '" data-cat="">All</button>' +
          cats.map(function (c) { return '<button class="chip' + (takeFilter.cat === c ? ' active' : '') + '" data-cat="' + esc(c) + '">' + esc(c) + '</button>'; }).join('') + '</div>' : '') +
      '</div>' +
      '<div id="itemList" class="item-list"></div>' +
      (isOffice() ? '' : '<div class="mt-4">' + faultBlock() + '</div>') +
      '<div class="cart-bar" id="cartBar"></div>');
    paintItems(); paintCart(); paintBroadcastBanner(); loadThumbs(S.items); paintPushPrompt(); paintToiCard(true);
    on($app, 'click', '[data-zoom]', function (e, b) { zoomPhoto(S.items.find(function (i) { return i.id === b.getAttribute('data-zoom'); })); });

    qs('#tSearch').addEventListener('input', debounce(function (e) { takeFilter.q = e.target.value; paintItems(); }, 120));
    on($app, 'click', '[data-cat]', function (e, b) {
      takeFilter.cat = b.getAttribute('data-cat');
      qsa('[data-cat]').forEach(function (x) { x.classList.toggle('active', x === b); });
      paintItems();
    });
    on($app, 'click', '[data-step]', function (e, b) {
      var id = b.getAttribute('data-id'), d = +b.getAttribute('data-step'), it = S.items.find(function (i) { return i.id === id; });
      var q = Math.max(0, (S.cart[id] || 0) + d);
      if (it && it.max_per_take != null && q > it.max_per_take) { toast('Max ' + it.max_per_take + ' per take for ' + it.name, true); q = it.max_per_take; }
      if (q) S.cart[id] = q; else delete S.cart[id];
      paintRow(id); paintCart();
      if (navigator.vibrate) navigator.vibrate(8);
    });
    qs('#cartBar').addEventListener('click', function (e) { if (e.target.closest('button')) openReview(); });
  }
  function itemRowHtml(i) {
    var q = S.cart[i.id] || 0;
    return '<div class="item-row' + (q ? ' has-qty' : '') + '" id="row-' + i.id + '">' + thumbHtml(i, S.anyImg) +
      '<div class="grow"><div class="item-name">' + esc(i.name) + '</div><div class="item-meta">' + esc(i.unit) +
      (i.max_per_take != null ? ' · max ' + i.max_per_take : '') + (isAdmin() && i.low ? ' · <span class="text-danger fw-bold">low</span>' : '') + '</div></div>' +
      '<div class="stepper">' +
        '<button type="button" data-step="-1" data-id="' + i.id + '" aria-label="One less ' + esc(i.name) + '"' + (q ? '' : ' disabled') + '>−</button>' +
        '<span class="qty" aria-live="polite">' + (q || '') + '</span>' +
        '<button type="button" class="plus" data-step="1" data-id="' + i.id + '" aria-label="One more ' + esc(i.name) + '">+</button>' +
      '</div></div>';
  }
  function paintRow(id) {
    var i = S.items.find(function (x) { return x.id === id; }), row = document.getElementById('row-' + id);
    if (i && row) row.outerHTML = itemRowHtml(i);
  }
  function paintItems() {
    var q = takeFilter.q.trim().toLowerCase(), cat = takeFilter.cat, lastCat = null, html = '';
    var list = S.items.filter(function (i) {
      return (!cat || i.category === cat) && (!q || (i.name + ' ' + i.category).toLowerCase().indexOf(q) >= 0);
    });
    list.forEach(function (i) {
      if (!cat && i.category !== lastCat) { html += '<div class="cat-head">' + esc(i.category) + '</div>'; lastCat = i.category; }
      html += itemRowHtml(i);
    });
    if (!S.items.length) html = '<div class="empty">No items have been set up yet.' + (isAdmin() ? ' <a href="#/stock">Add items</a> or <a href="#/import">import a list</a>.' : '') + '</div>';
    else if (!list.length) html = '<div class="empty">Nothing matches “' + esc(takeFilter.q) + '”.<br>Can\'t find it? Ask your manager.</div>';
    qs('#itemList').innerHTML = html;
    paintThumbs();
  }
  function cartLines() {
    return Object.keys(S.cart).map(function (id) { return { item: S.items.find(function (i) { return i.id === id; }), qty: S.cart[id] }; })
      .filter(function (l) { return l.item; });
  }
  function paintCart() {
    var lines = cartLines(), units = lines.reduce(function (s, l) { return s + l.qty; }, 0);
    qs('#cartBar').innerHTML = lines.length ?
      '<button class="btn btn-primary btn-lg" type="button"><span>Review ' + plural(lines.length, 'item') + ' (' + units + ')</span><span>→</span></button>' : '';
  }
  function openReview() {
    var lines = cartLines(); if (!lines.length) return;
    var w = sheet({
      title: 'Check and confirm',
      body:
        '<table class="table"><thead><tr><th>Item</th><th class="num">Qty</th></tr></thead><tbody>' +
        lines.map(function (l) { return '<tr><td>' + esc(l.item.name) + '<div class="small text-muted">' + esc(l.item.unit) + '</div></td><td class="num fs-5 fw-bold">' + l.qty + '</td></tr>'; }).join('') +
        '</tbody></table>' +
        '<label class="form-label mt-3" for="takeNote">Note <span class="fw-normal text-muted">(optional)</span></label>' +
        '<input class="form-control" id="takeNote" maxlength="200" placeholder="e.g. vehicle, job, who it\'s for">' +
        '<p class="small text-muted mt-2 mb-0">Logged as <b>' + esc(S.me.name) + '</b> · ' + when(new Date().toISOString()) + '</p>',
      foot: '<button class="btn btn-outline-secondary" data-close>Back</button><button class="btn btn-success btn-lg" id="takeGo">' + I.check.replace('<svg', '<svg width="20" height="20"') + ' Log these items</button>'
    });
    qs('#takeGo', w).addEventListener('click', async function (e) {
      var btn = e.currentTarget; btn.disabled = true;
      var payload = lines.map(function (l) { return { item_id: l.item.id, qty: l.qty }; });
      var note = qs('#takeNote', w).value.trim();
      try {
        await call('take_items', { p_lines: payload, p_note: note || null });
        closeSheet(); showDone(lines, false);
      } catch (err) {
        if (err.kind === 'network') {
          var box = outbox();
          var stamp = new Date().toLocaleString('en-AU', { timeZone: TZ, day: 'numeric', month: 'short', hour: 'numeric', minute: '2-digit' });
          box.push({ staff_id: S.me.id, lines: payload, note: ((note ? note + ' ' : '') + '(logged offline ' + stamp + ')').trim() });
          LS.set('outbox', box); updateOfflineBanner(); closeSheet(); showDone(lines, true);
        } else { btn.disabled = false; errToast(err); }
      }
    });
  }
  function showDone(lines, offline) {
    S.cart = {};
    render('<div class="done-screen">' +
      '<div class="done-tick">' + I.check + '</div>' +
      '<h4 class="text-center">' + (offline ? 'Saved on this phone' : 'Logged — thanks, ' + esc(S.me.name.split(' ')[0]) + '!') + '</h4>' +
      (offline ? '<p class="text-center">No signal right now. It will send automatically when you\'re back online.</p>' : '') +
      '<ul class="list-unstyled my-3">' + lines.map(function (l) { return '<li><b>' + l.qty + ' ×</b> ' + esc(l.item.name) + '</li>'; }).join('') + '</ul>' +
      '<div class="d-grid gap-2" style="max-width:340px;margin:0 auto">' +
        '<a class="btn btn-primary btn-lg" href="#/take" id="again">Take something else</a>' +
        '<a class="btn btn-outline-secondary" href="#/history">See my history</a>' +
      '</div></div>');
    qs('#again').addEventListener('click', function (e) { e.preventDefault(); route(); });
  }

  // ------------------------------------------------------------------
  //  MY HISTORY
  // ------------------------------------------------------------------
  async function viewHistory() {
    loading();
    var rows = await call('my_history', { p_limit: 100 });
    var pend = outbox().filter(function (j) { return S.me && j.staff_id === S.me.id; });
    var lastDay = null, html = '';
    rows.forEach(function (r) {
      var d = dayKey(r.created_at);
      if (d !== lastDay) { html += '<div class="cat-head">' + esc(d === todayKey() ? 'Today' : fmtDay(r.created_at)) + '</div>'; lastDay = d; }
      html += '<div class="list-row" style="border:1px solid var(--qr-line);border-radius:.5rem;margin-bottom:.4rem">' +
        '<div class="grow"><div class="ttl"' + (r.undone ? ' style="text-decoration:line-through;opacity:.6"' : '') + '>' + r.qty + ' × ' + esc(r.item) + '</div>' +
        '<div class="sub">' + fmtTime(r.created_at) + (r.note ? ' · ' + esc(r.note) : '') + (r.undone ? ' · undone' : '') + '</div></div>' +
        (r.can_undo ? '<button class="btn btn-sm btn-outline-danger" data-undo="' + r.id + '">Undo</button>' : '') + '</div>';
    });
    render('<div class="page-title"><h4>My history</h4></div>' +
      (pend.length ? '<div class="alert alert-warning">' + plural(pend.length, 'take') + ' saved on this phone, waiting for signal to send.</div>' : '') +
      '<p class="small text-muted">Made a mistake? You can undo an entry for 15 minutes. After that, ask the manager.</p>' +
      (html || '<div class="empty">You haven\'t logged anything yet.</div>'));
    on($app, 'click', '[data-undo]', async function (e, b) {
      if (!(await confirmSheet('Undo this entry?', '<p>The items will be put back on the shelf count.</p>', 'Undo', true))) return;
      try { await call('undo_take', { p_tx_id: +b.getAttribute('data-undo') }); toast('Entry undone'); viewHistory(); } catch (err) { errToast(err); }
    });
  }

  // ------------------------------------------------------------------
  //  BULLETIN BOARD
  //  Everyone can post a bulletin under a category, comment and like.
  //  Filter by category, search, and hide ones marked "sorted".
  // ------------------------------------------------------------------
  var BOARD = { cat: null, q: '', sort: 'new', sorted: false, prev: null };
  var CAT_EMOJI = ['💬', '🎉', '🛒', '🔄', '🔎', '🛠️', '👏', '🚗', '🍔', '⚽', '🎣', '🐶', '📣', '🧰'];
  function authorBadge(role) {
    return role === 'admin' ? ' <span class="badge bg-navy">Manager</span>' : role === 'administrator' ? ' <span class="badge bg-info">Administrator</span>' : '';
  }
  function catTag(c) { return '<span class="cat-tag">' + esc(c.emoji) + ' ' + esc(c.name) + '</span>'; }

  async function viewBoard() {
    loading();
    var cats = await call('list_board_categories');
    if (BOARD.cat && !cats.some(function (c) { return c.id === BOARD.cat; })) BOARD.cat = null;
    // First time into the board this visit: remember what was new, then clear the badge
    if (!BOARD.prev) {
      var seen = null;
      try { seen = await call('seen_board'); } catch (e) { if (e.kind === 'stale') throw e; }
      BOARD.prev = (seen && seen.prev) || new Date().toISOString();
      S.pulse.board_new = 0; renderNav(); pulse();   // clear the badge straight away
    }
    var prev = new Date(BOARD.prev).getTime();
    render(msgTabs('board') +
      '<button class="btn btn-primary btn-lg w-100 mb-3" id="bNew">＋ New bulletin</button>' +
      '<div class="search-bar"><input class="form-control" id="bQ" type="search" placeholder="Search bulletins…" aria-label="Search bulletins" autocomplete="off" value="' + esc(BOARD.q) + '"></div>' +
      '<div class="chips wrap" id="bChips" role="group" aria-label="Categories"></div>' +
      '<div class="board-tools">' +
        '<select class="form-select form-select-sm" id="bSort" aria-label="Sort bulletins">' +
          [['new', 'Newest first'], ['active', 'Most recent activity'], ['liked', 'Most liked']].map(function (o) { return '<option value="' + o[0] + '"' + (BOARD.sort === o[0] ? ' selected' : '') + '>' + o[1] + '</option>'; }).join('') +
        '</select>' +
        '<div class="form-check mb-0"><input class="form-check-input" type="checkbox" id="bSorted"' + (BOARD.sorted ? ' checked' : '') + '><label class="form-check-label small" for="bSorted">Show sorted</label></div>' +
        (isOffice() ? '<button class="btn btn-sm btn-outline-secondary ms-auto" id="bCats">Categories</button>' : '') +
      '</div>' +
      '<div id="bList" class="d-flex flex-column gap-2" aria-live="polite"></div><div id="bMore"></div>');

    function paintChips() {
      qs('#bChips').innerHTML = '<button type="button" class="chip' + (BOARD.cat == null ? ' active' : '') + '" data-c="">All</button>' +
        cats.map(function (c) { return '<button type="button" class="chip' + (BOARD.cat === c.id ? ' active' : '') + '" data-c="' + c.id + '">' + esc(c.emoji) + ' ' + esc(c.name) + '</button>'; }).join('');
    }
    paintChips();

    function card(p) {
      var isNew = !p.mine && new Date(p.created_at).getTime() > prev;
      return '<a class="post-card' + (p.pinned ? ' is-pinned' : '') + (p.resolved ? ' is-sorted' : '') + '" href="#/board/' + p.id + '">' +
        '<div class="post-top">' + catTag(p.category) +
          (p.pinned ? '<span class="badge bg-warning">📌 Pinned</span>' : '') +
          (p.resolved ? '<span class="badge bg-success">✓ Sorted</span>' : '') +
          (isNew ? '<span class="badge bg-danger">New</span>' : '') + '</div>' +
        '<div class="post-title">' + esc(p.title) + '</div>' +
        (p.preview ? '<div class="post-snip">' + esc(p.preview) + (p.long ? '…' : '') + '</div>' : '') +
        '<div class="post-meta">' + esc(p.mine ? 'You' : p.author) + authorBadge(p.author_role) + ' · ' + esc(ago(p.created_at)) +
          '<span class="ms-auto">' + '👍 ' + p.likes + ' &nbsp;💬 ' + p.comments + '</span></div></a>';
    }
    var offset = 0, first = [];
    function args(off) { return { p_category: BOARD.cat, p_q: BOARD.q || null, p_show_resolved: BOARD.sorted, p_sort: BOARD.sort, p_offset: off }; }
    async function load(reset) {
      var r;
      try { r = await call('list_board_posts', args(reset ? 0 : offset)); } catch (e) { return errToast(e); }
      var list = qs('#bList'); if (!list) return;
      if (reset) { offset = 0; first = r.posts; list.innerHTML = ''; }
      if (reset && !r.posts.length) {
        var filtered = BOARD.cat != null || BOARD.q || BOARD.sorted;
        list.innerHTML = '<div class="empty">' + (filtered ? 'No bulletins match.<br><button class="btn btn-sm btn-outline-primary mt-2" id="bClear">Clear filters</button>'
                                                          : 'Nothing on the board yet.<br>Be the first to post something 👋') + '</div>';
      } else list.insertAdjacentHTML('beforeend', r.posts.map(card).join(''));
      offset += r.posts.length;
      qs('#bMore').innerHTML = r.more ? '<button class="btn btn-outline-primary w-100 mt-3" id="bMoreBtn">Show more</button>' : '';
    }
    load(true);

    on($app, 'click', '[data-c]', function (e, b) {
      BOARD.cat = b.getAttribute('data-c') ? +b.getAttribute('data-c') : null; paintChips(); load(true);
    });
    qs('#bQ').addEventListener('input', debounce(function () { BOARD.q = qs('#bQ').value.trim(); load(true); }, 300));
    qs('#bSort').addEventListener('change', function () { BOARD.sort = qs('#bSort').value; load(true); });
    qs('#bSorted').addEventListener('change', function () { BOARD.sorted = qs('#bSorted').checked; load(true); });
    on($app, 'click', '#bMoreBtn', function () { load(false); });
    on($app, 'click', '#bClear', function () {
      BOARD.cat = null; BOARD.q = ''; BOARD.sorted = false; qs('#bQ').value = ''; qs('#bSorted').checked = false; paintChips(); load(true);
    });
    qs('#bNew').addEventListener('click', function () { postSheet(cats, null, function () { load(true); }); });
    var bc = qs('#bCats'); if (bc) bc.addEventListener('click', function () { categorySheet(function () { viewBoard(); }); });

    // Pick up new bulletins while the board is open (only the first page, and never while typing or in a sheet)
    var t = setInterval(async function () {
      if ($sheetHost.innerHTML || document.hidden || offset > 30 || document.activeElement === qs('#bQ')) return;
      try { var n = await call('list_board_posts', args(0), { bg: true }); if (qs('#bList') && JSON.stringify(n.posts) !== JSON.stringify(first)) load(true); } catch (_) {}
    }, 20000);
    S.viewCleanup = function () { clearInterval(t); };
  }

  // New bulletin / edit your own
  function postSheet(cats, existing, done) {
    var def = existing ? existing.category.id : (BOARD.cat || (cats[0] && cats[0].id));
    var opts = cats.slice();
    if (existing && !opts.some(function (c) { return c.id === existing.category.id; })) opts.push(existing.category);   // keep a hidden category on an old post
    var w = sheet({
      title: existing ? 'Edit bulletin' : 'New bulletin',
      body: '<label class="form-label" for="npCat">Category</label><select class="form-select mb-3" id="npCat">' +
          opts.map(function (c) { return '<option value="' + c.id + '"' + (c.id === def ? ' selected' : '') + '>' + esc(c.emoji) + ' ' + esc(c.name) + '</option>'; }).join('') + '</select>' +
        '<label class="form-label" for="npTitle">Title</label><input class="form-control mb-3" id="npTitle" maxlength="120" autocomplete="off" placeholder="e.g. Depot BBQ this Friday" autofocus>' +
        '<label class="form-label" for="npBody">Details <span class="fw-normal text-muted">(optional)</span></label>' +
        '<textarea class="form-control" id="npBody" rows="6" maxlength="3000" placeholder="Add the when, where, price or anything people need to know"></textarea>' +
        '<p class="small text-muted mt-2 mb-0">Everyone at the depot can see this, with your name on it. Keep it friendly and work-appropriate. ' +
        'For something just for the manager, use the anonymous Suggestion box instead.</p>',
      foot: '<button class="btn btn-outline-secondary" data-close>Cancel</button><button class="btn btn-primary" id="npSave">' + (existing ? 'Save' : 'Post') + '</button>'
    });
    if (existing) { qs('#npTitle', w).value = existing.title; qs('#npBody', w).value = existing.body || ''; }
    qs('#npSave', w).addEventListener('click', async function (e) {
      var btn = e.currentTarget, title = qs('#npTitle', w).value.trim();
      if (!title) return toast('Give your bulletin a title', true);
      btn.disabled = true;
      try {
        var r = await call('save_board_post', { p_id: existing ? existing.id : null, p_category: +qs('#npCat', w).value, p_title: title, p_body: qs('#npBody', w).value.trim() }, { bg: true });
        closeSheet(); toast(existing ? 'Saved' : 'Posted'); if (done) done(r);
      } catch (err) { btn.disabled = false; errToast(err); }
    });
  }

  // One bulletin with its comments
  async function viewBoardPost(id) {
    loading();
    var d;
    try { d = await call('get_board_post', { p_id: id }); }
    catch (e) { if (e.kind === 'stale') throw e; toast(e.message, true); location.replace('#/board'); return; }
    var p = d.post;
    render('<a href="#/board" class="btn btn-sm btn-outline-secondary mb-3">‹ Board</a>' +
      '<article class="post-full' + (p.pinned ? ' is-pinned' : '') + '">' +
        '<div class="post-top">' + catTag(p.category) + (p.pinned ? '<span class="badge bg-warning">📌 Pinned</span>' : '') + (p.resolved ? '<span class="badge bg-success">✓ Sorted</span>' : '') + '</div>' +
        '<h4 class="post-title mt-2">' + esc(p.title) + '</h4>' +
        '<div class="post-meta mb-2">' + esc(p.mine ? 'You' : p.author) + authorBadge(p.author_role) + ' · ' + esc(when(p.created_at)) + (p.edited_at ? ' · edited' : '') + '</div>' +
        (p.body ? '<div class="post-body">' + linkify(p.body) + '</div>' : '') +
        '<div class="d-flex flex-wrap gap-2 mt-3">' +
          '<button class="btn btn-sm ' + (p.liked ? 'btn-primary' : 'btn-outline-primary') + '" id="bLike" aria-pressed="' + p.liked + '">👍 <span id="bLikes">' + p.likes + '</span></button>' +
          (p.can_edit ? '<button class="btn btn-sm btn-outline-secondary" id="bEdit">Edit</button>' : '') +
          (p.can_remove ? '<button class="btn btn-sm btn-outline-secondary" id="bResolve">' + (p.resolved ? 'Re-open' : 'Mark as sorted') + '</button>' : '') +
          (p.can_pin ? '<button class="btn btn-sm btn-outline-secondary" id="bPin">' + (p.pinned ? 'Unpin' : '📌 Pin to top') + '</button>' : '') +
          (p.can_remove ? '<button class="btn btn-sm btn-outline-danger ms-auto" id="bDel">Delete</button>' : '') +
        '</div>' +
      '</article>' +
      '<div class="section-title mt-4">' + plural(d.comments.length, 'comment') + '</div>' +
      (d.comments.length ? '<div class="d-flex flex-column gap-2 mb-3">' + d.comments.map(function (c) {
        return '<div class="cmt' + (c.mine ? ' mine' : '') + '"><span class="avatar' + (c.author_role !== 'staff' ? ' admin' : '') + '">' + esc(initials(c.author)) + '</span>' +
          '<div class="grow"><div class="cmt-head"><b>' + esc(c.mine ? 'You' : c.author) + '</b>' + authorBadge(c.author_role) + ' <span class="text-muted small">· ' + esc(ago(c.created_at)) + '</span>' +
          (c.can_remove ? '<button class="btn btn-link btn-sm text-danger p-0 ms-auto" data-delc="' + c.id + '" aria-label="Delete comment">Delete</button>' : '') + '</div>' +
          '<div class="cmt-body">' + linkify(c.body) + '</div></div></div>';
      }).join('') + '</div>' : '<div class="empty py-3">No comments yet.</div>') +
      '<form class="cmt-form" id="cForm"><textarea class="form-control" id="cText" rows="2" maxlength="1000" placeholder="Write a comment…" aria-label="Write a comment"></textarea>' +
        '<button class="btn btn-primary" id="cSend" type="submit">Send</button></form>');

    qs('#bLike').addEventListener('click', async function () {
      try { var r = await call('like_board_post', { p_id: id }); var b = qs('#bLike'); qs('#bLikes').textContent = r.likes; b.className = 'btn btn-sm ' + (r.liked ? 'btn-primary' : 'btn-outline-primary'); b.setAttribute('aria-pressed', r.liked); }
      catch (err) { errToast(err); }
    });
    var ed = qs('#bEdit'); if (ed) ed.addEventListener('click', async function () {
      try { var cats = await call('list_board_categories'); postSheet(cats, p, function () { viewBoardPost(id); }); } catch (err) { errToast(err); }
    });
    var rs = qs('#bResolve'); if (rs) rs.addEventListener('click', async function () {
      try { await call('resolve_board_post', { p_id: id, p_on: !p.resolved }); toast(p.resolved ? 'Re-opened' : 'Marked as sorted'); viewBoardPost(id); } catch (err) { errToast(err); }
    });
    var pn = qs('#bPin'); if (pn) pn.addEventListener('click', async function () {
      try { await call('pin_board_post', { p_id: id, p_on: !p.pinned }); toast(p.pinned ? 'Unpinned' : 'Pinned to the top'); viewBoardPost(id); } catch (err) { errToast(err); }
    });
    var dl = qs('#bDel'); if (dl) dl.addEventListener('click', async function () {
      if (!(await confirmSheet('Delete this bulletin?', '<p>It disappears for everyone, along with its comments.</p>', 'Delete', true))) return;
      try { await call('delete_board_post', { p_id: id }, { bg: true }); toast('Deleted'); location.hash = '#/board'; } catch (err) { errToast(err); }
    });
    on($app, 'click', '[data-delc]', async function (e, b) {
      if (!(await confirmSheet('Delete this comment?', '', 'Delete', true))) return;
      try { await call('delete_board_comment', { p_id: +b.getAttribute('data-delc') }, { bg: true }); viewBoardPost(id); } catch (err) { errToast(err); }
    });
    qs('#cForm').addEventListener('submit', async function (e) {
      e.preventDefault();
      var body = qs('#cText').value.trim(); if (!body) return;
      qs('#cSend').disabled = true;
      try { await call('add_board_comment', { p_post: id, p_body: body }, { bg: true }); await viewBoardPost(id); window.scrollTo(0, document.body.scrollHeight); }
      catch (err) { var s = qs('#cSend'); if (s) s.disabled = false; errToast(err); }
    });
  }

  // Manager / Administrator: add, rename, hide or delete categories
  async function categorySheet(done) {
    var cats;
    try { cats = await call('list_board_categories', { p_all: true }, { bg: true }); } catch (err) { return errToast(err); }
    var w = sheet({
      title: 'Board categories',
      body: '<p class="small text-muted">These are the categories people choose from when they post. A category that has posts can be hidden but not deleted.</p>' +
        '<div class="list mb-3">' + cats.map(function (c) {
          return '<div class="list-row" style="cursor:default"><span style="font-size:1.4rem">' + esc(c.emoji) + '</span>' +
            '<div class="grow"><div class="ttl">' + esc(c.name) + (c.active ? '' : ' <span class="badge bg-secondary">Hidden</span>') + '</div><div class="sub">' + plural(c.posts, 'bulletin') + '</div></div>' +
            '<button class="btn btn-sm btn-outline-secondary" data-ce="' + c.id + '">Edit</button></div>';
        }).join('') + '</div>' +
        '<button class="btn btn-outline-primary w-100" id="cAdd">＋ Add a category</button>',
      foot: '<button class="btn btn-primary" data-close>Done</button>',
      onClose: function () { if (done) done(); }
    });
    on(w, 'click', '[data-ce]', function (e, b) { categoryEditor(cats.find(function (c) { return c.id === +b.getAttribute('data-ce'); }), done); });
    qs('#cAdd', w).addEventListener('click', function () { categoryEditor(null, done); });
  }
  function categoryEditor(c, done) {
    var w = sheet({
      title: c ? 'Edit category' : 'New category',
      body: '<label class="form-label" for="ceName">Name</label><input class="form-control mb-3" id="ceName" maxlength="30" autocomplete="off" placeholder="e.g. Carpool" autofocus>' +
        '<label class="form-label" for="ceEmoji">Emoji</label><input class="form-control mb-2" id="ceEmoji" maxlength="8" autocomplete="off" style="max-width:6rem">' +
        '<div class="d-flex flex-wrap gap-1 mb-3">' + CAT_EMOJI.map(function (e) { return '<button type="button" class="btn btn-sm btn-outline-secondary" data-em="' + e + '" style="font-size:1.2rem">' + e + '</button>'; }).join('') + '</div>' +
        (c ? '<div class="form-check form-switch"><input class="form-check-input" type="checkbox" role="switch" id="ceActive"' + (c.active ? ' checked' : '') + '><label class="form-check-label" for="ceActive">Show this category</label></div>' : ''),
      foot: (c && !c.posts ? '<button class="btn btn-outline-danger me-auto" id="ceDel">Delete</button>' : '') +
        '<button class="btn btn-outline-secondary" id="ceBack">Back</button><button class="btn btn-primary" id="ceSave">Save</button>'
    });
    qs('#ceName', w).value = c ? c.name : ''; qs('#ceEmoji', w).value = c ? c.emoji : '💬';
    on(w, 'click', '[data-em]', function (e, b) { qs('#ceEmoji', w).value = b.getAttribute('data-em'); });
    qs('#ceBack', w).addEventListener('click', function () { categorySheet(done); });
    qs('#ceSave', w).addEventListener('click', async function (e) {
      var name = qs('#ceName', w).value.trim(); if (!name) return toast('Give the category a name', true);
      e.currentTarget.disabled = true;
      try {
        await call('save_board_category', { p_id: c ? c.id : null, p_name: name, p_emoji: qs('#ceEmoji', w).value.trim() || '💬', p_active: c ? qs('#ceActive', w).checked : true }, { bg: true });
        toast('Saved'); categorySheet(done);
      } catch (err) { e.currentTarget.disabled = false; errToast(err); }
    });
    var dl = qs('#ceDel', w); if (dl) dl.addEventListener('click', async function () {
      try { await call('delete_board_category', { p_id: c.id }, { bg: true }); toast('Deleted'); categorySheet(done); } catch (err) { errToast(err); }
    });
  }

  // ------------------------------------------------------------------
  //  ME
  // ------------------------------------------------------------------
  async function viewMe() {
    var ios = /iphone|ipad|ipod/i.test(navigator.userAgent), seq0 = routeSeq;
    var notif = await notifCardHtml();
    if (seq0 !== routeSeq) return;   // user moved on while we checked
    render('<div class="page-title"><h4>My account</h4></div>' +
      '<div class="card mb-3"><div class="card-body d-flex align-items-center gap-3">' +
        '<span class="avatar' + (isOffice() ? ' admin' : '') + '" style="width:3rem;height:3rem;font-size:1.1rem">' + esc(initials(S.me.name)) + '</span>' +
        '<div><div class="fw-bold fs-5">' + esc(S.me.name) + '</div><div class="text-muted">' + roleLabel(S.me.role) + '</div></div>' +
        '<button class="btn btn-outline-danger ms-auto" id="signOut">Sign out</button></div></div>' +
      notif +
      '<div class="card mb-3"><div class="card-header">Change my PIN</div><div class="card-body">' +
        '<form id="pinForm" class="row g-2">' +
          '<div class="col-6"><label class="form-label" for="oldPin">Current PIN</label><input class="form-control" id="oldPin" type="password" inputmode="numeric" maxlength="4" pattern="[0-9]{4}" required></div>' +
          '<div class="col-6"><label class="form-label" for="newPin">New PIN</label><input class="form-control" id="newPin" type="password" inputmode="numeric" maxlength="4" pattern="[0-9]{4}" required></div>' +
          '<div class="col-12"><button class="btn btn-primary">Change PIN</button></div></form></div></div>' +
      '<div class="card mb-3"><div class="card-header">Put Kippa Crew on your home screen</div><div class="card-body">' +
        (ios ? '<p class="mb-0">In <b>Safari</b>, tap the <b>Share</b> button (square with an arrow), then <b>Add to Home Screen</b>.</p>'
             : '<p class="mb-0">In <b>Chrome</b>, tap the <b>⋮</b> menu, then <b>Install app</b> or <b>Add to Home screen</b>.</p>') +
        '<p class="small text-muted mt-2 mb-0">It then opens like a normal app, and you stay signed in.</p></div></div>' +
      '<a class="list-row mb-2" style="border:1px solid var(--qr-line);border-radius:.5rem" href="#/faults"><span style="width:26px;color:var(--qr-light-blue)">' + I.wrench + '</span><div class="grow"><div class="ttl">Report a fault</div><div class="sub">Building and facilities faults</div></div><span class="text-muted">›</span></a>' +
      (!isAdmin() ? '<a class="list-row mb-2" style="border:1px solid var(--qr-line);border-radius:.5rem" href="#/suggest"><span style="width:26px;color:var(--qr-light-blue)">' + I.bulb + '</span><div class="grow"><div class="ttl">Suggestion box</div><div class="sub">Share an idea or concern — anonymously</div></div><span class="text-muted">›</span></a>' : '') +
      '<a class="list-row mb-2" style="border:1px solid var(--qr-line);border-radius:.5rem" href="#/my-uniforms"><span style="width:26px;color:var(--qr-light-blue)">' + I.shirt + '</span><div class="grow"><div class="ttl">My uniform orders' + (S.pulse.uniforms_ready ? ' <span class="badge bg-danger">' + S.pulse.uniforms_ready + ' ready</span>' : '') + '</div><div class="sub">Orders sent to the depot for you</div></div><span class="text-muted">›</span></a>' +
      '<div class="card mb-3"><div class="card-header">Sign out of all devices</div><div class="card-body"><p class="small mb-2">Lost a phone, or signed in on a shared one? This signs you out everywhere, including this device, and stops notifications going to them.</p>' +
        '<button class="btn btn-outline-danger" id="signOutAll">Sign out of all devices</button></div></div>' +
      '<a class="list-row mb-3" style="border:1px solid var(--qr-line);border-radius:.5rem" href="#/whatsnew"><span style="width:26px;color:var(--qr-light-blue)">' + I.megaphone + '</span><div class="grow"><div class="ttl">What\'s New</div><div class="sub">Past updates and changes</div></div><span class="text-muted">›</span></a>' +
      (api.isDemo ? '<div class="card mb-3"><div class="card-header">Demo mode</div><div class="card-body"><p>This is a demo running only on this device. Nothing is shared.</p>' +
        '<button class="btn btn-outline-danger" id="resetDemo">Reset demo data</button></div></div>' : '') +
      '<p class="small text-muted text-center">Kippa Crew · Kippa Ring Depot · v' + APP_VERSION + '</p>');
    wireNotifCard(viewMe);
    qs('#signOut').addEventListener('click', async function () {
      await disablePush(true);   // so the next person on this phone doesn't get your notifications
      S.pushCfg = null;
      try { await call('logout'); } catch (_) {}
      signOutLocal(); location.hash = '#/'; route();
    });
    qs('#signOutAll').addEventListener('click', async function () {
      if (!(await confirmSheet('Sign out of all devices?', '<p>You\'ll be signed out on this device and every other phone or computer where you are signed in. You can sign straight back in with your PIN.</p>', 'Sign out everywhere', true))) return;
      await disablePush(true); S.pushCfg = null;
      try { await call('logout_all'); toast('Signed out of all devices'); } catch (err) { if (err.kind !== 'session') { errToast(err); return; } }
      signOutLocal(); location.hash = '#/'; route();
    });
    qs('#pinForm').addEventListener('submit', async function (e) {
      e.preventDefault();
      try {
        var r = await call('change_my_pin', { p_old: qs('#oldPin').value, p_new: qs('#newPin').value });
        if (r && r.error) {
          if (r.locked) { signOutLocal(); LS.del('lastPerson'); location.hash = '#/'; route(); toast(r.error.replace(/^LOCKED:\s*/, ''), true); return; }
          toast(r.error, true); return;
        }
        toast('PIN changed'); e.target.reset();
      }
      catch (err) { errToast(err); }
    });
    var rd = qs('#resetDemo');
    if (rd) rd.addEventListener('click', function () { window.KRDDemo.reset(); signOutLocal(); LS.del('lastPerson'); location.hash = '#/'; route(); });
  }

  // ------------------------------------------------------------------
  //  ADMIN HOME
  // ------------------------------------------------------------------
  function kindLabel(k) { return { take: 'Taken', receive: 'Received', adjust: 'Adjusted', stocktake: 'Stocktake', undo: 'Undo' }[k] || k; }
  function kindBadge(k) { return { take: 'bg-primary', receive: 'bg-success', adjust: 'bg-warning', stocktake: 'bg-info', undo: 'bg-secondary' }[k] || 'bg-secondary'; }
  function reorderText(low) {
    return 'Kippa Ring Depot — stores reorder list ' + fmtDate(new Date().toISOString()) + '\n\n' +
      low.map(function (i) { return '• ' + i.name + (i.code ? ' [' + i.code + ']' : '') + ' — order ' + i.suggest + ' ' + i.unit + ' (on hand ' + i.on_hand + ', par ' + i.par + ')'; }).join('\n');
  }

  async function viewHome() {
    loading();
    var d = await call('admin_dashboard');
    S.pulse.low = d.low.length; renderNav();
    render(
      '<div id="bcBanner"></div><div id="pushPrompt"></div>' +
      '<div class="page-title"><h4>G\'day, ' + esc(S.me.name.split(' ')[0]) + '</h4><span class="small text-muted">' + esc(fmtDay(new Date().toISOString())) + '</span></div>' +
      '<div id="toiCard"></div>' +
      '<div class="tiles mb-3">' +
        '<a class="tile' + (d.low.length ? ' is-alert' : '') + '" href="#/stock?low"><div class="tile-n">' + d.low.length + '</div><div class="tile-l">To reorder</div></a>' +
        '<a class="tile" href="#/reports"><div class="tile-n">' + d.today_takes + '</div><div class="tile-l">Taken today</div></a>' +
        '<a class="tile' + (d.unexported ? ' is-warn' : '') + '" href="#/tracks"><div class="tile-n">' + d.unexported + '</div><div class="tile-l">To enter in TRACKS</div></a>' +
      '</div>' +
      (d.open_stocktake ? '<div class="alert alert-info d-flex align-items-center justify-content-between gap-2"><span>A stocktake is in progress.</span><a class="btn btn-sm btn-primary" href="#/count">Continue</a></div>' : '') +
      (d.suggestions_new ? '<a href="#/suggestions" class="alert alert-info d-flex align-items-center gap-2 text-decoration-none" style="color:var(--qr-ink)"><span style="width:26px;flex:none">' + I.bulb + '</span><span class="flex-grow-1"><b>' + plural(d.suggestions_new, 'new suggestion') + '</b> in the suggestion box</span><span>›</span></a>' : '') +
      '<div class="action-grid mb-3">' +
        '<a class="action primary" href="#/take">' + I.take + 'Take items</a>' +
        '<a class="action" href="#/receive">' + I.truck + 'Receive delivery</a>' +
        '<a class="action" href="#/count">' + I.count + 'Stocktake</a>' +
        '<a class="action" href="#/tracks">' + I.export + 'TRACKS entry</a>' +
        '<a class="action" href="#/broadcasts/new">' + I.megaphone + 'TOI broadcast</a>' +
        uniAction(d.uniforms_open) +
        '<a class="action" href="#/suggestions" style="grid-column:1/-1">' + I.bulb + 'Suggestion box' + (d.suggestions_new ? ' <span class="badge bg-danger ms-1">' + d.suggestions_new + '</span>' : '') + '</a>' +
      '</div>' +
      faultBlock() +
      '<div class="card mb-3"><div class="card-header d-flex justify-content-between align-items-center"><span>Reorder list</span>' +
        (d.low.length ? '<span class="d-flex gap-1"><button class="btn btn-sm btn-outline-primary" id="copyOrder">' + 'Copy</button><button class="btn btn-sm btn-outline-primary" id="csvOrder">CSV</button></span>' : '') + '</div>' +
        (d.low.length ?
          '<div class="table-responsive"><table class="table table-stack"><thead><tr><th>Item</th><th class="num">On hand</th><th class="num">Par</th><th class="num">Order</th></tr></thead><tbody>' +
          d.low.map(function (i) {
            return '<tr><td>' + esc(i.name) + '</td><td class="num text-danger fw-bold" data-label="On hand">' + i.on_hand + '</td><td class="num" data-label="Par">' + i.par +
              '</td><td class="num fw-bold" data-label="Order">' + i.suggest + ' ' + esc(i.unit) + '</td></tr>';
          }).join('') + '</tbody></table></div>'
          : '<div class="card-body text-success fw-bold">' + I.check.replace('<svg', '<svg width="20" height="20"') + ' Everything is above par.</div>') +
      '</div>' +
      '<div class="section-title">Recent activity</div>' +
      (d.recent.length ? '<div class="list">' + d.recent.slice(0, 15).map(function (t) {
        return '<div class="list-row"><span class="badge ' + kindBadge(t.kind) + '" style="min-width:5.6rem">' + kindLabel(t.kind) + '</span>' +
          '<div class="grow"><div class="ttl"' + (t.undone ? ' style="text-decoration:line-through;opacity:.6"' : '') + '>' + Math.abs(t.qty) + ' × ' + esc(t.item) + '</div>' +
          '<div class="sub">' + esc(t.who || '—') + ' · ' + esc(when(t.created_at)) + (t.note ? ' · ' + esc(t.note) : '') + '</div></div></div>';
      }).join('') + '</div><div class="text-center mt-2"><a href="#/reports">See all activity →</a></div>' : '<div class="empty">No activity yet.</div>'));
    paintToiCard(true);
    paintBroadcastBanner(); paintPushPrompt();
    var co = qs('#copyOrder'); if (co) co.addEventListener('click', function () { copyText(reorderText(d.low)); });
    var cc = qs('#csvOrder'); if (cc) cc.addEventListener('click', function () {
      download('KRD-reorder-' + todayKey() + '.csv', toCsv([['Item', 'Code', 'Category', 'Unit', 'On hand', 'Par', 'Suggested order']].concat(
        d.low.map(function (i) { return [i.name, i.code || '', i.category, i.unit, i.on_hand, i.par, i.suggest]; }))));
    });
  }

  // ------------------------------------------------------------------
  //  ADMINISTRATOR HOME & SHARE THE APP
  // ------------------------------------------------------------------
  function uniAction(n) { return '<a class="action" href="#/uniforms">' + I.shirt + 'Uniforms' + (n ? ' <span class="badge bg-danger ms-1">' + n + '</span>' : '') + '</a>'; }
  async function viewOfficeHome() {
    loading();
    var st = await call('list_stocktakes');
    try { S.pulse = await call('heartbeat', null, { bg: true }); } catch (_) {}
    var open = st.find(function (x) { return x.status === 'open'; });
    render('<div id="bcBanner"></div><div id="pushPrompt"></div>' +
      '<div class="page-title"><h4>G\'day, ' + esc(S.me.name.split(' ')[0]) + '</h4><span class="small text-muted">' + esc(fmtDay(new Date().toISOString())) + '</span></div>' +
      '<div id="toiCard"></div>' +
      (open ? '<div class="alert alert-info d-flex align-items-center justify-content-between gap-2"><span>A stocktake is in progress.</span><a class="btn btn-sm btn-primary" href="#/count">Continue</a></div>' : '') +
      '<div class="action-grid mb-3">' +
        '<a class="action primary" href="#/take">' + I.take + 'Take items</a>' +
        '<a class="action" href="#/receive">' + I.truck + 'Receive delivery</a>' +
        '<a class="action" href="#/count">' + I.count + 'Stocktake</a>' +
        '<a class="action" href="#/staff">' + I.users + 'Staff</a>' +
        '<a class="action" href="#/broadcasts/new">' + I.megaphone + 'Depot Announcement</a>' +
        uniAction(S.pulse.uniforms_open) +
      '</div>' +
      faultBlock() +
      '<div class="list"><a class="list-row" href="#/share"><span style="width:26px;color:var(--qr-light-blue)">' + I.export + '</span><div class="grow"><div class="ttl">Share the app</div><div class="sub">Send the link to the crew</div></div><span class="text-muted">›</span></a></div>');
    paintBroadcastBanner(); paintPushPrompt(); paintToiCard(true);
  }

  function viewShare() {
    var url = location.origin + location.pathname;
    render('<div class="page-title"><h4>Share the app</h4></div>' +
      '<div class="card mb-3"><div class="card-body">' +
        '<p class="mb-2">Send the crew this link. They open it on their phone, tap their name, and sign in with the PIN you give them.</p>' +
        '<div class="input-group mb-3"><input class="form-control" readonly value="' + esc(url) + '" id="shareUrl" aria-label="App link"><button class="btn btn-outline-primary" id="shareCopy">Copy</button></div>' +
        (navigator.share ? '<button class="btn btn-primary w-100 mb-2" id="shareNative">Share by text, email or Teams…</button>' : '') +
        '<a class="btn btn-outline-secondary w-100" href="sms:?&body=' + encodeURIComponent('Kippa Crew app: ' + url) + '">Send as a text message</a>' +
      '</div></div>' +
      '<div class="card"><div class="card-header">Tell them to</div><div class="card-body"><ol class="mb-0">' +
        '<li>Open the link on their phone.</li>' +
        '<li>Tap their name and enter their PIN, then choose their own.</li>' +
        '<li>Add it to the home screen. <b>iPhone:</b> Safari → Share → Add to Home Screen. <b>Android:</b> ⋮ → Install app.</li>' +
        '<li>Go to <b>Me → Turn on notifications</b>.</li></ol></div></div>');
    qs('#shareCopy').addEventListener('click', function () { copyText(url); });
    var sn = qs('#shareNative');
    if (sn) sn.addEventListener('click', function () { navigator.share({ title: 'Kippa Crew', text: 'Kippa Crew – the Kippa Ring Depot app', url: url }).catch(function () {}); });
  }

  // ------------------------------------------------------------------
  //  MORE (admin menu)
  // ------------------------------------------------------------------
  function viewMore() {
    function row(href, icon, t, s) { return '<a class="list-row" href="' + href + '"><span style="width:26px;color:var(--qr-light-blue)">' + icon + '</span><div class="grow"><div class="ttl">' + t + '</div><div class="sub">' + s + '</div></div><span class="text-muted">›</span></a>'; }
    if (isAdministrator()) {
      render('<div class="page-title"><h4>More</h4></div>' +
        '<div class="list mb-3">' +
          row('#/broadcasts/new', I.megaphone, 'Send a Depot Announcement', 'A notice to everyone, with PDFs & photos') +
          row('#/receive', I.truck, 'Receive a delivery', 'Add stock that has arrived') +
          row('#/uniforms', I.shirt, 'Uniform collections', 'Orders from TRACKS coming to the depot') +
          row('#/faults', I.wrench, 'Report a fault', 'Building and facilities faults') +
          row('#/count', I.count, 'Stocktake', 'Blind count of the store room') +
        '</div><div class="list mb-3">' +
          row('#/staff', I.users, 'Staff', 'Add people, reset PINs') +
          row('#/share', I.export, 'Share the app', 'Send the link to the crew') +
          row('#/history', I.history, 'My takes', 'What you have logged yourself') +
          row('#/me', I.me, 'My account', 'Change PIN, notifications, sign out') +
        '</div>');
      return;
    }
    render('<div class="page-title"><h4>More</h4></div>' +
      '<div class="list mb-3">' +
        row('#/broadcasts', I.megaphone, 'TOI Broadcasts', 'Notices to everyone, with PDFs & photos') +
        row('#/receive', I.truck, 'Receive a delivery', 'Add stock that has arrived') +
        row('#/shifts', I.phone, 'My shifts', 'TOI on duty card and Call TOI button') +
        row('#/uniforms', I.shirt, 'Uniform collections', 'Orders from TRACKS coming to the depot') +
        row('#/faults', I.wrench, 'Report a fault', 'Building and facilities faults') +
        row('#/tracks', I.export, 'TRACKS entry', 'Everything taken since you last entered it') +
        row('#/reports', I.chart, 'Reports', 'Usage by item and by person, CSV export') +
        row('#/stock', I.stock, 'Items & par levels', 'Add, edit, adjust stock') +
        row('#/secondary', I.stock, 'Secondary store', 'Only you see this: extra stock and transfers to FOH') +
        row('#/import', I.upload, 'Import items', 'Paste your list from Excel') +
      '</div><div class="list mb-3">' +
        row('#/staff', I.users, 'Staff', 'Add people, reset PINs') +
        row('#/suggestions', I.bulb, 'Suggestion box' + (S.pulse.suggestions_new ? ' <span class="badge bg-danger">' + S.pulse.suggestions_new + ' new</span>' : ''), 'Anonymous ideas and feedback from the crew') +
        row('#/whatsnew', I.megaphone, 'What\'s New', 'Post app updates & notes everyone sees once') +
        row('#/share', I.export, 'Share the app', 'Send the link to the crew') +
        row('#/settings', I.gear, 'Settings', 'Emails, notifications, TRACKS link') +
        row('#/history', I.history, 'My takes', 'What you have logged yourself') +
        row('#/me', I.me, 'My account', 'Change PIN, sign out, install app') +
      '</div>');
  }

  // ------------------------------------------------------------------
  //  STOCK (items & par)
  // ------------------------------------------------------------------
  var stockFilter = { q: '', low: false };
  async function viewStock(lowParam) {
    if (lowParam) stockFilter.low = true;
    loading();
    var items = await call('list_items');
    S.items = items; S.anyImg = items.some(function (i) { return i.img; });
    render('<div class="page-title"><h4>Items & stock</h4><button class="btn btn-primary" id="addItem">' + '+ Add item</button></div>' +
      '<div class="search-bar"><input class="form-control mb-2" id="sSearch" type="search" placeholder="Search items…" value="' + esc(stockFilter.q) + '">' +
      '<div class="seg mb-1"><button data-f="all" class="' + (stockFilter.low ? '' : 'active') + '">All (' + items.length + ')</button>' +
      '<button data-f="low" class="' + (stockFilter.low ? 'active' : '') + '">At or below par (' + items.filter(function (i) { return i.low; }).length + ')</button></div></div>' +
      '<div id="stockList"></div>' +
      '<div class="d-flex gap-2 mt-3 flex-wrap"><a class="btn btn-outline-primary" href="#/import">' + 'Import list</a>' +
      '<button class="btn btn-outline-primary" id="expItems">Download items CSV</button></div>');
    function paint() {
      var q = stockFilter.q.toLowerCase(), lastCat = null, html = '';
      var list = items.filter(function (i) { return (!stockFilter.low || i.low) && (!q || (i.name + ' ' + i.category + ' ' + (i.code || '')).toLowerCase().indexOf(q) >= 0); });
      list.forEach(function (i) {
        if (i.category !== lastCat) { if (lastCat !== null) html += '</div>'; html += '<div class="cat-head">' + esc(i.category) + '</div><div class="list">'; lastCat = i.category; }
        var pct = i.par > 0 ? Math.min(100, Math.round(i.on_hand / (Math.max(i.order_up_to || i.par * 2, 1)) * 100)) : 100;
        html += '<button class="list-row" data-edit="' + i.id + '">' + thumbHtml(i, S.anyImg).replace('<button type="button" class="thumb"', '<span class="thumb"').replace('</button>', '</span>').replace(/ data-zoom="[^"]*"/, '') + '<div class="grow"><div class="ttl">' + esc(i.name) + '</div>' +
          '<div class="sub">' + esc(i.unit) + (i.code ? ' · ' + esc(i.code) : '') + ' · par ' + i.par + '</div>' +
          (i.par > 0 ? '<div class="low-bar' + (i.low ? ' is-low' : '') + '"><span style="width:' + Math.max(pct, 3) + '%"></span></div>' : '') + '</div>' +
          '<div class="text-end"><div class="fs-4 fw-bold' + (i.low ? ' text-danger' : '') + '" style="line-height:1">' + i.on_hand + '</div>' +
          (i.low ? '<span class="badge bg-danger">Order ' + i.suggest + '</span>' : '<div class="small text-muted">on hand</div>') + '</div></button>';
      });
      if (lastCat !== null) html += '</div>';
      qs('#stockList').innerHTML = html || '<div class="empty">' + (items.length ? 'Nothing matches.' : 'No items yet. Add one or import your list.') + '</div>';
      paintThumbs();
    }
    paint(); loadThumbs(items);
    qs('#sSearch').addEventListener('input', debounce(function (e) { stockFilter.q = e.target.value; paint(); }, 120));
    on($app, 'click', '[data-f]', function (e, b) { stockFilter.low = b.getAttribute('data-f') === 'low'; qsa('[data-f]').forEach(function (x) { x.classList.toggle('active', x === b); }); paint(); });
    on($app, 'click', '[data-edit]', function (e, b) { editItem(items.find(function (i) { return i.id === b.getAttribute('data-edit'); }), items); });
    qs('#addItem').addEventListener('click', function () { editItem(null, items); });
    qs('#expItems').addEventListener('click', function () {
      download('KRD-items-' + todayKey() + '.csv', toCsv([['name', 'category', 'unit', 'code', 'on_hand', 'par', 'order_up_to', 'max_per_take']].concat(
        items.map(function (i) { return [i.name, i.category, i.unit, i.code || '', i.on_hand, i.par, i.order_up_to == null ? '' : i.order_up_to, i.max_per_take == null ? '' : i.max_per_take]; }))));
    });
  }

  function editItem(item, items) {
    var isNew = !item; item = item || { name: '', category: '', unit: 'each', code: '', on_hand: 0, par: 0, order_up_to: null, max_per_take: null };
    var cats = Array.from(new Set(items.map(function (i) { return i.category; }))).sort();
    var units = Array.from(new Set(['each', 'pack', 'box', 'bottle', 'can', 'pair', 'roll', 'tube'].concat(items.map(function (i) { return i.unit; })))).sort();
    function f(id, label, val, type, extra) {
      return '<div class="' + (extra && extra.col || 'col-12') + '"><label class="form-label" for="' + id + '">' + label + '</label>' +
        '<input class="form-control" id="' + id + '" value="' + esc(val == null ? '' : val) + '" ' + (type === 'num' ? 'type="number" inputmode="numeric" min="0" step="1"' : 'type="text"') +
        (extra && extra.list ? ' list="' + extra.list + '"' : '') + (extra && extra.req ? ' required' : '') + '>' + (extra && extra.help ? '<div class="form-text">' + extra.help + '</div>' : '') + '</div>';
    }
    var w = sheet({
      title: isNew ? 'Add item' : 'Edit item',
      body: '<div class="item-photo mb-3"><div class="item-photo-box" id="iPhotoBox">' +
          (item.img && IMG[item.id] ? '<img src="' + IMG[item.id].url + '" alt="">' : '<span class="text-muted small">No photo</span>') + '</div>' +
          '<div class="d-flex flex-column gap-2"><label class="btn btn-outline-primary mb-0">' + (item.img ? 'Change photo' : 'Add photo') +
          '<input type="file" accept="image/*" id="iPhoto" hidden></label>' +
          '<button type="button" class="btn btn-outline-danger' + (item.img ? '' : ' d-none') + '" id="iPhotoRm">Remove photo</button>' +
          '<div class="small text-muted" id="iPhotoMsg">Staff see this when taking items.</div></div></div>' +
        '<form id="itemForm" class="row g-3">' +
        f('iName', 'Item name', item.name, 'text', { req: true }) +
        f('iCat', 'Category', item.category, 'text', { col: 'col-6', list: 'catList' }) +
        f('iUnit', 'Unit', item.unit, 'text', { col: 'col-6', list: 'unitList' }) +
        f('iOn', 'On hand now', item.on_hand, 'num', { col: 'col-6' }) +
        f('iPar', 'Par level', item.par, 'num', { col: 'col-6', help: 'Reorder alert at or below this' }) +
        f('iUpTo', 'Order up to', item.order_up_to, 'num', { col: 'col-6', help: 'Blank = 2 × par' }) +
        f('iMax', 'Max per take', item.max_per_take, 'num', { col: 'col-6', help: 'Blank = no limit' }) +
        f('iCode', 'TRACKS / supplier code', item.code, 'text', { help: 'Optional — shown on the TRACKS entry sheet' }) +
        '<div class="col-12 d-none" id="adjWrap"><label class="form-label" for="iAdj">Reason for stock change</label><input class="form-control" id="iAdj" placeholder="e.g. found extra, damaged, correction"></div>' +
        '<datalist id="catList">' + cats.map(function (c) { return '<option value="' + esc(c) + '">'; }).join('') + '</datalist>' +
        '<datalist id="unitList">' + units.map(function (c) { return '<option value="' + esc(c) + '">'; }).join('') + '</datalist>' +
        '</form>',
      onClose: function () { if (changedPhoto) route(); },
      foot: (isNew ? '' : '<button class="btn btn-outline-danger me-auto" id="iArchive">Remove</button>') +
        '<button class="btn btn-outline-secondary" data-close>Cancel</button><button class="btn btn-primary" id="iSave">Save</button>'
    });
    var onIn = qs('#iOn', w), pendingPhoto = null;
    qs('#iPhoto', w).addEventListener('change', async function (e) {
      var file = e.target.files && e.target.files[0]; e.target.value = ''; if (!file) return;
      var box = qs('#iPhotoBox', w), msg = qs('#iPhotoMsg', w);
      try {
        if (isNew) {
          pendingPhoto = file; var prev = await itemPhotoBlob(file);
          box.innerHTML = '<img src="' + URL.createObjectURL(prev) + '" alt="">'; msg.textContent = 'Photo will be saved with the item.';
        } else {
          msg.textContent = 'Uploading…';
          await uploadItemPhoto(item.id, file);
          box.innerHTML = '<img src="' + IMG[item.id].url + '" alt="">'; msg.textContent = 'Photo saved ✓';
          qs('#iPhotoRm', w).classList.remove('d-none'); changedPhoto = true;
          qs('.item-photo label', w).firstChild.nodeValue = 'Change photo';
        }
      } catch (err) { msg.textContent = ''; errToast(err); }
    });
    var changedPhoto = false;
    qs('#iPhotoRm', w).addEventListener('click', async function () {
      if (isNew) { pendingPhoto = null; qs('#iPhotoBox', w).innerHTML = '<span class="text-muted small">No photo</span>'; return; }
      try {
        await call('remove_item_image', { p_item_id: item.id }, { bg: true }); delete IMG[item.id];
        qs('#iPhotoBox', w).innerHTML = '<span class="text-muted small">No photo</span>'; qs('#iPhotoRm', w).classList.add('d-none');
        qs('#iPhotoMsg', w).textContent = 'Photo removed'; changedPhoto = true;
      } catch (err) { errToast(err); }
    });
    if (!isNew) onIn.addEventListener('input', function () { qs('#adjWrap', w).classList.toggle('d-none', int(onIn.value) === item.on_hand); });
    qs('#iSave', w).addEventListener('click', async function () {
      var form = qs('#itemForm', w); if (!form.reportValidity()) return;
      try {
        var saved = await call('save_item', { p_item: {
          id: isNew ? null : item.id, name: qs('#iName', w).value, category: qs('#iCat', w).value, unit: qs('#iUnit', w).value,
          code: qs('#iCode', w).value, on_hand: int(onIn.value) || 0, par: int(qs('#iPar', w).value) || 0,
          order_up_to: int(qs('#iUpTo', w).value), max_per_take: int(qs('#iMax', w).value), adjust_note: qs('#iAdj', w).value } });
        if (isNew && pendingPhoto) { try { await uploadItemPhoto(saved.id, pendingPhoto); } catch (err) { toast('Item saved, but the photo failed: ' + err.message, true); } }
        closeSheet(); toast(isNew ? 'Item added' : 'Saved'); route();
      } catch (err) { errToast(err); }
    });
    var ar = qs('#iArchive', w);
    if (ar) ar.addEventListener('click', async function () {
      if (!(await confirmSheet('Remove ' + item.name + '?', '<p>It will disappear from the list. Its history stays in reports.</p>', 'Remove', true))) return;
      try { await call('archive_item', { p_item_id: item.id }); toast('Removed'); route(); } catch (err) { errToast(err); }
    });
  }

  // ------------------------------------------------------------------
  //  IMPORT ITEMS (paste from Excel / CSV)
  // ------------------------------------------------------------------
  var HEADS = {
    name: /^(item|item ?name|name|description|product)$/,
    category: /^(category|cat|group|type)$/,
    unit: /^(unit|uom|unit of measure|units)$/,
    code: /^(code|sku|tracks ?code|item ?code|part ?(no|number)|supplier ?code)$/,
    on_hand: /^(on ?hand|soh|stock|qty|quantity|stock on hand|current)$/,
    par: /^(par|par ?level|min|minimum|reorder ?(point|level)?)$/,
    order_up_to: /^(order ?up ?to|max|maximum|target)$/,
    max_per_take: /^(max ?per ?take|limit|take ?limit)$/
  };
  function parseTable(text) {
    var lines = text.replace(/\r/g, '').split('\n').filter(function (l) { return l.trim(); });
    if (!lines.length) return { rows: [], cols: [] };
    var delim = lines[0].indexOf('\t') >= 0 ? '\t' : ',';
    function split(line) {
      if (delim === '\t') return line.split('\t');
      var out = [], cur = '', q = false;
      for (var i = 0; i < line.length; i++) {
        var ch = line[i];
        if (q) { if (ch === '"' && line[i + 1] === '"') { cur += '"'; i++; } else if (ch === '"') q = false; else cur += ch; }
        else if (ch === '"') q = true; else if (ch === ',') { out.push(cur); cur = ''; } else cur += ch;
      }
      out.push(cur); return out;
    }
    var head = split(lines[0]).map(function (h) { return h.trim().toLowerCase().replace(/[_\-]+/g, ' ').replace(/\s+/g, ' '); });
    var cols = head.map(function (h) { for (var k in HEADS) if (HEADS[k].test(h)) return k; return null; });
    var hasHeader = cols.indexOf('name') >= 0;
    if (!hasHeader) cols = ['name', 'category', 'unit', 'on_hand', 'par', 'order_up_to', 'code', 'max_per_take'];
    var rows = (hasHeader ? lines.slice(1) : lines).map(function (l) {
      var cells = split(l), r = {};
      cols.forEach(function (c, i) {
        if (!c) return; var v = (cells[i] || '').trim();
        if (/^(on_hand|par|order_up_to|max_per_take)$/.test(c)) { v = v === '' ? null : int(v.replace(/[^\d\-]/g, '')); }
        r[c] = v;
      });
      return r;
    }).filter(function (r) { return r.name; });
    return { rows: rows, cols: cols.filter(Boolean), hasHeader: hasHeader };
  }
  function viewImport() {
    render('<div class="page-title"><h4>Import items</h4></div>' +
      '<div class="alert alert-info"><b>Easiest way:</b> select your list in Excel (including the heading row) → Copy → paste below.<br>' +
      'Recognised headings: <b>Item</b>, Category, Unit, Code, On hand, Par, Order up to, Max per take. Only <b>Item</b> is required.<br>' +
      'Items that already exist (same name) are <b>updated</b>; blank cells keep the current value.</div>' +
      '<textarea class="form-control mb-2" id="impText" rows="9" placeholder="Item\tCategory\tUnit\tOn hand\tPar\nSunscreen 1L\tSun & Bugs\tbottle\t10\t4"></textarea>' +
      '<div class="d-flex gap-2 flex-wrap mb-3"><button class="btn btn-primary" id="impPreview">Preview</button>' +
      '<button class="btn btn-outline-primary" id="impTemplate">Download template</button>' +
      '<label class="btn btn-outline-primary mb-0">Open CSV file<input type="file" accept=".csv,.txt,text/csv" id="impFile" hidden></label></div>' +
      '<div id="impOut"></div>');
    var parsed = null;
    function preview() {
      parsed = parseTable(qs('#impText').value);
      if (!parsed.rows.length) { qs('#impOut').innerHTML = '<div class="alert alert-warning">No rows found. Make sure there is an <b>Item</b> column.</div>'; return; }
      var cols = ['name', 'category', 'unit', 'code', 'on_hand', 'par', 'order_up_to', 'max_per_take'].filter(function (c) { return parsed.cols.indexOf(c) >= 0; });
      var labels = { name: 'Item', category: 'Category', unit: 'Unit', code: 'Code', on_hand: 'On hand', par: 'Par', order_up_to: 'Up to', max_per_take: 'Max/take' };
      var existing = S.items.map(function (i) { return i.name.toLowerCase(); });
      qs('#impOut').innerHTML = (parsed.hasHeader ? '' : '<div class="alert alert-warning">No heading row found — columns were read in the template order.</div>') +
        '<div class="card"><div class="card-header">' + plural(parsed.rows.length, 'row') + ' ready</div><div class="table-responsive"><table class="table table-stack"><thead><tr><th></th>' +
        cols.map(function (c) { return '<th>' + labels[c] + '</th>'; }).join('') + '</tr></thead><tbody>' +
        parsed.rows.map(function (r) {
          var upd = existing.indexOf(String(r.name).toLowerCase()) >= 0;
          return '<tr><td><span class="badge ' + (upd ? 'bg-warning' : 'bg-success') + '">' + (upd ? 'Update' : 'New') + '</span></td>' +
            cols.map(function (c) { return '<td data-label="' + labels[c] + '">' + esc(r[c] == null ? '' : r[c]) + '</td>'; }).join('') + '</tr>';
        }).join('') + '</tbody></table></div><div class="card-body"><button class="btn btn-success btn-lg w-100" id="impGo">Import ' + plural(parsed.rows.length, 'item') + '</button></div></div>';
      qs('#impGo').addEventListener('click', async function (e) {
        e.currentTarget.disabled = true;
        try { var r = await call('import_items', { p_rows: parsed.rows }); toast(r.added + ' added, ' + r.updated + ' updated'); location.hash = '#/stock'; }
        catch (err) { e.currentTarget.disabled = false; errToast(err); }
      });
    }
    qs('#impPreview').addEventListener('click', preview);
    qs('#impTemplate').addEventListener('click', function () {
      download('KRD-items-template.csv', toCsv([['Item', 'Category', 'Unit', 'Code', 'On hand', 'Par', 'Order up to', 'Max per take'],
        ['Sunscreen SPF50+ 1L pump', 'Sun & Bugs', 'bottle', '', 10, 4, 12, ''], ['Batteries AA (4 pack)', 'Batteries', 'pack', '', 12, 5, 20, 2]]));
    });
    qs('#impFile').addEventListener('change', function (e) {
      var f = e.target.files[0]; if (!f) return;
      var rd = new FileReader(); rd.onload = function () { qs('#impText').value = String(rd.result).replace(/^﻿/, ''); preview(); }; rd.readAsText(f);
    });
    if (!S.items.length) call('list_items').then(function (x) { S.items = x; }).catch(function () {});
  }

  // ------------------------------------------------------------------
  //  RECEIVE DELIVERY
  // ------------------------------------------------------------------
  async function viewReceive() {
    loading();
    var items = await call('list_items'), qty = {}, q = '';
    render('<div class="page-title"><h4>Receive a delivery</h4></div>' +
      '<p class="text-muted" style="margin-top:-.5rem">Enter how many of each item arrived.' + (isAdmin() ? ' Low items are listed first.' : '') + '</p>' +
      '<div class="search-bar"><input class="form-control" id="rSearch" type="search" placeholder="Search items…"></div>' +
      '<div id="rList" class="item-list"></div>' +
      '<div class="cart-bar" id="rBar"></div>');
    var sorted = items.slice().sort(function (a, b) { return ((b.low ? 1 : 0) - (a.low ? 1 : 0)) || a.name.localeCompare(b.name); });
    function paint() {
      var ql = q.toLowerCase();
      qs('#rList').innerHTML = sorted.filter(function (i) { return !ql || i.name.toLowerCase().indexOf(ql) >= 0; }).map(function (i) {
        return '<div class="count-row' + (qty[i.id] ? ' is-counted' : '') + '"><div class="grow"><div class="item-name">' + esc(i.name) + '</div>' +
          '<div class="item-meta">' + esc(i.unit) + (i.on_hand != null ? ' · on hand ' + i.on_hand : '') + (i.low ? ' · <span class="text-danger fw-bold">suggest ' + i.suggest + '</span>' : '') + '</div></div>' +
          '<input class="form-control" type="number" inputmode="numeric" min="0" placeholder="0" data-r="' + i.id + '" value="' + (qty[i.id] || '') + '" aria-label="Received ' + esc(i.name) + '"></div>';
      }).join('') || '<div class="empty">No items.</div>';
    }
    function bar() {
      var n = Object.keys(qty).length;
      qs('#rBar').innerHTML = n ? '<button class="btn btn-success btn-lg" type="button"><span>Save delivery (' + plural(n, 'line') + ')</span><span>→</span></button>' : '';
    }
    paint(); bar();
    qs('#rSearch').addEventListener('input', debounce(function (e) { q = e.target.value; paint(); }, 120));
    on($app, 'input', '[data-r]', function (e, inp) {
      var v = int(inp.value); if (v > 0) qty[inp.getAttribute('data-r')] = v; else delete qty[inp.getAttribute('data-r')];
      inp.closest('.count-row').classList.toggle('is-counted', v > 0); bar();
    });
    qs('#rBar').addEventListener('click', function (e) {
      if (!e.target.closest('button')) return;
      var lines = Object.keys(qty).map(function (id) { return { item: items.find(function (i) { return i.id === id; }), qty: qty[id] }; });
      var w = sheet({ title: 'Confirm delivery',
        body: '<table class="table"><thead><tr><th>Item</th><th class="num">Received</th></tr></thead><tbody>' +
          lines.map(function (l) { return '<tr><td>' + esc(l.item.name) + '</td><td class="num fw-bold">+' + l.qty + ' ' + esc(l.item.unit) + '</td></tr>'; }).join('') + '</tbody></table>' +
          '<label class="form-label mt-3" for="rNote">Delivery note <span class="fw-normal text-muted">(optional)</span></label><input class="form-control" id="rNote" placeholder="e.g. supplier, docket number">',
        foot: '<button class="btn btn-outline-secondary" data-close>Back</button><button class="btn btn-success" id="rGo">Add to stock</button>' });
      qs('#rGo', w).addEventListener('click', async function (ev) {
        ev.currentTarget.disabled = true;
        try {
          await call('receive_stock', { p_lines: lines.map(function (l) { return { item_id: l.item.id, qty: l.qty }; }), p_note: qs('#rNote', w).value });
          closeSheet(); toast('Delivery added to stock'); location.hash = isAdmin() ? '#/stock' : '#/';
        } catch (err) { ev.currentTarget.disabled = false; errToast(err); }
      });
    });
  }


  // ------------------------------------------------------------------
  //  SECONDARY STORE — extra stock behind the front-of-house store.
  //  Manager only: the server refuses everyone else, and nothing here
  //  is sent to staff or Administrators.
  // ------------------------------------------------------------------
  var SEC = { tab: 'restock', q: '' };
  function secKindBadge(k) { return k === 'transfer' ? 'bg-info' : k === 'receive' ? 'bg-success' : 'bg-secondary'; }
  function secKindLabel(k) { return { transfer: 'To FOH', receive: 'Received', count: 'Count' }[k] || k; }
  async function viewSecondary() {
    loading();
    var items = await call('list_secondary'), log = null, pick = {}, picked = false;
    function lowItems() { return items.filter(function (i) { return i.low; }); }
    function initPick() {
      pick = {}; lowItems().forEach(function (i) { if (i.secondary > 0) pick[i.id] = Math.min(i.need, i.secondary); });
    }
    initPick();
    render('<div class="page-title"><h4>Secondary store</h4><span class="badge bg-navy">Only you can see this</span></div>' +
      '<div class="seg mb-2" id="secTabs"><button data-t="restock">Restock FOH</button><button data-t="all">All items</button><button data-t="log">History</button></div>' +
      '<div id="secBody"></div>');
    function tabs() { qsa('#secTabs button').forEach(function (b) { b.classList.toggle('active', b.getAttribute('data-t') === SEC.tab); }); }
    function lv(i) { return 'FOH ' + i.on_hand + (i.par > 0 ? ' of par ' + i.par : '') + ' · ' + esc(i.unit); }

    function paintRestock() {
      var low = lowItems(), can = low.filter(function (i) { return i.secondary > 0; }), none = low.filter(function (i) { return i.secondary <= 0; });
      var h = '<p class="text-muted small" style="margin-top:-.25rem">Items at or below par at the front of house. The amounts are suggestions: change an amount, or clear the box to leave that item out.</p>';
      if (!low.length) h += '<div class="empty">Front of house is stocked above par. Nothing to move.<br><span class="small">To move other items, use the <b>All items</b> tab.</span></div>';
      h += can.map(function (i) {
        var q = pick[i.id];
        return '<div class="count-row' + (q ? ' is-counted' : '') + '"><div class="grow"><div class="item-name">' + esc(i.name) + '</div>' +
          '<div class="item-meta">' + lv(i) + ' · <b>secondary ' + i.secondary + '</b> · <span class="text-danger fw-bold">needs ' + i.need + '</span></div></div>' +
          '<input class="form-control" type="number" inputmode="numeric" min="0" max="' + i.secondary + '" placeholder="0" data-t="' + i.id + '" value="' + (q || '') + '" aria-label="Move ' + esc(i.name) + ' to front of house"></div>';
      }).join('');
      if (none.length) h += '<div class="cat-head mt-3">Low, but none in the secondary store</div><div class="list">' + none.map(function (i) {
        return '<div class="list-row"><div class="grow"><div class="ttl">' + esc(i.name) + '</div><div class="sub">' + lv(i) + ' · needs ' + i.need + '</div></div><span class="badge bg-danger">Order</span></div>';
      }).join('') + '</div>';
      qs('#secBody').innerHTML = h + '<div class="cart-bar" id="secBar"></div>';
      bar();
    }
    function bar() {
      var el = qs('#secBar'); if (!el) return;
      var n = Object.keys(pick).length, units = Object.keys(pick).reduce(function (a, k) { return a + pick[k]; }, 0);
      el.innerHTML = n ? '<button class="btn btn-success btn-lg" type="button"><span>Move ' + plural(units, 'unit') + ' to FOH (' + plural(n, 'item') + ')</span><span>→</span></button>' : '';
    }
    function paintAll() {
      var q = SEC.q.toLowerCase(), last = null, h = '';
      var list = items.filter(function (i) { return !q || (i.name + ' ' + i.category + ' ' + (i.code || '')).toLowerCase().indexOf(q) >= 0; });
      list.forEach(function (i) {
        if (i.category !== last) { if (last !== null) h += '</div>'; h += '<div class="cat-head">' + esc(i.category) + '</div><div class="list">'; last = i.category; }
        h += '<button class="list-row" data-i="' + i.id + '"><div class="grow"><div class="ttl">' + esc(i.name) + '</div><div class="sub' + (i.low ? ' text-danger' : '') + '">' + lv(i) + (i.low ? ' · low' : '') + '</div></div>' +
          '<div class="text-end"><div class="fs-4 fw-bold" style="line-height:1">' + i.secondary + '</div><div class="small text-muted">secondary</div></div></button>';
      });
      if (last !== null) h += '</div>';
      qs('#secBody').innerHTML = '<div class="search-bar"><input class="form-control mb-2" id="secSearch" type="search" placeholder="Search items…" value="' + esc(SEC.q) + '"></div>' +
        '<div class="d-flex gap-2 mb-3 flex-wrap"><a class="btn btn-outline-primary" href="#/secondary/receive">Receive a delivery</a><a class="btn btn-outline-primary" href="#/secondary/count">Count the store</a></div>' +
        '<div id="secList">' + (h || '<div class="empty">' + (items.length ? 'Nothing matches.' : 'No items yet. Add items under Items & stock first.') + '</div>') + '</div>';
      qs('#secSearch').addEventListener('input', debounce(function (e) { SEC.q = e.target.value; var pos = e.target.selectionStart; paintAll(); var s = qs('#secSearch'); s.focus(); try { s.setSelectionRange(pos, pos); } catch (_) {} }, 150));
    }
    async function paintLog() {
      qs('#secBody').innerHTML = '<div class="empty">Loading…</div>';
      if (!log) { try { log = await call('list_secondary_log', { p_limit: 100 }); } catch (e) { if (e.kind !== 'stale') errToast(e); return; } }
      if (SEC.tab !== 'log') return;
      qs('#secBody').innerHTML = log.length ? '<div class="list">' + log.map(function (g) {
        var ch = (g.secondary_change > 0 ? '+' : '') + g.secondary_change + ' secondary' + (g.foh_change ? ', +' + g.foh_change + ' FOH' : '');
        return '<div class="list-row"><span class="badge ' + secKindBadge(g.kind) + '" style="min-width:5rem">' + secKindLabel(g.kind) + '</span><div class="grow"><div class="ttl">' + esc(g.item) + '</div><div class="sub">' + esc(ch) + ' · ' + esc(when(g.created_at)) + (g.note ? ' · ' + esc(g.note) : '') + '</div></div></div>';
      }).join('') + '</div>' : '<div class="empty">Nothing moved yet.</div>';
    }
    function paint() { tabs(); if (SEC.tab === 'all') paintAll(); else if (SEC.tab === 'log') paintLog(); else paintRestock(); }
    async function reload() { log = null; items = await call('list_secondary'); initPick(); paint(); }
    paint();
    on($app, 'click', '#secTabs [data-t]', function (e, b) { SEC.tab = b.getAttribute('data-t'); paint(); });
    on($app, 'input', 'input[data-t]', function (e, inp) {
      var v = int(inp.value), it = items.find(function (i) { return i.id === inp.getAttribute('data-t'); });
      if (v > it.secondary) { v = it.secondary; inp.value = v; }
      if (v > 0) pick[it.id] = v; else delete pick[it.id];
      inp.closest('.count-row').classList.toggle('is-counted', v > 0); bar();
    });
    on($app, 'click', '#secBar button', function () {
      var lines = Object.keys(pick).map(function (id) { return { item: items.find(function (i) { return i.id === id; }), qty: pick[id] }; });
      var w = sheet({ title: 'Move to front of house',
        body: '<table class="table"><thead><tr><th>Item</th><th class="num">Move</th><th class="num">FOH after</th></tr></thead><tbody>' +
          lines.map(function (l) { return '<tr><td>' + esc(l.item.name) + '</td><td class="num fw-bold">' + l.qty + '</td><td class="num">' + (l.item.on_hand + l.qty) + '</td></tr>'; }).join('') + '</tbody></table>' +
          '<label class="form-label mt-2" for="secNote">Note <span class="fw-normal text-muted">(optional)</span></label><input class="form-control" id="secNote" maxlength="160" placeholder="e.g. weekly top-up">',
        foot: '<button class="btn btn-outline-secondary" data-close>Back</button><button class="btn btn-success" id="secGo">Move stock</button>' });
      qs('#secGo', w).addEventListener('click', async function (ev) {
        ev.currentTarget.disabled = true;
        try {
          var r = await call('secondary_transfer', { p_lines: lines.map(function (l) { return { item_id: l.item.id, qty: l.qty }; }), p_note: qs('#secNote', w).value });
          closeSheet(); toast(plural(r.units, 'unit') + ' moved to front of house'); pulse(); reload();
        } catch (err) { ev.currentTarget.disabled = false; errToast(err); }
      });
    });
    on($app, 'click', '[data-i]', function (e, b) { secItemSheet(items.find(function (i) { return i.id === b.getAttribute('data-i'); }), reload); });
  }

  // One item: move some to FOH, add stock, or set the count
  function secItemSheet(it, done) {
    var mode = it.low && it.secondary > 0 ? 'move' : (it.secondary > 0 ? 'move' : 'add');
    function body() {
      var label = { move: 'How many to move to the front of house?', add: 'How many are you adding to the secondary store?', set: 'What is the secondary store count now?' }[mode];
      var val = mode === 'move' ? (it.low ? Math.min(it.need, it.secondary) : '') : mode === 'set' ? it.secondary : '';
      return '<div class="d-flex gap-3 mb-3"><div class="card flex-fill text-center"><div class="card-body py-2"><div class="small text-muted">Front of house</div><div class="fs-3 fw-bold' + (it.low ? ' text-danger' : '') + '">' + it.on_hand + '</div><div class="small text-muted">' + (it.par > 0 ? 'par ' + it.par : 'no par') + '</div></div></div>' +
        '<div class="card flex-fill text-center"><div class="card-body py-2"><div class="small text-muted">Secondary store</div><div class="fs-3 fw-bold">' + it.secondary + '</div><div class="small text-muted">' + esc(it.unit) + '</div></div></div></div>' +
        '<div class="chips wrap mb-3" id="sMode">' + chipBtn('m', 'move', 'Move to FOH', mode === 'move') + chipBtn('m', 'add', 'Add stock', mode === 'add') + chipBtn('m', 'set', 'Set count', mode === 'set') + '</div>' +
        '<label class="form-label" for="sQty">' + label + '</label><input class="form-control mb-1" id="sQty" type="number" inputmode="numeric" min="0" step="1" value="' + val + '"' + (mode === 'move' ? ' max="' + it.secondary + '"' : '') + '>' +
        '<div class="form-text mb-3" id="sPrev"></div>' +
        '<label class="form-label" for="sNote">Note <span class="fw-normal text-muted">(optional)</span></label><input class="form-control" id="sNote" maxlength="160">';
    }
    var w = sheet({ title: it.name, body: '<div id="sBody"></div>', foot: '<button class="btn btn-outline-secondary" data-close>Cancel</button><button class="btn btn-primary" id="sGo">Save</button>' });
    function prev() {
      var q = int(qs('#sQty', w).value) || 0, go = qs('#sGo', w), p = qs('#sPrev', w);
      if (mode === 'move') { p.textContent = q > 0 ? 'Front of house becomes ' + (it.on_hand + q) + ', secondary becomes ' + Math.max(it.secondary - q, 0) + '.' : (it.secondary ? 'Up to ' + it.secondary + ' available.' : 'Nothing in the secondary store to move.'); go.disabled = !(q > 0 && q <= it.secondary); go.textContent = 'Move to FOH'; }
      else if (mode === 'add') { p.textContent = q > 0 ? 'Secondary becomes ' + (it.secondary + q) + '.' : ''; go.disabled = !(q > 0); go.textContent = 'Add stock'; }
      else { p.textContent = q !== it.secondary ? 'Secondary changes from ' + it.secondary + ' to ' + q + '.' : 'No change.'; go.disabled = (q === it.secondary) || qs('#sQty', w).value === ''; go.textContent = 'Save count'; }
    }
    function draw() { qs('#sBody', w).innerHTML = body(); prev(); }
    draw();
    on(w, 'click', '[data-m]', function (e, b) { mode = b.getAttribute('data-m'); draw(); });
    on(w, 'input', '#sQty', prev);
    qs('#sGo', w).addEventListener('click', async function (ev) {
      var q = int(qs('#sQty', w).value) || 0, note = qs('#sNote', w).value, btn = ev.currentTarget; btn.disabled = true;
      try {
        if (mode === 'move') await call('secondary_transfer', { p_lines: [{ item_id: it.id, qty: q }], p_note: note });
        else if (mode === 'add') await call('secondary_receive', { p_lines: [{ item_id: it.id, qty: q }], p_note: note });
        else await call('secondary_count', { p_lines: [{ item_id: it.id, counted: q }], p_note: note });
        closeSheet(); toast(mode === 'move' ? q + ' moved to front of house' : mode === 'add' ? q + ' added' : 'Count saved'); pulse(); done();
      } catch (err) { btn.disabled = false; errToast(err); }
    });
  }

  // Receive a delivery into, or count, the whole secondary store
  async function viewSecondaryBulk(mode) {
    loading();
    var items = await call('list_secondary'), val = {}, q = '', isCount = mode === 'count';
    render('<div class="page-title"><h4>' + (isCount ? 'Count the secondary store' : 'Receive into secondary store') + '</h4><a class="btn btn-sm btn-outline-secondary" href="#/secondary">Back</a></div>' +
      '<p class="text-muted" style="margin-top:-.5rem">' + (isCount ? 'Type what you counted. Items you leave blank are left alone.' : 'Type how many of each item arrived. They go into the secondary store, not the front of house.') + '</p>' +
      '<div class="search-bar"><input class="form-control" id="bSearch" type="search" placeholder="Search items…"></div>' +
      '<div id="bList" class="item-list"></div><div class="cart-bar" id="bBar"></div>');
    function paint() {
      var ql = q.toLowerCase();
      qs('#bList').innerHTML = items.filter(function (i) { return !ql || (i.name + ' ' + i.category).toLowerCase().indexOf(ql) >= 0; }).map(function (i) {
        return '<div class="count-row' + (val[i.id] != null ? ' is-counted' : '') + '"><div class="grow"><div class="item-name">' + esc(i.name) + '</div>' +
          '<div class="item-meta">' + esc(i.unit) + ' · in secondary ' + i.secondary + '</div></div>' +
          '<input class="form-control" type="number" inputmode="numeric" min="0" placeholder="' + (isCount ? i.secondary : '0') + '" data-b="' + i.id + '" value="' + (val[i.id] != null ? val[i.id] : '') + '" aria-label="' + (isCount ? 'Counted ' : 'Received ') + esc(i.name) + '"></div>';
      }).join('') || '<div class="empty">No items.</div>';
    }
    function bar() {
      var n = Object.keys(val).length;
      qs('#bBar').innerHTML = n ? '<button class="btn btn-success btn-lg" type="button"><span>' + (isCount ? 'Save count' : 'Add to secondary store') + ' (' + plural(n, 'line') + ')</span><span>→</span></button>' : '';
    }
    paint(); bar();
    qs('#bSearch').addEventListener('input', debounce(function (e) { q = e.target.value; paint(); }, 120));
    on($app, 'input', '[data-b]', function (e, inp) {
      var v = int(inp.value), id = inp.getAttribute('data-b');
      if (v != null && v >= 0 && (isCount || v > 0)) val[id] = v; else delete val[id];
      inp.closest('.count-row').classList.toggle('is-counted', val[id] != null); bar();
    });
    on($app, 'click', '#bBar button', async function (e, b) {
      b.disabled = true;
      try {
        var lines = Object.keys(val).map(function (id) { return isCount ? { item_id: id, counted: val[id] } : { item_id: id, qty: val[id] }; });
        await call(isCount ? 'secondary_count' : 'secondary_receive', { p_lines: lines, p_note: isCount ? null : 'Delivery' });
        toast(isCount ? 'Count saved' : 'Added to the secondary store'); SEC.tab = 'all'; location.hash = '#/secondary';
      } catch (err) { b.disabled = false; errToast(err); }
    });
  }

  // ------------------------------------------------------------------
  //  BLIND STOCKTAKE
  // ------------------------------------------------------------------
  async function viewCount() {
    loading();
    var st = await call('get_stocktake');
    if (!st) return viewCountStart();
    var filter = { q: '', uncounted: false }, pending = {};
    function counted() { return st.items.filter(function (i) { return i.counted != null; }).length; }
    render('<div class="page-title"><h4>Stocktake</h4><span class="badge bg-info">Blind count</span></div>' +
      '<div class="card mb-2"><div class="card-body py-2">' +
        '<div class="d-flex justify-content-between small fw-bold mb-1"><span id="cProg"></span><span class="text-muted">Started ' + esc(when(st.started_at)) + (st.started_by ? ' by ' + esc(st.started_by) : '') + '</span></div>' +
        '<div class="progress"><div class="progress-bar" id="cBar"></div></div>' +
        (st.note ? '<div class="small text-muted mt-1">' + esc(st.note) + '</div>' : '') +
      '</div></div>' +
      '<div class="search-bar"><input class="form-control mb-2" id="cSearch" type="search" placeholder="Search items…">' +
        '<div class="seg mb-1"><button data-cf="all" class="active">All</button><button data-cf="todo">Not counted yet</button></div></div>' +
      '<p class="small text-muted mb-2">Count what is physically on the shelf. System quantities are hidden until you finish. Counts save automatically.</p>' +
      '<div id="cList" class="item-list"></div>' +
      '<div class="d-grid gap-2 mt-3"><button class="btn btn-success btn-lg" id="cFinish">Finish & see results</button>' +
      '<button class="btn btn-link text-danger" id="cCancel">Cancel this stocktake</button></div>');
    function prog() {
      var n = counted(), t = st.items.length;
      qs('#cProg').textContent = n + ' of ' + t + ' counted';
      qs('#cBar').style.width = (t ? Math.round(n / t * 100) : 0) + '%';
    }
    function paint() {
      var q = filter.q.toLowerCase(), lastCat = null, html = '';
      st.items.filter(function (i) { return (!filter.uncounted || i.counted == null) && (!q || i.name.toLowerCase().indexOf(q) >= 0); }).forEach(function (i) {
        if (i.category !== lastCat) { html += '<div class="cat-head">' + esc(i.category) + '</div>'; lastCat = i.category; }
        html += '<div class="count-row' + (i.counted != null ? ' is-counted' : '') + '" id="c-' + i.id + '">' + thumbHtml(i, anyImg) + '<div class="grow"><div class="item-name">' + esc(i.name) + '</div><div class="item-meta">' + esc(i.unit) + ' <span data-state></span></div></div>' +
          '<input class="form-control" type="number" inputmode="numeric" min="0" step="1" placeholder="–" data-c="' + i.id + '" value="' + (i.counted == null ? '' : i.counted) + '" aria-label="Count for ' + esc(i.name) + '"></div>';
      });
      qs('#cList').innerHTML = html || '<div class="empty">' + (filter.uncounted ? 'Everything has been counted 🎉' : 'Nothing matches.') + '</div>';
      prog(); paintThumbs();
    }
    var anyImg = st.items.some(function (i) { return i.img; });
    loadThumbs(st.items);
    on($app, 'click', '[data-zoom]', function (e, b) { zoomPhoto(st.items.find(function (i) { return i.id === b.getAttribute('data-zoom'); })); });
    var saveCount = async function (id, inp) {
      var raw = inp.value.trim(), v = raw === '' ? null : int(raw);
      if (raw !== '' && (v == null || v < 0)) { toast('Enter a whole number', true); return; }
      var row = qs('#c-' + id), stEl = row && qs('[data-state]', row);
      if (stEl) stEl.textContent = '· saving…';
      try {
        await call('save_count', { p_stocktake_id: st.id, p_item_id: id, p_counted: v });
        var it = st.items.find(function (i) { return i.id === id; }); it.counted = v;
        if (row) row.classList.toggle('is-counted', v != null);
        if (stEl) stEl.textContent = v != null ? '· saved ✓' : '';
        prog();
      } catch (err) { if (stEl) stEl.textContent = '· not saved'; errToast(err); }
      delete pending[id];
    };
    paint();
    qs('#cSearch').addEventListener('input', debounce(function (e) { filter.q = e.target.value; paint(); }, 150));
    on($app, 'click', '[data-cf]', function (e, b) { filter.uncounted = b.getAttribute('data-cf') === 'todo'; qsa('[data-cf]').forEach(function (x) { x.classList.toggle('active', x === b); }); paint(); });
    on($app, 'input', '[data-c]', function (e, inp) {
      var id = inp.getAttribute('data-c'); clearTimeout(pending[id]);
      pending[id] = setTimeout(function () { saveCount(id, inp); }, 700);
    });
    on($app, 'keydown', '[data-c]', function (e, inp) {
      if (e.key !== 'Enter') return; e.preventDefault();
      var all = qsa('[data-c]'), i = all.indexOf(inp); if (all[i + 1]) all[i + 1].focus(); else inp.blur();
    });
    qs('#cFinish').addEventListener('click', async function () {
      // flush pending saves first
      await Promise.all(Object.keys(pending).map(function (id) { clearTimeout(pending[id]); return saveCount(id, qs('[data-c="' + id + '"]')); }));
      var todo = st.items.length - counted();
      var ok = await confirmSheet('Finish stocktake?',
        '<p><b>' + counted() + '</b> of ' + st.items.length + ' items counted.</p>' +
        (todo ? '<div class="alert alert-warning">' + plural(todo, 'item is', 'items are') + ' not counted. Their stock will stay as it is.</div>' : '') +
        '<p class="mb-0">Stock on hand will be updated to your counts (allowing for anything taken while you were counting). You will then see the variances.</p>', 'Finish stocktake');
      if (!ok) return;
      try { await call('complete_stocktake', { p_stocktake_id: st.id }); toast('Stocktake completed'); location.hash = '#/count/' + st.id; }
      catch (err) { errToast(err); }
    });
    qs('#cCancel').addEventListener('click', async function () {
      if (!(await confirmSheet('Cancel stocktake?', '<p>All counts in this stocktake will be thrown away. Stock levels will not change.</p>', 'Cancel stocktake', true))) return;
      try { await call('cancel_stocktake', { p_stocktake_id: st.id }); toast('Stocktake cancelled'); viewCount(); } catch (err) { errToast(err); }
    });
    S.viewCleanup = function () { Object.keys(pending).forEach(function (id) { clearTimeout(pending[id]); var inp = qs('[data-c="' + id + '"]'); if (inp) saveCount(id, inp); }); };
  }

  async function viewCountStart() {
    var past = await call('list_stocktakes');
    render('<div class="page-title"><h4>Stocktake</h4></div>' +
      '<div class="card mb-3"><div class="card-body">' +
        '<h5>Start a blind stocktake</h5>' +
        '<p>You\'ll count each item on the shelf without seeing what the system expects. When you finish, the app shows the variances and updates stock on hand.</p>' +
        '<p class="small text-muted">Staff can keep logging takes while you count — the app allows for them.</p>' +
        '<label class="form-label" for="stNote">Name / note <span class="fw-normal text-muted">(optional)</span></label>' +
        '<input class="form-control mb-3" id="stNote" placeholder="e.g. End of month – November">' +
        '<button class="btn btn-primary btn-lg w-100" id="stStart">Start stocktake</button>' +
      '</div></div>' +
      '<div class="section-title">Previous stocktakes</div>' +
      (past.length ? '<div class="list">' + past.map(function (p) {
        return '<a class="list-row" href="#/count/' + p.id + '"><div class="grow"><div class="ttl">' + esc(p.note || 'Stocktake') + '</div>' +
          '<div class="sub">' + esc(fmtDay(p.started_at)) + ' · ' + plural(p.counted, 'item') + ' counted' + (p.started_by ? ' · ' + esc(p.started_by) : '') + '</div></div>' +
          (p.status === 'cancelled' ? '<span class="badge bg-secondary">Cancelled</span>' : '<span class="badge ' + (p.variances ? 'bg-warning' : 'bg-success') + '">' + plural(p.variances, 'variance') + '</span>') + '</a>';
      }).join('') + '</div>' : '<div class="empty">No stocktakes yet.</div>'));
    qs('#stStart').addEventListener('click', async function () {
      try { await call('start_stocktake', { p_note: qs('#stNote').value }); viewCount(); } catch (err) { errToast(err); }
    });
  }

  async function viewCountReport(id) {
    loading();
    var r = await call('stocktake_report', { p_stocktake_id: id });
    var withVar = r.lines.filter(function (l) { return l.variance !== 0; });
    var net = r.lines.reduce(function (s, l) { return s + l.variance; }, 0);
    function v(n) { return n > 0 ? '<span class="var-pos">+' + n + '</span>' : n < 0 ? '<span class="var-neg">' + n + '</span>' : '<span class="text-muted">0</span>'; }
    render('<div class="page-title"><h4>Stocktake results</h4><a href="#/count" class="small no-print">All stocktakes</a></div>' +
      '<p class="mb-2"><b>' + esc(r.note || 'Stocktake') + '</b> · ' + esc(fmtDay(r.started_at)) +
      (r.status === 'cancelled' ? ' · <span class="badge bg-secondary">Cancelled</span>' : ' · completed ' + esc(when(r.completed_at)) + (r.completed_by ? ' by ' + esc(r.completed_by) : '')) + '</p>' +
      '<div class="tiles mb-3"><div class="tile"><div class="tile-n">' + r.lines.length + '</div><div class="tile-l">Counted</div></div>' +
        '<div class="tile' + (withVar.length ? ' is-warn' : '') + '"><div class="tile-n">' + withVar.length + '</div><div class="tile-l">With variance</div></div>' +
        '<div class="tile' + (net < 0 ? ' is-alert' : '') + '"><div class="tile-n">' + (net > 0 ? '+' : '') + net + '</div><div class="tile-l">Net units</div></div></div>' +
      '<div class="d-flex gap-2 mb-3 no-print flex-wrap"><button class="btn btn-outline-primary" id="rpCsv">Download CSV</button><button class="btn btn-outline-primary" data-act="print">Print</button></div>' +
      (r.lines.length ? '<div class="card mb-3"><div class="table-responsive"><table class="table table-stack"><thead><tr><th>Item</th><th class="num">System</th><th class="num">Counted</th><th class="num">Variance</th></tr></thead><tbody>' +
        r.lines.map(function (l) {
          return '<tr><td>' + esc(l.item) + '<div class="small text-muted fw-normal">' + esc(l.unit) + (l.code ? ' · ' + esc(l.code) : '') + '</div></td>' +
            '<td class="num" data-label="System">' + l.expected + '</td><td class="num fw-bold" data-label="Counted">' + l.counted + '</td><td class="num" data-label="Variance">' + v(l.variance) + '</td></tr>';
        }).join('') + '</tbody></table></div></div>' : '') +
      (r.not_counted.length && r.status !== 'cancelled' ? '<div class="alert alert-secondary"><b>Not counted (unchanged):</b> ' + r.not_counted.map(esc).join(', ') + '</div>' : ''));
    qs('#rpCsv').addEventListener('click', function () {
      download('KRD-stocktake-' + dayKey(r.started_at) + '.csv', toCsv([['Item', 'Code', 'Category', 'Unit', 'System qty', 'Counted', 'Variance', 'Counted by', 'Counted at']].concat(
        r.lines.map(function (l) { return [l.item, l.code || '', l.category, l.unit, l.expected, l.counted, l.variance, l.who || '', when(l.counted_at)]; }))));
    });
  }

  // ------------------------------------------------------------------
  //  TRACKS ENTRY
  // ------------------------------------------------------------------
  async function viewTracks() {
    loading();
    var p = await call('tracks_pending'), detail = false;
    var total = p.by_item.reduce(function (s, r) { return s + r.qty; }, 0);
    function tableHtml() {
      if (!detail) return '<table class="table table-stack"><thead><tr><th>Item</th><th>Code</th><th class="num">Qty</th><th>Unit</th></tr></thead><tbody>' +
        p.by_item.map(function (r) { return '<tr><td>' + esc(r.item) + '</td><td data-label="Code">' + esc(r.code || '—') + '</td><td class="num fw-bold fs-5" data-label="Qty">' + r.qty + '</td><td data-label="Unit">' + esc(r.unit) + '</td></tr>'; }).join('') + '</tbody></table>';
      return '<table class="table table-stack"><thead><tr><th>Item</th><th>When</th><th>Who</th><th class="num">Qty</th><th>Note</th></tr></thead><tbody>' +
        p.lines.map(function (r) { return '<tr><td>' + esc(r.item) + '</td><td data-label="When">' + esc(when(r.created_at)) + '</td><td data-label="Who">' + esc(r.who || '') + '</td><td class="num fw-bold" data-label="Qty">' + r.qty + '</td><td data-label="Note">' + esc(r.note || '') + '</td></tr>'; }).join('') + '</tbody></table>';
    }
    if (!p.by_item.length) {
      render('<div class="page-title"><h4>TRACKS entry</h4></div><div class="done-screen"><div class="done-tick">' + I.check + '</div>' +
        '<h5 class="text-center">All caught up</h5><p class="text-center">Everything taken has been marked as entered into TRACKS.</p></div>');
      return;
    }
    render('<div class="page-title"><h4>TRACKS entry</h4></div>' +
      '<div class="alert alert-info">These takes have <b>not</b> been entered into TRACKS yet. Enter the totals, then press <b>Mark as entered</b> so they don\'t show up again.</div>' +
      '<div class="tiles mb-3" style="grid-template-columns:repeat(2,1fr)"><div class="tile"><div class="tile-n">' + p.by_item.length + '</div><div class="tile-l">Items</div></div>' +
      '<div class="tile"><div class="tile-n">' + total + '</div><div class="tile-l">Units taken since ' + esc(fmtDay(p.lines[0].created_at)) + '</div></div></div>' +
      '<div class="seg"><button data-v="sum" class="active">Totals by item</button><button data-v="det">Every entry</button></div>' +
      '<div class="card mb-3"><div class="table-responsive" id="trTable">' + tableHtml() + '</div></div>' +
      '<div class="d-flex gap-2 flex-wrap mb-3 no-print"><button class="btn btn-outline-primary" id="trCopy">Copy for Excel</button>' +
      '<button class="btn btn-outline-primary" id="trCsv">Download CSV</button><button class="btn btn-outline-primary" data-act="print">Print</button></div>' +
      '<button class="btn btn-success btn-lg w-100 no-print" id="trMark">Mark as entered in TRACKS</button>');
    on($app, 'click', '[data-v]', function (e, b) { detail = b.getAttribute('data-v') === 'det'; qsa('[data-v]').forEach(function (x) { x.classList.toggle('active', x === b); }); qs('#trTable').innerHTML = tableHtml(); });
    function rows() {
      return detail ? [['Date', 'Time', 'Item', 'Code', 'Qty', 'Unit', 'Taken by', 'Note']].concat(p.lines.map(function (r) { return [fmtDate(r.created_at), fmtTime(r.created_at), r.item, r.code || '', r.qty, r.unit, r.who || '', r.note || '']; }))
                    : [['Item', 'Code', 'Qty', 'Unit']].concat(p.by_item.map(function (r) { return [r.item, r.code || '', r.qty, r.unit]; }));
    }
    qs('#trCopy').addEventListener('click', function () { copyText(rows().map(function (r) { return r.join('\t'); }).join('\n')); });
    qs('#trCsv').addEventListener('click', function () { download('KRD-for-TRACKS-' + todayKey() + '.csv', toCsv(rows())); });
    qs('#trMark').addEventListener('click', async function () {
      if (!(await confirmSheet('Mark as entered?', '<p>Mark these <b>' + plural(p.lines.length, 'entry', 'entries') + '</b> (' + total + ' units) as entered into TRACKS?</p><p class="small text-muted mb-0">Anything taken after you opened this page is not included and will show next time.</p>', 'Mark as entered'))) return;
      try { var r = await call('tracks_mark_entered', { p_max_id: p.max_id }); toast(plural(r.marked, 'entry', 'entries') + ' marked'); viewTracks(); } catch (err) { errToast(err); }
    });
  }

  // ------------------------------------------------------------------
  //  REPORTS
  // ------------------------------------------------------------------
  var rep = { from: null, to: null, view: 'item', preset: '30' };
  async function viewReports() {
    if (!rep.from) { rep.to = todayKey(); rep.from = addDays(rep.to, -29); }
    render('<div class="page-title"><h4>Reports</h4></div>' +
      '<div class="seg" id="presets">' + [['0', 'Today'], ['7', '7 days'], ['30', '30 days'], ['m', 'This month'], ['c', 'Custom']].map(function (p) {
        return '<button data-p="' + p[0] + '" class="' + (rep.preset === p[0] ? 'active' : '') + '">' + p[1] + '</button>'; }).join('') + '</div>' +
      '<div class="row g-2 mb-2' + (rep.preset === 'c' ? '' : ' d-none') + '" id="custom"><div class="col-6"><label class="form-label" for="rFrom">From</label><input type="date" class="form-control" id="rFrom" value="' + rep.from + '"></div>' +
      '<div class="col-6"><label class="form-label" for="rTo">To</label><input type="date" class="form-control" id="rTo" value="' + rep.to + '"></div></div>' +
      '<div id="repOut"><div class="empty">Loading…</div></div>');
    on($app, 'click', '[data-p]', function (e, b) {
      var p = b.getAttribute('data-p'), t = todayKey(); rep.preset = p;
      qsa('[data-p]').forEach(function (x) { x.classList.toggle('active', x === b); });
      qs('#custom').classList.toggle('d-none', p !== 'c');
      if (p === '0') { rep.from = rep.to = t; } else if (p === '7') { rep.to = t; rep.from = addDays(t, -6); }
      else if (p === '30') { rep.to = t; rep.from = addDays(t, -29); } else if (p === 'm') { rep.to = t; rep.from = t.slice(0, 8) + '01'; }
      qs('#rFrom').value = rep.from; qs('#rTo').value = rep.to;
      if (p !== 'c') load();
    });
    ['#rFrom', '#rTo'].forEach(function (s) { qs(s).addEventListener('change', function () { rep.from = qs('#rFrom').value; rep.to = qs('#rTo').value; if (rep.from && rep.to) load(); }); });
    async function load() {
      qs('#repOut').innerHTML = '<div class="empty">Loading…</div>';
      try { paint(await call('list_transactions', { p_from: rep.from, p_to: rep.to, p_kind: null })); } catch (err) { errToast(err); }
    }
    function paint(tx) {
      var takes = tx.filter(function (t) { return t.kind === 'take' && !t.undone; });
      var byItem = {}, byWho = {};
      takes.forEach(function (t) {
        var a = byItem[t.item_id] || (byItem[t.item_id] = { item: t.item, unit: t.unit, cat: t.category, qty: 0, n: 0 }); a.qty -= t.qty; a.n++;
        var w = byWho[t.who || '—'] || (byWho[t.who || '—'] = { who: t.who || '—', qty: 0, n: 0, items: {} }); w.qty -= t.qty; w.n++; w.items[t.item] = (w.items[t.item] || 0) - t.qty;
      });
      var items = Object.keys(byItem).map(function (k) { return byItem[k]; }).sort(function (a, b) { return b.qty - a.qty; });
      var who = Object.keys(byWho).map(function (k) { return byWho[k]; }).sort(function (a, b) { return b.qty - a.qty; });
      var max = items.length ? items[0].qty : 1;
      var units = takes.reduce(function (s, t) { return s - t.qty; }, 0);
      var body;
      if (rep.view === 'item') body = items.length ? '<div class="table-responsive"><table class="table table-stack"><thead><tr><th>Item</th><th class="num">Taken</th><th class="num">Times</th><th style="width:30%">&nbsp;</th></tr></thead><tbody>' +
        items.map(function (i) { return '<tr><td>' + esc(i.item) + '</td><td class="num fw-bold" data-label="Taken">' + i.qty + ' ' + esc(i.unit) + '</td><td class="num" data-label="Times">' + i.n + '</td><td class="d-none d-md-table-cell"><div class="low-bar"><span style="width:' + Math.round(i.qty / max * 100) + '%"></span></div></td></tr>'; }).join('') + '</tbody></table></div>' : '<div class="empty">Nothing taken in this period.</div>';
      else if (rep.view === 'who') body = who.length ? '<div class="list">' + who.map(function (w) {
        var top = Object.keys(w.items).sort(function (a, b) { return w.items[b] - w.items[a]; }).slice(0, 4).map(function (k) { return w.items[k] + '× ' + k; }).join(', ');
        return '<div class="list-row"><span class="avatar">' + esc(initials(w.who)) + '</span><div class="grow"><div class="ttl">' + esc(w.who) + '</div><div class="sub">' + esc(top) + '</div></div><div class="text-end"><div class="fw-bold fs-5">' + w.qty + '</div><div class="small text-muted">' + plural(w.n, 'take') + '</div></div></div>';
      }).join('') + '</div>' : '<div class="empty">Nothing taken in this period.</div>';
      else body = tx.length ? '<div class="list">' + tx.map(function (t) {
        return '<div class="list-row"><span class="badge ' + kindBadge(t.kind) + '" style="min-width:5.6rem">' + kindLabel(t.kind) + '</span><div class="grow"><div class="ttl"' + (t.undone ? ' style="text-decoration:line-through;opacity:.6"' : '') + '>' + (t.qty > 0 ? '+' : '') + t.qty + ' ' + esc(t.item) + '</div><div class="sub">' + esc(t.who || '—') + ' · ' + esc(when(t.created_at)) + (t.note ? ' · ' + esc(t.note) : '') + '</div></div></div>';
      }).join('') + '</div>' : '<div class="empty">No activity in this period.</div>';
      qs('#repOut').innerHTML =
        '<div class="tiles mb-3"><div class="tile"><div class="tile-n">' + units + '</div><div class="tile-l">Units taken</div></div>' +
        '<div class="tile"><div class="tile-n">' + takes.length + '</div><div class="tile-l">Takes logged</div></div>' +
        '<div class="tile"><div class="tile-n">' + who.length + '</div><div class="tile-l">People</div></div></div>' +
        '<div class="seg"><button data-rv="item" class="' + (rep.view === 'item' ? 'active' : '') + '">By item</button><button data-rv="who" class="' + (rep.view === 'who' ? 'active' : '') + '">By person</button><button data-rv="all" class="' + (rep.view === 'all' ? 'active' : '') + '">All activity</button></div>' +
        '<div class="card mb-3">' + body + '</div>' +
        '<button class="btn btn-outline-primary" id="repCsv">Download all activity (CSV)</button>';
      qsa('[data-rv]').forEach(function (b) { b.addEventListener('click', function () { rep.view = b.getAttribute('data-rv'); paint(tx); }); });
      qs('#repCsv').addEventListener('click', function () {
        download('KRD-activity-' + rep.from + '-to-' + rep.to + '.csv', toCsv([['Date', 'Time', 'Type', 'Item', 'Code', 'Category', 'Qty change', 'Unit', 'Person', 'Note', 'Undone', 'Entered in TRACKS']].concat(
          tx.map(function (t) { return [fmtDate(t.created_at), fmtTime(t.created_at), kindLabel(t.kind), t.item, t.code || '', t.category, t.qty, t.unit, t.who || '', t.note || '', t.undone ? 'yes' : '', t.exported_at ? fmtDate(t.exported_at) : '']; }))));
      });
    }
    load();
  }

  // ------------------------------------------------------------------
  //  STAFF
  // ------------------------------------------------------------------
  async function viewStaff() {
    loading();
    var list = await call('list_staff');
    S.defaultPin = await call('staff_default_pin');
    render('<div class="page-title"><h4>Staff</h4><button class="btn btn-primary" id="addP">+ Add person</button></div>' +
      '<p class="text-muted" style="margin-top:-.5rem">Everyone signs in by tapping their name and entering their 4-digit PIN.</p>' +
      '<div class="list">' + list.filter(function (p) { return p.active; }).map(function (p) {
        return '<button class="list-row" data-p="' + p.id + '"' + (p.active ? '' : ' style="opacity:.55"') + '><span class="avatar' + (p.role === 'admin' ? ' admin' : '') + '">' + esc(initials(p.name)) + '</span>' +
          '<div class="grow"><div class="ttl">' + esc(p.name) + '</div><div class="sub">' + esc(posLabel(p.position)) + ' · ' + (p.last_login ? 'Last signed in ' + esc(ago(p.last_login)) : 'Never signed in') + '</div></div>' +
          (p.locked ? '<span class="badge bg-danger">Locked</span> ' : '') + (p.active && p.role === 'administrator' ? '<span class="badge bg-info me-1">Administrator</span>' : '') + (p.active && p.must_change_pin ? '<span class="badge bg-warning me-1">New PIN needed</span>' : '') + (p.active && p.role !== 'admin' && p.can_broadcast ? '<span class="badge bg-info me-1">Broadcaster</span>' : '') + (!p.active ? '<span class="badge bg-secondary">Inactive</span>' : p.role === 'admin' ? '<span class="badge bg-navy">Manager</span>' : '') + '</button>';
      }).join('') + '</div>' +
      (list.some(function (p) { return !p.active; }) ? '<details class="mt-3"><summary>Former staff (' + list.filter(function (p) { return !p.active; }).length + ')</summary><div class="list mt-2">' +
        list.filter(function (p) { return !p.active; }).map(function (p) {
          return '<button class="list-row" data-p="' + p.id + '"><span class="avatar" style="background:var(--qr-dark-grey)">' + esc(initials(p.name)) + '</span><div class="grow"><div class="ttl">' + esc(p.name) + '</div><div class="sub">' + esc(posLabel(p.position)) + ' · removed</div></div><span class="small text-muted">Bring back ›</span></button>';
        }).join('') + '</div></details>' : '') +
      '<div class="alert alert-secondary mt-3 small mb-0">New people start with the default PIN <b>' + esc(S.defaultPin) + '</b> (change it in <a href="#/settings">Settings</a>). ' +
      'The first time they sign in, the app makes them choose their own. If someone forgets their PIN, tap their name → <b>Reset PIN</b>.</div>');
    qs('#addP').addEventListener('click', function () { editPerson(null); });
    on($app, 'click', '[data-p]', function (e, b) {
      var who = list.find(function (x) { return x.id === b.getAttribute('data-p'); });
      if (isAdministrator() && who.role === 'admin') return toast('Only a Manager can change a Manager\'s details.', true);
      editPerson(who);
    });
  }
  function posLabel(p) { return { driver: 'Driver', guard: 'Guard' }[p] || 'Other'; }
  function editPerson(p) {
    var isNew = !p; p = p || { name: '', role: 'staff', active: true };
    var w = sheet({
      title: isNew ? 'Add person' : 'Edit ' + p.name,
      body: '<form id="pForm" class="row g-3">' +
        '<div class="col-12"><label class="form-label" for="pName">Name</label><input class="form-control" id="pName" required value="' + esc(p.name) + '" autocomplete="off"><div class="form-text">As it should appear on the sign-in screen. Use the same first and last name as in TRACKS so uniform orders match.</div></div>' +
        '<div class="col-6"><label class="form-label" for="pPos">Position</label><select class="form-select" id="pPos">' +
          [['driver', 'Driver'], ['guard', 'Guard'], ['other', 'Other']].map(function (o) { return '<option value="' + o[0] + '"' + ((p.position || (isNew ? '' : 'other')) === o[0] ? ' selected' : '') + '>' + o[1] + '</option>'; }).join('') +
          '</select><div class="form-text">Shown on the staff list</div></div>' +
        '<div class="col-6"><label class="form-label" for="pRole">Access</label><select class="form-select" id="pRole"' + (p.id === S.me.id ? ' disabled' : '') + '><option value="staff"' + (p.role === 'staff' ? ' selected' : '') + '>Staff</option><option value="administrator"' + (p.role === 'administrator' ? ' selected' : '') + '>Administrator</option>' + (isAdmin() ? '<option value="admin"' + (p.role === 'admin' ? ' selected' : '') + '>Manager</option>' : '') + '</select></div>' +
        (isNew ? '<div class="col-6"><label class="form-label" for="pPin">Starting PIN</label><input class="form-control" id="pPin" inputmode="numeric" pattern="[0-9]{4}" maxlength="4" placeholder="' + esc(S.defaultPin || '0000') + '" autocomplete="off">' +
          '<div class="form-text">Blank = default PIN</div></div>'
               : '<div class="col-6"><div class="form-label">PIN</div>' + (p.id === S.me.id ? '<a class="btn btn-outline-secondary w-100" href="#/me">Change mine</a>' : '<button type="button" class="btn btn-outline-danger w-100" id="pReset">Reset PIN</button>') +
          '<div class="form-text">' + (p.locked ? '<span class="text-danger fw-bold">Locked out</span> — reset unlocks' : p.must_change_pin ? 'Hasn\'t chosen their own yet' : 'Forgotten? Reset it') + '</div></div>') +
        (isNew ? '<div class="col-12 small text-muted" style="margin-top:.25rem">They\'ll choose their own PIN the first time they sign in.</div>' : '') +
        '<div class="col-12" id="pBcWrap"><div class="form-check form-switch"><input class="form-check-input" type="checkbox" role="switch" id="pBc"' + (p.can_broadcast ? ' checked' : '') + '><label class="form-check-label" for="pBc"><b>Can send TOI broadcasts</b> (e.g. depot supervisor)</label></div></div>' +
        '<input type="checkbox" id="pActive" hidden' + (p.active ? ' checked' : '') + '>' +
        (!isNew && !p.active ? '<div class="col-12"><div class="alert alert-warning mb-0">' + esc(p.name) + ' was removed (left the depot). Press <b>Bring back</b> to let them sign in again.</div></div>' : '') +
        '<div class="col-12 small text-muted"><b>Administrators</b> can receive deliveries, run stocktakes, manage staff and send Depot Announcements. <b>Managers</b> can also see stock levels, items, reports, TRACKS entry and settings, and send TOI Broadcasts.</div>' +
        '</form>',
      foot: (!isNew && p.id !== S.me.id && p.active ? '<button class="btn btn-outline-secondary" id="pSignOut">Sign out devices</button>' : '') +
        (!isNew && p.id !== S.me.id ? (p.active ? '<button class="btn btn-outline-danger me-auto" id="pRemove">Remove (left depot)</button>'
                                                      : '<button class="btn btn-success me-auto" id="pBack">Bring back</button>') : '') +
        '<button class="btn btn-outline-secondary" data-close>Cancel</button><button class="btn btn-primary" id="pSave">Save</button>'
    });
    var so = qs('#pSignOut', w);
    if (so) so.addEventListener('click', async function () {
      if (!(await confirmSheet('Sign ' + p.name + ' out?', '<p>' + esc(p.name) + ' is signed out on every phone and stops getting notifications there. Their PIN is unchanged, so they can sign straight back in.</p>', 'Sign out', true))) return;
      try { var r = await call('signout_person', { p_staff_id: p.id }); toast(p.name + ' signed out' + (r && r.devices ? ' (' + plural(r.devices, 'device') + ')' : '')); }
      catch (err) { errToast(err); }
    });
    var rmv = qs('#pRemove', w);
    if (rmv) rmv.addEventListener('click', async function () {
      if (!(await confirmSheet('Remove ' + p.name + '?',
        '<p>Use this when someone leaves Kippa Ring Depot. They will:</p><ul>' +
        '<li>be signed out straight away and can\'t sign in again</li><li>disappear from the sign-in list and the bulletin board</li>' +
        '<li>stop counting in broadcast and What\'s New read counts</li></ul>' +
        '<p class="mb-0">Everything they logged stays in your reports and TRACKS history. You can bring them back later from <b>Former staff</b>.</p>', 'Remove', true))) return;
      try { await call('save_staff', { p_person: { id: p.id, name: p.name, role: p.role, active: false, can_broadcast: p.can_broadcast, position: p.position || 'other' } }); toast(p.name + ' removed'); route(); }
      catch (err) { errToast(err); }
    });
    var bk = qs('#pBack', w);
    if (bk) bk.addEventListener('click', async function () {
      try { await call('save_staff', { p_person: { id: p.id, name: p.name, role: p.role, active: true, can_broadcast: p.can_broadcast, position: p.position || 'other' } }); toast(p.name + ' is back — their old PIN still works'); route(); }
      catch (err) { errToast(err); }
    });
    // TOI-broadcast permission: Managers decide it, and only for Staff (others already send their own kind)
    function bcVis() { qs('#pBcWrap', w).classList.toggle('d-none', !isAdmin() || qs('#pRole', w).value !== 'staff'); }
    qs('#pRole', w).addEventListener('change', bcVis); bcVis();
    if (isNew) { var ps = qs('#pPos', w); ps.insertAdjacentHTML('afterbegin', '<option value="" selected disabled>Choose…</option>'); ps.required = true; }
    var rb = qs('#pReset', w);
    if (rb) rb.addEventListener('click', async function () {
      if (!(await confirmSheet('Reset ' + p.name + '\'s PIN?', '<p>Their PIN goes back to the default PIN <b>' + esc(S.defaultPin || '0000') + '</b> and they\'re signed out on their phone. When they next sign in, they\'ll choose a new PIN.</p>', 'Reset PIN', true))) return;
      try {
        var r = await call('reset_pin', { p_staff_id: p.id });
        sheet({ title: 'PIN reset', body: '<p>Tell <b>' + esc(r.name) + '</b> to sign in with:</p><p class="display-5 fw-bold text-center" style="letter-spacing:.3em;color:var(--qr-dark-blue)">' + esc(r.pin) + '</p>' +
          '<p class="small text-muted mb-0">They\'ll be asked to choose a new PIN straight away.</p>', foot: '<button class="btn btn-primary" data-close>Done</button>', onClose: route });
      } catch (err) { errToast(err); }
    });
    qs('#pSave', w).addEventListener('click', async function () {
      if (!qs('#pForm', w).reportValidity()) return;
      var pinEl = qs('#pPin', w), pin = pinEl ? pinEl.value.trim() : '', name = qs('#pName', w).value.trim();
      try {
        var res = await call('save_staff', { p_person: { id: isNew ? null : p.id, name: name, role: qs('#pRole', w).value, active: qs('#pActive', w).checked, can_broadcast: qs('#pBc', w).checked, position: qs('#pPos', w).value, pin: pin || null } });
        closeSheet();
        if (isNew) {
          sheet({ title: name + ' added', body: '<p>Send <b>' + esc(name) + '</b> the app link and tell them to sign in with:</p><p class="display-5 fw-bold text-center" style="letter-spacing:.3em;color:var(--qr-dark-blue)">' + esc(res.pin || pin) + '</p>' +
            '<p class="small text-muted mb-0">The first time they sign in, they\'ll choose their own PIN.</p>', foot: '<button class="btn btn-primary" data-close>Done</button>', onClose: route });
        } else { toast('Saved'); route(); }
      } catch (err) { errToast(err); }
    });
  }

  // ------------------------------------------------------------------
  //  UNIFORM COLLECTIONS — tickets TRACKS sends when an order is
  //  dispatched to Kippa Ring. Office ticks "arrived", the person is
  //  notified, then it's handed over.
  // ------------------------------------------------------------------
  function uniWho(t) { return t.staff_name || t.person_name || 'Unknown person'; }
  function uniItems(n) { return n == null ? '' : ' · ' + plural(n, 'item'); }
  function uniBadge(st) {
    return { in_transit: '<span class="badge bg-warning">On its way</span>', arrived: '<span class="badge bg-primary">Waiting for pickup</span>',
             collected: '<span class="badge bg-success">Collected</span>', cancelled: '<span class="badge bg-secondary">Cancelled</span>' }[st] || '';
  }
  function daysSince(iso) { return Math.floor((Date.now() - new Date(iso).getTime()) / 86400000); }
  function uniCardHtml(t) {
    var detail = '', acts = '';
    if (t.status === 'in_transit') {
      var age = daysSince(t.created_at);
      detail = (t.source === 'manual' ? 'Added by hand ' : 'Sent by TRACKS ') + esc(when(t.created_at)) +
        (t.tracks_updates > 1 ? ' · updated ' + plural(t.tracks_updates - 1, 'time') : '') +
        (age >= 7 ? '<div class="text-danger fw-bold mt-1">Still not here after ' + age + ' days — check with the uniform store.</div>' : '');
      acts = '<button class="btn btn-primary" data-u-arrived="' + t.id + '">' + I.check.replace('<svg', '<svg width="18" height="18"') + ' It\'s arrived</button>' +
             '<button class="btn btn-link btn-sm text-muted ms-auto" data-u-close="' + t.id + '">Close ticket</button>';
    } else if (t.status === 'arrived') {
      detail = 'Arrived ' + esc(when(t.arrived_at)) + (t.arrived_by_name ? ' · ticked by ' + esc(t.arrived_by_name) : '') +
        (!t.staff_id ? '' : t.push_on ? '<div class="text-success mt-1">📲 ' + esc(uniWho(t).split(' ')[0]) + ' has been sent a notification.</div>'
                                      : '<div class="mt-1" style="color:#9a4a10">' + esc(uniWho(t).split(' ')[0]) + ' doesn\'t have notifications on — they\'ll see it next time they open the app. You may want to tell them too.</div>');
      acts = '<button class="btn btn-primary" data-u-collected="' + t.id + '">Handed over</button>' +
             '<button class="btn btn-outline-secondary btn-sm ms-auto" data-u-undo="' + t.id + '">Undo arrived</button>';
    } else if (t.status === 'collected') {
      detail = 'Collected ' + esc(when(t.collected_at)) + (t.collected_self ? ' · ' + esc(uniWho(t).split(' ')[0]) + ' confirmed in the app' : t.collected_by_name ? ' · handed over by ' + esc(t.collected_by_name) : '');
      acts = '<div class="form-check form-switch mb-0"><input class="form-check-input" type="checkbox" role="switch" id="ut' + t.id + '" data-u-tracks="' + t.id + '"' + (t.tracks_done ? ' checked' : '') + '>' +
             '<label class="form-check-label small" for="ut' + t.id + '">Marked <b>Collected</b> in TRACKS</label></div>' +
             '<button class="btn btn-link btn-sm text-muted ms-auto" data-u-reopen="' + t.id + '">Undo</button>';
    } else {
      detail = esc(t.note || 'Closed') + ' · ' + esc(when(t.updated_at));
    }
    return '<div class="card mb-2"><div class="card-body py-2">' +
      '<div class="d-flex justify-content-between align-items-start gap-2"><div><div class="fw-bold fs-6">' + esc(uniWho(t)) + '</div>' +
        '<div class="small text-muted">Order <b style="color:var(--qr-ink)">' + esc(t.order_number) + '</b>' + uniItems(t.items) + '</div></div>' + uniBadge(t.status) + '</div>' +
      '<div class="small mt-1">' + detail + '</div>' +
      (!t.staff_id && (t.status === 'in_transit' || t.status === 'arrived')
        ? '<div class="alert alert-warning py-2 px-2 small mt-2 mb-0 d-flex align-items-center gap-2"><span class="flex-grow-1">' + (t.person_name ? '"' + esc(t.person_name) + '" isn\'t matched to anyone in Kippa Crew' : 'Not matched to anyone in Kippa Crew') + ', so no one will be notified.</span>' +
          '<button class="btn btn-sm btn-outline-dark" data-u-link="' + t.id + '">Choose person</button></div>' : '') +
      (acts ? '<div class="d-flex align-items-center gap-2 mt-2">' + acts + '</div>' : '') +
      '</div></div>';
  }
  async function viewUniforms(done) {
    loading();
    var d = await call('list_uniform_orders', { p_done: !!done });
    S.pulse.uniforms_open = d.open; renderNav();
    var list = d.tickets;
    var waiting = list.filter(function (t) { return t.status === 'arrived'; }), coming = list.filter(function (t) { return t.status === 'in_transit'; });
    render('<div class="page-title"><h4>Uniform collections</h4><button class="btn btn-primary" id="uAdd">+ Add</button></div>' +
      '<div class="seg"><a href="#/uniforms" class="' + (done ? '' : 'active') + '">To do (' + d.open + ')</a><a href="#/uniforms/done" class="' + (done ? 'active' : '') + '">Collected' +
        (d.tracks_todo ? ' <span class="badge bg-warning">' + d.tracks_todo + '</span>' : '') + '</a></div>' +
      (!d.linked ? '<div class="alert alert-info small">TRACKS isn\'t connected yet, so orders only show here when you add them. ' +
        (isAdmin() ? '<a href="#/settings#tracks">Connect TRACKS</a>' : 'Ask a manager to connect it in Settings.') + '</div>' : '') +
      (api.isDemo && !done ? '<button class="btn btn-outline-secondary btn-sm mb-3" id="uSim">Demo: pretend TRACKS just dispatched an order</button>' : '') +
      (done
        ? (d.tracks_todo ? '<div class="alert alert-warning d-flex align-items-center gap-2"><span class="flex-grow-1">' + plural(d.tracks_todo, 'order') + ' still to mark as <b>Collected</b> in TRACKS.</span><button class="btn btn-sm btn-dark" id="uTracksAll">All done</button></div>' : '') +
          (list.length ? list.map(uniCardHtml).join('') : '<div class="empty">Nothing collected yet.</div>')
        : (waiting.length ? '<div class="section-title">Waiting for pickup (' + waiting.length + ')</div>' + waiting.map(uniCardHtml).join('') : '') +
          (coming.length ? '<div class="section-title">On the way to the depot (' + coming.length + ')</div>' + coming.map(uniCardHtml).join('') : '') +
          (!list.length ? '<div class="empty">No uniform orders on the way.<br><span class="small">When the uniform store dispatches an order to Kippa Ring, it appears here.</span></div>' : '')));

    async function act(fn, args, msg) {
      try { var r = await call(fn, args); if (msg) toast(typeof msg === 'function' ? msg(r) : msg); viewUniforms(done); }
      catch (err) { errToast(err); }
    }
    function find(id) { return list.find(function (t) { return t.id === +id; }); }
    on($app, 'click', '[data-u-arrived]', function (e, b) {
      b.disabled = true;
      act('uniform_set_status', { p_id: +b.getAttribute('data-u-arrived'), p_status: 'arrived' }, function (r) {
        return !r.staff_id ? 'Ticked as arrived. Choose who it\'s for so they get told.'
             : r.notified && r.push_on ? '📲 ' + uniWho(r) + ' has been told it\'s ready to collect'
             : 'Ticked. ' + uniWho(r) + ' will see it when they open the app';
      });
    });
    on($app, 'click', '[data-u-collected]', function (e, b) { b.disabled = true; act('uniform_set_status', { p_id: +b.getAttribute('data-u-collected'), p_status: 'collected' }, 'Marked as collected ✓ — remember TRACKS'); });
    on($app, 'click', '[data-u-undo]', function (e, b) { act('uniform_set_status', { p_id: +b.getAttribute('data-u-undo'), p_status: 'in_transit' }, 'Put back to "on its way"'); });
    on($app, 'click', '[data-u-reopen]', function (e, b) { act('uniform_set_status', { p_id: +b.getAttribute('data-u-reopen'), p_status: 'arrived' }, 'Back to waiting for pickup'); });
    on($app, 'change', '[data-u-tracks]', function (e, b) { act('uniform_tracks_done', { p_ids: [+b.getAttribute('data-u-tracks')], p_done: b.checked }); });
    on($app, 'click', '[data-u-close]', async function (e, b) {
      var t = find(b.getAttribute('data-u-close'));
      if (!(await confirmSheet('Close this ticket?', '<p>Order <b>' + esc(t.order_number) + '</b> for <b>' + esc(uniWho(t)) + '</b> will be marked as cancelled. Use this if it was sent here by mistake or won\'t be coming.</p>', 'Close ticket', true))) return;
      act('uniform_set_status', { p_id: t.id, p_status: 'cancelled' }, 'Ticket closed');
    });
    on($app, 'click', '[data-u-link]', function (e, b) { uniLinkPerson(find(b.getAttribute('data-u-link')), function () { viewUniforms(done); }); });
    var ta = qs('#uTracksAll');
    if (ta) ta.addEventListener('click', function () {
      act('uniform_tracks_done', { p_ids: list.filter(function (t) { return t.status === 'collected' && !t.tracks_done; }).map(function (t) { return t.id; }), p_done: true }, 'All marked as done in TRACKS');
    });
    qs('#uAdd').addEventListener('click', function () { uniAdd(function () { location.hash = '#/uniforms'; viewUniforms(false); }); });
    var sim = qs('#uSim');
    if (sim) sim.addEventListener('click', function () { act('demo_simulate_tracks', {}, '🚚 TRACKS sent an order (demo)'); });
  }
  async function uniPeopleOptions(selected) {
    var people = (await call('list_staff')).filter(function (p) { return p.active; });
    return '<option value="">Choose…</option>' + people.map(function (p) {
      return '<option value="' + p.id + '"' + (p.id === selected ? ' selected' : '') + '>' + esc(p.name) + '</option>';
    }).join('');
  }
  async function uniLinkPerson(t, done) {
    var opts = await uniPeopleOptions(t.staff_id);
    var w = sheet({ title: 'Who is order ' + t.order_number + ' for?',
      body: (t.person_name ? '<p class="small text-muted">TRACKS says: <b>' + esc(t.person_name) + '</b></p>' : '') +
        '<label class="form-label" for="ulP">Person</label><select class="form-select" id="ulP">' + opts + '</select>' +
        '<div class="form-text">Kippa Crew will remember this, so future orders under ' + (t.person_name ? '"' + esc(t.person_name) + '"' : 'this name') + ' go straight to them.</div>',
      foot: '<button class="btn btn-outline-secondary" data-close>Cancel</button><button class="btn btn-primary" id="ulSave">Save</button>' });
    qs('#ulSave', w).addEventListener('click', async function () {
      var v = qs('#ulP', w).value; if (!v) { qs('#ulP', w).focus(); return; }
      try { var r = await call('uniform_link_person', { p_id: t.id, p_staff_id: v }); closeSheet();
            toast(r.notified ? (r.push_on ? '📲 ' + r.staff_name + ' has been told it\'s ready' : 'Saved — ' + r.staff_name + ' will see it in the app') : 'Saved'); done(); }
      catch (err) { errToast(err); }
    });
  }
  async function uniAdd(done) {
    var opts = await uniPeopleOptions(null);
    var w = sheet({ title: 'Add a uniform order',
      body: '<p class="small text-muted">For an order TRACKS didn\'t send (or anything else coming to the depot for someone).</p><form id="uaForm" class="row g-3">' +
        '<div class="col-7"><label class="form-label" for="uaO">Order number</label><input class="form-control" id="uaO" required maxlength="40" autocomplete="off"></div>' +
        '<div class="col-5"><label class="form-label" for="uaN">Items <span class="text-muted">(optional)</span></label><input class="form-control" id="uaN" type="number" min="0" max="999" inputmode="numeric"></div>' +
        '<div class="col-12"><label class="form-label" for="uaP">For</label><select class="form-select" id="uaP" required>' + opts + '</select></div>' +
        '<div class="col-12"><label class="form-label" for="uaNote">Note <span class="text-muted">(optional)</span></label><input class="form-control" id="uaNote" maxlength="300"></div></form>',
      foot: '<button class="btn btn-outline-secondary" data-close>Cancel</button><button class="btn btn-primary" id="uaSave">Add</button>' });
    qs('#uaSave', w).addEventListener('click', async function () {
      if (!qs('#uaForm', w).reportValidity()) return;
      try { await call('uniform_add', { p_order: qs('#uaO', w).value.trim(), p_staff_id: qs('#uaP', w).value, p_items: int(qs('#uaN', w).value), p_note: qs('#uaNote', w).value.trim() || null });
            closeSheet(); toast('Added — tick it when it arrives'); done(); }
      catch (err) { errToast(err); }
    });
  }
  async function viewMyUniforms() {
    loading();
    var list = await call('my_uniform_orders');
    render('<div class="page-title"><h4>My uniform orders</h4></div>' +
      (list.length ? list.map(function (t) {
        var body = t.status === 'arrived'
          ? '<div class="fw-bold text-success fs-5 mb-1">📦 Ready to collect</div><div class="small mb-2">Arrived at Kippa Ring Depot ' + esc(when(t.arrived_at)) + '.</div>' +
            '<button class="btn btn-primary w-100" data-got="' + t.id + '">I\'ve picked it up</button>'
          : t.status === 'in_transit'
          ? '<div class="fw-bold mb-1" style="color:#9a4a10">🚚 On its way to the depot</div><div class="small text-muted">Sent ' + esc(when(t.created_at)) + '. You\'ll get a notification when it arrives.</div>'
          : '<div class="fw-bold text-muted mb-1">✓ Collected</div><div class="small text-muted">' + esc(when(t.collected_at)) + '</div>';
        return '<div class="card mb-2"' + (t.status === 'arrived' ? ' style="border:2px solid var(--qr-light-blue)"' : '') + '><div class="card-body">' +
          '<div class="small text-muted mb-1">Uniform order <b style="color:var(--qr-ink)">' + esc(t.order_number) + '</b>' + uniItems(t.items) + '</div>' + body + '</div></div>';
      }).join('') : '<div class="empty">No uniform orders coming to the depot for you right now.<br><span class="small">When the uniform store sends one to Kippa Ring, it shows here and you\'ll get a notification when it arrives.</span></div>'));
    on($app, 'click', '[data-got]', async function (e, b) {
      b.disabled = true;
      try { await call('uniform_got_it', { p_id: +b.getAttribute('data-got') }); toast('Thanks — marked as collected'); pulse(); viewMyUniforms(); }
      catch (err) { b.disabled = false; errToast(err); }
    });
  }

  // Settings > TRACKS link (Managers)
  function tracksCode(key) {
    var c = window.KRD_CONFIG || {};
    return '    KIPPA_CREW: {\n' +
           "      URL: '" + String(c.SUPABASE_URL || 'https://YOUR-PROJECT.supabase.co').replace(/\/+$/, '') + "',\n" +
           "      ANON_KEY: '" + String(c.SUPABASE_ANON_KEY || 'YOUR-PUBLISHABLE-KEY') + "',\n" +
           "      LINK_KEY: '" + key + "',\n" +
           "      DEPOTS: ['Kippa Ring']\n" +
           '    },';
  }
  async function paintTracksLink() {
    var host = qs('#tracksLink'); if (!host) return;
    var seq0 = routeSeq, t;
    try { t = await call('tracks_link_info', null, { bg: true }); } catch (err) { host.innerHTML = ''; return; }
    if (seq0 !== routeSeq || !document.body.contains(host)) return;
    host.innerHTML = '<div class="card mb-3" id="tracks"><div class="card-header">👕 TRACKS link (uniform orders)</div><div class="card-body">' +
      (!t.key
        ? '<p>When TRACKS dispatches a uniform order to Kippa Ring Depot, it can make a ticket here with the person\'s name and order number. You tick it when it arrives, and Kippa Crew tells them it\'s ready to collect.</p>' +
          '<p class="small text-muted">TRACKS only <b>sends</b> to Kippa Crew — Kippa Crew can\'t see or change anything in TRACKS.</p>' +
          '<button type="button" class="btn btn-primary" id="tlOn">Turn on TRACKS link</button>'
        : '<p class="mb-2">' + (t.last_seen ? '✅ Last heard from TRACKS <b>' + esc(ago(t.last_seen)) + '</b>' + (t.last_event ? ' <span class="small text-muted">(' + esc(t.last_event) + ')</span>' : '')
                                           : '⏳ <b>Waiting for TRACKS.</b> Nothing received yet.') + '</p>' +
          '<p class="small mb-1">In TRACKS <code>admin.aspx</code>, find <code>KIPPA_CREW</code> near the top (in <code>var CONFIG</code>) and replace it with:</p>' +
          '<pre class="small p-2 mb-2" style="background:#F7F6F2;border:1px solid var(--qr-line);border-radius:.4rem;white-space:pre-wrap;word-break:break-all" id="tlCode">' + esc(tracksCode(t.key)) + '</pre>' +
          '<div class="d-flex gap-2 flex-wrap mb-2"><button type="button" class="btn btn-primary btn-sm" id="tlCopy">' + 'Copy</button>' +
          '<button type="button" class="btn btn-outline-secondary btn-sm" id="tlNew">Make a new key</button>' +
          '<button type="button" class="btn btn-outline-danger btn-sm" id="tlOff">Turn off</button></div>' +
          '<p class="small text-muted mb-0">Keep the link key private. If it gets out, press <b>Make a new key</b> and paste the new code into TRACKS.</p>' +
          (t.remembered ? '<p class="small text-muted mt-2 mb-0">' + plural(t.remembered, 'TRACKS name') + ' linked to people by hand and remembered.</p>' : '') +
          (t.unmatched ? '<div class="alert alert-warning small mt-2 mb-0"><a href="#/uniforms">' + plural(t.unmatched, 'uniform order') + '</a> couldn\'t be matched to anyone.</div>' : '')) +
      '</div></div>';
    if (location.hash === '#/settings#tracks') host.scrollIntoView();
    var on1 = qs('#tlOn', host), nw = qs('#tlNew', host), off = qs('#tlOff', host), cp = qs('#tlCopy', host);
    if (on1) on1.addEventListener('click', async function () { try { await call('tracks_link_set', { p_on: true }); paintTracksLink(); } catch (err) { errToast(err); } });
    if (cp) cp.addEventListener('click', function () { copyText(tracksCode(t.key)); });
    if (nw) nw.addEventListener('click', async function () {
      if (!(await confirmSheet('Make a new link key?', '<p>TRACKS will stop being able to send orders until you paste the new code into it.</p>', 'Make new key', true))) return;
      try { await call('tracks_link_set', { p_on: true }); toast('New key made — paste the new code into TRACKS'); paintTracksLink(); } catch (err) { errToast(err); }
    });
    if (off) off.addEventListener('click', async function () {
      if (!(await confirmSheet('Turn off the TRACKS link?', '<p>TRACKS won\'t be able to send uniform orders here. Tickets you already have stay.</p>', 'Turn off', true))) return;
      try { await call('tracks_link_set', { p_on: false }); paintTracksLink(); } catch (err) { errToast(err); }
    });
  }

  // ------------------------------------------------------------------
  //  TOI ON DUTY card + Call TOI button
  // ------------------------------------------------------------------
  var TOI_KINDS = [['coverage', 'Coverage'], ['test_train', 'Test train'], ['assessment', 'Assessment'], ['audits', 'Audits / Routes'], ['leave', 'Annual Leave']];
  function shiftWhen(iso) {
    var k = dayKey(iso), t = todayKey();
    if (k === t) return fmtTime(iso);
    if (k === addDays(t, 1)) return 'tomorrow ' + fmtTime(iso);
    return fmtDay(iso) + ' ' + fmtTime(iso);
  }
  function toiKindBadge(kind, label) {
    var c = kind === 'coverage' ? 'background:#00768C;color:#fff' : kind === 'test_train' ? 'background:#FECA32;color:#000' : kind === 'assessment' ? 'background:#6AE3C1;color:#000' : kind === 'leave' ? 'background:#fff;color:#00576B;border:1px solid #00768C' : 'background:#E4E1D8;color:#000';
    return '<span class="badge" style="' + c + ';font-size:.85rem">' + esc(label) + '</span>';
  }
  function toiCardHtml(t) {
    if (!t) return '';
    var mine = isAdmin() ? '<a href="#/shifts" class="small ms-auto">My shifts ›</a>' : '';
    if (!t.on || !t.on.length) {
      return '<div class="toi-card off mb-3"><div class="d-flex align-items-center gap-2"><span class="toi-dot off"></span><b>TOI off duty</b>' + mine + '</div>' +
        (t.next ? '<div class="small text-muted mt-1">Next on duty: ' + esc(t.next.name) + ', ' + esc(shiftWhen(t.next.starts_at)) + '</div>' : '') + '</div>';
    }
    return t.on.map(function (p, i) {
      return '<div class="toi-card on mb-3"><div class="d-flex align-items-center gap-2 flex-wrap"><span class="toi-dot on"></span><b>TOI on duty</b>' + (i === 0 ? mine : '') + '</div>' +
        '<div class="d-flex align-items-center gap-2 flex-wrap mt-1"><span class="fs-5 fw-bold">' + esc(p.name) + '</span>' + toiKindBadge(p.kind, p.kind_label) + '</div>' +
        '<div class="small text-muted mb-2">Until ' + esc(shiftWhen(p.ends_at)) + '</div>' +
        (p.phone ? '<a class="btn btn-call w-100" href="tel:' + esc(p.phone) + '">' + I.phone + ' Call TOI</a>'
                 : (isAdmin() ? '<div class="small" style="color:#9a4a10">Add your phone number in <a href="#/shifts">My shifts</a> so the crew can call you.</div>' : '')) +
        '</div>';
    }).join('');
  }
  async function paintToiCard(fresh) {
    var el = qs('#toiCard'); if (!el) return;
    var t = S.pulse && S.pulse.toi;
    if (fresh || !t) {
      try { t = await call('toi_status', null, { bg: true }); S.pulse = S.pulse || {}; S.pulse.toi = t; } catch (_) { return; }
      el = qs('#toiCard'); if (!el) return;
    }
    el.innerHTML = toiCardHtml(t);
  }

  // ----- Managers: My shifts -----
  function brisIso(date, time) { return date + 'T' + time + ':00+10:00'; }  // Brisbane has no daylight saving
  function brisToday() { return todayKey(); }
  function brisNowTime() { return new Date().toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit', hourCycle: 'h23', timeZone: TZ }); }
  function isoDate(iso) { return dayKey(iso); }
  function isoTime(iso) { return new Date(iso).toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit', hourCycle: 'h23', timeZone: TZ }); }
  // 24-hour wording for the My shifts page
  function when24(iso) {
    var k = dayKey(iso), tk = todayKey();
    if (k === tk) return isoTime(iso);
    if (k === addDays(tk, 1)) return 'tomorrow ' + isoTime(iso);
    return fmtDay(iso) + ' ' + isoTime(iso);
  }
  // Annual leave covers the whole day: midnight to midnight
  function leaveRange(day) { return [brisIso(day, '00:00'), brisIso(addDays(day, 1), '00:00')]; }
  // Understand 24-hour times typed any sensible way: 0530, 530, 5:30, 05.30, 17, 1745
  function parseHM(s) {
    s = String(s == null ? '' : s).trim();
    var m, h, mi;
    if ((m = /^(\d{1,2})\s*[:.hH]\s*(\d{2})$/.exec(s))) { h = +m[1]; mi = +m[2]; }
    else if ((m = /^(\d{3,4})$/.exec(s))) { var dg = m[1].length === 3 ? '0' + m[1] : m[1]; h = +dg.slice(0, 2); mi = +dg.slice(2); }
    else if ((m = /^(\d{1,2})$/.exec(s))) { h = +m[1]; mi = 0; }
    else return null;
    if (h === 24 && mi === 0) h = 0;
    if (h > 23 || mi > 59) return null;
    return pad2(h) + ':' + pad2(mi);
  }
  // finish on/before start means it runs past midnight
  function shiftRange(date, start, finish) {
    var s = brisIso(date, start), e = brisIso(date, finish);
    if (new Date(e) <= new Date(s)) e = brisIso(addDays(date, 1), finish);
    return [s, e];
  }
  // ----- Shift entry: pick a type, pick a length, tap the days -----
  var SHIFT_LENS = [['std', '8h 25m', 505], ['long', '9h', 540], ['custom', 'Custom', null]];
  function pad2(n) { return (n < 10 ? '0' : '') + n; }
  function addMinsHM(hm, mins) { var p = hm.split(':'), t = ((+p[0]) * 60 + (+p[1]) + mins) % 1440; return pad2(Math.floor(t / 60)) + ':' + pad2(t % 60); }
  function lenMins(k) { var f = SHIFT_LENS.find(function (l) { return l[0] === k; }); return f ? f[2] : null; }
  function chipBtn(grp, v, label, on) { return '<button type="button" class="chip' + (on ? ' active' : '') + '" data-' + grp + '="' + v + '" aria-pressed="' + (on ? 'true' : 'false') + '">' + esc(label) + '</button>'; }
  // Work out type / length / times for an existing shift (so Edit opens on the right chips)
  function shiftState(x) {
    var st = { kind: x.kind, start: isoTime(x.starts_at), end: isoTime(x.ends_at), lenTouched: true };
    var mins = Math.round((new Date(x.ends_at) - new Date(x.starts_at)) / 60000);
    st.len = mins === 505 ? 'std' : mins === 540 ? 'long' : 'custom';
    return st;
  }
  // Type + length + start/finish. In "now" mode the start is fixed to the current time.
  // Times are typed in 24-hour form (0530, 17:45), so there is no AM/PM to pick.
  var SHIFT_HINT = 'VOCs and Summatives are <b>Assessment</b>. Any other shift shows to the crew as Audits / Routes.';
  var LEAVE_HINT = '<b>Annual Leave</b> blocks out the whole day. You won\'t show as on duty. Tap every day you\'re away.';
  function shiftControls(st, nowMode) {
    var pf = nowMode ? 'now' : 'sh';   // unique ids: the on-duty card and the Add sheet can be on screen together
    var kinds = TOI_KINDS.filter(function (k) { return !(nowMode && k[0] === 'leave'); });
    function tbox(id, f, label, val, dis) {
      return '<label class="form-label" for="' + id + '">' + label + '</label>' +
        '<input class="form-control" type="text" inputmode="numeric" autocomplete="off" autocapitalize="off" spellcheck="false" maxlength="5" placeholder="e.g. 0530" id="' + id + '" data-f="' + f + '"' + (dis ? ' disabled' : '') + ' value="' + esc(val || '') + '">';
    }
    return '<label class="form-label mb-1">Shift type</label>' +
      '<div class="chips wrap mb-1" data-grp="kind">' + kinds.map(function (k) { return chipBtn('k', k[0], k[1], st.kind === k[0]); }).join('') + '</div>' +
      '<div class="form-text mb-3 mt-1" data-f="hint">' + SHIFT_HINT + '</div>' +
      '<div data-f="times">' +
      '<label class="form-label mb-1">Length</label>' +
      '<div class="chips wrap mb-3" data-grp="len">' + SHIFT_LENS.map(function (l) { return chipBtn('l', l[0], l[1], st.len === l[0]); }).join('') + '</div>' +
      '<div class="row g-2 mb-1"><div class="col-6">' + tbox(pf + 'Start', 'start', nowMode ? 'Start (now, 24 h)' : 'Start (24 h)', st.start, nowMode) + '</div>' +
      '<div class="col-6">' + tbox(pf + 'End', 'end', 'Finish (24 h)', st.end, false) + '</div></div>' +
      '<div class="form-text mb-3" data-f="note"></div></div>';
  }
  // Wire the chips and time boxes to the state object; onChange runs after every change
  function bindShiftControls(root, st, onChange) {
    var se = qs('[data-f="start"]', root), ee = qs('[data-f="end"]', root);
    function refresh() {
      var leave = st.kind === 'leave', m = lenMins(st.len);
      if (m != null) st.end = st.start ? addMinsHM(st.start, m) : '';
      qsa('[data-k]', root).forEach(function (b) { var on = b.getAttribute('data-k') === st.kind; b.classList.toggle('active', on); b.setAttribute('aria-pressed', on); });
      qsa('[data-l]', root).forEach(function (b) { var on = b.getAttribute('data-l') === st.len; b.classList.toggle('active', on); b.setAttribute('aria-pressed', on); });
      qs('[data-f="hint"]', root).innerHTML = leave ? LEAVE_HINT : SHIFT_HINT;
      qs('[data-f="times"]', root).hidden = leave;
      if (!se.disabled && st.start && document.activeElement !== se) se.value = st.start;
      if (st.len !== 'custom') ee.value = st.end || '';
      else if (st.end && document.activeElement !== ee) ee.value = st.end;
      ee.readOnly = st.len !== 'custom';
      // a hidden box must never block the form, and a bad time must
      se.setCustomValidity(leave || st.start ? '' : 'Enter a 24-hour time, like 0530');
      ee.setCustomValidity(leave || st.end ? '' : 'Enter a 24-hour time, like 1355');
      se.classList.toggle('is-invalid', !leave && !st.start && se.value !== '' && document.activeElement !== se);
      ee.classList.toggle('is-invalid', !leave && !st.end && ee.value !== '' && document.activeElement !== ee && st.len === 'custom');
      var nx = st.end && st.start && st.end <= st.start;
      var bad = !leave && ((!st.start && se.value !== '' && !se.disabled && document.activeElement !== se) || (st.len === 'custom' && !st.end && ee.value !== '' && document.activeElement !== ee));
      qs('[data-f="note"]', root).textContent = bad ? 'Use 24-hour time, like 0530 or 17:45.' :
        (st.len === 'custom' ? 'Type any start and finish in 24-hour time. A finish earlier than the start means the next morning.' : (nx ? 'Finishes the next morning.' : ''));
      if (onChange) onChange();
    }
    on(root, 'click', '[data-k]', function (e, b) {
      st.kind = b.getAttribute('data-k');
      if (!st.lenTouched && st.len !== 'custom') st.len = st.kind === 'assessment' ? 'long' : 'std';   // Assessments are 9 hours
      refresh();
    });
    on(root, 'click', '[data-l]', function (e, b) { st.len = b.getAttribute('data-l'); st.lenTouched = true; refresh(); });
    // While typing, only take a time once it looks finished (4 digits, or 5:30 style); on leaving the box, take whatever is sensible
    function bindTime(inp, key) {
      inp.addEventListener('input', function () {
        var raw = inp.value.trim();
        if (/^\d{4}$|^\d{1,2}[:.]\d{2}$/.test(raw)) { var v = parseHM(raw); if (v) { st[key] = v; refresh(); return; } }
        st[key] = ''; refresh();
      });
      inp.addEventListener('change', function () {
        var v = parseHM(inp.value);
        st[key] = v || '';
        if (v) inp.value = v;
        refresh();
      });
    }
    bindTime(se, 'start'); bindTime(ee, 'end');
    refresh();
  }
  function shiftPref() { return LS.get('shiftPref', null) || {}; }
  function rememberShift(st) { if (st.kind === 'leave') return; LS.set('shiftPref', { kind: st.kind, len: st.len, start: st.start, end: st.end }); }


  async function viewShifts() {
    loading();
    var d = await call('my_shifts');
    var cur = d.shifts.find(function (x) { return x.now && x.kind !== 'leave'; });
    var onLeave = !cur && d.shifts.find(function (x) { return x.now && x.kind === 'leave'; });
    var upcoming = d.shifts.filter(function (x) { return (!x.now || x.kind === 'leave') && new Date(x.ends_at) > new Date(); });
    // consecutive leave days are shown as one row
    var rows = [];
    upcoming.forEach(function (x) {
      var last = rows[rows.length - 1];
      if (x.kind === 'leave' && last && last.kind === 'leave' && last.ends_at === x.starts_at) { last.ends_at = x.ends_at; last.ids.push(x.id); last.days++; if (!last.note) last.note = x.note; }
      else rows.push({ id: x.id, ids: [x.id], days: 1, kind: x.kind, kind_label: x.kind_label, starts_at: x.starts_at, ends_at: x.ends_at, note: x.note, source: x.source });
    });
    var pf = shiftPref(), nowSt = { kind: pf.kind || 'audits', len: pf.len === 'long' ? 'long' : 'std', start: brisNowTime(), end: '', lenTouched: !!pf.len };
    render('<div class="page-title"><h4>My shifts</h4></div>' +
      '<p class="small text-muted">Everyone sees a <b>TOI on duty</b> card with a <b>Call TOI</b> button while you\'re on a shift. Coverage, Test train and Assessment show by name, and any other shift shows as <b>Audits / Routes</b>. Times are 24-hour. Annual Leave blocks out whole days and never shows you as on duty. When you\'re off duty, the button disappears.</p>' +
      '<div class="card mb-3"><div class="card-header">📞 Your phone number</div><div class="card-body">' +
        '<div class="d-flex gap-2"><input class="form-control" id="shPhone" type="tel" inputmode="tel" maxlength="20" placeholder="04xx xxx xxx" value="' + esc(d.phone || '') + '">' +
        '<button class="btn btn-primary" id="shPhoneSave">Save</button></div>' +
        '<div class="form-text">Only shown to signed-in crew, and only while you\'re on duty.</div></div></div>' +
      (cur
        ? '<div class="card mb-3" style="border:2px solid #00AF9E"><div class="card-body"><div class="d-flex align-items-center gap-2 mb-1"><span class="toi-dot on"></span><b>You\'re on duty</b> ' + toiKindBadge(cur.kind, cur.kind_label) + '</div>' +
          '<div class="small text-muted mb-2">Until ' + esc(when24(cur.ends_at)) + '</div>' +
          (cur.source === 'roster' ? '<div class="small text-muted mb-2">From your roster. Going off duty early or changing it here overrides the roster.</div>' : '') +
          '<div class="d-flex gap-2"><button class="btn btn-outline-secondary" data-edit="' + cur.id + '">Change</button><button class="btn btn-dark flex-grow-1" id="shOff">Go off duty now</button></div></div></div>'
        : onLeave
        ? '<div class="card mb-3" style="border:2px solid #00768C"><div class="card-body"><div class="d-flex align-items-center gap-2 mb-1"><b>You\'re on leave today</b> ' + toiKindBadge('leave', 'Annual Leave') + '</div>' +
          '<div class="small text-muted">You don\'t show as on duty. Working today after all? Remove today from your leave below.</div></div></div>'
        : '<div class="card mb-3"><div class="card-header">On duty now</div><div class="card-body" id="nowBox">' + shiftControls(nowSt, true) +
          '<button class="btn btn-primary w-100" id="shOn">Go on duty now</button></div></div>') +
      '<div class="d-flex justify-content-between align-items-center"><div class="section-title mb-0">Coming up</div><button class="btn btn-sm btn-primary" id="shAdd">+ Add shifts / leave</button></div>' +
      '<div class="mt-2">' + (rows.length ? rows.map(function (x) {
        var lv = x.kind === 'leave', sk = dayKey(x.starts_at), ek = dayKey(x.ends_at), ttl;
        if (lv) { var lastDay = addDays(ek, -1); ttl = esc(fmtDay(x.starts_at)) + (lastDay !== sk ? ' – ' + esc(fmtDay(brisIso(lastDay, '12:00'))) : '') + ' <span class="small text-muted">(' + plural(x.days, 'day') + ')</span>'; }
        else ttl = esc(fmtDay(x.starts_at)) + ', ' + isoTime(x.starts_at) + ' – ' + isoTime(x.ends_at) + (ek !== sk ? ' <span class="small text-muted">(next day)</span>' : '');
        return '<div class="list-row" style="border:1px solid var(--qr-line);border-radius:.5rem;margin-bottom:.5rem"><div class="grow"><div class="ttl">' + ttl + '</div><div class="sub">' + toiKindBadge(x.kind, x.kind_label) + (x.source === 'roster' ? ' <span class="badge bg-light text-dark border">From roster</span>' : '') + (x.note ? ' ' + esc(x.note) : '') + '</div></div>' +
          (lv ? '<button class="btn btn-sm btn-outline-danger" data-leave="' + x.ids.join(',') + '" data-days="' + x.days + '">Remove</button>'
              : '<button class="btn btn-sm btn-outline-secondary" data-edit="' + x.id + '">Edit</button>') + '</div>';
      }).join('') : '<div class="empty">No shifts coming up. Add them here, or link your roster below.</div>') + '</div>' +
      '<div id="rosterLink" class="mt-4"></div>');
    paintRosterLink();

    qs('#shPhoneSave').addEventListener('click', async function () {
      try { await call('save_my_phone', { p_phone: qs('#shPhone').value }); toast('Phone number saved'); } catch (err) { errToast(err); }
    });
    var on1 = qs('#shOn');
    if (on1) {
      bindShiftControls(qs('#nowBox'), nowSt, function () { on1.textContent = 'Go on duty now · until ' + (nowSt.end || '–'); });
      on1.addEventListener('click', async function () {
        if (!nowSt.end) { qs('#nowEnd').focus(); return; }
        var r = shiftRange(brisToday(), nowSt.start, nowSt.end);
        try { await call('save_shift', { p_starts: new Date().toISOString(), p_ends: r[1], p_kind: nowSt.kind }); rememberShift(nowSt); toast('You\'re on duty — the crew can now call you'); pulse(); viewShifts(); }
        catch (err) { errToast(err); }
      });
    }
    var off = qs('#shOff');
    if (off) off.addEventListener('click', async function () {
      try { await call('end_shift_now'); toast('You\'re off duty — the Call TOI button is hidden'); pulse(); viewShifts(); } catch (err) { errToast(err); }
    });
    qs('#shAdd').addEventListener('click', function () { shiftSheet(null, d.shifts); });
    on($app, 'click', '[data-edit]', function (e, b) { shiftSheet(d.shifts.find(function (x) { return x.id === +b.getAttribute('data-edit'); }), d.shifts); });
    on($app, 'click', '[data-leave]', async function (e, b) {
      var ids = b.getAttribute('data-leave').split(','), n = +b.getAttribute('data-days');
      if (!(await confirmSheet('Remove this leave?', '<p>' + (n > 1 ? 'All ' + n + ' days of this leave' : 'This day of leave') + ' will be removed.</p>', 'Remove', true))) return;
      try { for (var i = 0; i < ids.length; i++) await call('delete_shift', { p_id: +ids[i] }, { bg: true }); toast('Leave removed'); pulse(); viewShifts(); }
      catch (err) { errToast(err); viewShifts(); }
    });
  }

  // ----- Roster link (shift calendar on SharePoint -> Kippa Crew) -----
  function rosterCode(key) {
    var c = window.KRD_CONFIG || {};
    return '  const KIPPA_CREW = {\n' +
           "    URL: '" + String(c.SUPABASE_URL || 'https://YOUR-PROJECT.supabase.co').replace(/\/+$/, '') + "',\n" +
           "    ANON_KEY: '" + String(c.SUPABASE_ANON_KEY || 'YOUR-PUBLISHABLE-KEY') + "',\n" +
           "    LINK_KEY: '" + key + "',\n" +
           "    NAME: '" + String((S.me && S.me.name) || '').replace(/'/g, '') + "'\n" +
           '  };';
  }
  async function paintRosterLink() {
    var host = qs('#rosterLink'); if (!host) return;
    var seq0 = routeSeq, t;
    try { t = await call('roster_link_info', null, { bg: true }); } catch (_) { host.innerHTML = ''; return; }
    if (seq0 !== routeSeq || !document.body.contains(host)) return;
    host.innerHTML = '<div class="card"><div class="card-header">🗓️ Roster link (shift calendar)</div><div class="card-body">' +
      (!t.key
        ? '<p class="mb-2">Your shift calendar on SharePoint can send your upcoming shifts here, so you don\'t have to enter them. Only your own shifts are sent.</p>' +
          '<button type="button" class="btn btn-primary" id="rlOn">Turn on roster link</button>'
        : (!t.mine ? '<div class="alert alert-warning small">The roster link is set up for <b>' + esc(t.who || 'another manager') + '</b>. Turning it on again ties it to you.</div>' : '') +
          '<p class="mb-2">' + (t.last_seen ? '✅ Last update from your roster <b>' + esc(ago(t.last_seen)) + '</b>' + (t.last_count ? ' (' + plural(+t.last_count, 'shift') + ' in the next fortnight)' : '')
                                           : '⏳ <b>Waiting for your roster.</b> Open the shift calendar once after pasting the code.') + '</p>' +
          '<p class="small mb-1">In the shift calendar page (<code>index.aspx</code>), find <code>const KIPPA_CREW</code> and replace it with:</p>' +
          '<pre class="small p-2 mb-2" style="background:#F7F6F2;border:1px solid var(--qr-line);border-radius:.4rem;white-space:pre-wrap;word-break:break-all">' + esc(rosterCode(t.key)) + '</pre>' +
          '<div class="d-flex gap-2 flex-wrap mb-2"><button type="button" class="btn btn-primary btn-sm" id="rlCopy">Copy</button>' +
          '<button type="button" class="btn btn-outline-secondary btn-sm" id="rlNew">Make a new key</button>' +
          '<button type="button" class="btn btn-outline-danger btn-sm" id="rlOff">Turn off</button></div>' +
          '<p class="small text-muted mb-0">Each time the shift calendar is opened it sends your next two weeks. Shifts are 8 h 25 min, or 9 h for VOCs, Summatives and special test trains. Anything you change here wins over the roster.</p>') +
      '</div></div>';
    var on1 = qs('#rlOn', host), nw = qs('#rlNew', host), off = qs('#rlOff', host), cp = qs('#rlCopy', host);
    if (on1) on1.addEventListener('click', async function () { try { await call('roster_link_set', { p_on: true }); paintRosterLink(); } catch (err) { errToast(err); } });
    if (cp) cp.addEventListener('click', function () { copyText(rosterCode(t.key)); });
    if (nw) nw.addEventListener('click', async function () {
      if (!(await confirmSheet('Make a new roster key?', '<p>Your shift calendar will stop sending shifts until you paste the new code into it.</p>', 'Make new key', true))) return;
      try { await call('roster_link_set', { p_on: true }); toast('New key made — paste the new code into the shift calendar'); paintRosterLink(); } catch (err) { errToast(err); }
    });
    if (off) off.addEventListener('click', async function () {
      if (!(await confirmSheet('Turn off the roster link?', '<p>Upcoming shifts that came from the roster are removed. Shifts you entered yourself stay.</p>', 'Turn off', true))) return;
      try { await call('roster_link_set', { p_on: false }); toast('Roster link off'); viewShifts(); } catch (err) { errToast(err); }
    });
  }
  // Add shifts (tap several days at once) or edit one
  function shiftSheet(x, shifts) {
    var pref = shiftPref();
    var st = x ? shiftState(x) : { kind: pref.kind || 'audits', len: pref.len || 'std', start: pref.start || '06:00', end: pref.end || '', lenTouched: !!pref.len };
    var sel = {}, have = {}, MON = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    (shifts || []).forEach(function (s) { have[dayKey(s.starts_at)] = true; });
    function gridHtml() {
      var t = todayKey(), dow = new Date(t + 'T12:00:00Z').getUTCDay(), monday = addDays(t, -((dow + 6) % 7));
      var h = '<div class="day-grid" role="group" aria-label="Days">' + 'MTWTFSS'.split('').map(function (l) { return '<div class="dg-h" aria-hidden="true">' + l + '</div>'; }).join('');
      for (var i = 0; i < 28; i++) {
        var k = addDays(monday, i), n = +k.slice(8), past = k < t;
        h += '<button type="button" class="dg' + (k === t ? ' today' : '') + (have[k] ? ' has' : '') + (sel[k] ? ' on' : '') + '" data-d="' + k + '"' + (past ? ' disabled' : '') +
             ' aria-pressed="' + (sel[k] ? 'true' : 'false') + '" aria-label="' + esc(fmtDay(brisIso(k, '12:00')) + (have[k] ? ', already has a shift' : '')) + '">' +
             (n === 1 || i === 0 ? '<span class="dg-m">' + MON[+k.slice(5, 7) - 1] + '</span>' : '') + '<b>' + n + '</b></button>';
      }
      return h + '</div><div class="form-text mt-1">A dot means you already have a shift that day.</div>';
    }
    var w = sheet({ title: x ? 'Edit shift' : 'Add shifts or leave',
      body: '<form id="shForm">' + shiftControls(st, false) +
        (x ? '<div class="mb-3"><label class="form-label" for="shDate">Date</label><input class="form-control" type="date" id="shDate" required value="' + esc(isoDate(x.starts_at)) + '"></div>'
           : '<label class="form-label mb-1">Days <span class="fw-normal text-muted">(tap each day)</span></label><div id="shGrid" class="mb-3"></div>') +
        (x && x.source === 'roster' ? '<div class="small text-muted mb-3">This shift came from your roster. Changing it here makes it yours; Remove hides it even if the roster still has it.</div>' : '') +
        '<label class="form-label" for="shNote">Note <span class="text-muted fw-normal">(only you see this)</span></label><input class="form-control" id="shNote" maxlength="200" value="' + esc(x && x.note || '') + '"></form>',
      foot: (x ? '<button class="btn btn-outline-danger" id="shDel">' + (x.source === 'roster' ? 'Remove' : 'Delete') + '</button>' : '<button class="btn btn-outline-secondary" data-close>Cancel</button>') +
        '<button class="btn btn-primary" id="shSave">' + (x ? 'Save' : 'Add') + '</button>' });
    var save = qs('#shSave', w);
    function summary() {
      if (x) return;
      var n = Object.keys(sel).length, kind = (TOI_KINDS.find(function (k) { return k[0] === st.kind; }) || [])[1];
      save.disabled = !n;
      save.textContent = !n ? 'Pick the days' : st.kind === 'leave' ? 'Add ' + plural(n, 'day') + ' of Annual Leave' : 'Add ' + plural(n, 'shift') + ' · ' + kind + ' · ' + (st.start || '–') + '–' + (st.end || '–');
    }
    if (!x) {
      var paintGrid = function () { qs('#shGrid', w).innerHTML = gridHtml(); summary(); };
      paintGrid();
      on(w, 'click', '[data-d]', function (e, b) { var k = b.getAttribute('data-d'); if (sel[k]) delete sel[k]; else sel[k] = true; paintGrid(); });
    }
    bindShiftControls(w, st, summary);
    save.addEventListener('click', async function () {
      if (!qs('#shForm', w).reportValidity()) return;
      var note = qs('#shNote', w).value.trim() || null;
      save.disabled = true;
      if (x) {
        var r = shiftRange(qs('#shDate', w).value, st.start, st.end);
        try { await call('save_shift', { p_starts: r[0], p_ends: r[1], p_kind: st.kind, p_note: note, p_id: x.id }, { bg: true });
              rememberShift(st); closeSheet(); toast('Shift saved'); pulse(); viewShifts(); }
        catch (err) { save.disabled = false; errToast(err); }
        return;
      }
      var days = Object.keys(sel).sort(), ok = 0, fails = [];
      for (var i = 0; i < days.length; i++) {
        var rr = st.kind === 'leave' ? leaveRange(days[i]) : shiftRange(days[i], st.start, st.end);
        try { await call('save_shift', { p_starts: rr[0], p_ends: rr[1], p_kind: st.kind, p_note: note }, { bg: true }); ok++; }
        catch (err) { fails.push(fmtDay(brisIso(days[i], '12:00')) + ': ' + (err.message || err)); }
      }
      rememberShift(st); closeSheet(); pulse(); viewShifts();
      var what = st.kind === 'leave' ? 'day' : 'shift';
      if (fails.length) toast((ok ? plural(ok, what) + ' added. ' : '') + 'Skipped ' + fails.join('; '), true);
      else toast(plural(ok, what) + (st.kind === 'leave' ? ' of leave added' : ' added'));
    });
    var del = qs('#shDel', w);
    if (del) del.addEventListener('click', async function () {
      try { await call('delete_shift', { p_id: x.id }); closeSheet(); toast('Shift deleted'); pulse(); viewShifts(); } catch (err) { errToast(err); }
    });
  }

  // ------------------------------------------------------------------
  //  REPORT A FAULT — opens QR's facilities fault forms (ServiceNow)
  // ------------------------------------------------------------------
  var FAULT_FORMS = [
    { title: 'Building & facilities faults', sub: 'Opens the QR Building Faults page', icon: '🔧',
      url: 'https://queenslandrail.sharepoint.com/OurOrganisation/FCS/CS/Property/Pages/CF-Building-Faults.aspx' }
  ];
  // Safety-orange "Report a fault" buttons used on the home screens
  function faultBlock() {
    return '<div class="fault-block mb-3"><div class="section-title d-flex align-items-center gap-2"><span style="width:22px;color:#B4560F">' + I.wrench + '</span>Report a fault</div>' +
      '<div class="fault-grid">' + FAULT_FORMS.map(function (f) {
        return '<a class="btn btn-safety fault-link" href="' + esc(f.url) + '" target="_blank" rel="noopener noreferrer">' +
          '<span class="fw-bold">' + esc(f.title) + ' ↗</span><span class="small">' + esc(f.sub) + '</span></a>';
      }).join('') + '</div></div>';
  }
  function viewFaults() {
    render('<div class="page-title"><h4>Report a fault</h4></div>' +
      '<p class="text-muted">Broken light, leaking tap, faulty door or anything else that needs fixing? Tap below to open the QR Building Faults page.</p>' +
      FAULT_FORMS.map(function (f) {
        return '<a class="card mb-3 text-decoration-none fault-link" href="' + esc(f.url) + '" target="_blank" rel="noopener noreferrer" style="border:2px solid var(--qr-orange)">' +
          '<div class="card-body"><div class="d-flex align-items-center gap-3 mb-3">' +
          '<span style="font-size:2rem;line-height:1">' + f.icon + '</span>' +
          '<div><div class="fw-bold fs-5" style="color:var(--qr-ink);line-height:1.25">' + esc(f.title) + '</div><div class="small text-muted">' + esc(f.sub) + '</div></div></div>' +
          '<span class="btn btn-safety w-100">Report a fault here ↗</span></div></a>';
      }).join('') +
      '<div class="alert alert-light border small"><b>Good to know</b><ul class="mb-0 ps-3 mt-1">' +
        '<li>The form opens on the QR website. You may need to sign in with your QR account.</li>' +
        '<li>Kippa Crew doesn\'t see or keep anything you put in the form.</li>' +
        '<li>Anything unsafe? Report it to your TOI or supervisor straight away as well.</li></ul></div>');
  }

  // ------------------------------------------------------------------
  //  SUGGESTION BOX (anonymous)
  // ------------------------------------------------------------------
  var SUG_CATS = [['stores', 'Store room'], ['rosters', 'Rosters & shifts'], ['facilities', 'Facilities'], ['safety', 'Safety'], ['communication', 'Communication'], ['other', 'Other']];
  function sugCat(c) { var f = SUG_CATS.find(function (x) { return x[0] === c; }); return f ? f[1] : 'Other'; }
  var SUG_STATUS = { 'new': ['New', 'bg-danger'], seen: ['Read', 'bg-secondary'], planned: ['Working on it', 'bg-warning'], done: ['Done', 'bg-success'], not_doing: ['Not going ahead', 'bg-dark'] };
  function sugBadge(st) { var x = SUG_STATUS[st] || SUG_STATUS.seen; return '<span class="badge ' + x[1] + '">' + x[0] + '</span>'; }

  async function viewSuggest() {
    loading();
    var shared = await call('shared_suggestions');
    render('<div class="page-title"><h4>Suggestion box</h4></div>' +
      '<div class="card mb-3" style="border:2px solid var(--qr-light-blue)"><div class="card-body">' +
        '<div class="d-flex gap-2 align-items-start mb-3"><span style="font-size:1.6rem;line-height:1">🔒</span><div><b>Anonymous.</b> Your name is not saved with your suggestion, so no one — not even the managers — can see who sent it.' +
        ' <span class="text-muted">Tip: leave out details only you would know if you want to stay anonymous.</span></div></div>' +
        '<form id="sgForm">' +
          '<label class="form-label">What\'s it about?</label><div class="d-flex flex-wrap gap-2 mb-3" id="sgCats">' +
            SUG_CATS.map(function (c, i) { return '<button type="button" class="btn btn-sm ' + (c[0] === 'other' ? 'btn-primary' : 'btn-outline-primary') + '" data-cat="' + c[0] + '">' + c[1] + '</button>'; }).join('') + '</div>' +
          '<label class="form-label" for="sgBody">Your suggestion</label>' +
          '<textarea class="form-control" id="sgBody" rows="5" maxlength="1000" required placeholder="An idea, something that bugs you, something we could do better…"></textarea>' +
          '<div class="d-flex justify-content-between align-items-center mt-2"><span class="small text-muted" id="sgCount">0 / 1000</span>' +
          '<button class="btn btn-primary" id="sgSend">Send anonymously</button></div>' +
        '</form></div></div>' +
      '<div class="section-title">You said, we did</div>' +
      (shared.length ? shared.map(function (x) {
        return '<div class="card mb-2"><div class="card-body py-2">' +
          '<div class="d-flex justify-content-between align-items-center mb-1"><span class="small text-muted">' + esc(sugCat(x.category)) + '</span>' + sugBadge(x.status) + '</div>' +
          '<div class="mb-2" style="white-space:pre-wrap">“' + esc(x.body) + '”</div>' +
          '<div class="p-2 small" style="background:#F7F6F2;border-left:4px solid var(--qr-light-blue);border-radius:.3rem;white-space:pre-wrap"><b>Reply:</b> ' + esc(x.reply) + '</div>' +
          '</div></div>';
      }).join('') : '<div class="empty">Nothing here yet. When a manager replies to a suggestion and shares it, it shows here.</div>'));
    var cat = 'other', body = qs('#sgBody'), count = qs('#sgCount');
    on($app, 'click', '[data-cat]', function (e, b) {
      cat = b.getAttribute('data-cat');
      qsa('[data-cat]').forEach(function (x) { x.className = 'btn btn-sm ' + (x === b ? 'btn-primary' : 'btn-outline-primary'); });
    });
    body.addEventListener('input', function () { count.textContent = body.value.length + ' / 1000'; });
    qs('#sgForm').addEventListener('submit', async function (e) {
      e.preventDefault();
      var btn = qs('#sgSend');
      if (body.value.trim().length < 3) { body.focus(); return; }
      btn.disabled = true;
      try {
        await call('send_suggestion', { p_body: body.value.trim(), p_category: cat });
        body.value = ''; count.textContent = '0 / 1000';
        sheet({ title: 'Thanks — suggestion sent', body: '<p>It\'s gone into the suggestion box with no name on it.</p><p class="mb-0 text-muted small">If a manager replies and shares it, you\'ll see it under <b>You said, we did</b>.</p>',
                foot: '<button class="btn btn-primary" data-close>OK</button>' });
      } catch (err) { errToast(err); }
      btn.disabled = false;
    });
  }

  async function viewSuggestions(done) {
    loading();
    var d = await call('list_suggestions', { p_done: !!done });
    if (d.new) { try { await call('seen_suggestions', null, { bg: true }); } catch (_) {} }
    S.pulse.suggestions_new = 0; renderNav();
    render('<div class="page-title"><h4>Suggestion box</h4></div>' +
      '<div class="seg"><a href="#/suggestions" class="' + (done ? '' : 'active') + '">Open (' + d.open + ')</a><a href="#/suggestions/done" class="' + (done ? 'active' : '') + '">Closed</a></div>' +
      '<p class="small text-muted">🔒 These are anonymous: the app doesn\'t record who sent them, so there\'s no way to reply to one person. Reply here and tick <b>Share with the crew</b> to show it to everyone under <b>You said, we did</b>.</p>' +
      (d.items.length ? d.items.map(function (x) {
        return '<div class="card mb-2" data-s="' + x.id + '"><div class="card-body py-2">' +
          '<div class="d-flex justify-content-between align-items-center mb-1"><span class="small text-muted">' + esc(sugCat(x.category)) + ' · ' + esc(fmtDay(x.created_on)) + '</span>' + sugBadge(x.status) + '</div>' +
          '<div class="mb-2 fs-6" style="white-space:pre-wrap">' + esc(x.body) + '</div>' +
          '<details' + (x.reply ? ' open' : '') + '><summary class="small fw-bold" style="cursor:pointer;color:var(--qr-light-blue)">' + (x.reply ? 'Your reply' : 'Reply / update') + '</summary>' +
            '<div class="row g-2 mt-1"><div class="col-12"><select class="form-select form-select-sm" data-st>' +
              Object.keys(SUG_STATUS).filter(function (k) { return k !== 'new'; }).map(function (k) { return '<option value="' + k + '"' + (x.status === k || (x.status === 'new' && k === 'seen') ? ' selected' : '') + '>' + SUG_STATUS[k][0] + '</option>'; }).join('') +
            '</select></div>' +
            '<div class="col-12"><textarea class="form-control form-control-sm" rows="3" maxlength="1000" data-reply placeholder="What you\'re doing about it (optional)">' + esc(x.reply || '') + '</textarea></div>' +
            '<div class="col-12 d-flex align-items-center gap-2"><div class="form-check form-switch mb-0 flex-grow-1"><input class="form-check-input" type="checkbox" role="switch" id="sh' + x.id + '" data-share' + (x.shared ? ' checked' : '') + '>' +
              '<label class="form-check-label small" for="sh' + x.id + '">Share with the crew</label></div>' +
              '<button class="btn btn-link btn-sm text-danger" data-del>Delete</button><button class="btn btn-primary btn-sm" data-save>Save</button></div></div>' +
          '</details></div></div>';
      }).join('') : '<div class="empty">' + (done ? 'Nothing closed yet.' : 'No suggestions yet. Let the crew know the box is there — try a TOI broadcast.') + '</div>'));
    on($app, 'click', '[data-save]', async function (e, b) {
      var c = b.closest('[data-s]');
      b.disabled = true;
      try {
        await call('update_suggestion', { p_id: +c.getAttribute('data-s'), p_status: qs('[data-st]', c).value, p_reply: qs('[data-reply]', c).value.trim() || null, p_shared: qs('[data-share]', c).checked });
        toast(qs('[data-share]', c).checked ? 'Saved and shared with the crew' : 'Saved'); viewSuggestions(done);
      } catch (err) { b.disabled = false; errToast(err); }
    });
    on($app, 'click', '[data-del]', async function (e, b) {
      var c = b.closest('[data-s]');
      if (!(await confirmSheet('Delete this suggestion?', '<p>Use this for anything offensive or sent by mistake. It can\'t be undone.</p>', 'Delete', true))) return;
      try { await call('delete_suggestion', { p_id: +c.getAttribute('data-s') }); toast('Deleted'); viewSuggestions(done); } catch (err) { errToast(err); }
    });
  }

  // ------------------------------------------------------------------
  //  SETTINGS
  // ------------------------------------------------------------------
  async function viewSettings() {
    loading();
    var s = await call('get_settings');
    var appUrl = s.app_url || (location.origin + location.pathname);
    var seq0 = routeSeq, pc = await pushCfg(true);
    if (seq0 !== routeSeq) return;
    var fnUrl = String((window.KRD_CONFIG || {}).SUPABASE_URL || '').replace(/\/+$/, '') + '/functions/v1/kippa-push';
    var pushCard = '<div class="card mb-3"><div class="card-header">🔔 Phone notifications</div><div class="card-body">' +
      (api.isDemo ? '<p class="mb-0">Available in the live app.</p>'
       : pc.ready ? '<p class="mb-2">✅ <b>Connected.</b> ' + pc.people_on + ' of ' + pc.people_total + ' people have turned notifications on.</p>' +
                    '<p class="small text-muted mb-2">Banners go out for new TOI broadcasts, uniform pickups, and (to managers) items reaching par. Each person turns them on under <b>Me</b>.</p>' +
                    '<button type="button" class="btn btn-outline-primary btn-sm" id="pushReconnect">Re-check connection</button>'
       : '<p>Not connected yet. First add the <b>kippa-push</b> function in Supabase (see the setup guide), then press:</p>' +
         '<button type="button" class="btn btn-primary" id="pushConnect">Connect notifications</button>') +
      '</div></div>';
    render('<div class="page-title"><h4>Settings</h4></div>' +
      (api.isDemo ? '<div class="alert alert-warning">Demo mode — emails are not really sent.</div>' : '') +
      '<form id="setForm"><div class="card mb-3"><div class="card-header">Reorder emails</div><div class="card-body">' +
        '<div class="mb-3"><label class="form-label" for="sEmail">Send alerts to</label><input class="form-control" id="sEmail" type="text" inputmode="email" value="' + esc(s.alert_email) + '" placeholder="you@example.com">' +
          '<div class="form-text">Separate several addresses with commas.</div></div>' +
        '<div class="form-check form-switch mb-2"><input class="form-check-input" type="checkbox" role="switch" id="sInstant"' + (s.instant_alerts ? ' checked' : '') + '><label class="form-check-label" for="sInstant"><b>Instant alert</b> when an item reaches its par level</label></div>' +
        '<div class="form-check form-switch mb-0"><input class="form-check-input" type="checkbox" role="switch" id="sDaily"' + (s.daily_summary ? ' checked' : '') + '><label class="form-check-label" for="sDaily"><b>Daily summary</b> at 7:00am (reorder list + what was taken yesterday)</label></div>' +
      '</div></div>' +
      pushCard +
      '<div id="tracksLink"></div>' +
      '<div class="card mb-3"><div class="card-header">Staff sign-in</div><div class="card-body">' +
        '<label class="form-label" for="sDefPin">Default PIN for new staff & PIN resets</label><input class="form-control" id="sDefPin" inputmode="numeric" pattern="[0-9]{4}" maxlength="4" required value="' + esc(s.default_pin || '0000') + '" style="max-width:9rem">' +
        '<div class="form-text">People sign in with this once, then must choose their own PIN.</div></div></div>' +
      '<div class="card mb-3"><div class="card-header">Email sending (Resend)</div><div class="card-body">' +
        '<div class="mb-3"><label class="form-label" for="sKey">Resend API key</label><input class="form-control" id="sKey" type="password" autocomplete="off" placeholder="' + (s.resend_key_set ? 'Saved (' + esc(s.resend_key_hint) + ') — paste to replace' : 're_...') + '">' +
          '<div class="form-text">Free at resend.com — see the setup guide. Stored in your database, never shown again.</div></div>' +
        '<div class="mb-3"><label class="form-label" for="sFrom">From</label><input class="form-control" id="sFrom" value="' + esc(s.email_from) + '"><div class="form-text">Keep <code>onboarding@resend.dev</code> unless you verify your own domain in Resend.</div></div>' +
        '<div class="mb-0"><label class="form-label" for="sUrl">App link (used in emails)</label><input class="form-control" id="sUrl" value="' + esc(appUrl) + '"></div>' +
      '</div></div>' +
      '<div class="d-flex gap-2 flex-wrap mb-3"><button class="btn btn-primary">Save settings</button><button type="button" class="btn btn-outline-primary" id="sTest">Send test email</button></div></form>' +
      '<div class="card mb-3"><div class="card-header d-flex justify-content-between align-items-center">Recent emails <button class="btn btn-sm btn-outline-primary" id="sRefresh">Refresh</button></div><div id="sLog"><div class="empty">Loading…</div></div></div>' +
      (!api.isDemo && (!s.net_ready || !s.cron_ready) ? '<div class="alert alert-warning">' + (!s.net_ready ? 'The <b>pg_net</b> extension is off, so emails can\'t be sent. ' : '') + (!s.cron_ready ? 'The <b>pg_cron</b> extension is off, so the daily summary won\'t run. ' : '') + 'Turn them on in Supabase → Database → Extensions, then run schema.sql again.</div>' : '') +
      '<div class="card"><div class="card-header">Share the app</div><div class="card-body"><p class="mb-2">Send staff this link. They open it on their phone and add it to their home screen:</p>' +
        '<div class="input-group"><input class="form-control" readonly value="' + esc(appUrl) + '" id="shareUrl"><button class="btn btn-outline-primary" id="copyUrl">Copy</button></div></div></div>');
    async function log() {
      try {
        var l = await call('email_status');
        qs('#sLog').innerHTML = l.length ? '<div class="list" style="border:0;border-radius:0">' + l.map(function (e) {
          var ok = e.status_code >= 200 && e.status_code < 300, bad = e.status_code && !ok || /^FAILED/.test(e.subject);
          return '<div class="list-row"><div class="grow"><div class="ttl">' + esc(e.subject) + '</div><div class="sub">' + esc(when(e.created_at)) + (bad && e.detail ? ' · ' + esc(e.detail) : '') + '</div></div>' +
            '<span class="badge ' + (ok ? 'bg-success' : bad ? 'bg-danger' : 'bg-secondary') + '">' + (ok ? 'Sent' : bad ? 'Failed' : (api.isDemo ? 'Demo' : 'Pending')) + '</span></div>';
        }).join('') + '</div>' : '<div class="empty">No emails sent yet.</div>';
      } catch (err) { errToast(err); }
    }
    log(); paintTracksLink();
    async function connectPush(btn) {
      btn.disabled = true;
      try {
        var k = String((window.KRD_CONFIG || {}).SUPABASE_ANON_KEY || '');
        var res = await fetch(fnUrl, { method: 'POST', headers: { 'Content-Type': 'application/json', apikey: k }, body: JSON.stringify({ action: 'init' }) });
        var out = {}; try { out = await res.json(); } catch (_) {}
        if (res.status === 401) throw new Error('Supabase blocked it: turn OFF "Verify JWT" for the kippa-push function, then try again.');
        if (res.status === 404) throw new Error('No kippa-push function found. Check it\'s deployed with exactly that name.');
        if (!res.ok || !out.ok) throw new Error(out.error || ('Connection failed (' + res.status + ')'));
        toast('🔔 Notifications connected. Now turn them on under Me.');
        viewSettings();
      } catch (err) { btn.disabled = false; errToast(err.message === 'Failed to fetch' ? { message: 'Couldn\'t reach the kippa-push function. Check it\'s deployed and "Verify JWT" is off.' } : err); }
    }
    var pcb = qs('#pushConnect') || qs('#pushReconnect');
    if (pcb) pcb.addEventListener('click', function () { connectPush(pcb); });
    qs('#sRefresh').addEventListener('click', log);
    qs('#copyUrl').addEventListener('click', function () { copyText(qs('#shareUrl').value); });
    qs('#setForm').addEventListener('submit', async function (e) {
      e.preventDefault();
      try {
        await call('save_settings', { p_settings: { alert_email: qs('#sEmail').value, instant_alerts: qs('#sInstant').checked, daily_summary: qs('#sDaily').checked,
          resend_api_key: qs('#sKey').value, email_from: qs('#sFrom').value, app_url: qs('#sUrl').value, default_pin: qs('#sDefPin').value } });
        toast('Settings saved'); viewSettings();
      } catch (err) { errToast(err); }
    });
    qs('#sTest').addEventListener('click', async function () {
      try { await call('send_test_email'); toast('Test email sent — check your inbox (and junk folder)'); setTimeout(log, 2500); } catch (err) { errToast(err); }
    });
  }

  // ------------------------------------------------------------------
  //  TOI BROADCASTS
  // ------------------------------------------------------------------
  function msgTabs(active) {
    var nb = S.pulse.broadcasts || 0, nn = S.pulse.board_new || 0;
    return '<div class="page-title"><h4>Board</h4></div>' +
      '<div class="seg"><a href="#/board" class="' + (active === 'board' ? 'active' : '') + '">📌 Bulletins' + (nn ? ' <span class="badge bg-danger">' + nn + '</span>' : '') + '</a>' +
      '<a href="#/broadcasts" class="' + (active === 'bc' ? 'active' : '') + '">📣 Broadcasts' + (nb ? ' <span class="badge bg-danger">' + nb + '</span>' : '') + '</a></div>';
  }
  function fmtSize(n) { return n >= 1048576 ? (n / 1048576).toFixed(1) + ' MB' : Math.max(1, Math.round(n / 1024)) + ' KB'; }
  function linkify(text) {
    return esc(text).replace(/(https?:\/\/[^\s<]+)/g, function (u) { return '<a href="' + u + '" target="_blank" rel="noopener">' + u + '</a>'; });
  }
  function paintBroadcastBanner() {
    var el = document.getElementById('bcBanner'); if (!el) return;
    var n = S.pulse.broadcasts || 0;
    var u = S.pulse.uniforms_ready || 0;
    el.innerHTML = (u ? '<a href="#/my-uniforms" class="alert alert-success d-flex align-items-center gap-2 text-decoration-none mb-3" style="color:var(--qr-ink)">' +
      '<span style="width:26px;flex:none">' + I.shirt + '</span><span class="flex-grow-1"><b>' + (u === 1 ? 'Your uniform order is' : u + ' uniform orders are') + ' ready to collect</b> at the depot</span><span>›</span></a>' : '') +
      (n ? '<a href="#/broadcasts" class="alert alert-warning d-flex align-items-center gap-2 text-decoration-none mb-3" style="color:var(--qr-ink)">' +
      '<span style="width:26px;flex:none;color:#9a4a10">' + I.megaphone + '</span><span class="flex-grow-1"><b>' + plural(n, 'new broadcast') + '</b> — tap to read</span><span>›</span></a>' : '');
  }
  function maybeUrgentPopup() {
    var list = (S.pulse.urgent || []).filter(function (u) { return !S.urgentShown[u.id] && location.hash !== '#/broadcast/' + u.id; });
    if (!list.length || $sheetHost.innerHTML) return;
    var u = list[0]; S.urgentShown[u.id] = true;
    var w = sheet({
      title: '📣 URGENT ' + String(u.kind_label || 'TOI Broadcast').toUpperCase(),
      body: '<p class="fs-5 fw-bold mb-1" style="color:var(--qr-dark-blue)">' + esc(u.title) + '</p>' +
            '<p class="text-muted mb-0">From ' + esc(u.who || '—') + ' · ' + esc(when(u.at)) + '</p>' +
            (list.length > 1 ? '<p class="small mt-2 mb-0">+ ' + plural(list.length - 1, 'other urgent broadcast') + '</p>' : ''),
      foot: '<button class="btn btn-outline-secondary" data-close>Later</button><a class="btn btn-danger btn-lg" href="#/broadcast/' + u.id + '">Read now</a>'
    });
    qs('.sheet-head', w).style.background = 'var(--qr-red)';
  }

  async function viewBroadcasts() {
    loading();
    var r = await call('list_broadcasts');
    render(msgTabs('bc') +
      (r.can_send ? '<a class="btn btn-primary btn-lg w-100 mb-3 d-flex align-items-center justify-content-center gap-2" href="#/broadcasts/new"><span style="width:24px">' + I.megaphone + '</span>New ' + (r.send_kind === 'depot' ? 'Depot Announcement' : 'TOI Broadcast') + '</a>' : '') +
      (r.items.length ? '<div class="d-flex flex-column gap-2">' + r.items.map(function (b) {
        var needAck = !b.mine && b.require_ack && !b.acked_at, isNew = !b.mine && !b.seen_at;
        var status = b.can_manage && b.require_ack ? '<span class="badge bg-navy">' + b.ack_count + '/' + b.audience + ' acknowledged</span>'
          : b.can_manage ? '<span class="badge bg-navy">' + b.seen_count + '/' + b.audience + ' opened</span>'
          : needAck ? '<span class="badge bg-warning">Please acknowledge</span>'
          : b.acked_at && b.require_ack ? '<span class="badge bg-success">✓ Acknowledged</span>' : '';
        return '<a class="bc-card' + (b.urgent ? ' is-urgent' : '') + (isNew ? ' is-new' : '') + '" href="#/broadcast/' + b.id + '">' +
          '<div class="d-flex justify-content-between gap-2 align-items-start"><div class="bc-title">' + (isNew ? '<span class="new-dot" aria-label="New"></span>' : '') + esc(b.title) + '</div>' +
          (b.urgent ? '<span class="badge bg-danger flex-none">URGENT</span>' : '') + '</div>' +
          '<div class="bc-meta">' + esc(b.sender) + ' · ' + esc(when(b.published_at)) + (b.files.length ? ' · <span style="display:inline-block;width:14px;vertical-align:-2px">' + I.clip + '</span>' + b.files.length : '') + '</div>' +
          (b.body ? '<div class="bc-snip">' + esc(b.body.slice(0, 140)) + (b.body.length > 140 ? '…' : '') + '</div>' : '') +
          (status ? '<div class="mt-1">' + status + '</div>' : '') + '</a>';
      }).join('') + '</div>' : '<div class="empty">No broadcasts yet.</div>'));
  }

  async function loadFile(f) {
    if (S.fileCache[f.id]) return S.fileCache[f.id];
    var r = await call('get_broadcast_file', { p_file_id: f.id }, { bg: true });
    var bin = atob(r.data), bytes = new Uint8Array(bin.length);
    for (var i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    S.fileCache[f.id] = URL.createObjectURL(new Blob([bytes], { type: r.mime }));
    return S.fileCache[f.id];
  }

  async function viewBroadcast(id) {
    loading();
    var b = await call('get_broadcast', { p_broadcast_id: id });
    pulse();
    var needAck = !b.mine && b.require_ack && !b.acked_at;
    render('<div class="d-flex align-items-center gap-2 mb-2"><a href="#/broadcasts" class="btn btn-sm btn-outline-secondary" aria-label="Back" style="width:40px">' + I.back + '</a>' +
        '<span class="small text-muted">' + esc(b.kind_label || 'TOI Broadcast') + '</span>' + (b.urgent ? '<span class="badge bg-danger ms-auto">URGENT</span>' : '') + '</div>' +
      '<article class="card mb-3' + (b.urgent ? ' border-danger' : '') + '" style="' + (b.urgent ? 'border-left:6px solid var(--qr-red)' : 'border-left:6px solid var(--qr-light-blue)') + '"><div class="card-body">' +
        '<h4 class="mb-1">' + esc(b.title) + '</h4>' +
        '<div class="small text-muted mb-3">From <b>' + esc(b.sender) + '</b> · ' + esc(when(b.published_at)) + '</div>' +
        (b.body ? '<div class="bc-body">' + linkify(b.body) + '</div>' : '') +
        (b.files.length ? '<div class="section-title mt-3">Attachments</div><div class="bc-files">' + b.files.map(function (f) {
          var img = /^image\//.test(f.mime);
          return '<div class="bc-file' + (img ? ' is-img' : '') + '" data-file="' + f.id + '">' +
            (img ? '<div class="bc-img-ph">Loading photo…</div>'
                 : '<span class="bc-pdf-ico">' + I.pdf + '</span><div class="grow"><div class="fw-bold text-break">' + esc(f.name) + '</div><div class="small text-muted">PDF · ' + fmtSize(f.size) + '</div></div>' +
                   '<span class="btn btn-sm btn-outline-primary disabled" data-open>Loading…</span>') + '</div>';
        }).join('') + '</div>' : '') +
      '</div></article>' +
      '<div id="ackArea">' + ackHtml(b) + '</div>' +
      (b.can_manage ? '<div class="card mb-3"><div class="card-header d-flex justify-content-between align-items-center"><span>Read receipts</span><span class="badge bg-navy">' +
          (b.require_ack ? b.ack_count + '/' + b.audience + ' acknowledged' : b.seen_count + '/' + b.audience + ' opened') + '</span></div><div id="receipts"><div class="empty">Loading…</div></div></div>' +
        '<button class="btn btn-outline-danger w-100 mb-3" id="bcDelete">Delete this broadcast for everyone</button>' : ''));
    function ackHtml(x) {
      if (x.mine) return '';
      if (needAck) return '<button class="btn btn-success btn-lg w-100 mb-3" id="bcAck">' + I.check.replace('<svg', '<svg width="22" height="22"') + ' I have read and understood</button>';
      if (x.require_ack && x.acked_at) return '<div class="alert alert-success">✓ You acknowledged this ' + esc(when(x.acked_at)) + '.</div>';
      return '';
    }
    var ab = qs('#bcAck');
    if (ab) ab.addEventListener('click', async function () {
      ab.disabled = true;
      try { await call('ack_broadcast', { p_broadcast_id: b.id }); b.acked_at = new Date().toISOString(); needAck = false; qs('#ackArea').innerHTML = ackHtml(b); toast('Thanks — acknowledged'); pulse(); }
      catch (err) { ab.disabled = false; errToast(err); }
    });
    var del = qs('#bcDelete');
    if (del) del.addEventListener('click', async function () {
      if (!(await confirmSheet('Delete broadcast?', '<p>It will be removed from everyone\'s phone, along with its attachments.</p>', 'Delete', true))) return;
      try { await call('delete_broadcast', { p_broadcast_id: b.id }); toast('Broadcast deleted'); location.hash = '#/broadcasts'; } catch (err) { errToast(err); }
    });
    if (b.can_manage) {
      call('broadcast_receipts', { p_broadcast_id: b.id }, { bg: true }).then(function (rows) {
        var el = qs('#receipts'); if (!el) return;
        el.innerHTML = rows.length ? '<div class="list" style="border:0;border-radius:0">' + rows.map(function (r) {
          var st = r.acked_at ? '<span class="badge bg-success">✓ ' + esc(when(r.acked_at)) + '</span>'
                 : r.seen_at ? '<span class="badge bg-warning">' + (b.require_ack ? 'Opened, not acknowledged' : 'Opened ' + esc(when(r.seen_at))) + '</span>'
                 : '<span class="badge bg-secondary">Not opened</span>';
          if (!b.require_ack && r.acked_at) st = '<span class="badge bg-success">Opened ' + esc(when(r.seen_at)) + '</span>';
          return '<div class="list-row"><span class="avatar">' + esc(initials(r.name)) + '</span><div class="grow ttl">' + esc(r.name) + '</div>' + st + '</div>';
        }).join('') + '</div>' : '<div class="empty">No one else is set up yet.</div>';
      }).catch(errToast);
    }
    // load attachments one by one
    for (var i = 0; i < b.files.length; i++) {
      var f = b.files[i], box = qs('[data-file="' + f.id + '"]');
      try {
        var url = await loadFile(f);
        box = qs('[data-file="' + f.id + '"]'); if (!box) return;   // user left the page
        if (/^image\//.test(f.mime)) box.innerHTML = '<a href="' + url + '" target="_blank" rel="noopener" title="Open full size"><img src="' + url + '" alt="' + esc(f.name) + '"></a>';
        else { var o = qs('[data-open]', box); o.outerHTML = '<a class="btn btn-sm btn-primary" href="' + url + '" target="_blank" rel="noopener" download="' + esc(f.name) + '">Open</a>'; }
      } catch (err) {
        if (box) box.insertAdjacentHTML('beforeend', '<div class="small text-danger w-100">' + esc(err.message) + '</div>');
        var oo = box && qs('[data-open]', box); if (oo) oo.remove();
        var ph = box && qs('.bc-img-ph', box); if (ph) ph.textContent = 'Photo unavailable';
      }
    }
  }

  // Shrink phone photos before upload (keeps uploads fast on mobile data).
  function compressImage(file) {
    return new Promise(function (resolve) {
      if (file.type === 'image/gif') return resolve(file);
      var url = URL.createObjectURL(file), img = new Image();
      img.onload = function () {
        var max = 1800, w = img.naturalWidth, h = img.naturalHeight, k = Math.min(1, max / Math.max(w, h));
        var c = document.createElement('canvas'); c.width = Math.round(w * k); c.height = Math.round(h * k);
        var ctx = c.getContext('2d'); ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, c.width, c.height); ctx.drawImage(img, 0, 0, c.width, c.height);
        URL.revokeObjectURL(url);
        c.toBlob(function (blob) {
          if (!blob || (blob.size >= file.size && /^image\/(jpeg|png|webp)$/.test(file.type))) return resolve(file);
          resolve(new File([blob], file.name.replace(/\.[^.]+$/, '') + '.jpg', { type: 'image/jpeg' }));
        }, 'image/jpeg', 0.82);
      };
      img.onerror = function () { URL.revokeObjectURL(url); resolve(file); };
      img.src = url;
    });
  }
  function toBase64(blob) {
    return new Promise(function (resolve, reject) {
      var r = new FileReader(); r.onload = function () { resolve(String(r.result).split(',')[1] || ''); }; r.onerror = reject; r.readAsDataURL(blob);
    });
  }

  function viewNewBroadcast() {
    if (!S.me.can_broadcast) { location.hash = '#/broadcasts'; return; }
    var files = [];   // {file, url}
    render('<div class="d-flex align-items-center gap-2 mb-2"><a href="#/broadcasts" class="btn btn-sm btn-outline-secondary" aria-label="Back" style="width:40px">' + I.back + '</a><h4 class="m-0">New ' + sendLabel() + '</h4></div>' +
      '<p class="text-muted">Goes to <b>everyone</b> in Kippa Crew.</p>' +
      '<form id="bcForm" class="card mb-3"><div class="card-body">' +
        '<div class="mb-3"><label class="form-label" for="bcTitle">Title</label><input class="form-control" id="bcTitle" maxlength="150" required placeholder="e.g. Track work Saturday – Petrie to Kippa-Ring"></div>' +
        '<div class="mb-3"><label class="form-label" for="bcBody">Message</label><textarea class="form-control" id="bcBody" rows="6" maxlength="5000" placeholder="What does everyone need to know?"></textarea></div>' +
        '<div class="mb-3"><div class="form-label mb-1">Attachments <span class="fw-normal text-muted">(PDF or photos, up to 6, max 10 MB each)</span></div>' +
          '<div id="bcFileList" class="bc-files mb-2"></div>' +
          '<label class="btn btn-outline-primary d-inline-flex align-items-center gap-2 mb-0"><span style="width:20px">' + I.clip + '</span>Add PDF or photo' +
            '<input type="file" id="bcFiles" accept="application/pdf,image/*" multiple hidden></label></div>' +
        '<div class="form-check form-switch mb-2"><input class="form-check-input" type="checkbox" role="switch" id="bcAckReq" checked><label class="form-check-label" for="bcAckReq"><b>Require “read & understood”</b> — see who has acknowledged</label></div>' +
        '<div class="form-check form-switch mb-0"><input class="form-check-input" type="checkbox" role="switch" id="bcUrgent"><label class="form-check-label" for="bcUrgent"><b>Urgent</b> — pops up on everyone\'s screen until they read it</label></div>' +
      '</div></form>' +
      '<div id="bcProgress" class="small text-muted mb-2"></div>' +
      '<button class="btn btn-primary btn-lg w-100 d-flex align-items-center justify-content-center gap-2" id="bcSend"><span style="width:22px">' + I.send + '</span>Send to everyone</button>');
    function paintFiles() {
      qs('#bcFileList').innerHTML = files.map(function (x, i) {
        var img = /^image\//.test(x.file.type);
        return '<div class="bc-file">' + (img ? '<img class="bc-thumb" src="' + x.url + '" alt="">' : '<span class="bc-pdf-ico">' + I.pdf + '</span>') +
          '<div class="grow"><div class="fw-bold text-break">' + esc(x.file.name) + '</div><div class="small text-muted">' + (img ? 'Photo' : 'PDF') + ' · ' + fmtSize(x.file.size) + '</div></div>' +
          '<button type="button" class="btn btn-sm btn-outline-danger" data-rm="' + i + '" aria-label="Remove ' + esc(x.file.name) + '">Remove</button></div>';
      }).join('');
    }
    qs('#bcFiles').addEventListener('change', async function (e) {
      var picked = Array.prototype.slice.call(e.target.files || []); e.target.value = '';
      for (var i = 0; i < picked.length; i++) {
        var f = picked[i];
        if (files.length >= 6) { toast('Maximum 6 attachments', true); break; }
        var isPdf = f.type === 'application/pdf' || /\.pdf$/i.test(f.name), isImg = /^image\//.test(f.type);
        if (!isPdf && !isImg) { toast(f.name + ': only PDFs and photos can be attached', true); continue; }
        if (isImg) f = await compressImage(f);
        if (isPdf && f.type !== 'application/pdf') f = new File([f], f.name, { type: 'application/pdf' });
        if (f.size > 10 * 1024 * 1024) { toast(f.name + ' is larger than 10 MB', true); continue; }
        files.push({ file: f, url: URL.createObjectURL(f) });
      }
      paintFiles();
    });
    on($app, 'click', '[data-rm]', function (e, b) { files.splice(+b.getAttribute('data-rm'), 1); paintFiles(); });
    qs('#bcSend').addEventListener('click', async function () {
      if (!qs('#bcForm').reportValidity()) return;
      var urgent = qs('#bcUrgent').checked, ack = qs('#bcAckReq').checked;
      var ok = await confirmSheet('Send to everyone?',
        '<p class="fw-bold mb-1">' + esc(qs('#bcTitle').value) + '</p><p class="small text-muted">' + (files.length ? plural(files.length, 'attachment') + ' · ' : '') +
        (urgent ? '<span class="text-danger fw-bold">Urgent pop-up</span> · ' : '') + (ack ? 'Acknowledgement required' : 'No acknowledgement') + '</p>', 'Send broadcast');
      if (!ok) return;
      var btn = qs('#bcSend'), prog = qs('#bcProgress'); btn.disabled = true;
      try {
        prog.textContent = 'Creating broadcast…';
        var id = await call('create_broadcast', { p_title: qs('#bcTitle').value, p_body: qs('#bcBody').value, p_urgent: urgent, p_require_ack: ack }, { bg: true });
        for (var i = 0; i < files.length; i++) {
          prog.textContent = 'Uploading ' + (i + 1) + ' of ' + files.length + ' — ' + files[i].file.name + '…';
          await call('add_broadcast_file', { p_broadcast_id: id, p_name: files[i].file.name, p_mime: files[i].file.type, p_data: await toBase64(files[i].file) }, { bg: true });
        }
        prog.textContent = 'Sending…';
        await call('publish_broadcast', { p_broadcast_id: id }, { bg: true });
        toast('Broadcast sent to everyone 📣');
        location.hash = '#/broadcast/' + id;
      } catch (err) {
        btn.disabled = false; prog.textContent = '';
        errToast(err.kind === 'network' ? { message: 'No connection — the broadcast was NOT sent. Try again when you have signal.' } : err);
      }
    });
  }

  // ------------------------------------------------------------------
  //  PHONE NOTIFICATIONS (Web Push)
  // ------------------------------------------------------------------
  var IS_IOS = /iphone|ipad|ipod/i.test(navigator.userAgent) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  function isInstalled() { return window.navigator.standalone === true || (window.matchMedia && window.matchMedia('(display-mode: standalone)').matches); }
  function pushSupported() { return 'serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window && window.isSecureContext; }
  function u8FromB64url(s) {
    s = s.replace(/-/g, '+').replace(/_/g, '/'); while (s.length % 4) s += '=';
    var bin = atob(s), out = new Uint8Array(bin.length); for (var i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i); return out;
  }
  function deviceLabel() {
    var ua = navigator.userAgent;
    var m = /iPhone|iPad|Android|Windows|Macintosh/.exec(ua); var b = /SamsungBrowser/.test(ua) ? 'Samsung Internet' : /Edg\//.test(ua) ? 'Edge' : /Chrome\//.test(ua) ? 'Chrome' : /Safari\//.test(ua) ? 'Safari' : 'Browser';
    return (m ? m[0] : 'Device') + ' · ' + b;
  }
  async function pushCfg(force) {
    if (api.isDemo) return { ready: false, demo: true };
    if (!S.pushCfg || force) { try { S.pushCfg = await call('push_config', null, { bg: true }); } catch (_) { S.pushCfg = { ready: false }; } }
    return S.pushCfg;
  }
  // Never waits on a background helper that isn't running (that would hang sign-out)
  async function currentSub() {
    if (!pushSupported()) return null;
    try {
      var reg = await navigator.serviceWorker.getRegistration();
      return reg ? await reg.pushManager.getSubscription() : null;
    } catch (_) { return null; }
  }
  async function readyRegistration() {
    var reg = await navigator.serviceWorker.getRegistration();
    if (!reg) reg = await navigator.serviceWorker.register('sw.js');
    return Promise.race([navigator.serviceWorker.ready, new Promise(function (_, rej) {
      setTimeout(function () { rej(new Error('This phone couldn\'t start notifications. Close the app fully, reopen it and try again.')); }, 10000);
    })]);
  }
  // Must be called from a button tap (iPhone requires it)
  async function enablePush() {
    if (api.isDemo) return toast('Phone notifications work in the live app, not the demo.', true);
    if (!pushSupported()) {
      if (IS_IOS && !isInstalled()) return toast('On iPhone, first add Kippa Crew to your Home Screen, then open it from there.', true);
      return toast('This browser can\'t show notifications. Try Chrome or Samsung Internet.', true);
    }
    var cfg = await pushCfg(true);
    if (!cfg.ready) return toast('Notifications aren\'t set up yet — a manager needs to connect them in Settings.', true);
    var perm = await Notification.requestPermission();
    if (perm !== 'granted') return toast(perm === 'denied' ? 'Notifications are blocked for this app. Allow them in your phone\'s settings, then try again.' : 'Notifications not turned on.', true);
    var reg = await readyRegistration();
    var sub = await reg.pushManager.getSubscription();
    if (sub && sub.options && sub.options.applicationServerKey) {
      var have = new Uint8Array(sub.options.applicationServerKey), want = u8FromB64url(cfg.public_key);
      if (have.length !== want.length || have.some(function (b, i) { return b !== want[i]; })) { await sub.unsubscribe(); sub = null; }
    }
    if (!sub) sub = await reg.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: u8FromB64url(cfg.public_key) });
    var j = sub.toJSON();
    await call('save_push_subscription', { p_endpoint: j.endpoint, p_p256dh: j.keys.p256dh, p_auth: j.keys.auth, p_device: deviceLabel() }, { bg: true });
    LS.set('pushOn', true);
    toast('🔔 Notifications are on for this phone');
    return true;
  }
  async function disablePush(quiet) {
    var sub = await currentSub();
    if (sub) {
      try { await api.rpc('remove_push_subscription', { p_endpoint: sub.endpoint }); } catch (_) {}
      try { await sub.unsubscribe(); } catch (_) {}
    }
    LS.del('pushOn');
    if (!quiet) toast('Notifications turned off for this phone');
  }
  // Keep this phone linked to whoever is signed in (endpoints can change over time)
  async function syncPush() {
    if (api.isDemo || !S.token || !pushSupported() || Notification.permission !== 'granted') return;
    var sub = await currentSub(); if (!sub) return;
    var cfg = await pushCfg(); if (!cfg.ready) return;
    var j = sub.toJSON();
    try { await call('save_push_subscription', { p_endpoint: j.endpoint, p_p256dh: j.keys.p256dh, p_auth: j.keys.auth, p_device: deviceLabel() }, { bg: true }); } catch (_) {}
  }
  // Small "turn on" card for the Take / Home screens
  async function paintPushPrompt() {
    var el = document.getElementById('pushPrompt'); if (!el || api.isDemo || LS.get('pushPromptHidden', false)) return;
    if (pushSupported() && Notification.permission !== 'default') return;
    if (!pushSupported() && !(IS_IOS && !isInstalled())) return;
    var cfg = await pushCfg(); if (!cfg.ready) return;
    el = document.getElementById('pushPrompt'); if (!el) return;
    var ios = IS_IOS && !isInstalled();
    el.innerHTML = '<div class="alert alert-info d-flex gap-2 align-items-start mb-3"><span style="font-size:1.4rem;line-height:1">🔔</span><div class="flex-grow-1">' +
      '<b>Get a banner on your phone</b> for new TOI broadcasts and uniform pickups' + (isAdmin() ? ' (and low stock)' : '') + '.' +
      (ios ? '<div class="small mt-1">On iPhone: tap <b>Share</b> → <b>Add to Home Screen</b>, open Kippa Crew from there, then turn this on.</div>' : '') +
      '<div class="d-flex gap-2 mt-2">' + (ios ? '' : '<button class="btn btn-sm btn-primary" id="ppOn">Turn on</button>') +
      '<button class="btn btn-sm btn-outline-secondary" id="ppLater">Not now</button></div></div></div>';
    var on1 = document.getElementById('ppOn');
    if (on1) on1.addEventListener('click', async function () { try { if (await enablePush()) el.innerHTML = ''; } catch (e) { errToast(e); } });
    document.getElementById('ppLater').addEventListener('click', function () { LS.set('pushPromptHidden', true); el.innerHTML = ''; });
  }
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.addEventListener('message', function (e) {
      var m = e.data || {};
      if (m.type === 'push') pulse();
      if (m.type === 'open' && m.hash) { location.hash = m.hash; pulse(); }
    });
  }
  async function notifCardHtml() {
    if (api.isDemo) return '<div class="card mb-3"><div class="card-header">🔔 Phone notifications</div><div class="card-body"><p class="mb-0">Banner notifications work in the live app (not in this demo).</p></div></div>';
    var cfg = await pushCfg(true), sub = await currentSub(), perm = ('Notification' in window) ? Notification.permission : 'unsupported';
    var on1 = sub && perm === 'granted' && cfg.my_devices > 0, body;
    if (!cfg.ready) body = '<p class="mb-0">Not set up yet. ' + (isAdmin() ? 'Connect them in <a href="#/settings">Settings</a>.' : 'Ask a manager to connect them.') + '</p>';
    else if (!pushSupported() && IS_IOS && !isInstalled()) body = '<p class="mb-0">On iPhone, notifications only work from the Home Screen app: tap <b>Share</b> → <b>Add to Home Screen</b>, open Kippa Crew from there, and come back here.</p>';
    else if (!pushSupported()) body = '<p class="mb-0">This browser can\'t show notifications. Use Chrome or Samsung Internet (Android), or the Home Screen app (iPhone).</p>';
    else if (perm === 'denied') body = '<p class="mb-0">Notifications are <b>blocked</b> for this app. Open your phone\'s <b>Settings → Notifications</b> (or the browser\'s site settings), allow Kippa Crew, then come back.</p>';
    else body = '<p>' + (on1 ? '✅ <b>On</b> for this phone.' : 'Off for this phone.') + ' You\'ll get a banner for new TOI broadcasts and uniform pickups' + (isAdmin() ? ', and when stock drops to its par level' : '') + '.</p>' +
      '<div class="d-flex gap-2 flex-wrap">' + (on1 ? '<button class="btn btn-outline-primary" id="nTest">Send me a test</button><button class="btn btn-outline-danger" id="nOff">Turn off</button>'
                                                    : '<button class="btn btn-primary" id="nOn">🔔 Turn on notifications</button>') + '</div>';
    return '<div class="card mb-3" id="notifCard"><div class="card-header">🔔 Phone notifications</div><div class="card-body">' + body + '</div></div>';
  }
  function wireNotifCard(rerender) {
    var a = qs('#nOn'), b = qs('#nOff'), c = qs('#nTest');
    if (a) a.addEventListener('click', async function () { a.disabled = true; try { await enablePush(); } catch (e) { errToast(e); } rerender(); });
    if (b) b.addEventListener('click', async function () { await disablePush(); S.pushCfg = null; rerender(); });
    if (c) c.addEventListener('click', async function () { try { await call('push_test', null, { bg: true }); toast('Test sent — it should pop up in a few seconds'); } catch (e) { errToast(e); } });
  }

  // ------------------------------------------------------------------
  //  WHAT'S NEW (patch notes pop-up)
  // ------------------------------------------------------------------
  var whatsNewBusy = false;
  function noteHtml(n) {
    return '<div class="wn-note"><div class="wn-title">' + esc(n.title) + '</div>' +
      '<div class="small text-muted mb-2">' + esc(fmtDay(n.published_at)) + (n.by ? ' · ' + esc(n.by) : '') + '</div>' +
      '<ul class="wn-points">' + n.points.map(function (p) { return '<li>' + linkify(p) + '</li>'; }).join('') + '</ul></div>';
  }
  async function maybeWhatsNew() {
    if (whatsNewBusy || !S.token || !S.me || S.me.must_change_pin || !(S.pulse.whats_new > 0) || $sheetHost.innerHTML) return;
    if (/^#\/broadcast(s\/new|\/)/.test(location.hash)) return;   // don't interrupt someone reading or writing a broadcast
    whatsNewBusy = true;
    try {
      var notes = await call('whats_new_pending', null, { bg: true });
      if (!notes.length || $sheetHost.innerHTML) return;
      var w = sheet({ title: '✨ What\'s New', locked: true,
        body: notes.map(noteHtml).join('<hr>'),
        foot: '<button class="btn btn-primary btn-lg w-100" id="wnOk">Got it</button>' });
      qs('#wnOk', w).addEventListener('click', async function (e) {
        e.currentTarget.disabled = true;
        try { await call('ack_whats_new', { p_ids: notes.map(function (n) { return n.id; }) }, { bg: true }); S.pulse.whats_new = 0; closeSheet(); maybeUrgentPopup(); }
        catch (err) { e.currentTarget.disabled = false; errToast(err); }
      });
    } catch (_) {} finally { whatsNewBusy = false; }
  }

  async function viewWhatsNew() {
    loading();
    var notes = await call('list_whats_new');
    var today = fmtDay(new Date().toISOString());
    render('<div class="page-title"><h4>What\'s New</h4></div>' +
      (isAdmin() ? '<div class="card mb-3"><div class="card-header">Post an update</div><div class="card-body">' +
          '<p class="small text-muted">Everyone sees this as a pop-up the next time they open the app, and taps <b>Got it</b> to close it. It only shows once per person.</p>' +
          '<label class="form-label" for="wnTitle">Title</label><input class="form-control mb-3" id="wnTitle" maxlength="120" value="Update – ' + esc(today) + '">' +
          '<label class="form-label" for="wnPoints">Points <span class="fw-normal text-muted">(one per line)</span></label>' +
          '<textarea class="form-control mb-2" id="wnPoints" rows="7" placeholder="New: item photos on the Take screen&#10;Fixed: the unread badge now clears straight away&#10;Reminder: log everything you take"></textarea>' +
          '<div class="d-flex gap-2 flex-wrap"><button class="btn btn-outline-primary" id="wnFill">Fill in this version\'s app changes</button>' +
          '<button class="btn btn-outline-secondary" id="wnPreview">Preview</button><button class="btn btn-primary" id="wnPost">Post to everyone</button></div>' +
        '</div></div>' : '') +
      '<div class="section-title">' + (isAdmin() ? 'Past updates' : 'Updates') + '</div>' +
      (notes.length ? notes.map(function (n) {
        return '<div class="card mb-2"><div class="card-body">' + noteHtml(n) +
          (isAdmin() ? '<div class="d-flex justify-content-between align-items-center mt-2"><span class="badge bg-navy">Seen by ' + n.seen_count + ' of ' + n.audience + '</span>' +
            '<button class="btn btn-sm btn-outline-danger" data-wndel="' + n.id + '">Delete</button></div>' : '') + '</div></div>';
      }).join('') : '<div class="empty">No updates yet.</div>'));
    if (!isAdmin()) return;
    function points() { return qs('#wnPoints').value.split('\n').map(function (x) { return x.replace(/^\s*[-•*]\s*/, '').trim(); }).filter(Boolean); }
    qs('#wnFill').addEventListener('click', function () {
      var ta = qs('#wnPoints'), cur = ta.value.trim();
      ta.value = (cur ? cur + '\n' : '') + APP_CHANGES.join('\n');
      if (/^Update – /.test(qs('#wnTitle').value)) qs('#wnTitle').value = 'Kippa Crew v' + APP_VERSION + ' – ' + today;
    });
    qs('#wnPreview').addEventListener('click', function () {
      if (!points().length) return toast('Add at least one point', true);
      sheet({ title: '✨ What\'s New', body: '<div class="alert alert-secondary small">Preview — this is what everyone will see.</div>' +
        noteHtml({ title: qs('#wnTitle').value, published_at: new Date().toISOString(), by: S.me.name, points: points() }),
        foot: '<button class="btn btn-primary btn-lg w-100" data-close>Got it</button>' });
    });
    qs('#wnPost').addEventListener('click', async function () {
      var pts = points(), title = qs('#wnTitle').value.trim();
      if (!title) return toast('Give the update a title', true);
      if (!pts.length) return toast('Add at least one point', true);
      if (!(await confirmSheet('Post to everyone?', '<p>Everyone will see <b>' + esc(title) + '</b> (' + plural(pts.length, 'point') + ') next time they open the app.</p>', 'Post update'))) return;
      try { await call('publish_whats_new', { p_title: title, p_points: pts }); toast('Update posted ✨'); viewWhatsNew(); } catch (err) { errToast(err); }
    });
    on($app, 'click', '[data-wndel]', async function (e, b) {
      if (!(await confirmSheet('Delete this update?', '<p>It will be removed from everyone\'s history. People who haven\'t seen it yet won\'t get the pop-up.</p>', 'Delete', true))) return;
      try { await call('delete_whats_new', { p_id: +b.getAttribute('data-wndel') }); toast('Deleted'); viewWhatsNew(); } catch (err) { errToast(err); }
    });
  }

  // ------------------------------------------------------------------
  //  Boot
  // ------------------------------------------------------------------
  if (api.isDemo) {
    var db = document.getElementById('demoBanner');
    db.innerHTML = 'DEMO MODE — data stays on this device. <a href="#/me" style="color:#000">Reset</a>';
    db.classList.remove('d-none');
  }
  updateOfflineBanner();
  (async function boot() {
    if (S.token) {
      try { S.me = await call('me'); LS.set('me', S.me); }
      catch (e) { if (e.kind === 'network' && S.me) { /* offline: keep cached identity */ } else if (e.kind !== 'session') { signOutLocal(); } }
    }
    await route();
    pulse(); flushOutbox(); syncPush();
  })();
})();
