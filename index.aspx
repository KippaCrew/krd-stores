<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>TOI / TOG Roster</title>
<style>
/* ============================================================
   TSD house style, inlined.
   Per STYLE-GUIDE.md s1, a self-contained single-file page inlines the
   token block instead of importing tokens.css - this page must keep
   working from a SharePoint document library with no asset dependency.
   Brand hexes appear here and nowhere else.

   NOTE: the guide (s3) wants Atkinson Hyperlegible shipped as a base64
   @font-face rather than a CDN link. The .woff2 files are not in this
   project, so the stack falls back to Arial, which the identity guide
   also sanctions. Drop the base64 in below when the fonts are to hand.

   This file is deliberately pure ASCII and saved with a UTF-8 BOM.
   Without the BOM, ASP.NET parses an .aspx from a document library using
   the system codepage and turns any non-ASCII character into mojibake.

   Layout is mobile-first (s6): the phone gets a bottom view bar in thumb
   reach and puts the set-once pickers behind an Options sheet, so the top
   of the screen stays for content. Desktop promotes those to an inline
   card via the 768px enhancement.
   ============================================================ */
:root {
  /* --- Brand palette (identity guide) --- */
  --qr-red:         #C4262E;
  --qr-dark-red:    #73182C;
  --qr-dark-blue:   #151A40;
  --qr-light-blue:  #00768C;
  --qr-dark-green:  #00AF9E;
  --qr-light-green: #6AE3C1;
  --qr-orange:      #E37222;
  --qr-yellow:      #FECA32;
  --qr-dark-grey:   #A7A9AC;
  --qr-light-grey:  #E4E1D8;

  /* --- Semantic roles: People pillar (dark blue / light green) --- */
  --c-primary:        var(--qr-dark-blue);
  --c-accent:         var(--qr-light-green);
  --c-link:           var(--qr-light-blue);
  --c-success:        var(--qr-dark-green);
  --c-warn:           var(--qr-yellow);
  --c-danger:         var(--qr-red);

  --c-bg:             #FFFFFF;
  --c-surface:        #F7F6F2;
  --c-surface-alt:    var(--qr-light-grey);
  --c-border:         #D8D5CC;
  --c-text:           #1A1A1A;
  --c-text-muted:     #5E6064;
  --c-text-on-dark:   #FFFFFF;

  /* Text-on-colour rule (identity guide) - never chosen by hand */
  --on-red:         #FFFFFF;
  --on-dark-red:    #FFFFFF;
  --on-dark-blue:   #FFFFFF;
  --on-light-blue:  #FFFFFF;
  --on-dark-green:  #000000;
  --on-light-green: #000000;
  --on-orange:      #000000;
  --on-yellow:      #000000;
  --on-dark-grey:   #000000;
  --on-light-grey:  #000000;

  --font-body: "Atkinson Hyperlegible", Arial, Helvetica, sans-serif;

  --fs-display: clamp(1.75rem, 5vw, 2.5rem);
  --fs-h1:      clamp(1.375rem, 4vw, 1.75rem);
  --fs-h2:      1.125rem;
  --fs-body:    1rem;
  --fs-small:   0.875rem;

  --lh-tight: 1.25;
  --lh-body:  1.5;

  --sp-1: 0.25rem;
  --sp-2: 0.5rem;
  --sp-3: 0.75rem;
  --sp-4: 1rem;
  --sp-5: 1.5rem;
  --sp-6: 2rem;
  --sp-7: 3rem;

  --radius:    6px;
  --radius-lg: 10px;

  /* Minimum touch target - field use, one-handed. */
  --tap: 48px;

  /* Queensland Rail angle: exactly 56.5deg. Never approximate, never
     use transform:skew() on anything containing text. */
  --qr-angle: 56.5deg;

  --shadow-1: 0 1px 2px rgba(21, 26, 64, 0.08), 0 1px 3px rgba(21, 26, 64, 0.06);
  --shadow-2: 0 4px 12px rgba(21, 26, 64, 0.12);
  --shadow-3: 0 -2px 16px rgba(21, 26, 64, 0.14);

  --t-fast: 150ms ease-out;
  --t-base: 200ms ease-out;

  --z-sticky: 40;
  --z-sheet:  60;
  --z-toast:  80;
}

@media (prefers-reduced-motion: reduce) {
  :root { --t-fast: 1ms linear; --t-base: 1ms linear; }
}

/* ---------- global reset (s6) ---------- */
*, *::before, *::after { box-sizing: border-box; }
html { -webkit-text-size-adjust: 100%; text-size-adjust: 100%; }
[hidden] { display: none !important; }
h1, h2, h3 { line-height: var(--lh-tight); margin: 0; }
p { margin: 0; }

body {
  margin: 0;
  background: var(--c-surface);
  color: var(--c-text);
  font-family: var(--font-body);
  font-size: var(--fs-body);
  line-height: var(--lh-body);
}

:focus-visible {
  outline: 2px solid var(--c-link);
  outline-offset: 2px;
  border-radius: 3px;
}

/* ---------- app shell ---------- */
.app__header {
  position: sticky; top: 0; z-index: var(--z-sticky);
  background: var(--c-primary); color: var(--c-text-on-dark);
  padding: var(--sp-2) var(--sp-4) var(--sp-3);
  padding-top: max(var(--sp-2), env(safe-area-inset-top));
  overflow: hidden;
}
/* The 56.5deg accent. Decoration only: it carries no meaning, and
   pointer-events must stay off or it eats taps on the header. */
.app__header::after {
  content: ""; position: absolute; inset: 0 0 0 auto; width: 84px;
  pointer-events: none;
  background-image: linear-gradient(
    calc(180deg - var(--qr-angle)),
    transparent 0 49.9%,
    var(--c-accent) 50% 100%
  );
  opacity: 0.9;
}
.app__header > * { position: relative; z-index: 1; }
.app__inner { max-width: 980px; margin: 0 auto; }
.app__titlebar { display: flex; align-items: center; gap: var(--sp-2); }

/* Accessible label for a control whose purpose is obvious on screen. */
.visually-hidden {
  position: absolute; width: 1px; height: 1px; margin: -1px;
  padding: 0; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; border: 0;
}

/* The view dropdown sits on the dark header, and is hidden below 768px where
   the fixed bottom bar takes over. The selector is scoped to .app__header so it
   outranks `.input { width: 100% }`, which is declared further down the sheet
   and would otherwise stretch it across the whole title bar. */
#viewPick { display: none; }
.app__header .input--onDark {
  flex: none; width: auto; min-width: 9rem; min-height: 40px;
  background: rgba(255,255,255,0.12); color: var(--c-text-on-dark);
  border-color: rgba(255,255,255,0.45); font-weight: 700;
  font-size: var(--fs-small);
}
.app__header .input--onDark option { color: var(--c-text); background: var(--c-bg); }
.app__title { font-size: var(--fs-h1); flex: 1; min-width: 0; }

.app__main {
  max-width: 980px; margin: 0 auto;
  padding: var(--sp-3) var(--sp-4);
  /* Reserve room so the fixed bottom bar can never cover the last row. */
  padding-bottom: calc(var(--tap) + var(--sp-6) + env(safe-area-inset-bottom));
}

/* ---------- roster (grade) switch ---------- */
.grades {
  display: flex; gap: 2px; margin-top: var(--sp-2);
  background: rgba(255,255,255,0.14); border-radius: var(--radius); padding: 2px;
  width: fit-content;
}
.grades__btn {
  min-height: 34px; padding: 0 var(--sp-4);
  border: 0; border-radius: 4px; background: transparent;
  color: var(--c-text-on-dark); font: inherit; font-weight: 700;
  font-size: var(--fs-small); cursor: pointer; touch-action: manipulation;
  opacity: .75;
}
.grades__btn[aria-pressed="true"] {
  background: var(--c-bg); color: var(--c-primary); opacity: 1;
}
.grades__btn:disabled { cursor: wait; }

/* ---------- fields (s7) ---------- */
.field { display: block; min-width: 0; }
.field__label {
  display: block; font-size: var(--fs-small); font-weight: 700;
  color: var(--c-primary); margin-bottom: 2px;
}
.input {
  width: 100%; min-width: 0; min-height: var(--tap);
  padding: var(--sp-2) var(--sp-3);
  border: 2px solid var(--c-border); border-radius: var(--radius);
  background: var(--c-bg); color: var(--c-text);
  font: inherit;
  /* Below 16px iOS Safari zooms the page on focus and the user has to pinch back. */
  font-size: max(var(--fs-body), 16px);
  transition: border-color var(--t-fast);
}
/* The guide's field snippet says `outline: none` on :focus, but that beats the
   global :focus-visible rule on specificity and would strip the keyboard focus
   ring from the page's inputs. Suppress it only for pointer focus. */
.input:focus { border-color: var(--c-link); }
.input:focus:not(:focus-visible) { outline: none; }

/* 230px rather than 190px: the week stepper spends 96px of its column on the
   two 48px arrows, and the date between them must not be clipped. */
.form-grid { display: grid; gap: var(--sp-3); grid-template-columns: repeat(auto-fit, minmax(230px, 1fr)); }
.form-grid > * { min-width: 0; }

/* Prev / next stepper. Both arrows keep the full 48px target; the value or
   select between them takes the remaining width. */
.stepper { display: flex; gap: var(--sp-2); align-items: stretch; }
.stepper__btn { flex: none; min-width: var(--tap); padding: 0 var(--sp-2); font-size: 1.25rem; line-height: 1; }
.stepper .input { flex: 1; min-width: 0; }
.stepper__value {
  flex: 1; min-width: 0;
  /* Block rather than flex: text-overflow: ellipsis does not apply to a flex
     container, so a long value was being clipped mid-word instead. */
  display: block; min-height: var(--tap);
  line-height: calc(var(--tap) - 4px); padding: 0 var(--sp-1);
  border: 2px solid var(--c-border); border-radius: var(--radius);
  background: var(--c-bg); color: var(--c-text);
  font-weight: 700; font-size: max(var(--fs-body), 16px); text-align: center;
  white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
}

/* ---------- buttons (s7) ---------- */
.btn {
  display: inline-flex; align-items: center; justify-content: center; gap: var(--sp-2);
  min-height: var(--tap); padding: 0 var(--sp-4);
  border: 2px solid transparent; border-radius: var(--radius);
  font: inherit; font-weight: 700; cursor: pointer; text-decoration: none;
  touch-action: manipulation;
  transition: background var(--t-fast), border-color var(--t-fast), transform var(--t-fast);
}
.btn:active { transform: scale(0.98); }
.btn:disabled { opacity: 0.5; cursor: not-allowed; transform: none; }
.btn--primary { background: var(--c-primary); color: var(--on-dark-blue); }
.btn--ghost   { background: transparent; color: var(--c-primary); border-color: var(--c-border); }
/* Ghost button sitting on the dark header. */
.btn--onDark  { background: transparent; color: var(--c-text-on-dark); border-color: rgba(255,255,255,0.5); }

.icon-btn {
  min-width: var(--tap); min-height: var(--tap); border: 0; background: transparent;
  font: inherit; font-size: 1.25rem; line-height: 1; cursor: pointer;
  border-radius: var(--radius); color: inherit; touch-action: manipulation;
}
.icon-btn:active { transform: scale(0.94); }
.icon-btn[aria-busy="true"] { opacity: .5; }

/* ---------- view switcher ----------
   Phone: fixed bottom bar, in thumb reach. Desktop: inline pill row. */
.viewbar {
  position: fixed; left: 0; right: 0; bottom: 0; z-index: var(--z-sticky);
  display: flex; gap: 0;
  background: var(--c-bg); border-top: 1px solid var(--c-border);
  box-shadow: var(--shadow-3);
  padding-bottom: env(safe-area-inset-bottom);
}
.viewbar__btn {
  flex: 1 1 0; min-width: 0; min-height: var(--tap);
  padding: var(--sp-1) var(--sp-1);
  border: 0; border-top: 3px solid transparent; background: transparent;
  color: var(--c-text-muted); font: inherit; font-weight: 700;
  font-size: 0.75rem; cursor: pointer; touch-action: manipulation;
  white-space: nowrap; overflow: hidden; text-overflow: ellipsis;
}
.viewbar__btn[aria-pressed="true"] { color: var(--c-primary); border-top-color: var(--c-primary); }

/* ---------- options summary (phone only) ---------- */
.optionsbar {
  display: flex; align-items: center; gap: var(--sp-3);
  width: 100%; min-height: var(--tap); margin-bottom: var(--sp-3);
  padding: var(--sp-2) var(--sp-3); text-align: left;
  background: var(--c-bg); border: 1px solid var(--c-border);
  border-radius: var(--radius-lg); box-shadow: var(--shadow-1);
  font: inherit; color: var(--c-text); cursor: pointer; touch-action: manipulation;
}
.optionsbar:active { transform: scale(0.995); }
.optionsbar__text { flex: 1; min-width: 0; font-weight: 700; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
.optionsbar__hint { flex: none; font-size: var(--fs-small); font-weight: 700; color: var(--c-link); }

/* ---------- cards ---------- */
.card {
  background: var(--c-bg); border: 1px solid var(--c-border);
  border-radius: var(--radius-lg); box-shadow: var(--shadow-1);
  padding: var(--sp-4); margin-bottom: var(--sp-4);
}
/* Inside the Options sheet the controls are the sheet body, not a card. */
.sheet__body .card { border: 0; box-shadow: none; padding: 0; margin: 0; }

/* ---------- notices (s7) ---------- */
.notice {
  display: flex; gap: var(--sp-2); align-items: flex-start;
  padding: var(--sp-2) var(--sp-3); margin-bottom: var(--sp-3);
  border-radius: var(--radius); font-size: var(--fs-small); line-height: 1.35;
}
.notice--warn  { background: #FFF6DC; border: 1px solid var(--qr-yellow); color: var(--c-text); }
/* The guide defines --warn and --info tints only; this is the same treatment
   carried over to red for a hard failure. Body text stays --c-text for contrast. */
.notice--error { background: #FBE9EA; border: 1px solid var(--qr-red); color: var(--c-text); }
.notice--info  { background: var(--c-surface); border: 1px solid var(--c-border); color: var(--c-text); }
.notice__icon { flex: none; font-weight: 700; }

/* ---------- stats ----------
   One-off to this app, so it stays a local component rather than a token.
   On a phone it is a single compact scrolling row rather than a wrapping block. */
.stats {
  display: flex; gap: var(--sp-4); margin-bottom: var(--sp-4);
  overflow-x: auto; padding-bottom: var(--sp-1);
}
.stat { flex: none; }
.stat__value {
  display: block; font-size: var(--fs-h2); font-weight: 700;
  line-height: var(--lh-tight); color: var(--c-primary);
  font-variant-numeric: tabular-nums;
}
.stat__label { font-size: 0.75rem; color: var(--c-text-muted); white-space: nowrap; }

/* ---------- shift list ---------- */
.month {
  font-size: var(--fs-small); font-weight: 700; text-transform: uppercase;
  letter-spacing: 0.06em; color: var(--c-text-muted);
  margin: var(--sp-5) 0 var(--sp-2);
}
.month:first-child { margin-top: 0; }

/* Prev/next flanking the Weekly and Calendar heading, phone-only - see the
   768px rule below. Reuses .month's typography so it reads the same as a
   plain heading once the arrows are hidden on desktop. */
.view-stepper {
  display: flex; align-items: center; gap: var(--sp-1);
  text-transform: none; letter-spacing: normal;
}
.view-stepper__label { flex: 1; min-width: 0; }
.view-stepper__btn {
  flex: none; font-size: 1.375rem; color: var(--c-primary);
  border: 1px solid var(--c-border); border-radius: var(--radius);
}
.view-stepper__btn:disabled { opacity: 0.35; }

.shift {
  display: flex; gap: var(--sp-3); align-items: baseline;
  background: var(--c-bg);
  border: 1px solid var(--c-border);
  border-left: 4px solid var(--c-primary);
  border-radius: var(--radius-lg);
  padding: var(--sp-3); margin-bottom: var(--sp-2);
}
/* Status colour is never the only carrier of meaning (s9): an off day is
   also labelled, today carries a "Today" pill, overtime an "Overtime" pill. */
.shift.is-off { border-left-color: var(--qr-light-grey); background: var(--c-surface); }
.shift.is-overtime { border-left-color: var(--qr-dark-green); background: #EAF9F5; }
.shift.is-today { border-color: var(--c-primary); box-shadow: var(--shadow-1); }

.shift__when { flex: 0 0 4.25rem; min-width: 0; }
.shift__dow { display: block; font-size: var(--fs-small); color: var(--c-text-muted); }
.shift__date { display: block; font-weight: 700; }
.shift__time {
  flex: 0 0 4rem; min-width: 0; font-weight: 700;
  color: var(--c-primary); font-variant-numeric: tabular-nums;
}
.shift.is-off .shift__time { color: var(--c-text-muted); font-weight: 400; font-size: var(--fs-small); }
.shift__what { flex: 1; min-width: 0; }
.shift__duty { overflow-wrap: anywhere; }
.shift__note { font-size: var(--fs-small); color: var(--c-text-muted); font-variant-numeric: tabular-nums; }

.pill {
  display: inline-flex; align-items: center; padding: 2px var(--sp-2);
  border-radius: 999px; font-size: var(--fs-small); font-weight: 700; white-space: nowrap;
  margin-left: var(--sp-2);
}
/* Status colour meanings table: neutral/informational vs success/done. */
.pill--today    { background: var(--c-primary);     color: var(--on-dark-blue); }
.pill--overtime { background: var(--qr-dark-green); color: var(--on-dark-green); }
.pill--vacant   { background: var(--qr-light-grey); color: var(--on-light-grey); }

/* ---------- calendar ---------- */
.cal { display: grid; grid-template-columns: repeat(7, 1fr); gap: 2px; }
.cal__head {
  font-size: 0.6875rem; font-weight: 700; color: var(--c-text-muted);
  text-align: center; padding: var(--sp-1) 0;
}
.cal__cell {
  min-height: 62px; padding: 3px;
  background: var(--c-bg); border: 1px solid var(--c-border); border-radius: var(--radius);
  font-size: 0.6875rem; overflow: hidden;
}
.cal__cell.is-blank { background: transparent; border-color: transparent; }
.cal__cell.is-off { background: var(--c-surface); }
.cal__cell.is-overtime { background: #EAF9F5; border-color: var(--qr-dark-green); }
.cal__cell.is-today { outline: 2px solid var(--c-primary); outline-offset: -2px; }
.cal__num { font-weight: 700; font-variant-numeric: tabular-nums; }
.cal__time { color: var(--c-primary); font-weight: 700; font-variant-numeric: tabular-nums; }
.cal__cell.is-off .cal__time { color: var(--c-text-muted); font-weight: 400; }
.cal__duty { color: var(--c-text-muted); line-height: 1.2; }
.cal__ot { display: block; font-weight: 700; color: #00795F; }

/* ---------- everyone grid ----------
   Inherently wide data, so it scrolls inside its own container and the
   page body never scrolls sideways. */
.gridwrap { overflow-x: auto; border: 1px solid var(--c-border); border-radius: var(--radius-lg); background: var(--c-bg); }
table.grid { border-collapse: separate; border-spacing: 0; width: 100%; font-size: var(--fs-small); }

/* The name column plus 7 day columns comes to about 1100px at their own
   min-widths (9rem + 7 x 8.5rem), which the page's ordinary 980px reading
   column cannot fit - so even on a plenty-wide desktop monitor, Everyone
   was left scrolled short of Sunday on first paint. Only this view needs
   the wider column; every other view stays at the narrower, easier-to-read
   width. Capped rather than left unbound, or table.grid's width:100% would
   stretch each day column absurdly wide on an ultrawide monitor.

   @media screen, not a plain rule: two classes here outrank the print
   stylesheet's plain ".app__main { max-width: none }" on specificity
   alone, media block or not, which would have quietly re-capped a printed
   Everyone view to 1400px instead of the unlimited width print wants. */
@media screen {
  body.is-view-all .app__main { max-width: 1400px; }
}
table.grid th, table.grid td {
  border-bottom: 1px solid var(--c-border); border-right: 1px solid var(--c-border);
  padding: var(--sp-2); vertical-align: top; text-align: left;
}
table.grid thead th {
  position: sticky; top: 0; z-index: 2;
  background: var(--c-primary); color: var(--c-text-on-dark);
  font-size: var(--fs-small); white-space: nowrap;
}
table.grid th.grid__name {
  position: sticky; left: 0; z-index: 1;
  background: var(--c-surface); min-width: 9rem; white-space: nowrap;
}
table.grid thead th.grid__name { z-index: 3; background: var(--c-primary); }
table.grid td { min-width: 8.5rem; }
table.grid td.is-off { background: var(--c-surface); color: var(--c-text-muted); }
table.grid td.is-overtime { background: #EAF9F5; }
table.grid tr.is-vacant th.grid__name { color: var(--c-text-muted); font-style: italic; }
.grid__time { font-weight: 700; color: var(--c-primary); font-variant-numeric: tabular-nums; }
td.is-off .grid__time { color: var(--c-text-muted); font-weight: 400; }
.grid__duty { color: var(--c-text-muted); line-height: 1.25; }
.grid__line { font-size: 0.75rem; color: var(--c-text-muted); font-weight: 400; }


/* ---------- master roster: projected + link job ----------
   "Projected" = not in the workbook yet, worked out from the master. Dashed
   edges read as provisional, and the word "Projected" is always beside it.
   Any workbook day under a master version can be tapped to show its link
   job. Deliberately NOT marked when it differs from the job - every such day
   looks the same, so only the pointer cursor hints that a tap does something. */
.pill--projected { background: transparent; color: var(--c-text-muted); border: 1px dashed var(--c-text-muted); }

.has-job[role="button"] { cursor: pointer; }
.shift.is-projected { border-style: dashed; border-left-style: dashed; background: transparent; }
.shift.is-projected .shift__time { font-style: italic; }
.cal__cell.is-projected { border-style: dashed; background: transparent; }
.cal__cell.is-projected .cal__time { font-style: italic; }
.grid--projected td .grid__time { font-style: italic; }

.proj-divider {
  margin: var(--sp-5) 0 var(--sp-2); padding: var(--sp-2) var(--sp-3);
  border: 1px dashed var(--c-text-muted); border-radius: var(--radius);
  font-size: var(--fs-small); color: var(--c-text-muted); background: var(--c-bg);
}
.proj-divider strong { color: var(--c-text); }

/* The link-job popover: one floating card, shared by every view. */
.jobpop {
  position: fixed; z-index: var(--z-toast); max-width: min(20rem, calc(100vw - 16px));
  background: var(--c-bg); color: var(--c-text);
  border: 1px solid var(--c-border); border-top: 4px solid var(--c-primary);
  border-radius: var(--radius-lg); box-shadow: var(--shadow-2);
  padding: var(--sp-3) var(--sp-4); font-size: var(--fs-small); line-height: 1.4;
}
.jobpop__head { display: flex; align-items: center; justify-content: space-between; gap: var(--sp-2); }
.jobpop__title { font-weight: 700; color: var(--c-primary); }
.jobpop__close { min-width: 36px; min-height: 36px; font-size: 1.125rem; }
.jobpop__job { font-size: var(--fs-h2); font-weight: 700; color: var(--c-primary); font-variant-numeric: tabular-nums; }
.jobpop__muted { color: var(--c-text-muted); }

/* ---------- master roster editor ---------- */
@media (min-width: 768px) {
  #adminSheet .sheet__panel { max-width: 960px; height: 88dvh; }
}
/* Grade switch + tabs: fixed under the head, so neither scrolls away. */
.adm-bar {
  display: flex; flex-wrap: wrap; gap: var(--sp-2) var(--sp-4); align-items: center;
  padding: var(--sp-2) var(--sp-4); border-bottom: 1px solid var(--c-border); background: var(--c-surface);
}
.adm-grades { display: flex; gap: 2px; background: var(--c-surface-alt); border-radius: var(--radius); padding: 2px; }
.adm-grade {
  min-height: 40px; min-width: 4rem; border: 0; border-radius: 4px; background: transparent;
  font: inherit; font-weight: 700; color: var(--c-text-muted); cursor: pointer; touch-action: manipulation;
}
.adm-grade[aria-pressed="true"] { background: var(--c-bg); color: var(--c-primary); box-shadow: var(--shadow-1); }
.adm-tabs { display: flex; gap: var(--sp-1); flex: 1; }
.adm-tab {
  min-height: 44px; padding: 0 var(--sp-3); border: 0; border-bottom: 3px solid transparent;
  background: transparent; font: inherit; font-weight: 700; color: var(--c-text-muted);
  cursor: pointer; touch-action: manipulation;
}
.adm-tab[aria-selected="true"] { color: var(--c-primary); border-bottom-color: var(--c-primary); }
.adm-dirty { flex: 1; align-self: center; font-size: var(--fs-small); font-weight: 700; color: #6B4E00; }

/* "What the app is reading" overview. */
.adm-files td, .adm-files th { vertical-align: middle; }
.adm-files td.is-dim { color: var(--c-text-muted); }
.adm-files .input { min-height: 40px; padding: 4px 8px; }
.adm-status { display: inline-block; font-size: var(--fs-small); font-weight: 700; }
.adm-status.is-ok { color: #00795F; }
.adm-status.is-warn { color: #6B4E00; }
.adm-status.is-bad { color: var(--qr-red); }
.adm-summary { display: grid; gap: var(--sp-2) var(--sp-5); grid-template-columns: repeat(auto-fit, minmax(13rem, 1fr)); }
.adm-summary div span { display: block; font-size: var(--fs-small); color: var(--c-text-muted); }
.adm-summary div strong { font-variant-numeric: tabular-nums; }
.mr-h { font-size: var(--fs-h2); color: var(--c-primary); margin: var(--sp-5) 0 var(--sp-2); }
.mr-h:first-child { margin-top: 0; }
.mr-muted { color: var(--c-text-muted); font-size: var(--fs-small); }
.mr-ver {
  display: flex; align-items: center; gap: var(--sp-3); flex-wrap: wrap;
  padding: var(--sp-2) var(--sp-3); margin-bottom: var(--sp-2);
  border: 1px solid var(--c-border); border-radius: var(--radius); background: var(--c-bg);
}
.mr-ver.is-sel { border-color: var(--c-primary); box-shadow: inset 4px 0 0 var(--c-primary); }
.mr-ver__main { flex: 1; min-width: 12rem; }
.mr-ver__main span { display: block; font-size: var(--fs-small); color: var(--c-text-muted); }
.mr-row { display: flex; gap: var(--sp-2); flex-wrap: wrap; align-items: flex-end; }
.mr-row .field { flex: 1 1 12rem; }
.mr-box { padding: var(--sp-3); border: 1px solid var(--c-border); border-radius: var(--radius-lg); background: var(--c-surface); }
.mr-pat { font-variant-numeric: tabular-nums; white-space: nowrap; display: flex; gap: 2px; }
/* Each pattern day is a button that opens the day editor below its link. */
.mr-day {
  min-width: 3.1rem; min-height: 36px; padding: 2px 4px;
  border: 1px solid transparent; border-radius: 4px; background: transparent;
  font: inherit; font-size: var(--fs-small); color: inherit; cursor: pointer;
  touch-action: manipulation;
}
.mr-day:hover { border-color: var(--c-border); background: var(--c-surface); }
.mr-day.is-off { color: var(--c-text-muted); }
/* Edited here rather than as imported: stated in the legend, and in each
   button's accessible name, so the underline is never the only carrier. */
.mr-day.is-edited { font-weight: 700; text-decoration: underline dotted; text-underline-offset: 3px; }
.mr-day[aria-expanded="true"] { background: var(--c-primary); color: var(--on-dark-blue); text-decoration: none; }
.mr-dayhead { display: flex; gap: 2px; font-size: 0.75rem; }
.mr-dayhead span { min-width: 3.1rem; text-align: center; }
tr.mr-editrow td { background: var(--c-surface); }
.mr-dayform { display: grid; gap: var(--sp-3); grid-template-columns: repeat(auto-fit, minmax(11rem, 1fr)); align-items: end; }
.mr-dayform .input { min-height: 44px; }
table.grid td.mr-sel { min-width: 13rem; }
table.grid td.mr-sel .input { min-height: 40px; padding: 4px 8px; }
table.grid td.mr-num { min-width: 3rem; font-weight: 700; }
.mr-list { margin: var(--sp-2) 0 0; padding-left: 1.25rem; font-size: var(--fs-small); }
.mr-person { display: flex; align-items: center; gap: var(--sp-2); padding: var(--sp-1) 0; border-bottom: 1px solid var(--c-border); }
.mr-person__name { flex: 1; min-width: 0; overflow-wrap: anywhere; }
.mr-person__name span { display: block; font-size: var(--fs-small); color: var(--c-text-muted); }

/* ---------- empty + loading (s7) ---------- */
.empty {
  text-align: left; padding: var(--sp-6) var(--sp-4);
  background: var(--c-bg); border: 1px dashed var(--c-border); border-radius: var(--radius-lg);
}
.empty__title { font-size: var(--fs-h2); color: var(--c-primary); margin-bottom: var(--sp-2); }
.empty__body { color: var(--c-text-muted); }

.skeleton { display: grid; gap: var(--sp-2); }
.skeleton__row {
  height: 72px; border-radius: var(--radius-lg);
  background: linear-gradient(90deg, var(--c-surface) 25%, #EEECE6 37%, var(--c-surface) 63%);
  background-size: 400% 100%; animation: shimmer 1.4s ease infinite;
}
@keyframes shimmer { 0% { background-position: 100% 0; } 100% { background-position: 0 0; } }
@media (prefers-reduced-motion: reduce) { .skeleton__row { animation: none; } }

/* ---------- drop zone (fallback only) ---------- */
.dropzone {
  border: 2px dashed var(--c-border); border-radius: var(--radius-lg);
  background: var(--c-bg); padding: var(--sp-6) var(--sp-4);
  text-align: center; cursor: pointer;
  transition: border-color var(--t-fast), background var(--t-fast);
}
.dropzone:hover, .dropzone.is-over { border-color: var(--c-link); background: var(--c-surface); }
.dropzone__title { font-size: var(--fs-h2); color: var(--c-primary); margin-bottom: var(--sp-1); }
.dropzone__hint { color: var(--c-text-muted); font-size: var(--fs-small); }

.foot { margin-top: var(--sp-5); font-size: var(--fs-small); color: var(--c-text-muted); text-align: center; }

/* ---------- sheets (s7) ---------- */
/* Phone: a full-screen panel, so a long list of names has the whole viewport
   and nothing of the page shows behind it. Desktop centres it as a dialog. */
.sheet { position: fixed; inset: 0; z-index: var(--z-sheet); background: var(--c-bg); display: flex; align-items: stretch; }
.sheet__panel {
  width: 100%; height: 100dvh; max-height: 100dvh;
  display: flex; flex-direction: column;
  background: var(--c-bg); border-radius: 0; box-shadow: none;
}
.sheet__head {
  display: flex; align-items: center; justify-content: space-between; gap: var(--sp-3);
  padding: var(--sp-3) var(--sp-4); background: var(--c-primary); color: var(--c-text-on-dark);
  border-radius: var(--radius-lg) var(--radius-lg) 0 0;
}
.sheet__title { font-size: var(--fs-h2); }
.sheet__body { padding: var(--sp-4); overflow-y: auto; overflow-x: hidden; flex: 1; }
.sheet__hint { color: var(--c-text-muted); font-size: var(--fs-small); margin-bottom: var(--sp-3); }
.sheet__foot {
  display: flex; gap: var(--sp-3); padding: var(--sp-3) var(--sp-4);
  padding-bottom: max(var(--sp-3), env(safe-area-inset-bottom));
  border-top: 1px solid var(--c-border); background: var(--c-bg);
}
.sheet__foot .btn { flex: 1; }
.stack > * + * { margin-top: var(--sp-4); }

@media (min-width: 768px) {
  .sheet { align-items: center; padding: var(--sp-5); background: rgba(21,26,64,0.45); }
  .sheet__panel {
    max-width: 640px; margin: 0 auto; height: auto; max-height: 88dvh;
    border-radius: var(--radius-lg); box-shadow: var(--shadow-2);
  }
  .sheet__foot { justify-content: flex-end; }
  .sheet__foot .btn { flex: 0 0 auto; min-width: 8rem; }
}

/* ---------- desktop enhancement (s6: phone first, desktop is the add-on) ---------- */
@media (min-width: 768px) {
  .app__header { padding-left: var(--sp-5); padding-right: var(--sp-5); }
  .app__main { padding: var(--sp-4) var(--sp-5) var(--sp-7); }

  /* The bottom bar is a phone pattern. On desktop the view is a quiet
     dropdown in the header instead - it is a set-and-forget choice, not
     something that deserves a full-width bar. */
  .viewbar { display: none; }
  #viewPick { display: block; }

  .optionsbar { display: none; }

  /* The controls card already has a dedicated week/month stepper on desktop,
     so the inline arrows here would be a second, redundant control. */
  .view-stepper__btn { display: none; }

  .cal__cell { min-height: 92px; font-size: var(--fs-small); }
  .cal__head { font-size: var(--fs-small); }
  .shift__when { flex-basis: 5.5rem; }
  .shift__time { flex-basis: 4.5rem; }
  .stat__value { font-size: var(--fs-h1); }
  .stat__label { font-size: var(--fs-small); }
  .stats { gap: var(--sp-5); }
}

/* Rosters get printed and pinned up, so keep the content and drop the furniture. */
@media print {
  .app__header, .viewbar, .optionsbar, #controlsSlot, .dropzone, .notice, .sheet { display: none !important; }
  body { background: #FFFFFF; }
  .app__main { padding: 0; max-width: none; }
  .shift, .cal__cell, table.grid tr { break-inside: avoid; box-shadow: none; }
  .gridwrap { overflow: visible; }
}
</style>
</head>
<body>

<header class="app__header">
  <div class="app__inner">
    <div class="app__titlebar">
      <h1 class="app__title">Shift Calendar</h1>
      <!-- Desktop view switch. The phone uses the fixed bottom bar instead, so
           only one of the two is ever visible. -->
      <label class="visually-hidden" for="viewPick">View</label>
      <select class="input input--onDark" id="viewPick" hidden>
        <option value="list">All shifts</option>
        <option value="week">Weekly</option>
        <option value="calendar">Calendar</option>
        <option value="all">Everyone</option>
      </select>
      <button class="icon-btn" id="refresh" aria-label="Refresh roster" title="Refresh roster" hidden>&#8635;</button>
      <button class="btn btn--onDark" id="openAdmin" hidden>Admin</button>
      <button class="btn btn--onDark" id="openSettings" hidden>Settings</button>
    </div>
    <div class="grades" id="grades" role="group" aria-label="Roster" hidden>
      <button class="grades__btn" data-grade="TOI" aria-pressed="true">TOI</button>
      <button class="grades__btn" data-grade="TOG" aria-pressed="false">TOG</button>
    </div>
  </div>
</header>

<main class="app__main">

  <div id="notices"></div>

  <div id="boot" class="skeleton" role="status" aria-live="polite" aria-label="Loading the roster">
    <div class="skeleton__row"></div>
    <div class="skeleton__row"></div>
    <div class="skeleton__row"></div>
    <div class="skeleton__row"></div>
  </div>

  <div id="drop" class="dropzone" role="button" tabindex="0" hidden>
    <div class="dropzone__title">Drop the roster .xlsx here</div>
    <div class="dropzone__hint">or press to choose a file</div>
    <input type="file" id="file" accept=".xlsx" hidden>
  </div>

  <div id="app" hidden>

    <!-- Phone: opens the Options sheet. Hidden from 768px, where the same
         controls sit inline in #controlsSlot instead. -->
    <button class="optionsbar" id="openOptions" type="button" aria-haspopup="dialog">
      <span class="optionsbar__text" id="optionsSummary">Options</span>
      <span class="optionsbar__hint" aria-hidden="true">Change</span>
    </button>

    <!-- #controls physically moves between here and the Options sheet at the
         768px breakpoint, so there is only ever one set of inputs. -->
    <div id="controlsSlot"></div>

    <div class="card controls" id="controls">
      <div class="form-grid">
        <div class="field" id="personField">
          <label class="field__label" for="person">Showing shifts for</label>
          <select id="person" class="input"></select>
        </div>
        <div class="field" id="weekField" hidden>
          <span class="field__label" id="weekLabel">Week starting</span>
          <div class="stepper" role="group" aria-labelledby="weekLabel">
            <button class="btn btn--ghost stepper__btn" id="weekPrev" type="button" aria-label="Previous week">&lsaquo;</button>
            <output class="stepper__value" id="weekValue" for="weekPrev weekNext"></output>
            <button class="btn btn--ghost stepper__btn" id="weekNext" type="button" aria-label="Next week">&rsaquo;</button>
          </div>
        </div>
        <div class="field" id="jumpField" hidden>
          <label class="field__label" for="jumpDate">Jump to a date</label>
          <input type="date" id="jumpDate" class="input">
        </div>
        <div class="field" id="monthField" hidden>
          <label class="field__label" for="monthPick">Month</label>
          <div class="stepper">
            <button class="btn btn--ghost stepper__btn" id="monthPrev" type="button" aria-label="Previous month">&lsaquo;</button>
            <select id="monthPick" class="input"></select>
            <button class="btn btn--ghost stepper__btn" id="monthNext" type="button" aria-label="Next month">&rsaquo;</button>
          </div>
        </div>
      </div>
    </div>

    <div class="stats" id="stats"></div>
    <div id="view"></div>
    <p class="foot"><span id="foot"></span> <span id="source"></span></p>
  </div>

</main>

<nav class="viewbar" id="viewbar" role="group" aria-label="View" hidden>
  <button class="viewbar__btn" data-view="list"     aria-pressed="false">All shifts</button>
  <button class="viewbar__btn" data-view="week"     aria-pressed="false">Weekly</button>
  <button class="viewbar__btn" data-view="calendar" aria-pressed="false">Calendar</button>
  <button class="viewbar__btn" data-view="all"      aria-pressed="false">Everyone</button>
</nav>

<!-- Options. Holds the pickers on a phone; on desktop they live inline and
     this sheet is never opened. -->
<div class="sheet" id="optionsSheet" hidden role="dialog" aria-modal="true" aria-labelledby="optionsTitle">
  <div class="sheet__panel" tabindex="-1">
    <div class="sheet__head">
      <h2 class="sheet__title" id="optionsTitle">Options</h2>
      <button class="icon-btn" id="closeOptions" aria-label="Close options">&times;</button>
    </div>
    <div class="sheet__body" id="optionsBody"></div>
    <div class="sheet__foot">
      <button class="btn btn--primary" id="doneOptions">Done</button>
    </div>
  </div>
</div>

<!-- Personal settings. No click-outside-to-close: this holds a form (s7). -->
<div class="sheet" id="settingsSheet" hidden role="dialog" aria-modal="true" aria-labelledby="settingsTitle">
  <div class="sheet__panel" tabindex="-1">
    <div class="sheet__head">
      <h2 class="sheet__title" id="settingsTitle">Settings</h2>
      <button class="icon-btn" id="closeSettings" aria-label="Close settings">&times;</button>
    </div>
    <div class="sheet__body">
      <div id="settingsNotices"></div>
      <p class="sheet__hint">
        If your name in the roster differs from your Queensland Rail account name
        (a nickname, for instance), pick your roster row here and it will be
        remembered against your login.
      </p>
      <div class="stack">
        <div class="field">
          <label class="field__label" for="settingsGrade">My roster</label>
          <select id="settingsGrade" class="input">
            <option value="TOI">TOI</option>
            <option value="TOG">TOG</option>
          </select>
        </div>
        <div class="field">
          <label class="field__label" for="settingsName">My name in the roster</label>
          <select id="settingsName" class="input"></select>
        </div>
        <div class="field">
          <label class="field__label" for="settingsView">Default view when the page opens</label>
          <select id="settingsView" class="input">
            <option value="list">All shifts</option>
            <option value="week">Weekly</option>
            <option value="calendar">Calendar</option>
            <option value="all">Everyone</option>
          </select>
        </div>
      </div>
      <p class="foot" id="settingsWho" style="text-align:left;margin-top:var(--sp-4);"></p>
    </div>
    <div class="sheet__foot">
      <button class="btn btn--ghost" id="cancelSettings">Cancel</button>
      <button class="btn btn--primary" id="saveSettings">Save</button>
    </div>
  </div>
</div>

<!-- Admin panel, admins only. Holds forms, so no click-outside close. The
     grade switch and tabs sit in a bar under the head so they never scroll
     away; everything below is redrawn by renderAdmin(). -->
<div class="sheet" id="adminSheet" hidden role="dialog" aria-modal="true" aria-labelledby="adminTitle">
  <div class="sheet__panel" tabindex="-1">
    <div class="sheet__head">
      <h2 class="sheet__title" id="adminTitle">Admin</h2>
      <button class="icon-btn" id="closeAdmin" aria-label="Close admin">&times;</button>
    </div>
    <div class="adm-bar">
      <div class="adm-grades" role="group" aria-label="Roster">
        <button type="button" class="adm-grade" data-grade="TOI" aria-pressed="true">TOI</button>
        <button type="button" class="adm-grade" data-grade="TOG" aria-pressed="false">TOG</button>
      </div>
      <div class="adm-tabs" role="tablist" aria-label="Admin sections">
        <button type="button" class="adm-tab" role="tab" id="admTab-rosters" data-tab="rosters" aria-selected="true">Rosters</button>
        <button type="button" class="adm-tab" role="tab" id="admTab-master" data-tab="master" aria-selected="false">Master</button>
        <button type="button" class="adm-tab" role="tab" id="admTab-people" data-tab="people" aria-selected="false">People</button>
      </div>
    </div>
    <div class="sheet__body" id="adminScroll">
      <div id="adminNotices"></div>
      <div id="adminBody" role="tabpanel"></div>
    </div>
    <div class="sheet__foot">
      <span class="adm-dirty" id="adminDirty" hidden>Unsaved changes</span>
      <button class="btn btn--ghost" id="cancelAdmin">Close</button>
      <button class="btn btn--primary" id="saveAdmin" disabled>Save changes</button>
    </div>
  </div>
</div>


<script>
/* ============================================================
   Minimal zero-dependency .xlsx reader.
   An xlsx is a ZIP of XML. Browsers inflate raw deflate via
   DecompressionStream and parse XML via DOMParser, so no library
   is needed and the whole app stays in one offline file.
   ============================================================ */

function findEOCD(dv, len) {
  const maxBack = Math.min(len, 65557);
  for (let i = len - 22; i >= len - maxBack && i >= 0; i--) {
    if (dv.getUint32(i, true) === 0x06054b50) return i;
  }
  return -1;
}

function readCentralDirectory(buf) {
  const dv = new DataView(buf);
  const u8 = new Uint8Array(buf);
  const eocd = findEOCD(dv, u8.length);
  if (eocd < 0) throw new Error('That does not look like an .xlsx file (no ZIP directory found).');

  let count = dv.getUint16(eocd + 10, true);
  let cdOffset = dv.getUint32(eocd + 16, true);

  // ZIP64: sentinel values mean the real numbers live in the ZIP64 record.
  if (count === 0xffff || cdOffset === 0xffffffff) {
    const locator = eocd - 20;
    if (locator >= 0 && dv.getUint32(locator, true) === 0x07064b50) {
      const z64 = Number(dv.getBigUint64(locator + 8, true));
      if (dv.getUint32(z64, true) === 0x06064b50) {
        count = Number(dv.getBigUint64(z64 + 32, true));
        cdOffset = Number(dv.getBigUint64(z64 + 48, true));
      }
    }
  }

  const dec = new TextDecoder();
  const entries = new Map();
  let p = cdOffset;
  for (let n = 0; n < count; n++) {
    if (dv.getUint32(p, true) !== 0x02014b50) break;
    const method = dv.getUint16(p + 10, true);
    const compSize = dv.getUint32(p + 20, true);
    const nameLen = dv.getUint16(p + 28, true);
    const extraLen = dv.getUint16(p + 30, true);
    const commentLen = dv.getUint16(p + 32, true);
    const localOffset = dv.getUint32(p + 42, true);
    const name = dec.decode(u8.subarray(p + 46, p + 46 + nameLen));
    entries.set(name, { method, compSize, localOffset });
    p += 46 + nameLen + extraLen + commentLen;
  }
  return { dv, u8, entries };
}

async function inflateEntry(zip, name) {
  const e = zip.entries.get(name);
  if (!e) return null;
  const { dv, u8 } = zip;
  const lo = e.localOffset;
  if (dv.getUint32(lo, true) !== 0x04034b50) throw new Error('Corrupt ZIP entry: ' + name);
  const nameLen = dv.getUint16(lo + 26, true);
  const extraLen = dv.getUint16(lo + 28, true);
  const start = lo + 30 + nameLen + extraLen;
  const data = u8.subarray(start, start + e.compSize);
  if (e.method === 0) return data;
  if (e.method !== 8) throw new Error('Unsupported ZIP compression method ' + e.method);
  const stream = new Blob([data]).stream().pipeThrough(new DecompressionStream('deflate-raw'));
  return new Uint8Array(await new Response(stream).arrayBuffer());
}

async function readXml(zip, name) {
  const bytes = await inflateEntry(zip, name);
  if (!bytes) return null;
  const doc = new DOMParser().parseFromString(new TextDecoder().decode(bytes), 'application/xml');
  if (doc.getElementsByTagName('parsererror').length) throw new Error('Unreadable XML in ' + name);
  return doc;
}

function refToRowCol(ref) {
  let col = 0, i = 0;
  while (i < ref.length) {
    const c = ref.charCodeAt(i);
    if (c < 65 || c > 90) break;
    col = col * 26 + (c - 64);
    i++;
  }
  return { row: parseInt(ref.slice(i), 10) - 1, col: col - 1 };
}

// Excel's 1900 date system includes the deliberate 1900-leap-year bug,
// so serial 1 is 1900-01-01 and the epoch anchor is 1899-12-30.
const EXCEL_EPOCH = Date.UTC(1899, 11, 30);
const excelSerialToDate = (s) => new Date(EXCEL_EPOCH + Math.round(s * 86400000));
const dateToExcelSerial = (d) => (d.getTime() - EXCEL_EPOCH) / 86400000;

// Rosters store shift times as clock-only cells, which are just a fraction of a
// day. Those must stay separate from real dates or they render as 1899-12-30.
const BUILTIN_DATE_FORMATS = new Set([14, 15, 16, 17, 22]);
const BUILTIN_TIME_FORMATS = new Set([18, 19, 20, 21, 45, 46, 47]);

// 'm' is ambiguous (month or minute), so y/d decide date and h/s decide time.
function classifyFormatCode(code) {
  const clean = code.replace(/\[[^\]]*\]/g, '').replace(/"[^"]*"/g, '').replace(/\\./g, '');
  if (/[yd]/i.test(clean)) return 'date';
  if (/[hs]/i.test(clean)) return 'time';
  return null;
}

function collectStyleKinds(stylesDoc) {
  const dateStyles = new Set(), timeStyles = new Set();
  if (!stylesDoc) return { dateStyles, timeStyles };

  const custom = new Map();
  for (const nf of stylesDoc.getElementsByTagName('numFmt')) {
    custom.set(+nf.getAttribute('numFmtId'), classifyFormatCode(nf.getAttribute('formatCode') || ''));
  }
  const cellXfs = stylesDoc.getElementsByTagName('cellXfs')[0];
  if (!cellXfs) return { dateStyles, timeStyles };
  const xfs = cellXfs.getElementsByTagName('xf');
  for (let i = 0; i < xfs.length; i++) {
    const id = +(xfs[i].getAttribute('numFmtId') || 0);
    const kind = BUILTIN_DATE_FORMATS.has(id) ? 'date'
               : BUILTIN_TIME_FORMATS.has(id) ? 'time' : custom.get(id);
    if (kind === 'date') dateStyles.add(i);
    else if (kind === 'time') timeStyles.add(i);
  }
  return { dateStyles, timeStyles };
}

// Shared strings: concatenate <t> runs, skipping phonetic <rPh> guides.
function textOfStringItem(si) {
  let out = '';
  (function walk(node) {
    for (const child of node.childNodes) {
      if (child.nodeType !== 1) continue;
      if (child.localName === 'rPh') continue;
      if (child.localName === 't') out += child.textContent;
      else walk(child);
    }
  })(si);
  return out;
}

async function readSheetGrid(zip, path, shared, styles) {
  const { dateStyles, timeStyles } = styles;
  const doc = await readXml(zip, path);
  const rows = [];
  if (!doc) return rows;

  for (const row of doc.getElementsByTagName('row')) {
    const rAttr = row.getAttribute('r');
    const rowIdx = rAttr ? parseInt(rAttr, 10) - 1 : rows.length;
    const cells = [];

    for (const c of row.getElementsByTagName('c')) {
      const ref = c.getAttribute('r');
      const col = ref ? refToRowCol(ref).col : cells.length;
      const t = c.getAttribute('t');
      const sAttr = c.getAttribute('s');
      const style = sAttr === null ? null : +sAttr;

      let value = null, kind = 'blank';
      if (t === 'inlineStr') {
        const is = c.getElementsByTagName('is')[0];
        if (is) { value = textOfStringItem(is); kind = 'text'; }
      } else {
        const v = c.getElementsByTagName('v')[0];
        if (v) {
          const raw = v.textContent;
          if (t === 's') { value = shared[+raw] ?? ''; kind = 'text'; }
          else if (t === 'b') { value = raw === '1'; kind = 'bool'; }
          else if (t === 'e') { value = raw; kind = 'error'; }
          else if (t === 'str') { value = raw; kind = 'text'; }
          else {
            const num = parseFloat(raw);
            if (style !== null && isFinite(num) && dateStyles.has(style)) {
              value = excelSerialToDate(num); kind = 'date';
            } else if (style !== null && isFinite(num) && timeStyles.has(style)) {
              value = num; kind = 'time';   // fraction of a day
            } else { value = num; kind = 'number'; }
          }
        }
      }

      if (kind === 'blank') continue;
      if (typeof value === 'string') {
        value = value.replace(/\s+/g, ' ').trim();
        if (!value) continue;
      }
      cells[col] = { value, kind };
    }
    if (cells.length) rows[rowIdx] = cells;
  }
  return rows;
}

async function readWorkbook(arrayBuffer) {
  const zip = readCentralDirectory(arrayBuffer);

  const sharedDoc = await readXml(zip, 'xl/sharedStrings.xml');
  const shared = [];
  if (sharedDoc) for (const si of sharedDoc.getElementsByTagName('si')) shared.push(textOfStringItem(si));

  const styles = collectStyleKinds(await readXml(zip, 'xl/styles.xml'));

  const relsDoc = await readXml(zip, 'xl/_rels/workbook.xml.rels');
  const relTargets = new Map();
  if (relsDoc) {
    for (const rel of relsDoc.getElementsByTagName('Relationship')) {
      relTargets.set(rel.getAttribute('Id'), rel.getAttribute('Target'));
    }
  }

  const wbDoc = await readXml(zip, 'xl/workbook.xml');
  if (!wbDoc) throw new Error('No workbook part found inside the file.');

  const RELS_NS = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  const sheets = [];
  for (const sh of wbDoc.getElementsByTagName('sheet')) {
    // r:id sits in a namespace, so a plain getAttribute misses it in XML documents.
    const rid = sh.getAttributeNS(RELS_NS, 'id') || sh.getAttribute('r:id');
    let target = relTargets.get(rid);
    if (!target) continue;
    if (target.startsWith('/')) target = target.slice(1);
    else if (!target.startsWith('xl/')) target = 'xl/' + target;

    const state = sh.getAttribute('state') || 'visible';
    sheets.push({
      name: sh.getAttribute('name'),
      hidden: state !== 'visible',
      rows: await readSheetGrid(zip, target, shared, styles)
    });
  }
  return sheets;
}

/* ============================================================
   Roster interpretation

   Each week lives on its own tab. Row 3 (usually) holds the seven
   dates as Excel serials in columns C..I; column A holds the roster
   LINE number; and each person occupies a PAIR of rows: name + start
   times, then phone/depot + the duty text for each day.

   Tabs also carry a second "Weekly O/T" grid further right with its
   own date header, sometimes on an earlier row than the main one,
   so the date header is chosen as the LEFTMOST run of dates - the
   grid that sits beside the name column.

   The MASTER tab is the 24-week base pattern, keyed by line number
   rather than by name, with days in columns C,E,G,I,K,M,O and the
   FAID fatigue scores between them.
   ============================================================ */

const LINE_COL = 0;          // column A - roster line number
const NAME_COL = 1;          // column B
const HEADER_SCAN_ROWS = 8;
// Codes in MASTER that mean "rostered day off", and so make a worked day
// overtime. In both current workbooks MASTER only ever uses BLP - SLP appears
// solely in the Weekly O/T block, never in MASTER or the main grid - but SLP is
// accepted here so it works the day it starts being used.
const MASTER_OFF_CODES = new Set(['BLP', 'SLP']);

const WEEKDAY_NAMES = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];

// MASTER's day columns are not at a fixed offset: TOI spaces them out with a
// FAID score column between each day (Mon=C, Tue=E, Wed=G ...), TOG lays them
// out consecutively (Mon=C, Tue=D, Wed=E ...). Read the real layout from the
// "Monday" .. "Sunday" header text instead of assuming one shape for both.
function findWeekdayCols(rows) {
  for (let r = 0; r < Math.min(6, rows.length); r++) {
    const row = rows[r];
    if (!row) continue;
    const cols = new Array(7).fill(-1);
    for (let c = 0; c < row.length; c++) {
      const cell = row[c];
      if (!cell || cell.kind !== 'text') continue;
      const idx = WEEKDAY_NAMES.indexOf(cell.value.trim().toLowerCase());
      if (idx >= 0 && cols[idx] === -1) cols[idx] = c;
    }
    if (cols.every(c => c >= 0) && cols.every((c, i) => i === 0 || c > cols[i - 1])) return cols;
  }
  return null;
}

function serialOf(cell) {
  if (!cell) return null;
  if (cell.kind === 'number' && cell.value >= 40000 && cell.value <= 60000) return cell.value;
  if (cell.kind === 'date') {
    const s = dateToExcelSerial(cell.value);
    if (s >= 40000 && s <= 60000) return s;
  }
  return null;
}

function findDateHeader(rows) {
  let best = null;
  for (let r = 0; r < Math.min(HEADER_SCAN_ROWS, rows.length); r++) {
    const row = rows[r];
    if (!row) continue;

    const found = [];
    for (let c = 0; c < row.length; c++) {
      const s = serialOf(row[c]);
      if (s !== null) found.push({ col: c, serial: s });
    }
    if (found.length < 5) continue;

    // Keep the first contiguous run of at least five columns, capped at a week.
    let run = [found[0]];
    for (let i = 1; i < found.length; i++) {
      if (found[i].col === run[run.length - 1].col + 1) {
        if (run.length < 7) run.push(found[i]);
      } else {
        if (run.length >= 5) break;
        run = [found[i]];
      }
    }
    if (run.length >= 5 && (!best || run[0].col < best.run[0].col)) best = { row: r, run };
  }
  return best;
}

// Detail rows start with the phone number, so a leading digit rules them out.
const looksLikeName = (v) => typeof v === 'string' && /^[A-Za-z]/.test(v) && /[A-Za-z]{2}/.test(v);

// Roster officers sometimes append a service number to the name in the same
// cell ("Brendan Dunstan 12345"). Strip digits so the same person does not
// split into two entries when only some weeks carry the number.
function cleanName(value) {
  return value
    .replace(/\d+/g, ' ')
    .replace(/\(\s*\)|\[\s*\]/g, ' ')   // brackets left empty by the digits
    .replace(/\s+/g, ' ')
    .replace(/[\s,;:#/\\-]+$/, '')      // trailing separator the number hung off
    .trim();
}

const OFF_CODES = new Set(['BLP', 'AL', 'RDO', 'ADO', 'LSL', 'SL', 'PH', 'LWOP', 'OFF', 'NA', 'N/A', 'FL']);   // FL = Family Leave

const pad2 = (n) => String(n).padStart(2, '0');
const hhmm = (mins) => pad2(Math.floor(mins / 60) % 24) + ':' + pad2(mins % 60);

// Start times are usually a day fraction, but hand-typed cells appear too:
// "SO 0800 - 1159", "12:30 (9hrs)", "0700SPD", "23:00 TBC".
function interpretShift(cell) {
  if (!cell) return null;

  if (cell.kind === 'time' || (cell.kind === 'number' && cell.value >= 0 && cell.value < 2)) {
    const mins = Math.round(((cell.value % 1) + 1) % 1 * 1440);
    return { off: false, time: hhmm(mins), note: '' };
  }

  // A start time typed without a colon lands in the cell as a plain number:
  // 600 = 06:00, 1530 = 15:30. Rare in TOI but very common in TOG, where
  // treating these as "no shift" wrongly showed working days as days off and
  // lost their overtime. Bounded so a stray count (e.g. 26) is not read as a
  // time: hours 1-23, minutes 00-59.
  if (cell.kind === 'number' && Number.isInteger(cell.value) &&
      cell.value >= 100 && cell.value <= 2359 && cell.value % 100 <= 59) {
    return {
      off: false,
      time: hhmm(Math.floor(cell.value / 100) * 60 + (cell.value % 100)),
      note: ''
    };
  }

  if (cell.kind !== 'text') return null;

  const text = cell.value;
  if (OFF_CODES.has(text.toUpperCase())) return { off: true, time: text.toUpperCase(), note: '' };

  // The first clock-like token becomes the start time. The cell is kept whole as
  // the note rather than having the token cut out of it, so ranges such as
  // "SO 1200 - 1559" stay readable instead of collapsing to "SO - 1559".
  const m = text.match(/(\d{1,2})\s*:\s*(\d{2})/) || text.match(/\b(\d{2})(\d{2})\b/);
  if (m) {
    const h = +m[1], min = +m[2];
    if (h < 24 && min < 60) {
      const time = hhmm(h * 60 + min);
      return { off: false, time, note: text === time ? '' : text };
    }
  }
  return { off: false, time: '', note: text };
}

// MASTER: line number -> the seven base-pattern cells, Monday first.
function parseMaster(sheets) {
  const map = new Map();
  const sheet = sheets.find(s => /^master/i.test(s.name || ''));
  if (!sheet) return map;

  const dayCols = findWeekdayCols(sheet.rows);
  if (!dayCols) return map;   // layout not recognised - overtime just goes unflagged

  for (let r = 0; r < sheet.rows.length; r++) {
    const row = sheet.rows[r];
    if (!row) continue;
    const a = row[LINE_COL];
    if (!a || a.kind !== 'number' || !Number.isInteger(a.value)) continue;
    map.set(a.value, dayCols.map(c => {
      const cell = row[c];
      if (!cell) return '';
      return cell.kind === 'text' ? cell.value : String(cell.value);
    }));
  }
  return map;
}

/* MASTER read as link JOBS, for the dated master roster (see "Master roster"
   below). Each day becomes one of:
     { time: '07:00', duty: 'Coverage' }  a fixed start
     { off: 'BLP' }                       rostered day off
     { spare: 'AM3' }                     spare, start anywhere in the band
     { other: 'text' }                    anything else - never compared
     {}                                   nothing in the cell
   A spare day is a BLANK start cell with the band in the detail row (TOI), or
   the band typed into the start cell itself as "AM 2" (TOG). */
const BAND_RE = /^(AM|PM)\s*(\d)$/i;
const normBand = (s) => {
  const m = BAND_RE.exec(String(s || '').trim());
  return m ? m[1].toUpperCase() + m[2] : '';
};
const cellText = (cell) => (cell && cell.kind === 'text' ? cell.value : '');

function masterJobOf(cell, detailCell) {
  const detail = cellText(detailCell);
  const band = normBand(cellText(cell)) || (!cell ? normBand(detail) : '');
  if (band) return { spare: band };
  if (!cell) return {};
  if (cell.kind === 'text' && MASTER_OFF_CODES.has(cell.value.toUpperCase())) {
    return { off: cell.value.toUpperCase() };
  }
  const shift = interpretShift(cell);
  if (shift && !shift.off && minutesOfHHMM(shift.time) !== null) {
    const job = { time: shift.time };
    if (detail && !normBand(detail)) job.duty = detail;
    return job;
  }
  return { other: cell.kind === 'text' ? cell.value : String(cell.value) };
}

// The band windows sit beside the grid as "AM1 | 00:00-03:59" pairs. TOI and
// TOG define different sets (TOG has no AM3/PM3, and its PM2 ends at 19:59),
// so they are read from the tab rather than assumed.
function parseMasterJobs(sheets) {
  const sheet = sheets.find(s => /^master/i.test(s.name || ''));
  if (!sheet) return null;
  const dayCols = findWeekdayCols(sheet.rows);
  if (!dayCols) return null;

  const links = new Map();
  for (let r = 0; r < sheet.rows.length; r++) {
    const row = sheet.rows[r];
    if (!row) continue;
    const a = row[LINE_COL];
    if (!a || a.kind !== 'number' || !Number.isInteger(a.value) || a.value < 1) continue;
    const detail = sheet.rows[r + 1] || [];
    links.set(a.value, dayCols.map(c => masterJobOf(row[c], detail[c])));
  }

  const bands = {};
  for (const row of sheet.rows) {
    if (!row) continue;
    for (let c = 0; c < row.length; c++) {
      const code = normBand(cellText(row[c]));
      if (!code || bands[code]) continue;
      for (let k = c + 1; k < Math.min(row.length, c + 4); k++) {
        const t = cellText(row[k]).replace(/\s+/g, '');
        if (/^\d{1,2}:\d{2}-\d{1,2}:\d{2}$/.test(t)) { bands[code] = t; break; }
      }
    }
  }
  return links.size ? { links, bands, tab: sheet.name } : null;
}

const isoOf = (d) => d.toISOString().slice(0, 10);
// Monday-first weekday index: Mon = 0 ... Sun = 6.
const dowIndex = (d) => (d.getUTCDay() + 6) % 7;

/* Build the whole roster once, rather than re-scanning per person per view. */
function buildModel(sheets) {
  const master = parseMaster(sheets);
  const byMonday = new Map();
  const names = new Map();
  const clashes = new Map();

  for (const sheet of sheets) {
    if (sheet.hidden) continue;
    const header = findDateHeader(sheet.rows);
    if (!header) continue;

    const dates = header.run.map(r => excelSerialToDate(r.serial));
    const people = [];

    for (let r = header.row + 1; r < sheet.rows.length; r++) {
      const row = sheet.rows[r];
      const nameCell = row && row[NAME_COL];
      if (!nameCell || nameCell.kind !== 'text' || !looksLikeName(nameCell.value)) continue;

      const detail = sheet.rows[r + 1] || [];
      const lineCell = row[LINE_COL];
      const line = lineCell && lineCell.kind === 'number' ? lineCell.value : null;
      const pattern = line !== null ? master.get(line) : null;

      const days = header.run.map(({ col }, i) => {
        const date = dates[i];
        const shift = interpretShift(row[col]);
        const dutyCell = detail[col];
        const duty = dutyCell && dutyCell.kind === 'text' ? dutyCell.value : '';
        const empty = !shift && !duty;
        const off = shift ? shift.off : true;

        // Overtime: the base pattern has this day as a rostered day off but the
        // finalised week has the person working it. A BLANK master cell is NOT a
        // day off - it means rostered spare, with the band (AM3, PM1) in the
        // detail row - so only an explicit day-off code counts.
        //
        // masterOff is kept on the day (not just used here) because the overtime
        // hours rule needs to ask whether the NEXT day is a rostered day off, and
        // that day sits on a different week tab under a different roster line.
        const masterOff = pattern
          ? MASTER_OFF_CODES.has(String(pattern[dowIndex(date)] || '').trim().toUpperCase())
          : null;

        // No sign-on time means no shift was actually worked. The roster uses
        // plenty of codes that read like a shift but are leave (FL, AL, ATD,
        // LSL and others), and none of them attract overtime. Requiring a real
        // start time covers every such code without having to list them all.
        const worked = !!(shift && minutesOfHHMM(shift.time) !== null);
        const overtime = masterOff === true && !off && !empty && worked;

        return {
          date, iso: isoOf(date), empty, off, overtime, masterOff,
          time: shift ? shift.time : '',
          note: shift ? shift.note : '',
          duty
        };
      });

      const display = cleanName(nameCell.value);
      if (!display) continue;
      const key = display.toLowerCase();
      // "Vacant" marks a roster line nobody is allocated to that week. It belongs
      // in the everyone grid, but must never reach the person picker.
      const vacant = /^vacant\b/i.test(display);
      if (!vacant && !names.has(key)) names.set(key, display);
      people.push({ name: display, key, line, days, vacant });
    }

    if (!people.length) continue;
    const mondayIso = isoOf(dates[0]);
    // Two tabs can cover the same week; the later one in the workbook wins,
    // but the collision is recorded so it can be surfaced if it is still ahead.
    if (byMonday.has(mondayIso) && byMonday.get(mondayIso).tab !== sheet.name) {
      clashes.set(mondayIso, byMonday.get(mondayIso).tab + ' and ' + sheet.name);
    }
    byMonday.set(mondayIso, { tab: sheet.name, mondayIso, dates, people });
  }

  const weeks = [...byMonday.values()].sort((a, b) => a.mondayIso.localeCompare(b.mondayIso));
  const people = [...names.entries()].sort((a, b) => a[1].localeCompare(b[1]));
  return { weeks, people, master, clashes, masterTab: parseMasterJobs(sheets) };
}

// Every dated entry for one person, oldest first.
function daysFor(key) {
  const out = [];
  for (const week of model.weeks) {
    const person = week.people.find(p => p.key === key);
    if (!person) continue;
    for (const day of person.days) {
      if (day.empty) continue;
      out.push({ ...day, line: person.line, tab: week.tab });
    }
  }
  return out.sort((a, b) => a.iso.localeCompare(b.iso));
}

function minutesOfHHMM(hhmm) {
  const m = /^(\d{1,2}):(\d{2})$/.exec(hhmm || '');
  if (!m) return null;
  const h = +m[1], mi = +m[2];
  if (h > 23 || mi > 59) return null;
  return h * 60 + mi;
}

/* ============================================================
   Master roster

   The workbook only runs to about January and its MASTER tab is
   overwritten whenever the roster changes, so the master is also kept as
   dated VERSIONS in the config file beside this page (see "Config" below).
   Each version has:
     effective  a Monday
     links      [{ n, days: [7 jobs, Monday first] }]  - see masterJobOf
     bands      { AM1: '00:00-03:59', ... }
     alloc      { '<link>': 'Name' } - who is on each link that Monday;
                a missing link is vacant

   Everyone moves down one link each Monday and the last wraps to the first,
   so where anyone should be on any later week is pure arithmetic.

   The workbook always wins for dates it covers. The master is used to:
     - show, on tap, the job of the link the WORKBOOK puts that person on
       that week. Differences are deliberately NOT highlighted.
     - decide rostered days off for overtime, per date
     - project weeks the workbook does not have yet ("Projected")
   Before the first version, the workbook MASTER tab stands in for overtime,
   as before.
   ============================================================ */

/* ---------- Config ----------
   Everything an admin can change lives in ONE file beside this page, edited
   from the Admin panel - so a new roster, a new master or a new admin never
   needs a code change:
     admins   [{ login, name }]                     extra admins
     rosters  { TOI: { folder, files: [{ file, from }] } }
                                                    workbooks to read, oldest
                                                    first; a later file takes
                                                    over from its `from` Monday
     masters  { TOI: [versions] }                   the dated master roster
     rev, savedAt, savedBy                          who saved, and a counter
                                                    that stops two admins
                                                    overwriting each other */
const CONFIG_FILE = 'shift-calendar-config.json';
// The file's earlier name. Read only when the new one does not exist yet;
// the first save from the Admin panel writes the new name.
const LEGACY_CONFIG_FILE = 'master-roster.json';
const PROJECT_WEEKS = 52;   // how far past today projection runs

const emptyConfig = () => ({ v: 2, rev: 0, admins: [], rosters: {}, masters: {} });
let config = emptyConfig();
let configState = 'none';   // none | offline | missing | loaded | error

const DAY_MS = 86400000;
const addDays = (iso, n) => isoOf(new Date(Date.parse(iso + 'T00:00:00Z') + n * DAY_MS));
const mondayOf = (iso) => addDays(iso, -dowIndex(new Date(iso + 'T00:00:00Z')));
const weeksBetween = (a, b) => Math.round((Date.parse(b) - Date.parse(a)) / (7 * DAY_MS));
const isMondayIso = (iso) => /^\d{4}-\d{2}-\d{2}$/.test(iso || '') && mondayOf(iso) === iso;

// Oldest first. Anything malformed is dropped rather than allowed to break the page.
function versionsIn(data, gradeId) {
  const list = (data && data.masters && Array.isArray(data.masters[gradeId])) ? data.masters[gradeId] : [];
  return list
    .filter(v => v && isMondayIso(v.effective) && Array.isArray(v.links) && v.links.length)
    .sort((a, b) => a.effective.localeCompare(b.effective));
}

function versionAt(data, gradeId, iso) {
  let found = null;
  for (const v of versionsIn(data, gradeId)) if (v.effective <= iso) found = v;
  return found;
}

// Link numbers in order; rotation steps through POSITIONS in this list, so a
// version with an odd numbering still wraps correctly.
const linkNumbers = (v) => v.links.map(l => +l.n).sort((a, b) => a - b);

// Keyed on the links ARRAY, not the version: a re-import swaps the array, and
// the stale lookup then simply falls out of the cache.
const linkCache = new WeakMap();
function linkDays(v, n) {
  let byN = linkCache.get(v.links);
  if (!byN) {
    byN = new Map(v.links.map(l => [+l.n, l.days || []]));
    linkCache.set(v.links, byN);
  }
  return byN.get(+n) || null;
}

// alloc moved on by `weeks` Mondays: link -> name.
function rotateAlloc(alloc, nums, weeks) {
  const out = {};
  const N = nums.length;
  if (!N) return out;
  const shift = ((weeks % N) + N) % N;
  nums.forEach((n, i) => {
    const name = alloc && alloc[n];
    if (name) out[nums[(i + shift) % N]] = name;
  });
  return out;
}

const allocAt = (v, mondayIso) =>
  rotateAlloc(v.alloc || {}, linkNumbers(v), weeksBetween(v.effective, mondayIso));

// The master job for one link on one date: the dated version in force, or
// the workbook MASTER tab when no version covers the date.
function jobAt(data, gradeId, m, iso, link) {
  if (link === null || link === undefined) return null;
  const dow = dowIndex(new Date(iso + 'T00:00:00Z'));
  const v = versionAt(data, gradeId, iso);
  if (v) {
    const days = linkDays(v, link);
    if (!days) return null;
    return { link: +link, job: days[dow] || {}, bands: v.bands || {}, src: 'version', effective: v.effective };
  }
  const tab = m && m.masterTab;
  const days = tab && tab.links.get(+link);
  if (!days) return null;
  return { link: +link, job: days[dow] || {}, bands: tab.bands || {}, src: 'tab' };
}

// The link job is offered on tap only under a DATED version. The MASTER tab
// is overwritten whenever the master changes, so for older weeks it is the
// wrong pattern (on the 2026 workbooks ~40% of January-August starts differ
// from it) and showing it as "the link job" would mislead.
const canShowJob = (day) => !!(day && !day.projected && day.job && day.job.src === 'version');

function describeJob(ref) {
  const j = (ref && ref.job) || {};
  if (j.time) return j.time;
  if (j.off) return j.off + ' (day off)';
  if (j.spare) {
    const r = (ref.bands || {})[j.spare];
    return 'Spare ' + j.spare + (r ? ' ' + r : '');
  }
  if (j.other) return j.other;
  return 'Nothing rostered';
}

function projectedDay(date, ref) {
  const j = ref.job || {};
  const blank = !j.time && !j.off && !j.spare && !j.other;
  return {
    date, iso: isoOf(date), projected: true,
    empty: blank, off: !!j.off, overtime: false, masterOff: !!j.off,
    time: j.time || j.off || j.spare || '',
    note: j.spare ? ((ref.bands || {})[j.spare] || '') : (j.other || ''),
    duty: j.spare ? 'Spare' : (j.duty || ''),
    job: ref
  };
}

function projectWeek(v, mondayIso) {
  const nums = linkNumbers(v);
  const alloc = allocAt(v, mondayIso);
  const dates = [0, 1, 2, 3, 4, 5, 6].map(i => new Date(Date.parse(mondayIso + 'T00:00:00Z') + i * DAY_MS));
  const people = nums.map(n => {
    const name = alloc[n] || '';
    const days = dates.map((date, i) => projectedDay(date, {
      link: n, job: (linkDays(v, n) || [])[i] || {}, bands: v.bands || {},
      src: 'version', effective: v.effective
    }));
    return name
      ? { name, key: name.toLowerCase(), line: n, days, vacant: false, projected: true }
      : { name: 'Vacant', key: 'vacant', line: n, days, vacant: true, projected: true };
  });
  return { tab: '', mondayIso, dates, people, projected: true, effective: v.effective };
}

/* Lay the master over a parsed workbook. Safe to run again whenever the
   master or the workbook changes: projected weeks are rebuilt, and each
   day's workbook-only overtime answer is kept aside so it is never lost. */
function applyMaster(m, gradeId, data) {
  data = data || config;
  if (!m.basePeople) m.basePeople = m.people;
  m.weeks = m.weeks.filter(w => !w.projected);

  for (const week of m.weeks) {
    for (const person of week.people) {
      for (const day of person.days) {
        if (!day.base) day.base = { masterOff: day.masterOff, overtime: day.overtime };
        const ref = jobAt(data, gradeId, m, day.iso, person.line);
        day.job = ref;
        if (ref && ref.src === 'version') {
          day.masterOff = !!(ref.job && ref.job.off);
          const worked = minutesOfHHMM(day.time) !== null;
          day.overtime = day.masterOff && !day.off && !day.empty && worked;
        } else {
          day.masterOff = day.base.masterOff;
          day.overtime = day.base.overtime;
        }
      }
    }
  }

  // Project from the current week forward, only where the workbook has no tab.
  const have = new Set(m.weeks.map(w => w.mondayIso));
  const start = mondayOf(todayIso());
  const projected = [];
  for (let i = 0; i <= PROJECT_WEEKS; i++) {
    const iso = addDays(start, i * 7);
    if (have.has(iso)) continue;
    const v = versionAt(data, gradeId, iso);
    if (v) projected.push(projectWeek(v, iso));
  }
  m.weeks = m.weeks.concat(projected).sort((a, b) => a.mondayIso.localeCompare(b.mondayIso));

  // Someone allocated in the master but not yet in the workbook still needs
  // to be pickable, or their projected shifts could never be seen.
  const names = new Map(m.basePeople);
  for (const week of projected) {
    for (const p of week.people) if (!p.vacant && !names.has(p.key)) names.set(p.key, p.name);
  }
  m.people = [...names.entries()].sort((a, b) => a[1].localeCompare(b[1]));
  m.projectedTo = projected.length ? addDays(projected[projected.length - 1].mondayIso, 6) : '';
  return m;
}

/* Does the allocation agree with the weeks the workbook already has? Every
   workbook week from the version's start until the next version is checked
   person by person, which catches a wrong starting link before anyone relies
   on the projection. */
function rotationCheck(data, gradeId, m, v) {
  const next = versionsIn(data, gradeId).find(x => x.effective > v.effective);
  const out = { weeks: 0, checked: 0, matched: 0, misses: [] };
  if (!m) return out;
  for (const week of m.weeks) {
    if (week.projected || week.mondayIso < v.effective) continue;
    if (next && week.mondayIso >= next.effective) continue;
    const expected = new Map();
    for (const [n, name] of Object.entries(allocAt(v, week.mondayIso))) expected.set(name.toLowerCase(), +n);
    let any = false;
    // The first row on a link owns it; later rows sharing the number are
    // extras (trainees shadowing a link), not part of the rotation.
    const seenLinks = new Set();
    for (const p of week.people) {
      if (p.line === null || p.line === undefined) continue;
      if (seenLinks.has(p.line)) continue;
      seenLinks.add(p.line);
      if (p.vacant) continue;
      any = true;
      out.checked++;
      const want = expected.get(p.key);
      if (want === p.line) out.matched++;
      else out.misses.push({ week: week.mondayIso, name: p.name, expected: want || null, actual: p.line });
    }
    if (any) out.weeks++;
  }
  return out;
}

/* ---------- config file: read and write ---------- */

const onSharePoint = () => /^https?:$/.test(location.protocol);

// Roster files, oldest first: the base file (no date) leads, then by date.
const sortRosterFiles = (files) => files.slice().sort((a, b) =>
  (a.from || '').localeCompare(b.from || ''));
const folderOf = (path) => String(path || '').replace(/\/[^/]*$/, '');

function normaliseConfig(raw) {
  const data = emptyConfig();
  if (!raw || typeof raw !== 'object') return data;
  data.rev = Number.isFinite(+raw.rev) ? +raw.rev : 0;
  if (raw.savedAt) data.savedAt = String(raw.savedAt);
  if (raw.savedBy) data.savedBy = String(raw.savedBy);
  data.admins = Array.isArray(raw.admins)
    ? raw.admins.filter(a => a && a.login).map(a => ({ login: String(a.login).toLowerCase(), name: String(a.name || a.login) }))
    : [];
  // `grades` is what the master versions were called before rosters joined them.
  const masters = raw.masters || raw.grades;
  if (masters && typeof masters === 'object') {
    for (const [g, list] of Object.entries(masters)) {
      if (Array.isArray(list)) data.masters[g] = list.filter(v => v && typeof v === 'object');
    }
  }
  if (raw.rosters && typeof raw.rosters === 'object') {
    for (const [g, r] of Object.entries(raw.rosters)) {
      if (!r || !Array.isArray(r.files)) continue;
      const files = r.files
        .filter(f => f && typeof f.file === 'string' && f.file.trim())
        .map(f => (isMondayIso(f.from) ? { file: f.file.trim(), from: f.from } : { file: f.file.trim() }));
      if (files.length) data.rosters[g] = { folder: String(r.folder || folderOf(files[0].file)), files: sortRosterFiles(files) };
    }
  }
  return data;
}

async function readConfigFile() {
  if (!onSharePoint()) return { state: 'offline', data: emptyConfig() };
  const read = async (name) => {
    const res = await fetch(btrDir() + '/' + name + '?c=' + Date.now(), {
      credentials: 'same-origin', cache: 'no-store'
    });
    if (res.status === 404) return { state: 'missing', data: emptyConfig() };
    if (!res.ok) return { state: 'error', reason: 'HTTP ' + res.status, data: emptyConfig() };
    const text = (await res.text()).replace(/^\uFEFF/, '');
    if (!text.trim()) return { state: 'missing', data: emptyConfig() };
    return { state: 'loaded', data: normaliseConfig(JSON.parse(text)), text, name };
  };
  try {
    const got = await read(CONFIG_FILE);
    if (got.state !== 'missing') return got;
    const legacy = await read(LEGACY_CONFIG_FILE);
    return legacy.state === 'loaded' ? legacy : got;
  } catch (err) {
    return { state: 'error', reason: err.message || String(err), data: emptyConfig() };
  }
}

// Returns true when what is in force has changed, so the caller knows to redraw.
let configText = '';
async function loadConfig() {
  const got = await readConfigFile();
  // A failed re-read keeps what was already loaded: one network blip should
  // not wipe every projection off the screen.
  if (got.state === 'error' && configState === 'loaded') return false;
  const text = got.text || '';
  const changed = got.state !== configState || text !== configText;
  configState = got.state;
  configText = text;
  config = got.data;
  return changed;
}

async function digestFor(web) {
  const res = await fetch(web + '/_api/contextinfo', {
    method: 'POST', credentials: 'same-origin',
    headers: { Accept: 'application/json;odata=nometadata' }
  });
  if (!res.ok) throw new Error('Could not get a form digest (HTTP ' + res.status + ').');
  const data = await res.json();
  const d = data && data.d ? data.d.GetContextWebInformation : data;
  if (!d || !d.FormDigestValue) throw new Error('SharePoint did not return a form digest.');
  return d.FormDigestValue;
}

// Writes a file into the folder this page lives in.
async function writeBesidePage(name, body) {
  try {
    const web = await btrWeb();
    const digest = await digestFor(web);
    const folder = decodeURIComponent(btrDir()).replace(/'/g, "''");
    const res = await fetch(web + "/_api/web/GetFolderByServerRelativeUrl('" + folder +
      "')/Files/add(url='" + name + "',overwrite=true)", {
      method: 'POST', credentials: 'same-origin',
      headers: { 'X-RequestDigest': digest, Accept: 'application/json;odata=nometadata' },
      body
    });
    if (!res.ok) {
      const text = await res.text();
      const m = text.match(/"value"\s*:\s*"([^"]{0,180})/);
      return { ok: false, reason: m ? m[1] : 'HTTP ' + res.status };
    }
    return { ok: true };
  } catch (err) {
    return { ok: false, reason: err.message || String(err) };
  }
}

/* ============================================================
   Identity and personal settings

   SharePoint will say who the caller is over the same cookie-authenticated
   REST endpoint, so matching the viewer to their roster row needs no extra
   permission and no Graph token. Where the roster uses a nickname that does
   not match the directory name, a row in the settings list pins the mapping.
   ============================================================ */

// Must match the site that setup-list.aspx created the list in. Same host as
// this page, so the fetches stay same-origin - no CORS and no token involved.
const SETTINGS_SITE = '/sites/SEQTSDOpsTOITOGLeadersAdmin';
const SETTINGS_LIST = 'TOIShiftCalendarSettings';
const LOCAL_KEY = 'shiftcal.settings';

let signedInUser = undefined;   // undefined = not looked up, null = unavailable
let settings = { rosterName: '', viewMode: '', grade: '', itemId: null, source: 'none' };

const webOf = (path) => {
  const m = path.match(/^(\/(?:sites|teams)\/[^/]+)\//i);
  return m ? m[1] : '';
};

async function currentUser() {
  for (const web of [webOf(location.pathname), '']) {
    try {
      const res = await fetch(web + '/_api/web/currentuser', {
        credentials: 'same-origin', cache: 'no-store',
        headers: { Accept: 'application/json;odata=nometadata' }
      });
      if (!res.ok) continue;
      const data = await res.json();
      // odata=nometadata returns flat; older tenants answer verbose under .d
      const u = data && data.d ? data.d : data;
      if (u && (u.Title || u.Email || u.LoginName)) {
        return {
          title: u.Title || '',
          email: u.Email || '',
          login: u.Email || u.LoginName || ''
        };
      }
    } catch (err) {
      /* not on SharePoint, or the endpoint is unavailable */
    }
  }
  return null;
}

// Roster rows read "Firstname Lastname". Directory display names are usually
// the same, but "Lastname, Firstname", middle names and mail aliases all turn
// up, so try each shape rather than assuming one.
function nameKeys(text) {
  const norm = (s) => s.toLowerCase()
    .normalize('NFKD').replace(/[^a-z\s]/g, ' ')
    .replace(/\s+/g, ' ').trim();

  const keys = new Set();
  const add = (s) => {
    const n = norm(s);
    if (!n) return;
    keys.add(n);
    keys.add(n.replace(/\s/g, ''));       // survives hyphens: "sao filipo" / "saofilipo"
    keys.add(n.split(' ').reverse().join(' '));
    const parts = n.split(' ');
    if (parts.length > 2) {
      const firstLast = parts[0] + ' ' + parts[parts.length - 1];
      keys.add(firstLast);
      keys.add(firstLast.replace(/\s/g, ''));
    }
  };
  add(text);
  const comma = text.split(',');
  if (comma.length === 2) add(comma[1] + ' ' + comma[0]);
  return keys;
}

const plainLogin = (s) => String(s || '').toLowerCase().replace(/^i:0#\.[fw]\|[^|]*\|/, '').trim();

function userInList(user, list) {
  if (!user) return false;
  const wanted = list.map(plainLogin).filter(Boolean);
  const candidates = [user.email, user.login].filter(Boolean).map(plainLogin);
  return candidates.some(c =>
    wanted.includes(c) ||
    // Same person, whichever mail domain the tenant hands back.
    wanted.some(v => v.includes('@') && c.includes('@') && v.split('@')[0] === c.split('@')[0])
  );
}

/* Who can open the Admin panel. The built-in admins cannot be removed from
   the page; others are added in Admin -> People and stored in the config file.
   NOTE: this only decides who SEES the panel - everything runs in the
   browser. The real guard on the config file is the edit permission on the
   folder it sits in, which SharePoint enforces on every save. */
const BUILT_IN_ADMINS = [
  'brendan.dunstan@qr.com.au',
  'brendan.dunstan@queenslandrail.com.au'
];
const isBuiltInAdmin = (login) => userInList({ login }, BUILT_IN_ADMINS);
const isAdmin = (user) =>
  userInList(user, BUILT_IN_ADMINS.concat((config.admins || []).map(a => a.login)));

function matchPerson(user, roster) {
  if (!user) return null;
  const wanted = new Set();
  if (user.title) for (const k of nameKeys(user.title)) wanted.add(k);
  if (user.email) for (const k of nameKeys(user.email.split('@')[0].replace(/[._-]+/g, ' '))) wanted.add(k);

  for (const [key, display] of roster) {
    for (const k of nameKeys(display)) if (wanted.has(k)) return key;
  }
  return null;
}

const listApi = SETTINGS_SITE + "/_api/web/lists/getbytitle('" + SETTINGS_LIST + "')";

async function loadSettings(login) {
  const local = readLocalSettings();
  if (!login || !/^https?:$/.test(location.protocol)) return { ...local, source: local.source };

  try {
    // Newest first: if a duplicate row exists from before the save bug was
    // fixed, this lands on the most recent choice rather than an arbitrary one.
    const filter = "$filter=Title eq '" + login.replace(/'/g, "''") + "'&$orderby=Id desc";
    const res = await fetch(listApi + '/items?$select=Id,Title,RosterName,ViewMode,Grade&' + filter, {
      credentials: 'same-origin', cache: 'no-store',
      headers: { Accept: 'application/json;odata=nometadata' }
    });
    if (!res.ok) return { ...local, source: local.source };
    const data = await res.json();
    const row = (data.value || [])[0];
    if (!row) return { ...local, source: local.source, listReachable: true };
    return {
      rosterName: row.RosterName || '',
      viewMode: row.ViewMode || '',
      grade: row.Grade || '',
      itemId: row.Id,
      source: 'list',
      listReachable: true
    };
  } catch (err) {
    return { ...local, source: local.source };
  }
}

function readLocalSettings() {
  try {
    const raw = localStorage.getItem(LOCAL_KEY);
    if (!raw) return { rosterName: '', viewMode: '', grade: '', itemId: null, source: 'none' };
    const o = JSON.parse(raw);
    return {
      rosterName: o.rosterName || '', viewMode: o.viewMode || '',
      grade: o.grade || '',
      itemId: null, source: 'local'
    };
  } catch (err) {
    return { rosterName: '', viewMode: '', grade: '', itemId: null, source: 'none' };
  }
}

function writeLocalSettings(next) {
  try {
    localStorage.setItem(LOCAL_KEY, JSON.stringify({
      rosterName: next.rosterName, viewMode: next.viewMode, grade: next.grade
    }));
  } catch (err) { /* private browsing, quota - not worth failing over */ }
}

// The digest must come from the web that owns the LIST, not the page's web.
async function formDigest() {
  const res = await fetch(SETTINGS_SITE + '/_api/contextinfo', {
    method: 'POST', credentials: 'same-origin',
    headers: { Accept: 'application/json;odata=nometadata' }
  });
  if (!res.ok) throw new Error('Could not get a form digest (HTTP ' + res.status + ').');
  const data = await res.json();
  const d = data && data.d ? data.d.GetContextWebInformation : data;
  return d.FormDigestValue;
}

// Always keep a local copy so a read-only user still gets their preference back
// on this device; the list write is best effort on top of that.
async function saveSettings(next) {
  writeLocalSettings(next);
  if (!signedInUser || !signedInUser.login || !/^https?:$/.test(location.protocol)) {
    return { ok: false, reason: 'Saved on this device only - not signed in to SharePoint.' };
  }
  try {
    const digest = await formDigest();
    const body = JSON.stringify({
      Title: signedInUser.login,
      RosterName: next.rosterName,
      ViewMode: next.viewMode,
      Grade: next.grade || ''
    });
    const headers = {
      Accept: 'application/json;odata=nometadata',
      'Content-Type': 'application/json;odata=nometadata',
      'X-RequestDigest': digest
    };

    let res;
    if (next.itemId) {
      res = await fetch(listApi + '/items(' + next.itemId + ')', {
        method: 'POST', credentials: 'same-origin',
        headers: { ...headers, 'X-HTTP-Method': 'MERGE', 'IF-MATCH': '*' },
        body
      });
    } else {
      res = await fetch(listApi + '/items', {
        method: 'POST', credentials: 'same-origin', headers, body
      });
    }
    if (!res.ok) {
      const text = await res.text();
      const m = text.match(/"value"\s*:\s*"([^"]{0,180})/);
      return { ok: false, reason: 'Saved on this device only. SharePoint said: ' + (m ? m[1] : 'HTTP ' + res.status) };
    }
    // Report the id the row now has - reused if this was an update, freshly
    // minted if it was a create - and let the caller decide what to do with
    // it. Reaching out and mutating the outer `settings` from in here was the
    // original bug: commitSettings then overwrote that mutation with the
    // itemId it had captured before the save ran, which was still null on a
    // first save, so the id was lost and the next save created a duplicate row.
    let itemId = next.itemId;
    if (!itemId && res.status !== 204) {
      try { const created = await res.json(); if (created && created.Id) itemId = created.Id; } catch (e) {}
    }
    return { ok: true, itemId };
  } catch (err) {
    return { ok: false, reason: 'Saved on this device only. ' + (err.message || String(err)) };
  }
}

/* ============================================================
   UI
   ============================================================ */

const $ = (id) => document.getElementById(id);
const DOW = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const MONTH = ['January', 'February', 'March', 'April', 'May', 'June',
               'July', 'August', 'September', 'October', 'November', 'December'];

let model = { weeks: [], people: [], master: new Map() };
const VIEWS = ['list', 'week', 'calendar', 'all'];
let viewMode = 'list';
let selectedWeek = '';
let selectedMonth = '';

const todayIso = () => {
  const n = new Date();
  return isoOf(new Date(Date.UTC(n.getFullYear(), n.getMonth(), n.getDate())));
};

// "saved 20 minutes ago" reads better than a timestamp for a file that changes
// weekly, but fall back to a date once it is more than a few days old.
function describeWhen(when) {
  const mins = Math.round((Date.now() - when.getTime()) / 60000);
  if (!isFinite(mins)) return 'recently';
  if (mins < 1) return 'just now';
  if (mins < 60) return mins + (mins === 1 ? ' minute ago' : ' minutes ago');
  const hrs = Math.round(mins / 60);
  if (hrs < 24) return hrs + (hrs === 1 ? ' hour ago' : ' hours ago');
  const days = Math.round(hrs / 24);
  if (days <= 6) return days + (days === 1 ? ' day ago' : ' days ago');
  return when.toLocaleDateString(undefined, { day: 'numeric', month: 'short' });
}

const fmtDay = (d) => d.getUTCDate() + ' ' + MONTH[d.getUTCMonth()].slice(0, 3);
const fmtFull = (d) => DOW[dowIndex(d)].slice(0, 3) + ' ' + fmtDay(d) + ' ' + d.getUTCFullYear();

/* Notices are standing messages that sit in the flow. They are rebuilt rather
   than toggled so a stale one can never be left up after it stops being true. */
function clearNotices(host) { $(host || 'notices').innerHTML = ''; }

function notice(kind, message, host) {
  const el = document.createElement('div');
  el.className = 'notice notice--' + kind;
  if (kind === 'error') el.setAttribute('role', 'alert');
  const icon = document.createElement('span');
  icon.className = 'notice__icon';
  icon.setAttribute('aria-hidden', 'true');
  icon.textContent = kind === 'error' ? '!' : 'i';
  const body = document.createElement('span');
  body.textContent = message;
  el.append(icon, body);
  $(host || 'notices').appendChild(el);
}

function emptyBox(title, body) {
  const box = document.createElement('div');
  box.className = 'empty';
  const t = document.createElement('div');
  t.className = 'empty__title';
  t.textContent = title;
  const b = document.createElement('div');
  b.className = 'empty__body';
  b.textContent = body;
  box.append(t, b);
  return box;
}

function pill(cls, text) {
  const el = document.createElement('span');
  el.className = 'pill ' + cls;
  el.textContent = text;
  return el;
}

/* ---------- link-job popover ----------
   One floating card shared by every view. Opened by tapping any workbook day
   that has a master version behind it, to show what the master link job is.
   Closed by its button, Escape, a tap anywhere else, or scrolling (it is
   fixed-position, so it would otherwise drift off the day it belongs to). */
let jobPop = null;

function closeJobPop(restoreFocus) {
  if (!jobPop) return;
  const { el, anchor } = jobPop;
  jobPop = null;
  el.remove();
  anchor.setAttribute('aria-expanded', 'false');
  if (restoreFocus && anchor.isConnected) anchor.focus();
}

function openJobPop(anchor, day) {
  if (jobPop && jobPop.anchor === anchor) { closeJobPop(true); return; }
  closeJobPop(false);
  const ref = day.job;
  if (!ref) return;

  const pop = document.createElement('div');
  pop.className = 'jobpop';
  pop.setAttribute('role', 'dialog');
  pop.setAttribute('aria-label', 'Link ' + ref.link + ' job');

  const head = document.createElement('div');
  head.className = 'jobpop__head';
  const title = document.createElement('span');
  title.className = 'jobpop__title';
  title.textContent = 'Link ' + ref.link + ' job \u00B7 ' + DOW[dowIndex(day.date)].slice(0, 3) + ' ' + fmtDay(day.date);
  const x = document.createElement('button');
  x.type = 'button';
  x.className = 'icon-btn jobpop__close';
  x.setAttribute('aria-label', 'Close');
  x.textContent = '\u00D7';
  x.onclick = (e) => { e.stopPropagation(); closeJobPop(true); };
  head.append(title, x);

  const job = document.createElement('div');
  job.className = 'jobpop__job';
  job.textContent = describeJob(ref);

  pop.append(head, job);
  if (ref.job && ref.job.duty) {
    const duty = document.createElement('div');
    duty.textContent = ref.job.duty;
    pop.appendChild(duty);
  }
  const now = document.createElement('div');
  now.style.marginTop = 'var(--sp-2)';
  now.textContent = 'Rostered: ' + (day.time || '\u2014') + (day.duty ? ' \u00B7 ' + day.duty : '');
  const src = document.createElement('div');
  src.className = 'jobpop__muted';
  src.textContent = ref.src === 'version'
    ? 'Master roster from ' + fmtFull(new Date(ref.effective + 'T00:00:00Z'))
    : 'From the workbook MASTER tab';
  pop.append(now, src);

  pop.addEventListener('click', e => e.stopPropagation());
  document.body.appendChild(pop);

  // Below the day if it fits, otherwise above; never off the side of a phone.
  const r = anchor.getBoundingClientRect();
  const w = pop.offsetWidth, h = pop.offsetHeight;
  const top = (r.bottom + 6 + h <= window.innerHeight - 8) ? r.bottom + 6 : Math.max(8, r.top - 6 - h);
  const left = Math.min(Math.max(8, r.left), Math.max(8, window.innerWidth - w - 8));
  pop.style.top = top + 'px';
  pop.style.left = left + 'px';

  anchor.setAttribute('aria-expanded', 'true');
  jobPop = { el: pop, anchor };
  x.focus({ preventScroll: true });
}

// The whole card/cell is the button, so the target is as large as the view
// allows. Every eligible day gets it alike, whether or not it matches the
// job, so being tappable says nothing about the shift.
function makeJobTrigger(el, day) {
  if (!canShowJob(day)) return;
  el.classList.add('has-job');
  el.tabIndex = 0;
  el.setAttribute('role', 'button');
  el.setAttribute('aria-haspopup', 'dialog');
  el.setAttribute('aria-expanded', 'false');
  el.title = 'Tap to see the master link job';
  el.addEventListener('click', (e) => { e.stopPropagation(); openJobPop(el, day); });
  el.addEventListener('keydown', (e) => {
    if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); openJobPop(el, day); }
  });
}

function timeNode(cls, day, text) {
  const t = document.createElement('div');
  t.className = cls;
  t.textContent = text;
  return t;
}

/* ---------- shift card, shared by the list and weekly views ---------- */
function shiftCard(day, today) {
  const row = document.createElement('div');
  row.className = 'shift' +
    (day.overtime ? ' is-overtime' : day.off ? ' is-off' : ' is-working') +
    (day.projected ? ' is-projected' : '') +
    (day.iso === today ? ' is-today' : '');

  const when = document.createElement('div');
  when.className = 'shift__when';
  const dow = document.createElement('span');
  dow.className = 'shift__dow';
  dow.textContent = DOW[dowIndex(day.date)].slice(0, 3);
  const dom = document.createElement('span');
  dom.className = 'shift__date';
  dom.textContent = fmtDay(day.date);
  when.append(dow, dom);

  const time = timeNode('shift__time', day, day.time || '\u2014');

  const what = document.createElement('div');
  what.className = 'shift__what';
  const duty = document.createElement('div');
  duty.className = 'shift__duty';
  // "Day off" is stated in words, so status never rides on colour alone.
  duty.textContent = day.duty || (day.off ? 'Day off' : '');
  what.appendChild(duty);
  if (day.note) {
    const note = document.createElement('div');
    note.className = 'shift__note';
    note.textContent = day.note;
    what.appendChild(note);
  }
  if (day.overtime) duty.appendChild(pill('pill--overtime', 'Overtime'));
  if (day.projected) duty.appendChild(pill('pill--projected', 'Projected'));
  if (day.iso === today) duty.appendChild(pill('pill--today', 'Today'));

  row.append(when, time, what);
  makeJobTrigger(row, day);
  return row;
}

function projectedDivider(effectiveIso) {
  const box = document.createElement('div');
  box.className = 'proj-divider';
  const strong = document.createElement('strong');
  strong.textContent = 'Projected from the master roster';
  box.append(strong, document.createTextNode(
    ' - not in the roster workbook yet' +
    (effectiveIso ? ' (master from ' + fmtFull(new Date(effectiveIso + 'T00:00:00Z')) + ')' : '') +
    '. These will change if the published roster differs.'));
  return box;
}

/* ---------- views ---------- */

function renderListView(host, key, today) {
  const all = daysFor(key).filter(d => d.iso >= today);
  const rows = all;

  if (!rows.length) {
    host.appendChild(emptyBox('Nothing rostered from today',
      'This person has no entries in the roster tabs from today onwards. Check the name above, or Refresh if the roster was just updated.'));
    return;
  }

  let currentMonth = '';
  let inProjection = false;
  for (const day of rows) {
    if (day.projected && !inProjection) {
      inProjection = true;
      host.appendChild(projectedDivider(day.job && day.job.effective));
      currentMonth = '';   // restate the month under the divider
    }
    const label = MONTH[day.date.getUTCMonth()] + ' ' + day.date.getUTCFullYear();
    if (label !== currentMonth) {
      currentMonth = label;
      const h = document.createElement('div');
      h.className = 'month';
      h.textContent = label;
      host.appendChild(h);
    }
    host.appendChild(shiftCard(day, today));
  }
}

// A heading row that doubles as a prev/next stepper. The arrows are visible
// only on a phone: on a phone this is the fastest way to move a week or month,
// right at the top of the content, with nothing to open first. On desktop the
// dedicated stepper in the controls card already does the job, so the arrows
// here are hidden and only the label remains - unchanged from before.
function stepperHeader(label, onPrev, onNext, prevDisabled, nextDisabled) {
  const row = document.createElement('div');
  row.className = 'month view-stepper';

  const prev = document.createElement('button');
  prev.type = 'button';
  prev.className = 'icon-btn view-stepper__btn';
  prev.setAttribute('aria-label', 'Previous');
  prev.textContent = '\u2039';
  prev.disabled = prevDisabled;
  prev.onclick = onPrev;

  const text = document.createElement('span');
  text.className = 'view-stepper__label';
  text.textContent = label;

  const next = document.createElement('button');
  next.type = 'button';
  next.className = 'icon-btn view-stepper__btn';
  next.setAttribute('aria-label', 'Next');
  next.textContent = '\u203A';
  next.disabled = nextDisabled;
  next.onclick = onNext;

  row.append(prev, text, next);
  return row;
}

function renderWeekView(host, key, today) {
  const week = model.weeks.find(w => w.mondayIso === selectedWeek);
  if (!week) { host.appendChild(emptyBox('No week selected', 'Pick a week starting date above.')); return; }
  const person = week.people.find(p => p.key === key);

  const i = weekIndex();
  const label = 'Week starting ' + fmtFull(week.dates[0]) +
    (person && person.line !== null ? '  -  link ' + person.line : '') +
    (week.projected ? '  (projected)' : '');
  host.appendChild(stepperHeader(label,
    () => stepWeek(-1), () => stepWeek(1), i <= 0, i < 0 || i >= model.weeks.length - 1));
  if (week.projected) host.appendChild(projectedDivider(week.effective));

  if (!person) {
    host.appendChild(emptyBox('Not on this week',
      'This person has no row on the tab for the week starting ' + fmtFull(week.dates[0]) + '.'));
    return;
  }

  const rows = person.days;
  if (!rows.length) {
    host.appendChild(emptyBox('Nothing rostered this week',
      'This person has no entries on the tab for this week.'));
    return;
  }
  for (const day of rows) {
    if (day.empty) continue;
    host.appendChild(shiftCard(day, today));
  }
}

function renderCalendarView(host, key, today) {
  const byIso = new Map();
  for (const day of daysFor(key)) byIso.set(day.iso, day);

  const [y, m] = selectedMonth.split('-').map(Number);
  const first = new Date(Date.UTC(y, m - 1, 1));
  const daysInMonth = new Date(Date.UTC(y, m, 0)).getUTCDate();
  const lead = dowIndex(first);

  const mi = $('monthPick').selectedIndex;
  host.appendChild(stepperHeader(MONTH[m - 1] + ' ' + y,
    () => stepMonth(-1), () => stepMonth(1), mi <= 0, mi < 0 || mi >= $('monthPick').options.length - 1));

  let anyProjected = false;
  const grid = document.createElement('div');
  grid.className = 'cal';
  for (const d of DOW) {
    const head = document.createElement('div');
    head.className = 'cal__head';
    head.textContent = d.slice(0, 3);
    grid.appendChild(head);
  }
  for (let i = 0; i < lead; i++) {
    const blank = document.createElement('div');
    blank.className = 'cal__cell is-blank';
    grid.appendChild(blank);
  }
  for (let dnum = 1; dnum <= daysInMonth; dnum++) {
    const date = new Date(Date.UTC(y, m - 1, dnum));
    const iso = isoOf(date);
    const day = byIso.get(iso);
    const cell = document.createElement('div');
    cell.className = 'cal__cell' +
      (day && day.overtime ? ' is-overtime' : (!day || day.off) ? ' is-off' : '') +
      (day && day.projected ? ' is-projected' : '') +
      (iso === today ? ' is-today' : '');
    if (day && day.projected) anyProjected = true;

    const num = document.createElement('div');
    num.className = 'cal__num';
    num.textContent = dnum;
    cell.appendChild(num);

    if (day && !day.empty) {
      cell.appendChild(timeNode('cal__time', day, day.time || (day.off ? 'Off' : '')));
      if (day.duty) {
        const duty = document.createElement('div');
        duty.className = 'cal__duty';
        duty.textContent = day.duty.slice(0, 42);
        cell.appendChild(duty);
      }
      if (day.overtime) {
        const ot = document.createElement('span');
        ot.className = 'cal__ot';
        ot.textContent = 'Overtime';
        cell.appendChild(ot);
      }
      makeJobTrigger(cell, day);
    }
    grid.appendChild(cell);
  }
  host.appendChild(grid);
  // Dashed edges carry the meaning in the grid, so say what they mean in words.
  if (anyProjected) {
    const key = projectedDivider('');
    key.firstChild.textContent = 'Dashed days are projected from the master roster';
    host.appendChild(key);
  }
}

function renderAllView(host, today) {
  const week = model.weeks.find(w => w.mondayIso === selectedWeek);
  if (!week) { host.appendChild(emptyBox('No week selected', 'Pick a week starting date above.')); return; }

  const h = document.createElement('div');
  h.className = 'month';
  // With more than one roster file in play, say which one this week came from.
  h.textContent = 'Everyone - week starting ' + fmtFull(week.dates[0]) +
    (week.projected ? '  (projected)' : '') +
    (!week.projected && week.file && (model.files || []).length > 1 ? '  -  ' + week.file : '');
  host.appendChild(h);
  if (week.projected) host.appendChild(projectedDivider(week.effective));

  const wrap = document.createElement('div');
  wrap.className = 'gridwrap';
  const table = document.createElement('table');
  table.className = 'grid' + (week.projected ? ' grid--projected' : '');

  const thead = document.createElement('thead');
  const hr = document.createElement('tr');
  const corner = document.createElement('th');
  corner.className = 'grid__name';
  corner.scope = 'col';
  corner.textContent = 'Name';
  hr.appendChild(corner);
  for (const date of week.dates) {
    const th = document.createElement('th');
    th.scope = 'col';
    th.textContent = DOW[dowIndex(date)].slice(0, 3) + ' ' + fmtDay(date);
    hr.appendChild(th);
  }
  thead.appendChild(hr);
  table.appendChild(thead);

  const tbody = document.createElement('tbody');
  for (const person of week.people) {
    const tr = document.createElement('tr');
    if (person.vacant) tr.className = 'is-vacant';
    const name = document.createElement('th');
    name.className = 'grid__name' + (person.vacant ? ' is-vacant' : '');
    name.scope = 'row';
    name.textContent = person.name;
    if (person.line !== null) {
      const ln = document.createElement('div');
      ln.className = 'grid__line';
      ln.textContent = 'Link ' + person.line;
      name.appendChild(ln);
    }
    tr.appendChild(name);

    for (const day of person.days) {
      const td = document.createElement('td');
      td.className = day.overtime ? 'is-overtime' : (day.off || day.empty) ? 'is-off' : '';
      if (day.iso === today) td.style.outline = '2px solid var(--c-primary)';

      if (!day.empty) {
        td.appendChild(timeNode('grid__time', day, day.time || (day.off ? 'Off' : '')));
        if (day.duty) {
          const duty = document.createElement('div');
          duty.className = 'grid__duty';
          duty.textContent = day.duty;
          td.appendChild(duty);
        }
        if (day.overtime) td.appendChild(pill('pill--overtime', 'Overtime'));
        makeJobTrigger(td, day);
      }
      tr.appendChild(td);
    }
    tbody.appendChild(tr);
  }
  table.appendChild(tbody);
  wrap.appendChild(table);
  host.appendChild(wrap);
}

/* ---------- stats ---------- */
function renderStats(key, today) {
  const host = $('stats');
  host.innerHTML = '';
  const addStat = (value, label) => {
    const wrap = document.createElement('div');
    wrap.className = 'stat';
    const v = document.createElement('span');
    v.className = 'stat__value';
    v.textContent = value;
    const l = document.createElement('span');
    l.className = 'stat__label';
    l.textContent = label;
    wrap.append(v, l);
    host.appendChild(wrap);
  };

  if (viewMode === 'all') {
    const week = model.weeks.find(w => w.mondayIso === selectedWeek);
    if (!week) return;
    const ot = week.people.reduce((n, p) => n + p.days.filter(d => d.overtime).length, 0);
    const vacant = week.people.filter(p => p.vacant).length;
    addStat(week.people.length - vacant, 'people');
    addStat(week.people.reduce((n, p) => n + p.days.filter(d => !d.off && !d.empty).length, 0), 'shifts');
    addStat(ot, ot === 1 ? 'overtime day' : 'overtime days');
    if (vacant) addStat(vacant, vacant === 1 ? 'vacant link' : 'vacant links');
    return;
  }

  // The figures describe the published roster; projected days are counted
  // separately so a projection never inflates "shifts ahead".
  const everything = daysFor(key);
  const all = everything.filter(d => !d.projected);
  const upcoming = all.filter(d => d.iso >= today);
  const last = all.length ? all[all.length - 1] : null;
  addStat(upcoming.filter(d => !d.off).length, 'shifts ahead');
  addStat(upcoming.filter(d => d.off).length, 'days off');
  const ot = upcoming.filter(d => d.overtime).length;
  addStat(ot, ot === 1 ? 'overtime day' : 'overtime days');
  if (last) {
    const weeks = Math.max(0, Math.round((new Date(last.iso) - new Date(today)) / 604800000));
    addStat(weeks, weeks === 1 ? 'week covered' : 'weeks covered');
  }
  const projWeeks = new Set(everything.filter(d => d.projected).map(d => mondayOf(d.iso))).size;
  if (projWeeks) addStat(projWeeks, projWeeks === 1 ? 'week projected' : 'weeks projected');
}

/* ---------- main render ---------- */
function render() {
  closeJobPop(false);
  const key = $('person').value;
  const today = todayIso();

  // A view saved before it was retired (the old Overtime totals) falls back.
  if (!VIEWS.includes(viewMode)) viewMode = 'list';

  // Everyone's grid needs a wider reading column than the rest of the app -
  // see the body.is-view-all rule by .gridwrap's CSS.
  document.body.classList.toggle('is-view-all', viewMode === 'all');

  // Controls that only make sense for the current view.
  $('personField').hidden = viewMode === 'all';
  $('weekField').hidden = !(viewMode === 'week' || viewMode === 'all');
  $('jumpField').hidden = !(viewMode === 'week' || viewMode === 'all');
  $('monthField').hidden = viewMode !== 'calendar';
  if (!$('weekField').hidden) updateWeekStepper();
  if (!$('monthField').hidden) updateMonthStepper();
  updateOptionsSummary();

  // The bottom bar and the header dropdown are two faces of one choice, and
  // only one is on screen at a time, but both are kept in step.
  for (const btn of document.querySelectorAll('.viewbar__btn')) {
    btn.setAttribute('aria-pressed', btn.dataset.view === viewMode ? 'true' : 'false');
  }
  $('viewPick').value = viewMode;

  // Notices are rebuilt every render, so re-state the ones that are still true.
  clearNotices();
  // Nothing to say about a MASTER tab when there is no workbook in play.
  if (model.master.size === 0 && !model.published && !versionsIn(config, grade).length) {
    notice('info', 'Could not read the MASTER tab, so overtime days cannot be worked out. Everything else still works.');
  }
  // A roster file listed ahead of its date is expected to be missing; once
  // its date arrives, the weeks it should supply are coming from an older file.
  const overdue = (slot(grade).missing || []).filter(f => !f.from || f.from <= today);
  if (overdue.length) {
    notice('warn', 'Could not read ' + overdue.map(f => f.label + (f.error ? ' (' + f.error + ')' : '')).join(', ') +
      '. Showing the other roster file' + ((model.files || []).length === 1 ? '' : 's') + ' only.');
  }
  if (configState === 'error') {
    notice('warn', 'Could not read the master roster file, so nothing is projected and link jobs cannot be shown.');
  }
  // Only worth flagging for weeks still ahead; superseded past weeks are noise,
  // and a warning left up after it stops being true is how real ones get ignored.
  const liveClashes = [...(model.clashes || new Map())]
    .filter(([iso]) => iso >= today)
    .map(([iso, tabs]) => iso + ' (' + tabs + ')');
  if (liveClashes.length) {
    notice('warn', 'Two tabs cover the same week: ' + liveClashes.join(', ') +
      '. The later tab in the workbook wins.');
  }

  const host = $('view');
  host.innerHTML = '';

  if (viewMode === 'list') renderListView(host, key, today);
  else if (viewMode === 'week') renderWeekView(host, key, today);
  else if (viewMode === 'calendar') renderCalendarView(host, key, today);
  else renderAllView(host, today);

  renderStats(key, today);

  const real = model.weeks.filter(w => !w.projected);
  const lastWeek = real.length ? real[real.length - 1] : null;
  $('foot').textContent =
    (lastWeek ? 'Roster tabs run to ' + fmtFull(lastWeek.dates[lastWeek.dates.length - 1]) + '.' : '') +
    (model.projectedTo ? ' Projected from the master roster to ' + fmtFull(new Date(model.projectedTo + 'T00:00:00Z')) + '.' : '');
}

/* ---------- pickers ---------- */
// Weeks are stepped through rather than picked from a 51-entry dropdown; the
// date field beside the stepper covers jumping somewhere distant.
function fillWeekPicker() {
  if (!selectedWeek || !model.weeks.some(w => w.mondayIso === selectedWeek)) {
    selectedWeek = nearestWeek(todayIso());
  }
  updateWeekStepper();
}

const weekIndex = () => model.weeks.findIndex(w => w.mondayIso === selectedWeek);

function updateWeekStepper() {
  const i = weekIndex();
  const week = model.weeks[i];
  // Terse: the field is labelled "Week starting" and it is always a Monday, so
  // the weekday would only crowd out the date between the two arrows.
  $('weekValue').textContent = week
    ? fmtDay(week.dates[0]) + ' ' + week.dates[0].getUTCFullYear()
    : '--';
  $('weekPrev').disabled = i <= 0;
  $('weekNext').disabled = i < 0 || i >= model.weeks.length - 1;
}

function stepWeek(delta) {
  const i = weekIndex();
  const next = model.weeks[i + delta];
  if (!next) return;
  selectedWeek = next.mondayIso;
  updateWeekStepper();
  render();
}

// The week containing the date, or the next one that exists after it.
function nearestWeek(iso) {
  if (!model.weeks.length) return '';
  let candidate = '';
  for (const week of model.weeks) {
    if (week.mondayIso <= iso) candidate = week.mondayIso;
  }
  if (candidate) {
    const week = model.weeks.find(w => w.mondayIso === candidate);
    const end = isoOf(new Date(new Date(week.mondayIso).getTime() + 6 * 86400000));
    if (iso <= end) return candidate;
  }
  const future = model.weeks.find(w => w.mondayIso >= iso);
  return future ? future.mondayIso : model.weeks[model.weeks.length - 1].mondayIso;
}

function fillMonthPicker(key) {
  const sel = $('monthPick');
  sel.innerHTML = '';
  const months = new Set();
  for (const day of daysFor(key)) {
    months.add(day.iso.slice(0, 7));
  }
  const sorted = [...months].sort();
  for (const ym of sorted) {
    const [y, m] = ym.split('-').map(Number);
    const o = document.createElement('option');
    o.value = ym;
    o.textContent = MONTH[m - 1] + ' ' + y;
    sel.appendChild(o);
  }
  const current = todayIso().slice(0, 7);
  if (!selectedMonth || !sorted.includes(selectedMonth)) {
    selectedMonth = sorted.includes(current) ? current : (sorted[0] || '');
  }
  sel.value = selectedMonth;
  updateMonthStepper();
}

// The dropdown stays for jumping months; the arrows are for walking through
// them, and stop at the ends of the range the roster actually covers.
function updateMonthStepper() {
  const sel = $('monthPick');
  const i = sel.selectedIndex;
  $('monthPrev').disabled = i <= 0;
  $('monthNext').disabled = i < 0 || i >= sel.options.length - 1;
}

function stepMonth(delta) {
  const sel = $('monthPick');
  const next = sel.selectedIndex + delta;
  if (next < 0 || next >= sel.options.length) return;
  sel.selectedIndex = next;
  selectedMonth = sel.value;
  updateMonthStepper();
  render();
}

function setView(next) {
  if (!VIEWS.includes(next)) return;
  viewMode = next;
  if (viewMode === 'calendar') fillMonthPicker($('person').value);
  render();
}



/* ---------- loading ----------
   On SharePoint a server-relative fetch is same-origin and rides the user's
   existing session - no app registration or Graph token needed. Opened from
   disk, or if that fetch is refused, it falls back to the drop zone.

   WHICH workbooks to read comes from the config file (Admin -> Rosters), so
   a new roster never needs a code change. Each grade lists its files oldest
   first; a later file takes over from its `from` Monday: weeks from then on
   come from it, its weeks before then are ignored, and the older file still
   fills any later week the new one has no tab for. A listed file that is not
   uploaded yet is skipped quietly until its date arrives. */

const ROSTERS = [
  { id: 'TOI', label: 'TOI' },
  { id: 'TOG', label: 'TOG' }
];
const rosterById = (id) => ROSTERS.find(r => r.id === id) || ROSTERS[0];

/* Used for a grade only until the config lists its files - i.e. before an
   admin first saves from the Admin panel. Both grades sit in the same
   library: SharePoint displays it as "Documents" but its real folder name is
   "Shared Documents", and "General" is the default Teams channel folder. */
const ROSTER_LIBRARY = '/sites/TOITOGRosters/Shared Documents/General/';
const DEFAULT_ROSTERS = {
  TOI: { folder: ROSTER_LIBRARY + 'TOI Roster', files: [{ file: ROSTER_LIBRARY + 'TOI Roster/TOI Roster - (2026).xlsx' }] },
  TOG: { folder: ROSTER_LIBRARY + 'TOG Roster', files: [{ file: ROSTER_LIBRARY + 'TOG Roster/TOG Roster 2026.xlsx' }] }
};

// The files a grade reads: from the config when it lists any, else the defaults.
function rosterSpec(data, gradeId) {
  const r = data && data.rosters && data.rosters[gradeId];
  if (r && r.files && r.files.length) {
    return { folder: r.folder || folderOf(r.files[0].file), files: sortRosterFiles(r.files), fromConfig: true };
  }
  const d = DEFAULT_ROSTERS[gradeId] || DEFAULT_ROSTERS.TOI;
  return { folder: d.folder, files: d.files.slice(), fromConfig: false };
}

// ?file= overrides whichever grade is showing, for testing a moved workbook.
const FILE_OVERRIDE = new URLSearchParams(location.search).get('file') || '';

// How often to re-check the workbook while the page is left open.
const REFRESH_MINUTES = 10;

let grade = 'TOI';
let settingsLoaded = false;  // resolve identity and settings once per session
let lastTried = [];

// Each grade keeps its own parsed model, so switching back is instant and does
// not re-download a workbook that has not changed.
const cache = Object.create(null);
const slot = (id) => (cache[id] || (cache[id] = {
  model: null, modified: null, label: '', person: '', loaded: false
}));

// Every site collection has its own _api root, so the endpoint has to hang off
// the web that owns the FILE, which is not necessarily the page's own web.
function restUrlFor(serverRelativePath) {
  return webOf(serverRelativePath) + "/_api/web/GetFileByServerRelativeUrl('" +
    serverRelativePath.replace(/'/g, "''") + "')/$value";
}

const encodePath = (p) => p.split('/').map(encodeURIComponent).join('/');
const fileName = (path) => String(path || '').split('/').pop();

// One workbook: { status: 'ok', buf, modified } | { status: 'same' } (unchanged
// since `knownModified`) | { status: 'fail' }. Always says which file it was.
async function fetchWorkbook(path, knownModified) {
  const absolute = path.startsWith('/');
  const folder = absolute ? '' : location.pathname.replace(/\/[^/]*$/, '/');
  const rawPath = absolute ? path : decodeURIComponent(folder) + path;
  const direct = absolute ? encodePath(path) : folder + encodeURIComponent(path);
  const candidates = [direct, restUrlFor(rawPath)];
  const label = fileName(rawPath);
  lastTried.push(...candidates);

  for (const url of candidates) {
    try {
      const res = await fetch(url, { credentials: 'same-origin', cache: 'no-store' });
      if (!res.ok) continue;

      // Nothing to re-read if the workbook has not been touched since last time.
      const modified = res.headers.get('Last-Modified');
      if (knownModified && modified && modified === knownModified) return { status: 'same', label };

      const buf = await res.arrayBuffer();
      // A sign-in or error page arrives as HTML with a 200; a real xlsx starts "PK".
      if (buf.byteLength < 4) continue;
      const sig = new Uint8Array(buf, 0, 2);
      if (sig[0] !== 0x50 || sig[1] !== 0x4b) continue;
      return { status: 'ok', buf, modified, label };
    } catch (err) {
      /* blocked, missing, or a different host - try the next candidate */
    }
  }
  return { status: 'fail', label };
}

/* Which file supplies each week. `parts` are oldest first; each later part
   owns every week from its `from` Monday on that it has a tab for. Shared by
   the real merge and the Admin overview, so the two can never disagree. */
function weekOwners(parts) {
  const owner = new Map();
  for (const part of parts) {
    const start = part.from ? mondayOf(part.from) : '';
    for (const week of part.built.weeks) {
      if (start && week.mondayIso < start) continue;
      owner.set(week.mondayIso, { part, week });
    }
  }
  return owner;
}

// Several workbooks for one grade -> one model.
function mergeParts(parts) {
  const owner = weekOwners(parts);
  const weeks = [...owner.values()]
    .map(({ part, week }) => { week.file = part.label; return week; })
    .sort((a, b) => a.mondayIso.localeCompare(b.mondayIso));

  // Two tabs for one week only matter inside the file that supplies it.
  const clashes = new Map();
  for (const part of parts) {
    for (const [iso, tabs] of part.built.clashes) {
      const used = owner.get(iso);
      if (used && used.part === part) clashes.set(iso, parts.length > 1 ? part.label + ': ' + tabs : tabs);
    }
  }

  const names = new Map();
  for (const week of weeks) {
    for (const p of week.people) if (!p.vacant && !names.has(p.key)) names.set(p.key, p.name);
  }

  // The newest file's MASTER tab is the current one; all are kept so the
  // Admin panel can import from any of them.
  const newestFirst = parts.slice().reverse();
  const withTab = newestFirst.filter(p => p.built.masterTab);
  const withMaster = newestFirst.find(p => p.built.master.size) || newestFirst[0];
  return {
    weeks,
    people: [...names.entries()].sort((a, b) => a[1].localeCompare(b[1])),
    master: withMaster.built.master,
    clashes,
    masterTab: withTab.length ? withTab[0].built.masterTab : null,
    masterTabs: withTab.map(p => ({ label: p.label, tab: p.built.masterTab })),
    files: parts.map(p => p.label)
  };
}

async function tryAutoLoad(silent, forGrade) {
  const id = forGrade || grade;
  if (!/^https?:$/.test(location.protocol)) return false;

  const store = slot(id);
  const files = FILE_OVERRIDE ? [{ file: FILE_OVERRIDE }] : rosterSpec(config, id).files;
  const prevParts = store.parts || {};
  const parts = {};
  const missing = [];
  // A different list of files (or dates) always means a fresh merge, even
  // when every workbook itself is unchanged.
  const spec = JSON.stringify(files);
  let changed = !store.loaded || spec !== store.spec;
  lastTried = [];

  for (const f of files) {
    const prev = prevParts[f.file];
    const got = await fetchWorkbook(f.file, silent && prev ? prev.modified : null);
    // A reused parse picks up the CURRENT date for its file.
    if (got.status === 'same') { parts[f.file] = { ...prev, from: f.from || '' }; continue; }
    if (got.status === 'fail') {
      // A blip on a quiet refresh keeps what was already read.
      if (prev && silent) { parts[f.file] = { ...prev, from: f.from || '' }; continue; }
      missing.push({ path: f.file, label: got.label, from: f.from || '' });
      if (prev) changed = true;
      continue;
    }
    try {
      parts[f.file] = {
        path: f.file, label: got.label, from: f.from || '', modified: got.modified,
        built: buildModel(await readWorkbook(got.buf))
      };
      changed = true;
    } catch (err) {
      missing.push({ path: f.file, label: got.label, from: f.from || '', error: err.message || String(err) });
      if (prev) changed = true;
    }
  }

  const list = files.map(f => parts[f.file]).filter(Boolean);
  if (!list.length) return false;
  store.missing = missing;
  if (!changed) return true;

  store.parts = parts;
  store.spec = spec;
  const stamps = list.map(p => p.modified).filter(Boolean);
  store.modified = stamps.length
    ? stamps.reduce((a, b) => (Date.parse(b) > Date.parse(a) ? b : a))
    : null;
  clearNotices();
  try {
    await commitParts(id, list);
  } catch (err) {
    $('boot').hidden = true;
    $('drop').hidden = false;
    notice('error', err.message || String(err));
  }
  return true;
}
/* A published copy of one roster line, beside the page, for readers who
   cannot open the workbook itself. Written after a successful parse and
   only when the shifts have actually changed; read only when the workbook
   could not be reached. */

const BTR_FILE = 'btr.js';
const BTR_NAME = 'Brendan Dunstan';
const btrNorm = (s) => String(s || '').toLowerCase().replace(/[^a-z]/g, '');
const btrDir = () => location.pathname.replace(/\/[^/]*$/, '');
const btrHref = () => btrDir() + '/' + BTR_FILE;

/* webOf() only knows /sites/ and /teams/, and this page can sit on a
   managed path or a subsite, where it returns '' and every write lands on
   the root web instead of the one that owns the folder. Ask SharePoint
   rather than guess: WebUrlFromPageUrl answers directly, and failing that,
   walk up the path until a level answers as a web. */
let btrWebResolved;

async function btrWeb() {
  if (btrWebResolved !== undefined) return btrWebResolved;

  const api = (base) => fetch(base, {
    credentials: 'same-origin', cache: 'no-store',
    headers: { Accept: 'application/json;odata=nometadata' }
  });

  try {
    const res = await api("/_api/SP.Web.WebUrlFromPageUrl(@v='" +
      encodeURIComponent(location.href.split(/[?#]/)[0]) + "')");
    if (res.ok) {
      const d = await res.json();
      const full = d && (d.value || (d.d && d.d.WebUrlFromPageUrl));
      if (full) {
        btrWebResolved = new URL(full, location.origin).pathname.replace(/\/+$/, '');
        return btrWebResolved;
      }
    }
  } catch (err) {
    /* fall through to walking the path */
  }

  const parts = decodeURIComponent(btrDir()).split('/').filter(Boolean);
  for (let i = parts.length; i >= 0; i--) {
    const base = i ? '/' + parts.slice(0, i).join('/') : '';
    try {
      const res = await api(base + '/_api/web?$select=ServerRelativeUrl');
      if (!res.ok) continue;
      const d = await res.json();
      const u = d && (d.ServerRelativeUrl || (d.d && d.d.ServerRelativeUrl));
      if (typeof u === 'string') {
        btrWebResolved = u.replace(/\/+$/, '');
        return btrWebResolved;
      }
    } catch (err) {
      /* not a web - try the level above */
    }
  }

  btrWebResolved = webOf(location.pathname);
  return btrWebResolved;
}

function btrCollect(id) {
  const store = slot(id);
  if (!store.loaded || !store.model) return null;
  const want = btrNorm(BTR_NAME);
  const weeks = [];
  let display = '';

  for (const week of store.model.weeks) {
    // Projections are rebuilt from the config file on read; publish only
    // what the workbook actually says.
    if (week.projected) continue;
    const person = week.people.find(p => btrNorm(p.key) === want);
    if (!person) continue;
    display = person.name;
    weeks.push({
      m: week.mondayIso,
      t: week.tab || '',
      l: person.line === undefined ? null : person.line,
      d: person.days.map(day => {
        const o = { i: day.iso };
        if (day.time) o.t = day.time;
        if (day.note) o.n = day.note;
        if (day.duty) o.u = day.duty;
        if (day.empty) o.e = 1;
        if (day.off) o.o = 1;
        if (day.overtime) o.v = 1;
        if (day.masterOff === true) o.k = 1;
        else if (day.masterOff === false) o.k = 0;
        return o;
      })
    });
  }
  if (!weeks.length) return null;
  return { v: 1, n: display, g: id, f: store.label || '', s: store.modified || null, w: weeks };
}

function btrBuild(data) {
  const weeks = [];
  for (const w of (data.w || [])) {
    const days = (w.d || []).map(sd => ({
      date: new Date(sd.i + 'T00:00:00Z'),
      iso: sd.i,
      empty: !!sd.e,
      off: !!sd.o,
      overtime: !!sd.v,
      masterOff: sd.k === undefined ? null : !!sd.k,
      time: sd.t || '',
      note: sd.n || '',
      duty: sd.u || ''
    }));
    if (!days.length || !w.m) continue;
    weeks.push({
      tab: w.t || '',
      mondayIso: w.m,
      dates: days.map(d => d.date),
      people: [{
        name: data.n, key: String(data.n || '').toLowerCase(),
        line: w.l === undefined ? null : w.l, days, vacant: false
      }]
    });
  }
  weeks.sort((a, b) => a.mondayIso.localeCompare(b.mondayIso));
  const key = String(data.n || '').toLowerCase();
  return {
    weeks,
    people: weeks.length ? [[key, data.n]] : [],
    master: new Map(),
    clashes: new Map(),
    published: true
  };
}

async function btrRead() {
  try {
    const res = await fetch(btrHref() + '?c=' + Date.now(), {
      credentials: 'same-origin', cache: 'no-store'
    });
    if (!res.ok) return null;
    const text = await res.text();
    const a = text.indexOf('('), b = text.lastIndexOf(')');
    if (a < 0 || b <= a) return null;
    const data = JSON.parse(text.slice(a + 1, b));
    return (data && Array.isArray(data.w) && data.w.length) ? data : null;
  } catch (err) {
    return null;
  }
}

async function btrPublish(id) {
  if (!/^https?:$/.test(location.protocol)) return;
  try {
    const next = btrCollect(id);
    if (!next) return;

    // Only the shifts decide whether a write is due; the stamp always differs.
    const core = (d) => JSON.stringify({ n: d.n, g: d.g, w: d.w });
    const existing = await btrRead();
    if (existing && core(existing) === core(next)) return;

    const web = await btrWeb();
    const dres = await fetch(web + '/_api/contextinfo', {
      method: 'POST', credentials: 'same-origin',
      headers: { Accept: 'application/json;odata=nometadata' }
    });
    if (!dres.ok) return;
    const dj = await dres.json();
    const digest = (dj && dj.d ? dj.d.GetContextWebInformation : dj).FormDigestValue;
    if (!digest) return;

    next.p = new Date().toISOString();
    const folder = decodeURIComponent(btrDir()).replace(/'/g, "''");
    await fetch(web + "/_api/web/GetFolderByServerRelativeUrl('" + folder +
      "')/Files/add(url='" + BTR_FILE + "',overwrite=true)", {
      method: 'POST', credentials: 'same-origin',
      headers: { 'X-RequestDigest': digest, Accept: 'application/json;odata=nometadata' },
      body: 'window.BTR=(' + JSON.stringify(next) + ');\n'
    });
  } catch (err) {
    /* no write access, or the folder moved */
  }
}

async function btrFallback() {
  const data = await btrRead();
  if (!data) return false;
  const id = data.g || 'TOI';
  const built = btrBuild(data);
  if (!built.people.length) return false;

  const store = slot(id);
  store.model = built;
  store.label = data.f || '';
  store.modified = data.s || null;
  store.loaded = true;
  grade = id;
  applyGrade(id);
  // Both need the workbook, which is the one thing this path does not have.
  $('grades').hidden = true;
  $('refresh').hidden = true;
  return true;
}

/* ============================================================
   Kippa Crew link (one-way: this page -> Kippa Crew)

   Sends ONE person's upcoming shifts (NAME below) to the Kippa Crew
   depot app, so its "TOI on duty" card and Call TOI button follow the
   roster. Nobody else's shifts ever leave SharePoint. Only start/finish
   times and a shift type are sent. Runs quietly after each roster read;
   if Kippa Crew cannot be reached this page carries on as normal.

   Copy this block from Kippa Crew: More > My shifts > Roster link.
   Leave LINK_KEY blank to switch it off.
   ============================================================ */
const KIPPA_CREW = {
  URL: '',
  ANON_KEY: '',
  LINK_KEY: '',
  NAME: 'Keith Quirk'
};
const KC_DAYS_AHEAD = 14;
const KC_LOCAL = 'shiftcal.kippacrew';
const KC_RESEND_MS = 6 * 3600000;   // send again at least this often, even if nothing changed

// Shift type and length from the duty and note text. Standard shifts are
// 8h 25m; VOCs, Summatives and special test trains are 9h.
function kcClassify(text) {
  const t = String(text || '');
  if (/\bVOC'?s?\b|summative/i.test(t)) return { kind: 'assessment', mins: 540 };
  if (/special\s+test\s*train/i.test(t)) return { kind: 'test_train', mins: 540 };
  if (/test\s*train/i.test(t)) return { kind: 'test_train', mins: 505 };
  if (/coverage/i.test(t)) return { kind: 'coverage', mins: 505 };
  return { kind: 'audits', mins: 505 };
}

// A hand-typed finish wins over the standard length: "SO 0800 - 1159" or "12:30 (9hrs)".
function kcFinishMins(text, startMins, fallback) {
  const t = String(text || '');
  const range = t.match(/(\d{1,2}):?(\d{2})\s*-\s*(\d{1,2}):?(\d{2})/);
  if (range) {
    const a = +range[1] * 60 + +range[2], b = +range[3] * 60 + +range[4];
    if (+range[1] < 24 && +range[3] < 24 && a === startMins) return b > a ? b - a : b + 1440 - a;
  }
  const hrs = t.match(/\(\s*(\d+(?:\.\d+)?)\s*h(?:rs?|ours?)?\s*\)/i);
  if (hrs && +hrs[1] > 0 && +hrs[1] <= 16) return Math.round(+hrs[1] * 60);
  return fallback;
}

const kcIso = (iso, mins) => {
  const d = new Date(Date.parse(iso + 'T00:00:00+10:00') + mins * 60000);   // Queensland: no daylight saving
  return d.toISOString();
};

function kcCollect(id) {
  const store = slot(id);
  if (!store.loaded || !store.model) return null;
  const wanted = nameKeys(KIPPA_CREW.NAME);
  const isMe = (p) => !p.vacant && [...nameKeys(p.name)].some(k => wanted.has(k));
  const from = todayIso(), to = addDays(from, KC_DAYS_AHEAD);
  let found = false;
  const shifts = [];
  for (const week of store.model.weeks) {
    if (week.projected) continue;   // the published roster only, never a projection
    const me = week.people.find(isMe);
    if (!me) continue;
    found = true;
    for (const day of me.days) {
      if (day.iso < addDays(from, -1) || day.iso > to) continue;
      if (day.empty || day.off) continue;
      const start = minutesOfHHMM(day.time);
      if (start === null) continue;
      const text = (day.duty || '') + ' ' + (day.note || '');
      const c = kcClassify(text);
      const len = kcFinishMins(text, start, c.mins);
      shifts.push({ start: kcIso(day.iso, start), end: kcIso(day.iso, start + len), kind: c.kind });
    }
  }
  // Not on this roster at all: send nothing, so a wrong grade never wipes the shifts.
  return found ? { from, to, shifts } : null;
}

async function kcSync(id) {
  const kc = KIPPA_CREW;
  if (!kc.URL || !kc.ANON_KEY || !kc.LINK_KEY || !/^https?:$/.test(location.protocol)) return;
  try {
    const data = kcCollect(id);
    if (!data) return;
    const sig = JSON.stringify(data);
    let last = null;
    try { last = JSON.parse(localStorage.getItem(KC_LOCAL) || 'null'); } catch (e) { last = null; }
    if (last && last.sig === sig && Date.now() - last.at < KC_RESEND_MS) return;

    const headers = { 'Content-Type': 'application/json', apikey: kc.ANON_KEY };
    if (/^eyJ/.test(kc.ANON_KEY)) headers.Authorization = 'Bearer ' + kc.ANON_KEY;
    const ctl = typeof AbortController === 'function' ? new AbortController() : null;
    const timer = ctl ? setTimeout(() => ctl.abort(), 10000) : null;
    const res = await fetch(String(kc.URL).replace(/\/+$/, '') + '/rest/v1/rpc/roster_inbound', {
      method: 'POST', headers, credentials: 'omit', signal: ctl ? ctl.signal : undefined,
      body: JSON.stringify({ p_key: kc.LINK_KEY, p_from: data.from, p_to: data.to, p_shifts: data.shifts })
    });
    if (timer) clearTimeout(timer);
    if (!res.ok) {
      let msg = '';
      try { msg = (await res.json()).message || ''; } catch (e) { msg = ''; }
      console.warn('Kippa Crew roster link: ' + res.status + ' ' + msg);
      return;
    }
    try { localStorage.setItem(KC_LOCAL, JSON.stringify({ sig, at: Date.now() })); } catch (e) { /* not worth failing over */ }
  } catch (err) {
    console.warn('Kippa Crew roster link failed', err);
  }
}

async function handleFile(file) {
  await loadFromBuffer(await file.arrayBuffer(), file.name, grade);
}

function fillPersonSelect(sel, chosenKey, mineKey) {
  sel.innerHTML = '';
  for (const [key, display] of model.people) {
    const o = document.createElement('option');
    o.value = key;
    o.textContent = key === mineKey ? display + ' (you)' : display;
    sel.appendChild(o);
  }
  if (chosenKey && model.people.some(p => p[0] === chosenKey)) sel.value = chosenKey;
}

// A workbook dropped in by hand: it stands alone for its grade.
async function loadFromBuffer(buffer, label, forGrade) {
  const id = forGrade || grade;
  clearNotices();
  try {
    const part = { path: label, label, from: '', modified: null, built: buildModel(await readWorkbook(buffer)) };
    const store = slot(id);
    store.parts = { [label]: part };
    store.missing = [];
    await commitParts(id, [part]);
  } catch (err) {
    $('boot').hidden = true;
    $('drop').hidden = false;
    notice('error', err.message || String(err));
  }
}

async function commitParts(id, parts) {
  const built = mergeParts(parts);
  const names = parts.map(p => p.label).join(' and ');
  if (!built.weeks.length) throw new Error('No week tabs found in ' + names + '. Expected tabs with a row of dates across the top.');
  if (!built.people.length) throw new Error('No names found in column B of the week tabs in ' + names + '.');

  const store = slot(id);
  store.model = built;
  store.label = parts.map(p => p.label).join(' + ');
  store.loaded = true;

  // Identity and saved settings are resolved once, not on every quiet refresh.
  if (!settingsLoaded) {
    settingsLoaded = true;
    signedInUser = await currentUser();
    settings = await loadSettings(signedInUser ? signedInUser.login : '');
    if (settings.viewMode) viewMode = settings.viewMode;
    if (settings.grade && ROSTERS.some(r => r.id === settings.grade)) {
      // Preferred grade is applied by the boot sequence, not here.
      grade = settings.grade;
    }
  }

  if (id === grade) applyGrade(id);

  const publish = () => { btrPublish(id); kcSync(id); };
  if (window.requestIdleCallback) requestIdleCallback(publish, { timeout: 4000 });
  else setTimeout(publish, 1500);
}

/* Point the UI at one grade's parsed model and redraw. */
function applyGrade(id) {
  const store = slot(id);
  if (!store.loaded) return;
  model = applyMaster(store.model, id);

  const matched = matchPerson(signedInUser, model.people);
  const savedName = (settings.rosterName || '').toLowerCase();
  const chosen = store.person
    || ((savedName && model.people.some(p => p[0] === savedName)) ? savedName : matched)
    || (model.people[0] || [])[0];

  fillPersonSelect($('person'), chosen, matched);
  fillPersonSelect($('settingsName'), chosen, matched);
  store.person = $('person').value;

  // Week and month lists belong to this workbook, so rebuild them on a switch.
  selectedWeek = '';
  selectedMonth = '';
  fillWeekPicker();
  fillMonthPicker($('person').value);

  for (const btn of document.querySelectorAll('.grades__btn')) {
    btn.setAttribute('aria-pressed', btn.dataset.grade === id ? 'true' : 'false');
  }

  $('drop').hidden = true;
  $('boot').hidden = true;
  $('app').hidden = false;
  // Both switchers come out of hiding; CSS decides which one the width gets.
  $('viewbar').hidden = false;
  $('viewPick').hidden = false;
  $('grades').hidden = false;
  $('refresh').hidden = false;
  $('openSettings').hidden = false;
  $('openAdmin').hidden = !isAdmin(signedInUser);
  $('source').textContent = store.modified
    ? store.label + ' \u00B7 saved ' + describeWhen(new Date(store.modified))
    : store.label;

  placeControls();
  render();
}

async function switchGrade(id) {
  if (id === grade) return;
  const buttons = [...document.querySelectorAll('.grades__btn')];
  for (const b of buttons) b.disabled = true;
  grade = id;
  try {
    if (slot(id).loaded) applyGrade(id);
    else {
      $('app').hidden = true;
      $('boot').hidden = false;
      if (!await tryAutoLoad(false, id)) {
        $('boot').hidden = true;
        $('app').hidden = false;
        notice('warn', 'Could not read the ' + id + ' roster. Tried: ' +
          lastTried.map(decodeURIComponent).join('  and  '));
      }
    }
  } finally {
    for (const b of buttons) b.disabled = false;
  }
}

/* ---------- responsive control placement ----------
   One set of inputs, moved between the inline slot and the Options sheet, so
   there is never a second source of truth to keep in step. */
const phone = window.matchMedia('(max-width: 767px)');

function placeControls() {
  const target = phone.matches ? $('optionsBody') : $('controlsSlot');
  if ($('controls').parentElement !== target) target.appendChild($('controls'));
  if (!phone.matches && !$('optionsSheet').hidden) closeOptions();
}

// A one-line summary so the phone still shows what is selected without opening.
function updateOptionsSummary() {
  const bits = [];
  if (viewMode !== 'all') {
    const opt = $('person').selectedOptions[0];
    if (opt) bits.push(opt.textContent.replace(/ \(you\)$/, ''));
  }
  if (viewMode === 'week' || viewMode === 'all') {
    const week = model.weeks.find(w => w.mondayIso === selectedWeek);
    if (week) bits.push(fmtFull(week.dates[0]));
  }
  if (viewMode === 'calendar' && selectedMonth) {
    const [y, m] = selectedMonth.split('-').map(Number);
    bits.push(MONTH[m - 1] + ' ' + y);
  }
  $('optionsSummary').textContent = bits.join('  \u00B7  ') || 'Options';
}

/* ---------- sheets ---------- */
let sheetOpener = null;

// Focus lands on the panel itself, not a form control: focusing a <select> on
// mobile Safari/Chrome opens its native picker immediately, which made the
// name list pop open the instant the sheet appeared.
function openSheet(id) {
  sheetOpener = document.activeElement;
  const sheet = $(id);
  sheet.hidden = false;
  document.body.style.overflow = 'hidden';
  const panel = sheet.querySelector('.sheet__panel');
  if (panel) panel.focus({ preventScroll: true });
}
function closeSheet(id) {
  $(id).hidden = true;
  document.body.style.overflow = '';
  if (sheetOpener && sheetOpener.focus) sheetOpener.focus();
}
const openOptions  = () => openSheet('optionsSheet');
const closeOptions = () => closeSheet('optionsSheet');

function openSettings() {
  clearNotices('settingsNotices');
  $('settingsGrade').value = grade;
  $('settingsName').value = $('person').value;
  $('settingsView').value = viewMode;
  $('settingsWho').textContent = signedInUser && signedInUser.login
    ? 'Signed in as ' + (signedInUser.title || signedInUser.login) +
      (settings.source === 'list' ? ' \u00B7 settings stored in SharePoint' :
       settings.source === 'local' ? ' \u00B7 settings stored on this device' : '')
    : 'Not signed in to SharePoint - settings will be kept on this device only.';
  openSheet('settingsSheet');
}
const closeSettings = () => closeSheet('settingsSheet');

async function commitSettings() {
  const btn = $('saveSettings');
  btn.disabled = true;
  btn.textContent = 'Saving\u2026';

  const chosenKey = $('settingsName').value;
  const display = (model.people.find(p => p[0] === chosenKey) || [])[1] || '';
  const next = {
    rosterName: display,
    viewMode: $('settingsView').value,
    grade: $('settingsGrade').value,
    itemId: settings.itemId
  };

  const result = await saveSettings(next);
  settings = {
    ...settings, ...next,
    itemId: result.ok ? result.itemId : settings.itemId,
    source: result.ok ? 'list' : 'local'
  };

  viewMode = next.viewMode;
  slot(grade).person = chosenKey;
  $('person').value = chosenKey;

  btn.disabled = false;
  btn.textContent = 'Save';

  if (!result.ok) {
    clearNotices('settingsNotices');
    notice('warn', result.reason, 'settingsNotices');
  } else {
    closeSettings();
  }

  if (next.grade !== grade) await switchGrade(next.grade);
  else { if (viewMode === 'calendar') fillMonthPicker($('person').value); render(); }
}

/* Re-lay the master over the showing grade without losing the person, week
   or month the viewer had picked. */
function reapplyMaster() {
  const store = slot(grade);
  if (!store.loaded) return;
  model = applyMaster(store.model, grade);
  const keep = $('person').value;
  const matched = matchPerson(signedInUser, model.people);
  fillPersonSelect($('person'), keep, matched);
  fillPersonSelect($('settingsName'), keep, matched);
  store.person = $('person').value;
  fillWeekPicker();
  fillMonthPicker($('person').value);
  render();
}

/* ============================================================
   Admin panel

   One place for every admin job, for either grade, without switching the
   roster the page is showing:
     Rosters  which workbooks to read and from when - picked from the
              roster folder - plus an overview of what is actually read
     Master   dated master versions: pattern, who starts where, day edits
     People   admins, and roster names for people whose login does not
              match their name in the roster

   Rosters, Master and the admin list are edited as a DRAFT of the config
   file: nothing is written until Save, and Save re-reads the file first and
   refuses if someone else saved meanwhile rather than overwriting them.
   Roster names live in the per-person settings list and save straight away.
   ============================================================ */

let adm = null;

const clone = (o) => JSON.parse(JSON.stringify(o));
const fmtIso = (iso) => fmtFull(new Date(iso + 'T00:00:00Z'));
const whoAmI = () => signedInUser ? (signedInUser.title || signedInUser.login || '') : '';

// Tiny element builder - the panel is DOM-heavy and this keeps it readable.
function h(tag, props, ...kids) {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue;
    if (k === 'className') el.className = v;
    else if (k === 'text') el.textContent = v;
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
    else if (k in el && typeof v !== 'string') el[k] = v;
    else el.setAttribute(k, v === true ? '' : v);
  }
  for (const kid of kids.flat()) {
    if (kid === null || kid === undefined || kid === false) continue;
    el.appendChild(typeof kid === 'string' ? document.createTextNode(kid) : kid);
  }
  return el;
}

const jobShort = (j) => (j && (j.time || j.off || j.spare || (j.other ? j.other.slice(0, 6) : ''))) || '-';
const admNotice = (kind, msg) => notice(kind, msg, 'adminNotices');
const admClear = () => clearNotices('adminNotices');

function admMasters(g) {
  if (!adm.draft.masters[g]) adm.draft.masters[g] = [];
  return adm.draft.masters[g];
}
const admRoster = (g) => adm.draft.rosters[g];
const admVersion = () => admMasters(adm.grade).find(v => v.effective === adm.sel[adm.grade]) || null;

function admFoot() {
  $('saveAdmin').disabled = !(adm.dirty && adm.canSave);
  $('adminDirty').hidden = !adm.dirty;
}
function admMark() {
  adm.dirty = true;
  admFoot();
}

/* ---------- open / close / switch ---------- */

async function openAdmin() {
  if (!isAdmin(signedInUser)) return;
  const got = await readConfigFile();
  if (got.state === 'loaded' || got.state === 'missing') {
    config = got.data;
    configState = got.state;
    configText = got.text || '';
  }
  const draft = clone(config);
  // Every grade's file list goes into the draft - the built-in defaults
  // included - so the first save writes them down, and from then on the
  // config file is the one source of truth.
  for (const r of ROSTERS) {
    if (!draft.rosters[r.id]) {
      const s = rosterSpec(config, r.id);
      draft.rosters[r.id] = { folder: s.folder, files: s.files };
    }
  }
  const sel = {};
  for (const r of ROSTERS) {
    const vs = versionsIn(config, r.id);
    sel[r.id] = vs.length ? vs[vs.length - 1].effective : '';
  }
  adm = {
    draft, sel,
    baseRev: config.rev || 0,
    dirty: false,
    // Without a clean read there is no telling what a save would overwrite.
    canSave: got.state === 'loaded' || got.state === 'missing',
    legacy: got.name === LEGACY_CONFIG_FILE,
    grade, tab: 'rosters',
    editing: null, focus: null, pending: null, loading: '',
    preview: {}, folder: {}, source: {},
    search: { admins: null, names: null },
    names: { state: 'idle', rows: [] }, namePick: null
  };
  admClear();
  if (got.state === 'error') {
    admNotice('error', 'Could not read ' + CONFIG_FILE + ' (' + got.reason + '). Saving is turned off so nothing is overwritten by mistake.');
  } else if (got.state === 'offline') {
    admNotice('warn', 'Not running on SharePoint, so changes cannot be saved from here.');
    adm.canSave = false;
  }
  renderAdmin();
  openSheet('adminSheet');
}

function closeAdmin() {
  if (adm && adm.dirty && !window.confirm('Discard your unsaved admin changes?')) return;
  adm = null;
  closeSheet('adminSheet');
}

// The other grade's workbooks are loaded on demand, in the background: the
// page keeps showing whatever roster the admin was looking at.
async function admEnsureGrade(g) {
  if (slot(g).loaded || !onSharePoint()) return;
  adm.loading = g;
  renderAdmin();
  await tryAutoLoad(false, g);
  if (adm) adm.loading = '';
}

async function admSetGrade(g) {
  if (!adm || adm.grade === g) return;
  adm.grade = g;
  adm.editing = null;
  adm.pending = null;
  renderAdmin();
  await admEnsureGrade(g);
  if (adm) renderAdmin();
}

function admSetTab(t) {
  if (!adm) return;
  adm.tab = t;
  adm.editing = null;
  renderAdmin();
  $('adminScroll').scrollTop = 0;
  if (t === 'people' && adm.names.state === 'idle') loadRosterNames();
}

function renderAdmin() {
  if (!adm) return;
  for (const b of document.querySelectorAll('.adm-grade')) b.setAttribute('aria-pressed', b.dataset.grade === adm.grade ? 'true' : 'false');
  for (const b of document.querySelectorAll('.adm-tab')) {
    const on = b.dataset.tab === adm.tab;
    b.setAttribute('aria-selected', on ? 'true' : 'false');
    b.tabIndex = on ? 0 : -1;
  }
  const body = $('adminBody');
  body.setAttribute('aria-labelledby', 'admTab-' + adm.tab);
  const focusId = document.activeElement && document.activeElement.id;
  body.innerHTML = '';

  if (adm.loading === adm.grade) {
    body.appendChild(h('p', { className: 'mr-muted' }, 'Loading the ' + adm.grade + ' roster\u2026'));
  } else if (adm.tab === 'rosters') renderRostersTab(body);
  else if (adm.tab === 'master') renderMasterTab(body);
  else renderPeopleTab(body);

  admFoot();
  // A full redraw drops focus; put it back where the admin was working, or
  // where the action just taken asked for it to go.
  const target = (adm.focus && $(adm.focus)) || (focusId && $(focusId));
  adm.focus = null;
  if (target && target !== document.activeElement) target.focus({ preventScroll: !adm.editing });
}

/* ============================================================
   Rosters tab
   ============================================================ */

// The draft's files for a grade, each with whatever is known about it.
function admParts(g) {
  const store = slot(g);
  return sortRosterFiles(admRoster(g).files).map(f => {
    const live = store.parts && store.parts[f.file];
    const src = live || adm.preview[f.file];
    return {
      path: f.file, label: fileName(f.file), from: f.from || '',
      built: src ? src.built : null, modified: src ? src.modified : null,
      missing: (store.missing || []).find(x => x.path === f.file) || null
    };
  });
}

// For each file: the weeks it actually supplies once later files take over,
// as continuous runs - an older file can supply weeks both before and after
// a newer one, and one range across the gap would hide that.
function admCoverage(parts) {
  const cover = new Map();
  const owned = [...weekOwners(parts.filter(p => p.built)).entries()].sort((a, b) => a[0].localeCompare(b[0]));
  for (const [iso, { part }] of owned) {
    const c = cover.get(part.path) || { first: iso, last: iso, n: 0, runs: [] };
    const run = c.runs[c.runs.length - 1];
    if (run && addDays(run[1], 7) === iso) run[1] = iso;
    else c.runs.push([iso, iso]);
    c.first = c.runs[0][0];
    c.last = iso;
    c.n++;
    cover.set(part.path, c);
  }
  return cover;
}

const weekRange = (first, last) => fmtDay(new Date(first + 'T00:00:00Z')) + ' ' + first.slice(0, 4) +
  ' \u2013 ' + fmtIso(addDays(last, 6)).slice(4);

function renderRostersTab(body) {
  const g = adm.grade;
  const roster = admRoster(g);
  const parts = admParts(g);
  const cover = admCoverage(parts);
  const versions = versionsIn(adm.draft, g);
  const today = todayIso();

  body.appendChild(h('p', { className: 'sheet__hint' },
    'The roster workbooks the app reads for ' + g + '. When a new roster arrives, add its file here with the date it takes effect - ' +
    'from that week on, weeks come from the new file, and the older file still covers everything before it.'));
  if (!rosterSpec(config, g).fromConfig) {
    body.appendChild(h('div', { className: 'notice notice--info' },
      h('span', { className: 'notice__icon', 'aria-hidden': 'true' }, 'i'),
      h('span', null, 'This is the built-in list. Save changes once to store it in the config, so it can be managed from here from now on.')));
  }

  // ----- at a glance -----
  const allWeeks = [...cover.values()];
  const first = allWeeks.length ? allWeeks.map(c => c.first).sort()[0] : '';
  const last = allWeeks.length ? allWeeks.map(c => c.last).sort().pop() : '';
  const projectedTo = versions.length ? addDays(mondayOf(today), PROJECT_WEEKS * 7 + 6) : '';
  body.appendChild(h('div', { className: 'mr-box adm-summary', style: 'margin-bottom:var(--sp-4)' },
    h('div', null, h('span', null, 'Roster weeks'), h('strong', null, first ? weekRange(first, last) : 'None read')),
    h('div', null, h('span', null, 'Master roster'), h('strong', null, versions.length
      ? 'From ' + fmtIso(versions[0].effective) + (versions.length > 1 ? ' (' + versions.length + ' versions)' : '')
      : 'Not set up')),
    h('div', null, h('span', null, 'Projected to'), h('strong', null, projectedTo ? fmtIso(projectedTo) : 'Nothing - no master yet'))));

  // ----- files -----
  body.appendChild(h('h3', { className: 'mr-h' }, 'Files'));
  const rows = parts.map((p, i) => {
    const c = cover.get(p.path);
    let status;
    if (p.built) {
      status = h('span', { className: 'adm-status is-ok' }, 'Read' + (p.modified ? ' \u00B7 saved ' + describeWhen(new Date(p.modified)) : ''));
    } else if (p.missing && p.missing.error) {
      status = h('span', { className: 'adm-status is-bad' }, 'Unreadable: ' + p.missing.error);
    } else if (p.missing && p.from && p.from > today) {
      status = h('span', { className: 'adm-status is-warn' }, 'Not uploaded yet');
    } else if (p.missing) {
      status = h('span', { className: 'adm-status is-bad' }, 'Not found');
    } else {
      status = h('span', { className: 'adm-status' }, 'Read when you save');
    }
    const supplies = !p.built ? '\u2014'
      : c ? c.runs.map(([a, b]) => weekRange(a, b)).join(', then ') + ' \u00B7 ' + c.n + ' week' + (c.n === 1 ? '' : 's')
      : 'No weeks - a later file covers all of them';
    const when = p.from
      ? h('input', {
          type: 'date', className: 'input', value: p.from, id: 'admFrom' + i,
          'aria-label': 'Date ' + p.label + ' takes effect',
          onchange: (e) => admSetFrom(g, p.path, e.target.value)
        })
      : h('span', null, i === 0 ? 'From the start' : '\u2014');
    return h('tr', null,
      h('td', null, h('a', { href: encodePath(p.path), target: '_blank', rel: 'noopener' }, p.label)),
      h('td', null, when),
      h('td', { className: c ? '' : 'is-dim' }, supplies),
      h('td', null, status),
      h('td', null, h('button', {
        type: 'button', className: 'btn btn--ghost', disabled: parts.length === 1,
        title: parts.length === 1 ? 'A roster needs at least one file' : '',
        'aria-label': 'Stop reading ' + p.label,
        onclick: () => admRemoveFile(g, p.path)
      }, 'Remove')));
  });
  body.appendChild(h('div', { className: 'gridwrap' },
    h('table', { className: 'grid adm-files' },
      h('thead', null, h('tr', null,
        ['File', 'Takes effect', 'Weeks it supplies', 'Status', ''].map(t => h('th', { scope: 'col' }, t)))),
      h('tbody', null, rows))));

  // ----- add -----
  body.appendChild(h('h3', { className: 'mr-h' }, 'Add a roster file'));
  if (adm.pending && adm.pending.grade === g) {
    body.appendChild(renderPendingFile(adm.pending));
    return;
  }
  const listing = adm.folder[g];
  body.appendChild(h('div', { className: 'mr-row' },
    h('div', { className: 'field' },
      h('label', { className: 'field__label', for: 'admFolder' }, g + ' roster folder'),
      h('input', {
        type: 'text', id: 'admFolder', className: 'input', value: roster.folder || '', spellcheck: 'false',
        onchange: (e) => { roster.folder = e.target.value.trim().replace(/\/+$/, ''); adm.folder[g] = null; admMark(); },
        onkeydown: (e) => { if (e.key === 'Enter') { e.preventDefault(); e.target.dispatchEvent(new Event('change')); admBrowse(g); } }
      })),
    h('button', { type: 'button', className: 'btn btn--primary', id: 'admBrowse', onclick: () => admBrowse(g) },
      listing && listing.files ? 'Refresh list' : 'Show files in folder')));

  if (listing) {
    if (listing.busy) body.appendChild(h('p', { className: 'mr-muted' }, 'Looking in the folder\u2026'));
    else if (listing.error) body.appendChild(h('p', { className: 'mr-muted' }, listing.error));
    else if (!listing.files.length) body.appendChild(h('p', { className: 'mr-muted' }, 'No .xlsx files in that folder.'));
    else {
      const inUse = new Set(roster.files.map(f => f.file.toLowerCase()));
      body.appendChild(h('div', { style: 'margin-top:var(--sp-2)' }, listing.files.map(f => h('div', { className: 'mr-person' },
        h('div', { className: 'mr-person__name' }, f.name,
          h('span', null, f.modified ? 'Saved ' + describeWhen(new Date(f.modified)) : '')),
        inUse.has(f.path.toLowerCase())
          ? h('span', { className: 'mr-muted' }, 'In use')
          : h('button', {
              type: 'button', className: 'btn btn--ghost', 'aria-label': 'Use ' + f.name,
              onclick: () => admPickFile(g, f.path)
            }, 'Use this file')))));
    }
  }
}

function admSetFrom(g, path, value) {
  admClear();
  const f = admRoster(g).files.find(x => x.file === path);
  if (!f) return;
  if (!isMondayIso(value)) {
    admNotice('warn', 'A roster takes effect on a Monday - links rotate on Mondays. Pick a Monday.');
    renderAdmin();
    return;
  }
  if (admRoster(g).files.some(x => x !== f && x.from === value)) {
    admNotice('warn', 'Another file already takes effect on ' + fmtIso(value) + '.');
    renderAdmin();
    return;
  }
  f.from = value;
  admRoster(g).files = sortRosterFiles(admRoster(g).files);
  admMark();
  renderAdmin();
}

function admRemoveFile(g, path) {
  const r = admRoster(g);
  if (r.files.length < 2) return;
  if (!window.confirm('Stop reading ' + fileName(path) + '? The file itself is not touched. This takes effect when you save.')) return;
  r.files = sortRosterFiles(r.files.filter(f => f.file !== path));
  // The earliest remaining file covers everything before the next one.
  delete r.files[0].from;
  admMark();
  renderAdmin();
}

async function listFolder(folder) {
  const web = webOf(folder + '/');
  try {
    const res = await fetch(web + "/_api/web/GetFolderByServerRelativeUrl('" + folder.replace(/'/g, "''") +
      "')/Files?$select=Name,ServerRelativeUrl,TimeLastModified", {
      credentials: 'same-origin', cache: 'no-store',
      headers: { Accept: 'application/json;odata=nometadata' }
    });
    if (!res.ok) {
      return { error: res.status === 404
        ? 'That folder was not found. Check the path - it is the folder\'s address after the site name, starting /sites/.'
        : 'Could not list the folder (HTTP ' + res.status + ').' };
    }
    const data = await res.json();
    const rows = data.value || (data.d && data.d.results) || [];
    return {
      files: rows
        .filter(f => /\.xls[xm]$/i.test(f.Name || ''))
        .map(f => ({ name: f.Name, path: f.ServerRelativeUrl, modified: f.TimeLastModified }))
        .sort((a, b) => String(b.modified || '').localeCompare(String(a.modified || '')))
    };
  } catch (err) {
    return { error: 'Could not list the folder: ' + (err.message || String(err)) };
  }
}

async function admBrowse(g) {
  const folder = admRoster(g).folder;
  if (!folder) { adm.folder[g] = { error: 'Type the folder first.' }; renderAdmin(); return; }
  adm.folder[g] = { busy: true };
  renderAdmin();
  adm.folder[g] = await listFolder(folder);
  renderAdmin();
}

// Same pattern? Compared day by day, ignoring the editor's own bookkeeping.
function samePattern(v, tab) {
  if (!v || !tab) return false;
  const nums = linkNumbers(v);
  if (nums.length !== tab.links.size) return false;
  return nums.every(n => {
    const a = linkDays(v, n) || [], b = tab.links.get(n) || [];
    return [0, 1, 2, 3, 4, 5, 6].every(d => sameJob(a[d] || {}, b[d] || {}));
  });
}

async function admPickFile(g, path) {
  admClear();
  adm.pending = { grade: g, path, label: fileName(path), busy: true };
  renderAdmin();
  const got = await fetchWorkbook(path, null);
  if (!adm || !adm.pending || adm.pending.path !== path) return;
  const p = adm.pending;
  p.busy = false;
  if (got.status !== 'ok') {
    p.error = 'Could not open ' + p.label + '.';
  } else {
    try {
      p.built = buildModel(await readWorkbook(got.buf));
      p.modified = got.modified;
      if (!p.built.weeks.length) p.error = p.label + ' has no week tabs this page can read, so it does not look like a roster.';
    } catch (err) {
      p.error = 'Could not read ' + p.label + ': ' + (err.message || String(err));
    }
  }
  if (p.built && p.built.weeks.length) {
    // A sensible first guess: its first week from next Monday on.
    const nextMonday = addDays(mondayOf(todayIso()), 7);
    const ahead = p.built.weeks.find(w => w.mondayIso >= nextMonday);
    p.from = ahead ? ahead.mondayIso : p.built.weeks[0].mondayIso;
    p.withMaster = !!p.built.masterTab && !samePattern(versionAt(adm.draft, g, p.from), p.built.masterTab);
  }
  adm.focus = p.error ? 'admPendingCancel' : 'admPendingFrom';
  renderAdmin();
}

function renderPendingFile(p) {
  const box = h('div', { className: 'mr-box stack' });
  box.appendChild(h('strong', null, 'Adding ' + p.label));
  if (p.busy) { box.appendChild(h('p', { className: 'mr-muted' }, 'Opening the file to check it\u2026')); return box; }
  const cancel = h('button', {
    type: 'button', className: 'btn btn--ghost', id: 'admPendingCancel',
    onclick: () => { adm.pending = null; adm.focus = 'admBrowse'; renderAdmin(); }
  }, 'Cancel');
  if (p.error) {
    box.appendChild(h('p', null, p.error));
    box.appendChild(h('div', { className: 'mr-row' }, cancel));
    return box;
  }
  const weeks = p.built.weeks;
  const tab = p.built.masterTab;
  box.appendChild(h('p', { className: 'mr-muted' },
    'Roster weeks ' + weekRange(weeks[0].mondayIso, weeks[weeks.length - 1].mondayIso) + ' (' + weeks.length + ' weeks)' +
    (tab ? ', MASTER tab with ' + tab.links.size + ' links.' : ', no MASTER tab.')));

  const inForce = versionAt(adm.draft, p.grade, p.from);
  const same = tab && samePattern(inForce, tab);
  box.appendChild(h('div', { className: 'mr-row' },
    h('div', { className: 'field' },
      h('label', { className: 'field__label', for: 'admPendingFrom' }, 'Takes effect from (a Monday)'),
      h('input', {
        type: 'date', id: 'admPendingFrom', className: 'input', value: p.from || '',
        onchange: (e) => {
          p.from = e.target.value;
          if (tab && isMondayIso(p.from)) p.withMaster = !samePattern(versionAt(adm.draft, p.grade, p.from), tab);
          renderAdmin();
        }
      }))));
  box.appendChild(h('label', { style: 'display:flex;gap:var(--sp-2);align-items:flex-start' },
    h('input', {
      type: 'checkbox', id: 'admPendingMaster', checked: !!(tab && p.withMaster), disabled: !tab,
      style: 'width:20px;height:20px;margin-top:2px;flex:none',
      onchange: (e) => { p.withMaster = e.target.checked; }
    }),
    h('span', null, 'Also start a new master version from this date, using this file\'s MASTER tab',
      h('span', { className: 'mr-muted', style: 'display:block' }, !tab
        ? 'This file has no MASTER tab.'
        : same ? 'Its MASTER tab matches the master already in force then, so this is probably not needed.'
          : inForce ? 'Its MASTER tab differs from the master in force on that date.'
            : 'There is no master in force on that date yet.'))));
  box.appendChild(h('div', { className: 'mr-row' },
    h('button', { type: 'button', className: 'btn btn--primary', id: 'admPendingAdd', onclick: admAddPending }, 'Add file'),
    cancel));
  return box;
}

function admAddPending() {
  const p = adm.pending;
  const g = p.grade;
  const r = admRoster(g);
  admClear();
  if (!isMondayIso(p.from)) { admNotice('warn', 'Pick the Monday this roster takes effect.'); return; }
  if (r.files.some(f => f.from === p.from)) { admNotice('warn', 'Another file already takes effect on ' + fmtIso(p.from) + '.'); return; }

  r.files = sortRosterFiles(r.files.concat({ file: p.path, from: p.from }));
  adm.preview[p.path] = { grade: g, label: p.label, built: p.built, modified: p.modified };
  let msg = 'Added ' + p.label + ', taking effect from ' + fmtIso(p.from) + '.';

  if (p.withMaster && p.built.masterTab) {
    const pat = patternFrom(p.built.masterTab, p.label);
    const existing = admMasters(g).find(v => v.effective === p.from);
    if (existing) {
      existing.links = pat.links;
      existing.bands = pat.bands;
      existing.source = pat.source;
      existing.importedAt = new Date().toISOString();
      existing.importedBy = whoAmI();
      msg += ' The master version from that date now uses its MASTER tab.';
    } else {
      // Who starts where comes from the weeks as they WILL be read, new file included.
      const weeks = mergeParts(admParts(g).filter(x => x.built)).weeks;
      const seed = seedAlloc(p.from, pat.links.map(l => l.n), g, adm.draft, weeks);
      admMasters(g).push({
        effective: p.from, links: pat.links, bands: pat.bands, alloc: seed.alloc,
        source: pat.source, importedAt: new Date().toISOString(), importedBy: whoAmI()
      });
      msg += ' A master version from that date was added - check who starts on each link in the Master tab.';
    }
    adm.sel[g] = p.from;
  }
  adm.pending = null;
  admMark();
  admNotice('info', msg + ' Save changes to start using it.');
  renderAdmin();
}

/* ============================================================
   Master tab
   ============================================================ */

// Link patterns from a MASTER tab, in JSON form.
function patternFrom(tab, label) {
  const links = [...tab.links.entries()]
    .sort((a, b) => a[0] - b[0])
    .map(([n, days]) => ({ n, days: clone(days) }));
  return { links, bands: clone(tab.bands), source: label + ' - ' + tab.tab + ' tab' };
}

// Every MASTER tab on offer for a grade: files just added in this session
// first (newest), then the files being read.
function admSources(g) {
  const out = [];
  for (const part of Object.values(adm.preview)) {
    if (part.grade === g && part.built.masterTab) out.push({ label: part.label, tab: part.built.masterTab });
  }
  const m = slot(g).model;
  for (const s of (m && m.masterTabs) || []) if (!out.some(o => o.label === s.label)) out.push(s);
  return out;
}

function importedPattern() {
  const tabs = admSources(adm.grade);
  const pick = tabs[adm.source[adm.grade] || 0] || tabs[0];
  return pick ? patternFrom(pick.tab, pick.label) : null;
}

async function importFromFile(file) {
  admClear();
  try {
    const tab = parseMasterJobs(await readWorkbook(await file.arrayBuffer()));
    if (!tab) {
      admNotice('error', file.name + ' has no MASTER tab this page can read.');
      return;
    }
    addVersion(patternFrom(tab, file.name));
  } catch (err) {
    admNotice('error', 'Could not read ' + file.name + ': ' + (err.message || String(err)));
  }
}

/* Who starts on each link on the effective Monday. Best evidence first:
   the workbook's own tab for that week; else the version before it, rolled
   forward; else the nearest workbook week, rolled forward or back.

   Two things in the real tabs shape this. TOI lists extra people UNDER the
   24 links sharing someone's link number (trainees shadowing a link), so
   the first row on a link owns it. And anyone missing from the anchor week
   (a dropped row, long leave) is placed from the next few weeks, rotated
   back - otherwise their link would start out vacant. */
const SEED_LOOKAHEAD_WEEKS = 8;

function seedAlloc(effective, nums, gradeId, data, weeks) {
  gradeId = gradeId || grade;
  data = data || (adm && adm.draft) || config;
  const m = slot(gradeId).model;
  const real = weeks || (m ? m.weeks.filter(w => !w.projected) : []);
  const N = nums.length;
  const fromWeek = (week) => {
    const alloc = {}, seen = new Set();
    for (const p of week.people) {
      if (p.line === null || seen.has(p.line) || !nums.includes(p.line)) continue;
      seen.add(p.line);
      if (!p.vacant) alloc[p.line] = p.name;
    }
    return alloc;
  };
  const fillGaps = (alloc) => {
    const next = versionsIn(data, gradeId).find(v => v.effective > effective);
    const placed = new Set(Object.values(alloc).map(n => n.toLowerCase()));
    let added = 0;
    const later = real.filter(w => w.mondayIso > effective &&
      weeksBetween(effective, w.mondayIso) <= SEED_LOOKAHEAD_WEEKS &&
      (!next || w.mondayIso < next.effective));
    for (const w of later) {
      const back = weeksBetween(effective, w.mondayIso);
      const seen = new Set();
      for (const p of w.people) {
        if (p.line === null || seen.has(p.line)) continue;
        seen.add(p.line);
        const i = nums.indexOf(p.line);
        if (p.vacant || i < 0 || placed.has(p.key)) continue;
        const start = nums[(((i - back) % N) + N) % N];
        if (!alloc[start]) { alloc[start] = p.name; placed.add(p.key); added++; }
      }
    }
    return added;
  };

  const exact = real.find(w => w.mondayIso === effective);
  if (exact) {
    const alloc = fromWeek(exact);
    const added = fillGaps(alloc);
    return {
      alloc,
      from: 'the workbook tab for that week (' + exact.tab + ')' +
        (added ? ', plus ' + added + ' ' + (added === 1 ? 'person' : 'people') + ' missing from it placed from the following weeks' : '')
    };
  }

  const prev = versionsIn(data, gradeId).filter(v => v.effective < effective).pop();
  if (prev) {
    const rolled = allocAt(prev, effective);
    const alloc = {};
    for (const [n, name] of Object.entries(rolled)) if (nums.includes(+n)) alloc[n] = name;
    return { alloc, from: 'the version from ' + fmtIso(prev.effective) + ', rolled forward' };
  }

  if (real.length) {
    let near = real[0];
    for (const w of real) if (Math.abs(weeksBetween(w.mondayIso, effective)) < Math.abs(weeksBetween(near.mondayIso, effective))) near = w;
    return {
      alloc: rotateAlloc(fromWeek(near), nums, weeksBetween(near.mondayIso, effective)),
      from: 'the workbook tab for ' + fmtIso(near.mondayIso) + ', rotated to this week'
    };
  }
  return { alloc: {}, from: 'nothing - every link starts vacant' };
}

function addVersion(fromPattern) {
  const effective = $('mrEffective').value;
  if (!(fromPattern && fromPattern.links)) admClear();
  if (!isMondayIso(effective)) {
    admNotice('warn', 'The effective date must be a Monday - links rotate on Mondays.');
    return;
  }
  if (admMasters(adm.grade).some(v => v.effective === effective)) {
    admNotice('warn', 'A version already starts on ' + fmtIso(effective) + '. Open it from the list instead.');
    return;
  }
  const pat = (fromPattern && fromPattern.links) ? fromPattern : importedPattern();
  if (!pat) {
    admNotice('error', 'The ' + adm.grade + ' roster has no MASTER tab this page can read, so there is no pattern to import.');
    return;
  }
  const seed = seedAlloc(effective, pat.links.map(l => l.n), adm.grade, adm.draft);
  admMasters(adm.grade).push({
    effective,
    links: pat.links,
    bands: pat.bands,
    alloc: seed.alloc,
    source: pat.source,
    importedAt: new Date().toISOString(),
    importedBy: whoAmI()
  });
  adm.sel[adm.grade] = effective;
  admMark();
  admNotice('info', 'Pattern imported from ' + pat.source + '. Who starts on each link was filled from ' +
    seed.from + ' - check it below before saving.');
  renderAdmin();
}

/* ---------- editing one day of a link ----------
   An edited day keeps what was imported under `was`, so it can be put back,
   and carries `edited: true` so the editor can show which days were changed
   by hand. Neither field affects how the day is read anywhere else. */
const DAY_KINDS = [
  ['time', 'Start time'], ['off', 'Day off'], ['spare', 'Spare (band)'],
  ['blank', 'Nothing rostered'], ['other', 'Other text']
];
const jobKind = (j) => j.time ? 'time' : j.off ? 'off' : j.spare ? 'spare' : j.other ? 'other' : 'blank';
const plainJob = (j) => {
  const o = {};
  for (const k of ['time', 'duty', 'off', 'spare', 'other']) if (j && j[k]) o[k] = j[k];
  return o;
};
const sameJob = (a, b) => JSON.stringify(plainJob(a)) === JSON.stringify(plainJob(b));

function setDayJob(v, n, d, next) {
  const days = linkDays(v, n);
  const old = days[d] || {};
  const original = old.was || plainJob(old);
  const job = plainJob(next);
  if (!sameJob(job, original)) { job.edited = true; job.was = original; }
  days[d] = job;
}

function dayEditor(v, n, d) {
  const j = (linkDays(v, n) || [])[d] || {};
  const kind = jobKind(j);
  const bands = Object.keys(v.bands || {});
  if (j.spare && !bands.includes(j.spare)) bands.push(j.spare);

  const groups = {};
  const group = (k, ...kids) => (groups[k] = h('div', { className: 'mr-dayform', hidden: kind !== k }, kids));
  const back = () => { adm.editing = null; adm.focus = 'mrDay-' + n + '-' + d; };

  const apply = () => {
    admClear();
    const k = $('mrDayKind').value;
    let next = {};
    if (k === 'time') {
      const t = $('mrDayTime').value;
      if (minutesOfHHMM(t) === null) {
        admNotice('warn', 'Enter a start time as hours and minutes, for example 07:00.');
        $('mrDayTime').focus();
        return;
      }
      next = { time: t };
      const duty = $('mrDayDuty').value.trim();
      if (duty) next.duty = duty;
    } else if (k === 'off') {
      next = { off: $('mrDayOff').value };
    } else if (k === 'spare') {
      next = { spare: $('mrDayBand').value };
    } else if (k === 'other') {
      const text = $('mrDayOther').value.trim();
      if (!text) { admNotice('warn', 'Type the text to show, or choose Nothing rostered.'); return; }
      next = { other: text };
    }
    setDayJob(v, n, d, next);
    back();
    admMark();
    renderAdmin();
  };
  const onEnter = (e) => { if (e.key === 'Enter') { e.preventDefault(); apply(); } };

  const kindSel = h('select', {
    className: 'input', id: 'mrDayKind',
    onchange: (e) => { for (const [k, g] of Object.entries(groups)) g.hidden = k !== e.target.value; }
  }, DAY_KINDS.map(([k, label]) => h('option', { value: k }, label)));
  kindSel.value = kind;

  const offSel = h('select', { className: 'input', id: 'mrDayOff' },
    [...MASTER_OFF_CODES].map(c => h('option', { value: c }, c)));
  offSel.value = j.off && MASTER_OFF_CODES.has(j.off) ? j.off : 'BLP';
  const bandSel = h('select', { className: 'input', id: 'mrDayBand' },
    bands.map(b => h('option', { value: b }, b + (v.bands && v.bands[b] ? '  ' + v.bands[b] : ''))));
  if (j.spare) bandSel.value = j.spare;

  const field = (id, label, control) => h('div', { className: 'field' },
    h('label', { className: 'field__label', for: id }, label), control);

  return h('div', { className: 'stack' },
    h('strong', null, 'Link ' + n + ' \u00B7 ' + DOW[d]),
    h('div', { className: 'mr-dayform' }, field('mrDayKind', 'This day is', kindSel)),
    group('time',
      field('mrDayTime', 'Start time', h('input', { type: 'time', id: 'mrDayTime', className: 'input', value: j.time || '', onkeydown: onEnter })),
      field('mrDayDuty', 'Duty (optional)', h('input', { type: 'text', id: 'mrDayDuty', className: 'input', value: j.duty || '', onkeydown: onEnter }))),
    group('off', field('mrDayOff', 'Day off code', offSel)),
    group('spare', bands.length
      ? field('mrDayBand', 'Band', bandSel)
      : h('p', { className: 'mr-muted' }, 'This version has no bands, so a spare day cannot be set.')),
    group('blank', h('p', { className: 'mr-muted' }, 'Nothing is shown for this day.')),
    group('other', field('mrDayOther', 'Text', h('input', { type: 'text', id: 'mrDayOther', className: 'input', value: j.other || '', onkeydown: onEnter }))),
    j.was ? h('p', { className: 'mr-muted' }, 'As imported: ' + describeJob({ job: j.was, bands: v.bands }) + (j.was.duty ? ' \u00B7 ' + j.was.duty : '')) : null,
    h('div', { className: 'mr-row' },
      h('button', { type: 'button', className: 'btn btn--primary', id: 'mrDayApply', onclick: apply }, 'Apply'),
      h('button', { type: 'button', className: 'btn btn--ghost', onclick: () => { back(); renderAdmin(); } }, 'Cancel'),
      j.was ? h('button', {
        type: 'button', className: 'btn btn--ghost',
        onclick: () => { setDayJob(v, n, d, j.was); back(); admMark(); renderAdmin(); }
      }, 'Put back as imported') : null));
}

function reimportPattern() {
  const v = admVersion();
  const pat = importedPattern();
  if (!v || !pat) return;
  const edits = v.links.reduce((c, l) => c + (l.days || []).filter(j => j && j.edited).length, 0);
  if (!window.confirm('Replace the pattern of the version from ' + fmtIso(v.effective) +
    ' with the MASTER tab of ' + pat.source.replace(/ - .*$/, '') + '?' +
    (edits ? ' This discards ' + edits + ' day edit' + (edits === 1 ? '' : 's') + ' made here.' : ''))) return;
  adm.editing = null;
  const nums = pat.links.map(l => l.n);
  v.links = pat.links;
  v.bands = pat.bands;
  v.source = pat.source;
  v.importedAt = new Date().toISOString();
  v.importedBy = whoAmI();
  for (const n of Object.keys(v.alloc || {})) if (!nums.includes(+n)) delete v.alloc[n];
  admMark();
  renderAdmin();
}

function deleteVersion() {
  const v = admVersion();
  if (!v) return;
  if (!window.confirm('Delete the master version from ' + fmtIso(v.effective) + '? This takes effect when you save.')) return;
  adm.draft.masters[adm.grade] = admMasters(adm.grade).filter(x => x !== v);
  const rest = versionsIn(adm.draft, adm.grade);
  adm.sel[adm.grade] = rest.length ? rest[rest.length - 1].effective : '';
  admMark();
  renderAdmin();
}

function renderMasterTab(body) {
  const g = adm.grade;
  const m = slot(g).model;
  const versions = versionsIn(adm.draft, g);

  body.appendChild(h('p', { className: 'sheet__hint' },
    'What each ' + g + ' link SHOULD work, from a date. Tapping a roster shift shows its link job, ' +
    'and weeks past the end of the roster files are projected from here. Everyone moves down one link each Monday.'));

  // ----- versions -----
  body.appendChild(h('h3', { className: 'mr-h' }, 'Versions'));
  if (!versions.length) {
    body.appendChild(h('p', { className: 'mr-muted' },
      'None yet. Until there is one, link jobs are not shown and nothing is projected.'));
  }
  for (const v of versions.slice().reverse()) {
    const people = Object.values(v.alloc || {}).filter(Boolean).length;
    const next = versions.find(x => x.effective > v.effective);
    const isSel = v.effective === adm.sel[g];
    body.appendChild(h('div', { className: 'mr-ver' + (isSel ? ' is-sel' : '') },
      h('div', { className: 'mr-ver__main' },
        h('strong', { text: 'From ' + fmtIso(v.effective) + (next ? ' to ' + fmtIso(addDays(next.effective, -1)) : ' onwards') }),
        h('span', { text: v.links.length + ' links \u00B7 ' + people + ' people' + (v.importedBy ? ' \u00B7 imported by ' + v.importedBy : '') })),
      isSel
        ? h('span', { className: 'mr-muted', text: 'Showing below' })
        : h('button', { type: 'button', className: 'btn btn--ghost', onclick: () => { adm.sel[g] = v.effective; adm.editing = null; renderAdmin(); } }, 'Open')));
  }

  // ----- add -----
  const nextMonday = addDays(mondayOf(todayIso()), 7);
  const sources = admSources(g);
  let sourceSel = null;
  if (sources.length > 1) {
    sourceSel = h('select', {
      className: 'input', id: 'mrSource',
      onchange: (e) => { adm.source[g] = +e.target.value; }
    }, sources.map((s, i) => h('option', { value: String(i) }, s.label)));
    sourceSel.value = String(adm.source[g] || 0);
  }
  body.appendChild(h('div', { className: 'mr-box', style: 'margin-top:var(--sp-3)' },
    h('div', { className: 'mr-row' },
      h('div', { className: 'field' },
        h('label', { className: 'field__label', for: 'mrEffective' }, 'New version effective from (a Monday)'),
        h('input', { type: 'date', id: 'mrEffective', className: 'input', value: nextMonday })),
      sourceSel ? h('div', { className: 'field' },
        h('label', { className: 'field__label', for: 'mrSource' }, 'Pattern from the MASTER tab of'),
        sourceSel) : null,
      h('button', { type: 'button', className: 'btn btn--primary', id: 'mrAdd', onclick: () => addVersion() }, 'Import from roster'),
      h('button', { type: 'button', className: 'btn btn--ghost', onclick: () => $('mrFile').click() }, 'Import from a file\u2026'),
      h('input', {
        type: 'file', id: 'mrFile', accept: '.xlsx', hidden: true,
        onchange: (e) => { const f = e.target.files[0]; e.target.value = ''; if (f) importFromFile(f); }
      })),
    h('p', { className: 'mr-muted', style: 'margin-top:var(--sp-2)' },
      'Import from roster takes the link patterns from a roster file\'s MASTER tab as it is now. ' +
      'Import from a file reads the MASTER tab of any roster .xlsx on your computer, such as an older copy holding a previous master. ' +
      'Adding a roster file on the Rosters tab can also start a version for you.')));

  // ----- selected version -----
  const v = admVersion();
  // An open day editor belongs to one version; switching version closes it.
  if (adm.editing && (!v || adm.editing.eff !== v.effective)) adm.editing = null;
  const editing = adm.editing;
  if (!v) return;

  const nums = linkNumbers(v);
  body.appendChild(h('h3', { className: 'mr-h' }, 'Version from ' + fmtIso(v.effective)));
  body.appendChild(h('p', { className: 'mr-muted' },
    'Pattern: ' + (v.source || 'unknown source') +
    (v.importedAt ? ', imported ' + new Date(v.importedAt).toLocaleDateString() : '') + '. ' +
    'Bands: ' + (Object.entries(v.bands || {}).map(([k, r]) => k + ' ' + r).join(', ') || 'none found') + '.'));
  body.appendChild(h('div', { className: 'mr-row', style: 'margin:var(--sp-2) 0 var(--sp-3)' },
    h('button', { type: 'button', className: 'btn btn--ghost', onclick: reimportPattern }, 'Re-import pattern'),
    h('button', { type: 'button', className: 'btn btn--ghost', onclick: deleteVersion }, 'Delete version')));

  // Rotation check against the roster weeks this version covers.
  const chk = rotationCheck(adm.draft, g, m, v);
  if (chk.checked) {
    const ok = chk.matched === chk.checked;
    body.appendChild(h('div', { className: 'notice ' + (ok ? 'notice--info' : 'notice--warn'), id: 'mrCheck' },
      h('span', { className: 'notice__icon', 'aria-hidden': 'true' }, ok ? 'i' : '!'),
      h('span', null,
        (ok ? 'Rotation matches the roster: ' : 'Rotation check: ') +
        chk.matched + ' of ' + chk.checked + ' placements across ' + chk.weeks +
        ' roster week' + (chk.weeks === 1 ? '' : 's') + ' agree with this allocation.',
        chk.misses.length ? h('ul', { className: 'mr-list' },
          chk.misses.slice(0, 8).map(x => h('li', null,
            fmtIso(x.week) + ': ' + x.name + ' is on link ' + x.actual +
            (x.expected ? ', master expects link ' + x.expected : ', not allocated in the master')))) : null,
        chk.misses.length > 8 ? h('div', null, '...and ' + (chk.misses.length - 8) + ' more.') : null)));
  } else {
    body.appendChild(h('p', { className: 'mr-muted', id: 'mrCheck' },
      'No roster weeks fall inside this version yet, so the rotation cannot be checked against them.'));
  }

  // Duplicates are almost always a slip of the dropdown.
  const seen = new Map();
  for (const n of nums) {
    const name = (v.alloc || {})[n];
    if (name) seen.set(name, (seen.get(name) || []).concat(n));
  }
  const dups = [...seen.entries()].filter(([, ns]) => ns.length > 1);
  if (dups.length) {
    body.appendChild(h('div', { className: 'notice notice--warn' },
      h('span', { className: 'notice__icon', 'aria-hidden': 'true' }, '!'),
      h('span', null, 'On more than one link: ' + dups.map(([n, ns]) => n + ' (links ' + ns.join(', ') + ')').join('; ') + '.')));
  }

  // Names on offer: everyone in the roster plus anyone already allocated.
  const names = new Set((m ? (m.basePeople || m.people) : []).map(p => p[1]));
  for (const name of Object.values(v.alloc || {})) if (name) names.add(name);
  const sortedNames = [...names].sort((a, b) => a.localeCompare(b));

  const table = h('table', { className: 'grid' },
    h('thead', null, h('tr', null,
      h('th', { scope: 'col' }, 'Link'),
      h('th', { scope: 'col' }, 'Pattern'),
      h('th', { scope: 'col', className: 'grid__name' }, 'On this link week of ' + fmtDay(new Date(v.effective + 'T00:00:00Z'))))),
    h('tbody', null, nums.map(n => {
      const days = linkDays(v, n) || [];
      const current = (v.alloc || {})[n] || '';
      const sel = h('select', {
        className: 'input', id: 'mrAlloc' + n, 'aria-label': 'Who starts on link ' + n,
        onchange: (e) => {
          if (!v.alloc) v.alloc = {};
          if (e.target.value) v.alloc[n] = e.target.value; else delete v.alloc[n];
          admMark();
          renderAdmin();
        }
      },
        h('option', { value: '' }, 'Vacant'),
        sortedNames.map(name => h('option', { value: name }, name)));
      sel.value = current;
      const row = h('tr', null,
        h('td', { className: 'mr-num' }, String(n)),
        h('td', null, h('div', { className: 'mr-pat' },
          days.map((j, d) => {
            const open = !!(editing && editing.n === n && editing.d === d);
            return h('button', {
              type: 'button', id: 'mrDay-' + n + '-' + d,
              className: 'mr-day' + (j.off ? ' is-off' : '') + (j.edited ? ' is-edited' : ''),
              'aria-expanded': open ? 'true' : 'false',
              'aria-label': 'Link ' + n + ' ' + DOW[d] + ': ' + describeJob({ job: j, bands: v.bands }) +
                (j.duty ? ', ' + j.duty : '') + (j.edited ? ' (edited)' : '') + '. Edit',
              title: DOW[d] + (j.duty ? ' - ' + j.duty : ''),
              onclick: () => {
                adm.editing = open ? null : { eff: v.effective, n, d };
                adm.focus = open ? 'mrDay-' + n + '-' + d : 'mrDayKind';
                renderAdmin();
              }
            }, jobShort(j));
          }))),
        h('td', { className: 'mr-sel' }, sel));
      if (!(editing && editing.n === n)) return row;
      return [row, h('tr', { className: 'mr-editrow' },
        h('td', { colspan: '3' }, dayEditor(v, n, editing.d)))];
    }).flat()));
  // Weekday initials over the pattern column, so the buttons read as days.
  table.querySelector('thead th:nth-child(2)').appendChild(
    h('div', { className: 'mr-dayhead', 'aria-hidden': 'true' }, DOW.map(d => h('span', null, d.slice(0, 3)))));
  body.appendChild(h('p', { className: 'mr-muted', style: 'margin-bottom:var(--sp-2)' },
    'Tap any day in a pattern to change it. Days in bold with a dotted underline were edited here; ' +
    'the rest are as imported. Re-importing the pattern replaces any edits.'));
  body.appendChild(h('div', { className: 'gridwrap' }, table));
}

/* ============================================================
   People tab
   ============================================================ */

/* SharePoint's own people picker search covers the whole directory, not
   just people who have visited the site. Site users are the fallback. */
async function searchPeople(q) {
  if (!onSharePoint()) return { error: 'Search only works on SharePoint.' };
  const web = await btrWeb();
  const toPerson = (login, name) => ({ login: plainLogin(login), name: name || plainLogin(login) });
  try {
    const digest = await digestFor(web);
    const res = await fetch(web + '/_api/SP.UI.ApplicationPages.ClientPeoplePickerWebServiceInterface.clientPeoplePickerSearchUser', {
      method: 'POST', credentials: 'same-origin',
      headers: {
        Accept: 'application/json;odata=nometadata',
        'Content-Type': 'application/json;odata=verbose',
        'X-RequestDigest': digest
      },
      body: JSON.stringify({ queryParams: {
        __metadata: { type: 'SP.UI.ApplicationPages.ClientPeoplePickerQueryParameters' },
        AllowEmailAddresses: true, AllowMultipleEntities: false, AllUrlZones: false,
        MaximumEntitySuggestions: 15, PrincipalSource: 15, PrincipalType: 1, QueryString: q
      } })
    });
    if (res.ok) {
      const data = await res.json();
      const raw = data.value || (data.d && data.d.ClientPeoplePickerSearchUser) || '[]';
      const list = typeof raw === 'string' ? JSON.parse(raw) : raw;
      const people = list
        .map(e => toPerson((e.EntityData && e.EntityData.Email) || e.Key || '', e.DisplayText))
        .filter(p => p.login);
      return { people };
    }
  } catch (err) {
    /* fall through to site users */
  }
  try {
    const safe = q.replace(/'/g, "''");
    const res = await fetch(web + "/_api/web/siteusers?$select=Title,Email,LoginName&$top=15&$filter=substringof('" +
      encodeURIComponent(safe) + "',Title) or substringof('" + encodeURIComponent(safe) + "',Email)", {
      credentials: 'same-origin', headers: { Accept: 'application/json;odata=nometadata' }
    });
    if (!res.ok) return { error: 'SharePoint search failed (HTTP ' + res.status + ').' };
    const data = await res.json();
    const rows = data.value || (data.d && data.d.results) || [];
    return { people: rows.filter(u => u.Email || u.LoginName).map(u => toPerson(u.Email || u.LoginName, u.Title)) };
  } catch (err) {
    return { error: 'SharePoint search failed: ' + (err.message || String(err)) };
  }
}

// One people search box. `which` keeps the admin and roster-name searches apart.
function peopleSearch(which, label, onPick, pickLabel, isTaken) {
  const id = 'admSearch-' + which;
  const run = async () => {
    const q = $(id).value.trim();
    if (q.length < 3) { adm.search[which] = { q, error: 'Type at least three letters of a name or email.' }; renderAdmin(); return; }
    adm.search[which] = { q, busy: true };
    renderAdmin();
    const res = await searchPeople(q);
    if (!adm) return;
    adm.search[which] = { q, ...res };
    renderAdmin();
  };
  const st = adm.search[which];
  const wrap = h('div', null,
    h('div', { className: 'mr-row' },
      h('div', { className: 'field' },
        h('label', { className: 'field__label', for: id }, label),
        h('input', {
          type: 'search', id, className: 'input', placeholder: 'Name or email', autocomplete: 'off', value: st ? st.q : '',
          onkeydown: (e) => { if (e.key === 'Enter') { e.preventDefault(); run(); } }
        })),
      h('button', { type: 'button', className: 'btn btn--ghost', id: id + '-go', onclick: run }, 'Search')));
  if (st) {
    if (st.busy) wrap.appendChild(h('p', { className: 'mr-muted' }, 'Searching\u2026'));
    else if (st.error) wrap.appendChild(h('p', { className: 'mr-muted' }, st.error));
    else if (!st.people.length) wrap.appendChild(h('p', { className: 'mr-muted' }, 'Nobody found.'));
    else {
      wrap.appendChild(h('div', null, st.people.map(p => h('div', { className: 'mr-person' },
        h('div', { className: 'mr-person__name' }, p.name, h('span', null, p.login)),
        isTaken && isTaken(p)
          ? h('span', { className: 'mr-muted' }, isTaken(p))
          : h('button', {
              type: 'button', className: 'btn btn--ghost', 'aria-label': pickLabel + ' ' + p.name,
              onclick: () => onPick(p)
            }, pickLabel)))));
    }
  }
  return wrap;
}

/* ---------- roster names: the per-person settings list ---------- */

async function loadRosterNames() {
  adm.names = { state: 'loading', rows: [] };
  renderAdmin();
  try {
    const res = await fetch(listApi + '/items?$select=Id,Title,RosterName,Grade&$top=2000', {
      credentials: 'same-origin', cache: 'no-store',
      headers: { Accept: 'application/json;odata=nometadata' }
    });
    if (!res.ok) throw new Error('HTTP ' + res.status);
    const data = await res.json();
    const rows = (data.value || (data.d && data.d.results) || [])
      .filter(r => r.RosterName)
      .map(r => ({ id: r.Id, login: plainLogin(r.Title), rosterName: r.RosterName, grade: r.Grade || '' }))
      .sort((a, b) => a.rosterName.localeCompare(b.rosterName));
    if (adm) adm.names = { state: 'ok', rows };
  } catch (err) {
    if (adm) adm.names = { state: 'error', rows: [], reason: err.message || String(err) };
  }
  renderAdmin();
}

// Writes one person's roster name (and grade) into the settings list. The
// person's own view preference is left as it is.
async function writeRosterName(login, rosterName, gradeId) {
  const digest = await formDigest();
  const headers = {
    Accept: 'application/json;odata=nometadata',
    'Content-Type': 'application/json;odata=nometadata',
    'X-RequestDigest': digest
  };
  const filter = "$filter=Title eq '" + login.replace(/'/g, "''") + "'&$orderby=Id desc&$top=1";
  const found = await fetch(listApi + '/items?$select=Id&' + filter, {
    credentials: 'same-origin', cache: 'no-store', headers: { Accept: 'application/json;odata=nometadata' }
  });
  const existing = found.ok ? ((await found.json()).value || [])[0] : null;
  const res = existing
    ? await fetch(listApi + '/items(' + existing.Id + ')', {
        method: 'POST', credentials: 'same-origin',
        headers: { ...headers, 'X-HTTP-Method': 'MERGE', 'IF-MATCH': '*' },
        body: JSON.stringify({ RosterName: rosterName, Grade: gradeId })
      })
    : await fetch(listApi + '/items', {
        method: 'POST', credentials: 'same-origin', headers,
        body: JSON.stringify({ Title: login, RosterName: rosterName, Grade: gradeId, ViewMode: '' })
      });
  if (!res.ok) {
    const text = await res.text();
    const m = text.match(/"value"\s*:\s*"([^"]{0,180})/);
    throw new Error(m ? m[1] : 'HTTP ' + res.status);
  }
}

async function admSaveName() {
  const pick = adm.namePick;
  const gradeId = $('admNameGrade').value;
  const rosterName = $('admNameRoster').value;
  if (!rosterName) { admNotice('warn', 'Pick their name in the roster.'); return; }
  admClear();
  $('admNameSave').disabled = true;
  try {
    await writeRosterName(pick.login, rosterName, gradeId);
    admNotice('info', pick.name + ' will now see ' + rosterName + ' (' + gradeId + ') when they open the page.');
    adm.namePick = null;
    adm.search.names = null;
    await loadRosterNames();
  } catch (err) {
    admNotice('error', 'Could not save the name: ' + (err.message || String(err)) +
      '. You need edit access to the ' + SETTINGS_LIST + ' list.');
    renderAdmin();
  }
}

async function admClearName(row) {
  if (!window.confirm('Stop pinning ' + row.login + ' to ' + row.rosterName + '? They will be matched by their account name again.')) return;
  admClear();
  try {
    await writeRosterName(row.login, '', row.grade);
    await loadRosterNames();
  } catch (err) {
    admNotice('error', 'Could not clear the name: ' + (err.message || String(err)));
  }
}

function renderPeopleTab(body) {
  // ----- admins -----
  body.appendChild(h('h3', { className: 'mr-h' }, 'Admins'));
  body.appendChild(h('p', { className: 'mr-muted' },
    'Admins see this panel, for both rosters. To save changes they also need edit access to the folder this page is in - SharePoint checks that on every save.'));
  body.appendChild(h('div', null,
    h('div', { className: 'mr-person' },
      h('div', { className: 'mr-person__name' }, BUILT_IN_ADMINS[0], h('span', null, 'Built in - cannot be removed'))),
    (adm.draft.admins || []).filter(a => !isBuiltInAdmin(a.login)).map(a => h('div', { className: 'mr-person' },
      h('div', { className: 'mr-person__name' }, a.name, h('span', null, a.login)),
      h('button', {
        type: 'button', className: 'btn btn--ghost', 'aria-label': 'Remove ' + a.name,
        onclick: () => {
          adm.draft.admins = adm.draft.admins.filter(x => x.login !== a.login);
          admMark();
          renderAdmin();
        }
      }, 'Remove')))));
  body.appendChild(h('div', { style: 'margin-top:var(--sp-3)' },
    peopleSearch('admins', 'Add an admin', (p) => {
      adm.draft.admins = (adm.draft.admins || []).concat({ login: p.login, name: p.name });
      admMark();
      renderAdmin();
    }, 'Add', (p) => (isBuiltInAdmin(p.login) || (adm.draft.admins || []).some(a => a.login === p.login)) ? 'Already an admin' : '')));

  // ----- roster names -----
  body.appendChild(h('h3', { className: 'mr-h' }, 'Roster names'));
  body.appendChild(h('p', { className: 'mr-muted' },
    'Most people are matched to their roster row by their account name. Where someone appears in the roster under a different name - ' +
    'a nickname, say - set it here and the page opens on their shifts. These save straight away.'));

  const st = adm.names;
  if (st.state === 'loading' || st.state === 'idle') body.appendChild(h('p', { className: 'mr-muted' }, 'Loading\u2026'));
  else if (st.state === 'error') {
    body.appendChild(h('p', { className: 'mr-muted' }, 'Could not read the ' + SETTINGS_LIST + ' list (' + st.reason + ').'));
  } else if (!st.rows.length) {
    body.appendChild(h('p', { className: 'mr-muted' }, 'Nobody is pinned to a roster name yet.'));
  } else {
    body.appendChild(h('div', null, st.rows.map(r => h('div', { className: 'mr-person' },
      h('div', { className: 'mr-person__name' }, r.rosterName + (r.grade ? ' (' + r.grade + ')' : ''), h('span', null, r.login)),
      h('button', {
        type: 'button', className: 'btn btn--ghost', 'aria-label': 'Clear the roster name for ' + r.login,
        onclick: () => admClearName(r)
      }, 'Clear')))));
  }

  if (adm.namePick) {
    const pick = adm.namePick;
    const g = pick.grade || adm.grade;
    const m = slot(g).model;
    const names = m ? (m.basePeople || m.people) : [];
    const gradeSel = h('select', {
      className: 'input', id: 'admNameGrade',
      onchange: async (e) => { pick.grade = e.target.value; await admEnsureGrade(pick.grade); renderAdmin(); }
    }, ROSTERS.map(r => h('option', { value: r.id }, r.label)));
    gradeSel.value = g;
    const current = st.rows.find(r => r.login === pick.login);
    const nameSel = h('select', { className: 'input', id: 'admNameRoster' },
      h('option', { value: '' }, 'Choose\u2026'),
      names.map(([, display]) => h('option', { value: display }, display)));
    if (current && names.some(n => n[1] === current.rosterName)) nameSel.value = current.rosterName;
    body.appendChild(h('div', { className: 'mr-box stack', style: 'margin-top:var(--sp-3)' },
      h('strong', null, 'Roster name for ' + pick.name),
      h('div', { className: 'mr-dayform' },
        h('div', { className: 'field' }, h('label', { className: 'field__label', for: 'admNameGrade' }, 'Roster'), gradeSel),
        h('div', { className: 'field' }, h('label', { className: 'field__label', for: 'admNameRoster' }, 'Their name in the roster'), nameSel)),
      h('div', { className: 'mr-row' },
        h('button', { type: 'button', className: 'btn btn--primary', id: 'admNameSave', onclick: admSaveName }, 'Save name'),
        h('button', { type: 'button', className: 'btn btn--ghost', onclick: () => { adm.namePick = null; renderAdmin(); } }, 'Cancel'))));
  } else {
    body.appendChild(h('div', { style: 'margin-top:var(--sp-3)' },
      peopleSearch('names', 'Set a roster name for', (p) => {
        adm.namePick = { login: p.login, name: p.name, grade: adm.grade };
        adm.focus = 'admNameRoster';
        renderAdmin();
      }, 'Choose')));
  }
}

/* ============================================================
   Save
   ============================================================ */

function admValidate() {
  for (const r of ROSTERS) {
    const files = (admRoster(r.id) || { files: [] }).files;
    if (!files.length) return r.id + ' has no roster files.';
    const dates = files.map(f => f.from).filter(Boolean);
    if (dates.some(d => !isMondayIso(d))) return 'Every ' + r.id + ' roster date must be a Monday.';
    if (new Set(dates).size !== dates.length) return 'Two ' + r.id + ' roster files take effect on the same date.';
  }
  return '';
}

async function saveAdmin() {
  if (!adm || !adm.dirty || !adm.canSave) return;
  const problem = admValidate();
  admClear();
  if (problem) { admNotice('warn', problem + ' Nothing was saved.'); return; }
  const btn = $('saveAdmin');
  btn.disabled = true;
  btn.textContent = 'Saving\u2026';
  try {
    const latest = await readConfigFile();
    if (latest.state === 'error') {
      admNotice('error', 'Could not re-read the settings before saving (' + latest.reason + '). Nothing was saved.');
      return;
    }
    const remoteRev = latest.state === 'loaded' ? (latest.data.rev || 0) : 0;
    if (remoteRev !== adm.baseRev) {
      admNotice('error', 'Someone else saved changes while you had this open' +
        (latest.data.savedBy ? ' (' + latest.data.savedBy + ')' : '') +
        '. Nothing was saved. Close this, open it again to load their changes, then redo yours.');
      return;
    }

    const next = clone(adm.draft);
    next.v = 2;
    next.rev = remoteRev + 1;
    next.savedAt = new Date().toISOString();
    next.savedBy = whoAmI();
    for (const g of Object.keys(next.masters)) {
      next.masters[g] = versionsIn(next, g);
      if (!next.masters[g].length) delete next.masters[g];
    }
    for (const g of Object.keys(next.rosters)) next.rosters[g].files = sortRosterFiles(next.rosters[g].files);
    delete next.grades;
    const text = JSON.stringify(next, null, 1);
    const result = await writeBesidePage(CONFIG_FILE, text);
    if (!result.ok) {
      admNotice('error', 'SharePoint refused the save: ' + result.reason +
        '. You need edit access to the folder this page is in.');
      return;
    }

    config = normaliseConfig(next);
    configState = 'loaded';
    configText = text;
    adm.draft = clone(config);
    adm.baseRev = config.rev;
    adm.dirty = false;
    admNotice('info', 'Saved. Everyone sees the change the next time their page loads or refreshes.' +
      (adm.legacy ? ' Settings now live in ' + CONFIG_FILE + ' - the old ' + LEGACY_CONFIG_FILE + ' can be deleted.' : ''));
    adm.legacy = false;

    // Re-read any roster whose files changed (unchanged workbooks are reused),
    // then lay the new master over what is showing.
    for (const r of ROSTERS) if (slot(r.id).loaded) await tryAutoLoad(true, r.id);
    reapplyMaster();
    renderAdmin();
  } finally {
    btn.textContent = 'Save changes';
    if (adm) admFoot();
  }
}

/* ---------- wiring ---------- */
const dropEl = $('drop'), fileEl = $('file');
dropEl.onclick = () => fileEl.click();
fileEl.onchange = () => { if (fileEl.files[0]) handleFile(fileEl.files[0]); };

// The drop zone is a real control, so it answers the keyboard as well as a tap.
dropEl.addEventListener('keydown', e => {
  if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); fileEl.click(); }
});

['dragenter', 'dragover'].forEach(ev =>
  dropEl.addEventListener(ev, e => { e.preventDefault(); dropEl.classList.add('is-over'); }));
['dragleave', 'drop'].forEach(ev =>
  dropEl.addEventListener(ev, e => { e.preventDefault(); dropEl.classList.remove('is-over'); }));
document.addEventListener('dragover', e => e.preventDefault());
document.addEventListener('drop', e => {
  e.preventDefault();
  if (e.dataTransfer.files[0]) handleFile(e.dataTransfer.files[0]);
});

for (const btn of document.querySelectorAll('.viewbar__btn')) {
  btn.addEventListener('click', () => setView(btn.dataset.view));
}
$('viewPick').onchange = () => setView($('viewPick').value);
for (const btn of document.querySelectorAll('.grades__btn')) {
  btn.addEventListener('click', () => switchGrade(btn.dataset.grade));
}

$('person').onchange = () => {
  slot(grade).person = $('person').value;
  if (viewMode === 'calendar') fillMonthPicker($('person').value);
  render();
};
$('weekPrev').onclick = () => stepWeek(-1);
$('weekNext').onclick = () => stepWeek(1);
$('monthPrev').onclick = () => stepMonth(-1);
$('monthNext').onclick = () => stepMonth(1);
$('monthPick').onchange = () => { selectedMonth = $('monthPick').value; updateMonthStepper(); render(); };
$('jumpDate').onchange = () => {
  const v = $('jumpDate').value;
  if (!v) return;
  selectedWeek = nearestWeek(v);
  updateWeekStepper();
  render();
};

$('refresh').onclick = async () => {
  const btn = $('refresh');
  btn.disabled = true; btn.setAttribute('aria-busy', 'true');
  await loadConfig();
  if (!await tryAutoLoad()) notice('warn', 'Could not re-read the roster from SharePoint.');
  btn.disabled = false; btn.removeAttribute('aria-busy');
};

$('openOptions').onclick = openOptions;
$('closeOptions').onclick = closeOptions;
$('doneOptions').onclick = closeOptions;
$('openSettings').onclick = openSettings;
$('closeSettings').onclick = closeSettings;
$('cancelSettings').onclick = closeSettings;
$('saveSettings').onclick = commitSettings;
$('openAdmin').onclick = openAdmin;
$('closeAdmin').onclick = closeAdmin;
$('cancelAdmin').onclick = closeAdmin;
$('saveAdmin').onclick = saveAdmin;
for (const b of document.querySelectorAll('.adm-grade')) b.onclick = () => admSetGrade(b.dataset.grade);
for (const b of document.querySelectorAll('.adm-tab')) {
  b.onclick = () => admSetTab(b.dataset.tab);
  // Arrow keys move between tabs, as a tablist should.
  b.onkeydown = (e) => {
    if (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft') return;
    const tabs = [...document.querySelectorAll('.adm-tab')];
    const i = tabs.indexOf(b) + (e.key === 'ArrowRight' ? 1 : -1);
    const next = tabs[(i + tabs.length) % tabs.length];
    admSetTab(next.dataset.tab);
    next.focus();
  };
}

// No click-outside-to-close on any sheet: they all hold form controls (s7).
// The link-job popover is not a form, so a tap anywhere else does close it.
// In the Admin panel, Escape backs out of the innermost thing first.
document.addEventListener('keydown', e => {
  if (e.key !== 'Escape') return;
  if (jobPop) closeJobPop(true);
  else if (!$('adminSheet').hidden) {
    if (adm && adm.editing) {
      adm.focus = 'mrDay-' + adm.editing.n + '-' + adm.editing.d;
      adm.editing = null;
      renderAdmin();
    } else if (adm && adm.pending) {
      adm.pending = null;
      adm.focus = 'admBrowse';
      renderAdmin();
    } else closeAdmin();
  }
  else if (!$('settingsSheet').hidden) closeSettings();
  else if (!$('optionsSheet').hidden) closeOptions();
});
document.addEventListener('click', () => closeJobPop(false));
window.addEventListener('scroll', () => closeJobPop(false), true);
window.addEventListener('resize', () => closeJobPop(false));

if (phone.addEventListener) phone.addEventListener('change', placeControls);
else phone.addListener(placeControls);   // Safari < 14

// Re-check quietly while the page is left open, so a tab parked on a second
// monitor still catches Friday's finalised version. Skipped while hidden, and
// a matching Last-Modified means nothing is re-parsed or redrawn.
// The config is re-read first, on the same beat: it is small, an unchanged
// file redraws nothing, and it may have changed WHICH workbooks to read.
// Skipped while an admin has the panel open, so their draft is not pulled
// out from under them.
async function quietRefresh() {
  if (document.hidden || !slot(grade).loaded) return;
  const configChanged = $('adminSheet').hidden && await loadConfig();
  await tryAutoLoad(true);
  if (configChanged) reapplyMaster();
}
setInterval(quietRefresh, REFRESH_MINUTES * 60000);
document.addEventListener('visibilitychange', quietRefresh);

/* boot */
(async () => {
  if (!window.DecompressionStream) {
    $('boot').hidden = true;
    notice('error', 'This browser cannot unzip files natively. Please use a current Chrome, Edge, or Firefox.');
    return;
  }

  // Resolve identity and saved settings BEFORE the first workbook fetch, so a
  // TOG user opens their own roster rather than downloading TOI and switching.
  settingsLoaded = true;
  // The master file is small and independent of who is asking, so it is
  // fetched alongside identity rather than after it.
  const masterLoad = loadConfig();
  signedInUser = await currentUser();
  settings = await loadSettings(signedInUser ? signedInUser.login : '');
  await masterLoad;
  if (settings.viewMode) viewMode = settings.viewMode;
  if (settings.grade && ROSTERS.some(r => r.id === settings.grade)) grade = settings.grade;

  if (await tryAutoLoad(false, grade)) return;

  // A saved grade that will not load should not strand the user: fall back.
  if (grade !== 'TOI' && await tryAutoLoad(false, 'TOI')) {
    grade = 'TOI';
    applyGrade('TOI');
    notice('warn', 'Could not read your saved ' + settings.grade + ' roster, so the TOI roster is showing instead.');
    return;
  }

  if (await btrFallback()) return;

  $('boot').hidden = true;
  $('drop').hidden = false;
  if (/^https?:$/.test(location.protocol)) {
    notice('warn', 'Could not read the roster automatically. Tried: ' +
      lastTried.map(decodeURIComponent).join('  and  ') +
      ' \u2014 check the path and that you have access, then drop a copy in below.');
  }
})();
</script>
</body>
</html>

