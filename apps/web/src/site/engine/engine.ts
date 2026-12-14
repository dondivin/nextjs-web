// @ts-nocheck
/*
 * OddsClub site engine — faithful port of design/prototype/oddsclub-prototype.html (script section).
 * Kept close to the prototype on purpose (same functions, same order) so behaviour stays identical.
 * Differences from the prototype:
 *   - libraries come from npm (gsap, ScrollTrigger, Draggable, lenis, motion, dayjs, floating-ui, three)
 *   - every user-facing string goes through S('key', vars) → translations from the database
 *   - partners, matches, settings and chat rules come from `cfg` (rendered by the server from Payload)
 *   - live scores come from the server's live feed (engine/live.ts). The website has no chat any more: the chat and
 *     accounts live in the mobile app (Site.tsx "Get the app" card)
 * TODO(phase 2+): split into typed modules; remove ts-nocheck.
 */
import gsap from 'gsap'
import { ScrollTrigger } from 'gsap/ScrollTrigger'
import { Draggable } from 'gsap/Draggable'
import Lenis from 'lenis'
import { animate as motionAnimate } from 'motion'
import dayjs from 'dayjs'
import 'dayjs/locale/fr'
import { computePosition, offset as fuOffset, shift as fuShift, flip as fuFlip } from '@floating-ui/dom'
import * as THREE from 'three'
import type { EngineConfig } from '@oddsclub/shared/engine-types'
import { connectLive } from './live'

export function startEngine(cfg: EngineConfig) {
  if (typeof window === 'undefined') return
  if (window.__oddsclubStarted) return
  window.__oddsclubStarted = true

  /* ---------- strings ---------- */
  function S(k, v) {
    var s = cfg.strings && cfg.strings[k] != null ? String(cfg.strings[k]) : k
    if (v) s = s.replace(/\{(\w+)\}/g, function (m, n) { return v[n] != null ? String(v[n]) : m })
    return s
  }
  try { dayjs.locale(cfg.locale) } catch (e) {}

var REDUCE = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
var G = gsap, HAS_ST = true;
G.registerPlugin(ScrollTrigger, Draggable);
document.body.classList.add('ready');
if (G && !REDUCE){ G.set('.headline .ln span', {transition:'none'}); G.fromTo('.headline .ln span', {yPercent:105, y:0}, {yPercent:0, y:0, duration:1.3, ease:'expo.out', stagger:.12, delay:.1}); }
// Lenis: smooth page scrolling, kept in sync with ScrollTrigger
// allowNestedScroll / prevent: the wheel scrolls whatever scrollable box it is over (sheets, chat lists, dropdowns) instead of
// being taken by the page's smooth scroll
var lenis = !REDUCE ? new Lenis({lerp:.1, smoothWheel:true, allowNestedScroll:true, prevent:function(node){ return node.id === 'allMatches' || node.id === 'bio'; }}) : null;   // (the page-panels scroll on their own)
if (lenis){
  lenis.on('scroll', ScrollTrigger.update); G.ticker.add(function(t){ lenis.raf(t * 1000); }); G.ticker.lagSmoothing(0);
  document.addEventListener('click', function(e){
    var a = e.target.closest && e.target.closest('a[href^="#"]'); if (!a || a.closest('#bio, #allMatches')) return;   // (links inside a page-panel scroll that panel)
    var h = a.getAttribute('href'); if (!h || h === '#') return;
    var t = document.querySelector(h); if (!t || e.defaultPrevented) return; e.preventDefault(); goToSection(t);
  });
}
/** Scroll the page to a section the way the menu links do: smooth (Lenis), with the 3D phone settling for the flight. */
function goToSection(t){
  if (!t) return;
  if (lenis){ if (window.__phoneJump) window.__phoneJump(1200); lenis.scrollTo(t, {duration:1.2}); }
  else t.scrollIntoView({behavior: REDUCE ? 'auto' : 'smooth', block: 'start'});
}
/** Hero rail card / phone-screen match → the matches section, then the match's card there lights up (if it's shown). */
function goToMatch(id){
  goToSection($('matchday'));
  var c = id && document.querySelector('#matches .match[data-id="' + (window.CSS && CSS.escape ? CSS.escape(id) : id) + '"]'); if (!c) return;
  setTimeout(function(){ c.classList.remove('hit'); void c.offsetWidth; c.classList.add('hit'); setTimeout(function(){ c.classList.remove('hit'); }, 1700); }, lenis ? 1150 : 300);
}
/** Live & upcoming matches as the hero shows them (rail + phone screen): live first, then the team's own board order
 *  (LIVE.matches comes sorted by it). */
function heroMatches(){
  var idx = {}; LIVE.matches.forEach(function(m, i){ idx[m.id] = i; });
  return LIVE.matches.filter(function(m){ return m.status === 'live' || m.status === 'upcoming'; })
    .sort(function(a, b){ return (a.status === 'live' ? 0 : 1) - (b.status === 'live' ? 0 : 1) || idx[a.id] - idx[b.id]; });
}
function $(id){ return document.getElementById(id); }
// initials, team badges and scores are not words: keep browser translators (Chrome / Google Translate) away from them
var NO_TRANSLATE = /(^|\s)(badge|ini|r-score|s|scorepill)(\s|$)/;
function el(tag, cls, text){ var e = document.createElement(tag); if (cls){ e.className = cls; if (NO_TRANSLATE.test(cls)){ e.setAttribute('translate', 'no'); e.classList.add('notranslate'); } } if (text != null) e.textContent = text; return e; }
function svg(path){ var s = document.createElementNS('http://www.w3.org/2000/svg','svg'); s.setAttribute('viewBox','0 0 24 24'); s.setAttribute('class','icon'); s.setAttribute('aria-hidden','true'); s.innerHTML = path; return s; }
var LIVE = {matches: [], dirty: true};

/* ---------- Scroll state for the 3D phone ---------- */
var hero = document.querySelector('.hero'), feat = $('features');
var callouts = Array.prototype.slice.call(document.querySelectorAll('.callout')), dots = Array.prototype.slice.call(document.querySelectorAll('.dots i'));
var S2 = {pA:0, pB:0, pC:0, feature:-1, prevFeature:-1, inFeat:false, local:0};
// the section's scroll is split into 4 features + a short hold at the end (FEAT_UNITS − 4), so the last progress bar fills
// before the section ends instead of crawling to the very bottom
var FEAT_UNITS = 4.08;
/* a programmatic jump (menu link, back to top) is in flight until JUMP.until: the features section doesn't play its
   per-feature animations for every feature it flies past — it fades out, and shows the arrival state once (phone code) */
var JUMP = {until: 0};
function jumpingNow(){ return !REDUCE && performance.now() < JUMP.until; }
/* Phones (same query as the CSS and the 3D phone): the features are NOT pinned. They are 4 blocks stacked down the page,
   each with an empty "slot" at its top where the phone sits. The phone rides with the current block, then glides DOWN to
   the next block's slot while turning once, landing (facing you, new screen) as that block reaches the rest line. */
var FLOW_MQ = window.matchMedia ? window.matchMedia('(max-width:760px), (max-width:1100px) and (orientation:portrait)') : null;
function isFlow(){ return !!(FLOW_MQ && FLOW_MQ.matches); }
var FLOW_R = 0.35;                       // rest line: where the phone's centre sits on screen (share of the viewport height)
var flowCallouts = null, flowSlotH = 0;  // callouts in reading order, slot height (= their padding-top), refreshed on layout
function flowMeasure(){
  flowCallouts = callouts.slice().sort(function(a, b){ return +a.dataset.i - +b.dataset.i; });
  flowSlotH = flowCallouts.length ? (parseFloat(getComputedStyle(flowCallouts[0]).paddingTop) || 0) : 0;
}
function flowEase(t){ var x = Math.max(0, Math.min(1, (t - 0.04) / 0.92)); return x * x * (3 - 2 * x); }   // smoothstep, barely held at the ends: the phone rides up a little, glides down, settles
/** phase before | between | after, the block k we leave, travel progress e (0→1) and the phone's centre on screen (px) */
function flowInfo(){
  if (!flowCallouts) flowMeasure();
  var vh = window.innerHeight, R = vh * FLOW_R, c = flowCallouts.map(function(el){ return el.getBoundingClientRect().top + flowSlotH / 2; }), n = c.length;
  if (!n) return {phase:'after', k:0, e:1, y:R, R:R};
  if (c[0] > R) return {phase:'before', k:0, e:0, y:c[0], R:R};
  if (c[n - 1] <= R) return {phase:'after', k:n - 1, e:0, y:R, R:R};   // last block reached: its turn is done (no extra spin)
  var k = 0; while (k < n - 2 && c[k + 1] <= R) k++;
  var D = c[k + 1] - c[k], t = D > 0 ? (R - c[k]) / D : 1, e = flowEase(t);
  return {phase:'between', k:k, e:e, y:c[k] + D * e, R:R};
}
window.__flowInfo = flowInfo;
function featureLocal(f){ if (f < 0) return 0; return Math.max(0, Math.min(1, S2.pB * FEAT_UNITS - f)); }
var progEls = [];
function paintProgress(f){
  S2.local = isFlow() ? (f >= 0 ? 1 : 0) : featureLocal(f);
  var els = f >= 0 ? [dots[f], callouts.filter(function(c){ return +c.dataset.i === f; })[0]].filter(Boolean).map(function(e){ return e.classList && e.classList.contains('callout') ? e.querySelector('.rule') : e; }).filter(Boolean) : [];
  progEls.forEach(function(e){ if (els.indexOf(e) < 0) e.style.setProperty('--p', '0'); });
  els.forEach(function(e){ e.style.setProperty('--p', S2.local.toFixed(4)); });
  progEls = els;
}
function applyFeature(){
  var f;
  if (isFlow()){ var fi = flowInfo(); f = S2.inFeat && S2.pC < 1 ? Math.min(3, fi.phase === 'between' ? fi.k + (fi.e >= 0.5 ? 1 : 0) : fi.k) : -1; }
  else f = S2.inFeat && S2.pC < 1 ? Math.min(3, Math.floor(S2.pB * FEAT_UNITS)) : -1;
  paintProgress(f);
  if (f !== S2.feature){ S2.feature = f;
    callouts.forEach(function(c){ var i = +c.dataset.i; c.classList.toggle('on', i === f); c.classList.toggle('seen', f >= 0 && i < f); });
    dots.forEach(function(d, i){ d.classList.toggle('on', i === f); });
    if (!jumpingNow()) animateCallouts(f, S2.prevFeature);   // flying past during a jump: no entrance per feature
    S2.prevFeature = f;
    if (window.onFeatureChange) window.onFeatureChange(f); }
}
function isNarrow(){ return window.innerWidth <= 860; }
function animateCallouts(f, prev, instant){
  feat.classList.add('gsap-callouts');
  if (isFlow()){
    callouts.forEach(function(c){
      var i = +c.dataset.i, parts = c.querySelectorAll('.ic, h3, p'), rule = c.querySelector('.rule');
      G.killTweensOf([c, parts, rule]); G.set(c, {autoAlpha:1, y:0});
      if (i === f && !c._seen && !instant && !REDUCE){ c._seen = true; G.fromTo(parts, {opacity:0, y:26}, {opacity:1, y:0, duration:.7, ease:'power3.out', stagger:.08}); }
      else if (!G.isTweening(parts)) G.set(parts, {opacity:1, y:0});
      G.set(rule, {width:90});
    });
    return;
  }
  var narrow = isNarrow();
  callouts.forEach(function(c){
    var i = +c.dataset.i, parts = c.querySelectorAll('.ic, h3, p'), rule = c.querySelector('.rule');
    var alpha = i === f ? 1 : (narrow ? 0 : (f >= 0 && i < f ? 0.38 : 0.12));
    G.killTweensOf([c, parts, rule]);
    if (instant || REDUCE){ G.set(c, {autoAlpha:alpha, y:0}); G.set(parts, {opacity:1, y:0}); G.set(rule, {width: i === f ? 90 : 0}); return; }
    if (i === f){
      G.set(c, {autoAlpha:1});
      G.fromTo(parts, {opacity:0, y:26}, {opacity:1, y:0, duration:.7, ease:'power3.out', stagger:.08, delay: narrow && prev >= 0 ? .22 : 0});
      G.fromTo(rule, {width:0}, {width:90, duration:.8, ease:'expo.out', delay:(narrow && prev >= 0 ? .22 : 0) + .25});
    } else if (narrow && i === prev){
      G.to(parts, {opacity:0, y:-18, duration:.28, ease:'power2.in', stagger:.04});
      G.to(rule, {width:0, duration:.25, ease:'power2.in'});
      G.set(c, {autoAlpha:0, delay:.4});
    } else {
      G.to(c, {autoAlpha:alpha, duration:.55, ease:'power2.out'});
      G.set(parts, {opacity:1, y:0}); G.to(rule, {width:0, duration:.35, ease:'power2.out'});
    }
  });
}
animateCallouts(-1, -1, true); window.addEventListener('resize', function(){ animateCallouts(S2.feature, S2.feature, true); });
ScrollTrigger.create({trigger:hero, start:'top top', end:'bottom top', onUpdate:function(st){ S2.pA = st.progress; }});
ScrollTrigger.create({trigger:feat, start:'top 15%', end:'bottom bottom', onToggle:function(st){ S2.inFeat = st.isActive || st.progress >= 1; applyFeature(); }, onUpdate:function(st){ S2.inFeat = true; }});
ScrollTrigger.create({trigger:feat, start:'top top', end:'bottom bottom', onUpdate:function(st){ S2.pB = st.progress; applyFeature(); }});
ScrollTrigger.create({trigger:feat, start:'bottom bottom', end:function(){ return '+=' + window.innerHeight * 0.8; }, onUpdate:function(st){ S2.pC = st.progress; applyFeature(); }});
ScrollTrigger.create({start:40, end:'max', onToggle:function(st){ navState(); }, onUpdate:navState});
function navState(){ var r = feat.getBoundingClientRect(), light = r.top < 60 && r.bottom > 60; document.body.classList.toggle('scrolled', window.scrollY > 40 && !light); document.body.classList.toggle('on-light', light); }
navState(); ScrollTrigger.addEventListener('refresh', navState); ScrollTrigger.addEventListener('refresh', flowMeasure); window.addEventListener('load', function(){ setTimeout(navState, 50); }); setTimeout(navState, 300);

/* ---------- Back to top: appears once you start scrolling, ring shows progress ---------- */
(function(){
  var btn = $('toTop'), prog = $('toTopProg'), C = 2 * Math.PI * 25;
  function update(){ var y = window.scrollY, max = document.documentElement.scrollHeight - window.innerHeight;
    btn.classList.toggle('show', y > 300); prog.style.strokeDashoffset = C * (1 - (max > 0 ? Math.min(1, y / max) : 0)); }
  if (lenis) lenis.on('scroll', update); window.addEventListener('scroll', update, {passive:true}); update();
  btn.addEventListener('click', function(){
    if (!REDUCE) G.fromTo(btn, {scale:.85}, {scale:1, duration:.6, ease:'elastic.out(1, .5)', clearProps:'transform'});
    // slower, calmer trip to the top: longer for longer distances (≈1.6 s → 3 s), gentle start and stop
    if (lenis){ var dur = Math.min(3, 1.6 + window.scrollY / 4500); if (window.__phoneJump) window.__phoneJump(dur * 1000);
      lenis.scrollTo(0, {duration:dur, easing:function(t){ return t < .5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2; }}); } else window.scrollTo({top:0, behavior: REDUCE ? 'auto' : 'smooth'});
  });
})();
/* ---------- Helpers ---------- */
function initials(n){ return String(n || '?').split(/\s+/).filter(Boolean).slice(0,2).map(function(w){ return w[0]; }).join('').toUpperCase(); }
function teamColor(n){ var h = 0, s = String(n || ''); for (var i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) % 360; return 'hsl(' + h + ',58%,44%)'; }
function fmtOdd(v){ var n = Number(v); return isFinite(n) && n > 0 ? n.toFixed(2) : '–'; }
function hhmm(ts){ return dayjs(ts).format('HH:mm'); }
function dayLabel(ts){ var d = dayjs(ts), n = dayjs(); if (d.isSame(n, 'day')) return S('time.today'); if (d.isSame(n.subtract(1, 'day'), 'day')) return S('time.yesterday'); return d.format(d.isSame(n, 'year') ? 'D MMMM' : 'D MMMM YYYY'); }
function isTodayLabel(l){ return l === S('time.today'); }
function listTime(ts){ if (!ts) return ''; var l = dayLabel(ts); return isTodayLabel(l) ? hhmm(ts) : l; }
function kickoffLabel(iso){ if (!iso) return ''; var d = dayjs(iso); if (!d.isValid()) return String(iso); return d.isSame(dayjs(), 'day') ? d.format('HH:mm') : d.format('D MMM HH:mm'); }
function store(k, v){ try { if (v === undefined) return JSON.parse(localStorage.getItem(k) || 'null'); localStorage.setItem(k, JSON.stringify(v)); } catch(e){ return null; } }

/* ================= Matches board ================= */
var prevOdds = {}, editing = null;
var SPORT_ICONS = {
  football:'<circle cx="12" cy="12" r="9"/><path d="M12 7l4 3-1.5 4.5h-5L8 10z"/>',
  basketball:'<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3v18M5.6 5.6c3 3 3 9.8 0 12.8M18.4 5.6c-3 3-3 9.8 0 12.8"/>',
  tennis:'<circle cx="12" cy="12" r="9"/><path d="M5.5 5.5c3.5 3.5 3.5 9.5 0 13M18.5 5.5c-3.5 3.5-3.5 9.5 0 13"/>',
  esports:'<rect x="2" y="7" width="20" height="11" rx="5"/><path d="M7 11v3M5.5 12.5h3M15 12h.01M18 13h.01"/>',
  hockey:'<path d="M4 4l6 12h7"/><path d="M20 4l-6 12"/><ellipse cx="12" cy="19" rx="3" ry="1.3"/>',
  volleyball:'<circle cx="12" cy="12" r="9"/><path d="M12 3a9 9 0 0 1 0 9 9 9 0 0 0 7.8 4.5M12 12a9 9 0 0 1-7.8 4.5M12 12c3.5-2 8.5-1.5 9 0"/>',
  other:'<path d="M8 21h8M12 17v4M7 4h10v5a5 5 0 0 1-10 0z"/><path d="M17 5h3v2a3 3 0 0 1-3 3M7 5H4v2a3 3 0 0 0 3 3"/>'
};
var SPORTS = {}; Object.keys(SPORT_ICONS).forEach(function(k){ SPORTS[k] = {label: S('sport.' + k), p: SPORT_ICONS[k]}; });
function sportOf(m){ return SPORTS[m.sport] ? m.sport : (m.sport ? 'other' : 'football'); }
var BOARD = {sport:'all'};
function renderSportTabs(){
  var box = $('sportTabs'); box.textContent = ''; var counts = {};
  LIVE.matches.forEach(function(m){ var k = sportOf(m); counts[k] = (counts[k] || 0) + 1; });
  var keys = Object.keys(SPORTS).filter(function(k){ return counts[k]; });
  if (BOARD.sport !== 'all' && !counts[BOARD.sport]) BOARD.sport = 'all';
  [['all',S('board.allSports'),null,LIVE.matches.length]].concat(keys.map(function(k){ return [k, SPORTS[k].label, SPORTS[k].p, counts[k]]; })).forEach(function(t){
    var b = el('button', 'stab'); b.type = 'button'; b.setAttribute('aria-pressed', BOARD.sport === t[0] ? 'true' : 'false');
    if (t[2]) b.appendChild(svg(t[2])); b.appendChild(document.createTextNode(t[1])); b.appendChild(el('i', null, String(t[3])));
    b.onclick = function(){ BOARD.sport = t[0]; renderSportTabs(); renderMatches(); }; box.appendChild(b); });
}
var SITE = {bookmaker:'', promo:'', bonus:'', payments:'', signupUrl:'', termsUrl:'', agentName: cfg.agentName || ''};
/* Partners: each one re-themes the whole site. Colours and texts are managed in the back office (Partners). */
var BRANDS = (cfg.partners || []).map(function(p){ return {id:p.id, name:p.name, c:p.c, hero:p.hero || null, motion:p.motion || null}; });
var BRAND_DATA = {}; (cfg.partners || []).forEach(function(p){ var o = {}; ['promo','bonus','payments','signupUrl','termsUrl'].forEach(function(k){ if (typeof p[k] === 'string' && p[k]) o[k] = p[k].slice(0, 300); }); BRAND_DATA[p.id] = o; });
var CUR_BRAND = null;
function brandById(id){ for (var i = 0; i < BRANDS.length; i++) if (BRANDS[i].id === id) return BRANDS[i]; return null; }
function brandVars(c){ return {'--night':c.night, '--navy':c.navy, '--navy-2':c.navy2, '--panel':c.panel, '--blue':c.blue, '--sky':c.sky, '--green':c.cta, '--green-ink':c.ink, '--yellow':c.odds, '--odd-bg':c.oddBg, '--tint':c.tint, '--deep':c.deep, '--mute':c.mute, '--nav-bg':c.nav}; }
// a field left empty in the back office stays empty: whatever needs it is hidden (see applySite / data-need)
function brandFields(b){ return Object.assign({promo:'', bonus:'', payments:'', signupUrl:'', termsUrl:''}, BRAND_DATA[b.id] || {}); }
function movePartnerPill(btn, instant){
  var pill = $('pPill'); if (!pill || !btn) return;
  var x = btn.offsetLeft, w = btn.offsetWidth;
  if (instant || REDUCE){ G.set(pill, {x:x, width:w}); return; }
  var cx = G.getProperty(pill, 'x'), cw = pill.offsetWidth, right = x > cx;
  G.killTweensOf(pill);
  G.timeline().to(pill, {x: right ? cx : x, width: right ? (x + w - cx) : (cx + cw - x), duration:.2, ease:'power2.in'})
              .to(pill, {x:x, width:w, duration:.6, ease:'elastic.out(1, .75)'});
}
/* the blocks that move when a partner's texts change length (the texts themselves crossfade separately) */
/* A partner's texts (name, code, bonus) change the size of the blocks that hold them. Their SIZE is animated from the old
   to the new one; everything around them is laid out by the browser on every frame, so neighbours (the Claim button next
   to the promo box, the rows under a paragraph…) glide along on their own — nothing can drift or overshoot.
   (Moving the neighbours separately, e.g. with FLIP, fought the centred button row: it re-centred and overshot.) */
var BRAND_SIZED = '.hero-cta .promo, .hero-foot > p:not(.brand-ghost), .steps li, .codecard .cc-code, .codecard .cc-bonus';
// whole sentences that contain the partner's name / bonus: crossfaded as a whole (not only the name)
var BRAND_TEXTS = '.hero-foot > p:not(.brand-ghost), .steps li > div:not(.brand-ghost)';
function brandSizes(){
  var els = Array.prototype.slice.call(document.querySelectorAll(BRAND_SIZED)).filter(function(e){ return e.offsetParent; });
  var before = els.map(function(e){ var r = e.getBoundingClientRect(); return [r.width, r.height]; });
  // parts that show / hide with the partner's data (data-need: code, bonus, terms link…)
  var terms = Array.prototype.slice.call(document.querySelectorAll('[data-need]')).map(function(e){ return [e, !e.hidden]; });
  // sentences with the partner's name inside re-wrap when the name changes length (words jump between lines): keep a copy
  // of the old sentence exactly where it was and crossfade it into the new one, while the block's height glides
  var ghosts = Array.prototype.slice.call(document.querySelectorAll(BRAND_TEXTS)).filter(function(e){ return e.offsetParent; }).map(function(e){
    var g = e.cloneNode(true), cs = getComputedStyle(e);
    g.removeAttribute('id'); g.setAttribute('aria-hidden', 'true'); g.classList.add('brand-ghost');
    Object.assign(g.style, {position: 'absolute', left: e.offsetLeft + 'px', top: e.offsetTop + 'px', width: e.offsetWidth + 'px', margin: '0', pointerEvents: 'none', textAlign: cs.textAlign});
    return [e, g];
  });
  return function(){   // call after the new texts are in
    ghosts.forEach(function(x){
      var e = x[0], g = x[1]; if (!e.parentNode || !e.offsetParent) return;
      if (g.textContent === e.textContent) return;   // same sentence (e.g. a part without the name): nothing to do
      // next to the sentence (same styles); positioned against the same box its offsets were measured from
      e.parentNode.insertBefore(g, e.nextSibling);
      // an even crossfade (the two always add up to about one fully visible sentence — never a blank moment)
      G.fromTo(g, {opacity: 1}, {opacity: 0, duration: .45, ease: 'sine.inOut', onComplete: function(){ g.remove(); }});
      G.fromTo(e, {opacity: 0}, {opacity: 1, duration: .45, ease: 'sine.inOut', clearProps: 'opacity'});
    });
    els.forEach(function(e, i){
      var r = e.getBoundingClientRect(), w0 = before[i][0], h0 = before[i][1], from = {}, to = {};
      if (Math.abs(r.width - w0) > .5){ from.width = w0; to.width = r.width; }
      if (Math.abs(r.height - h0) > .5){ from.height = h0; to.height = r.height; }
      if (!('width' in to) && !('height' in to)) return;
      from.overflow = 'hidden';
      G.fromTo(e, from, Object.assign(to, {duration: .6, ease: 'power3.inOut', overwrite: 'auto', clearProps: 'width,height,overflow'}));
    });
    // parts that appear / go away: open / close instead of popping in or out (its neighbours follow, as above) —
    // sideways for the ones in a row (links, buttons, the promo box), downwards for the blocks (a step, the code card)
    terms.forEach(function(t){
      var e = t[0], was = t[1], now = !e.hidden; if (was === now) return;
      if (e.closest('[data-need][hidden]') !== (now ? null : e)) return;   // inside a part that is hidden anyway
      if (!now) e.hidden = false;
      var cs = getComputedStyle(e), side = /^inline/.test(cs.display) || (e.parentNode && /flex/.test(getComputedStyle(e.parentNode).display) && getComputedStyle(e.parentNode).flexDirection === 'row');
      if (cs.display === 'inline') return;   // a bit of text: no size to animate (the sentence crossfade covers it)
      var dim = side ? 'width' : 'height', size = e.getBoundingClientRect()[dim], shut = {opacity: 0, overflow: 'hidden'}, open = {opacity: 1, overflow: 'hidden'};
      shut[dim] = 0; open[dim] = size; if (side){ shut.whiteSpace = open.whiteSpace = 'nowrap'; }
      if (!side){ shut.paddingTop = shut.paddingBottom = shut.marginTop = shut.marginBottom = 0; }
      var clear = 'width,height,opacity,overflow,whiteSpace,paddingTop,paddingBottom,marginTop,marginBottom';
      if (now) G.fromTo(e, shut, Object.assign({}, open, {duration: .5, ease: 'power3.out', clearProps: clear, onComplete: function(){ G.set(e, {clearProps: 'padding,margin'}); }}));
      else G.fromTo(e, open, Object.assign({}, shut, {duration: .35, ease: 'power2.in', clearProps: clear, onComplete: function(){ e.hidden = true; G.set(e, {clearProps: 'padding,margin'}); }}));
    });
  };
}
function setBrand(id, opts){
  opts = opts || {}; if (!BRANDS.length) return; var b = brandById(id) || BRANDS[0], first = !CUR_BRAND, prevBrand = CUR_BRAND;
  if (!first && b === CUR_BRAND && !opts.force) return;
  CUR_BRAND = b; var f = brandFields(b);
  SITE.bookmaker = b.name; SITE.promo = f.promo; SITE.bonus = f.bonus; SITE.payments = f.payments; SITE.signupUrl = f.signupUrl; SITE.termsUrl = f.termsUrl;
  var vars = brandVars(b.c), root = document.documentElement;
  if (!first && !REDUCE) G.to(root, Object.assign({duration:.9, ease:'power2.inOut', overwrite:true}, vars));
  else for (var k in vars) root.style.setProperty(k, vars[k]);
  // the partner's texts change length (name, code, bonus) and some parts show or hide (terms link): record where every
  // block is, apply the new texts, then glide each block from its old place / size to the new one — no jumping
  var resize = !first && !REDUCE ? brandSizes() : null;
  applySite();
  if (resize) resize();
  document.querySelectorAll('.p-btn').forEach(function(x){ x.setAttribute('aria-pressed', x.dataset.id === b.id ? 'true' : 'false'); });
  var active = document.querySelector('.p-btn[data-id="' + b.id + '"]'); movePartnerPill(active, first);
  if (active){ var box = $('partners'), left = active.offsetLeft - box.clientWidth / 2 + active.offsetWidth / 2; try { box.scrollTo({left: Math.max(0, left), behavior: (first || REDUCE) ? 'auto' : 'smooth'}); } catch(e){ box.scrollLeft = left; } }
  var word = $('pWord');
  if (word){ if (!first && !REDUCE){ G.timeline().to(word, {yPercent:40, opacity:0, duration:.25, ease:'power2.in'}).add(function(){ word.textContent = b.name; }).fromTo(word, {yPercent:-40, opacity:0}, {yPercent:0, opacity:1, duration:.6, ease:'expo.out'}); } else word.textContent = b.name; }
  if (!first && !REDUCE) G.fromTo('.js-code, .js-bookmaker, .js-bonus', {opacity:0, y:6}, {opacity:1, y:0, duration:.5, stagger:.015, ease:'power2.out', clearProps:'transform'});
  if (window.phoneBrand) window.phoneBrand(b, first);
  // which side the new picture comes from: given by the caller (arrows / phone drag), else where the partner sits in the switcher
  swapHero(b, first, opts.from || (prevBrand && BRANDS.indexOf(b) < BRANDS.indexOf(prevBrand) ? -1 : 1));
  store('ps_brand', b.id);
  if (!opts.fromHash && !first){ try { history.replaceState(null, '', '#b-' + b.id); } catch(e){} }
}
(function(){
  var box = $('partners');
  BRANDS.forEach(function(b){ var bt = el('button', 'p-btn', b.name); bt.type = 'button'; bt.dataset.id = b.id; bt.setAttribute('aria-pressed', 'false'); bt.onclick = function(){ setBrand(b.id); }; box.appendChild(bt); });
  box.addEventListener('keydown', function(e){ if (e.key !== 'ArrowRight' && e.key !== 'ArrowLeft') return; var i = BRANDS.indexOf(CUR_BRAND), n = BRANDS.length; i = (i + (e.key === 'ArrowRight' ? 1 : n - 1)) % n; setBrand(BRANDS[i].id, {from: e.key === 'ArrowRight' ? 1 : -1}); var nb = box.querySelector('.p-btn[data-id="' + BRANDS[i].id + '"]'); if (nb) nb.focus(); e.preventDefault(); });
  window.addEventListener('resize', function(){ movePartnerPill(document.querySelector('.p-btn[aria-pressed="true"]'), true); });
  if (window.ResizeObserver) new ResizeObserver(function(){ movePartnerPill(document.querySelector('.p-btn[aria-pressed="true"]'), true); }).observe(box);
  if (document.fonts && document.fonts.ready) document.fonts.ready.then(function(){ movePartnerPill(document.querySelector('.p-btn[aria-pressed="true"]'), true); });
})();
/* first-screen person picture: each partner's own (a partner without one shows none).
   Switching moves it sideways, following the partner: a partner to the right (or the next one when you drag the phone left)
   comes in from the right while the old person drifts out to the left — and the other way round. Unhurried on purpose:
   the old one leaves over .9 s, the new one glides in over 1.6 s with a soft ease-out, the two overlapping so there's no
   empty moment. The new file is decoded first so it never pops in half-drawn. Reduced motion: plain .6 s crossfade.
   First load (no switch): the page's own opening rise. */
var HERO = {el: document.querySelector('.hero-person'), seq: 0, preloaded: false, out: []};
// defaults; each partner can set its own in the back office (Partners → partner → First screen picture → Switch animation)
var HERO_MOTION = {style:'slide', inMs:1600, outMs:900, delay:180, dx:140, ease:'cubic-bezier(.22,.61,.36,1)', outEase:'cubic-bezier(.45,0,.55,1)'};
function heroFrames(M, from, entering){
  // entering: from the side (slide) / from below (rise) / in place (fade); leaving goes the opposite way, a bit less far
  var d = entering ? M.dx : -Math.round(M.dx * .8);
  var t = M.style === 'rise' ? 'translateY(' + (entering ? M.dx : Math.round(M.dx * .6)) + 'px)' : M.style === 'fade' ? 'none' : 'translateX(' + (from * d) + 'px)';
  return t;
}
function heroOf(b){ return (b && b.hero) || null; }
function heroDecode(url){
  return new Promise(function(ok){
    var pre = new Image(); pre.decoding = 'async'; pre.src = url;
    var done = function(){ ok(); };
    if (pre.decode) pre.decode().then(done, done); else { pre.onload = pre.onerror = done; }
    setTimeout(done, 4000); // never wait forever on a slow network
  });
}
function heroSet(img, h){ if (h.w) img.width = h.w; else img.removeAttribute('width'); if (h.h) img.height = h.h; else img.removeAttribute('height'); img.src = h.url; }
function heroAnim(img, frames, ms, ease, delay){
  var a = img.animate(frames, {duration: ms, easing: ease, delay: delay || 0, fill: 'both'});
  return new Promise(function(ok){ a.onfinish = function(){ ok(a); }; a.oncancel = function(){ ok(null); }; });
}
function swapHero(b, first, from){
  from = from < 0 ? -1 : 1;
  var M = Object.assign({}, HERO_MOTION, (b && b.motion) || {}); if (REDUCE) M.style = 'fade';
  var img = HERO.el; if (!img) return;
  var h = heroOf(b), url = h ? h.url : null, cur = img.hidden ? null : img.getAttribute('src');
  if (url === cur) return;
  var seq = ++HERO.seq;
  if (first){
    // the server rendered another partner's picture: keep it invisible until the right one is loaded, then the normal opening rise
    if (!url){ img.hidden = true; return; }
    img.style.transition = 'none'; img.style.opacity = '0'; img.style.transform = 'translateY(40px)';
    heroSet(img, h); img.hidden = false;
    heroDecode(url).then(function(){ if (seq !== HERO.seq) return; void img.offsetWidth; img.style.transition = ''; img.style.opacity = ''; img.style.transform = ''; });
    return;
  }
  // a quick second switch: drop whatever was still leaving
  HERO.out.forEach(function(o){ if (o.parentNode) o.parentNode.removeChild(o); }); HERO.out = [];
  (url ? heroDecode(url) : Promise.resolve()).then(function(){
    if (seq !== HERO.seq) return;
    var old = cur ? img : null;
    if (old){
      HERO.out.push(old);
      old.getAnimations().forEach(function(a){ a.commitStyles && a.commitStyles(); a.cancel(); });
      old.style.transition = 'none';
      var o0 = getComputedStyle(old).opacity, t0 = getComputedStyle(old).transform; if (!t0 || t0 === 'none') t0 = 'translateX(0)';
      heroAnim(old, [{opacity:o0, transform:t0}, {opacity:0, transform:heroFrames(M, from, false)}], REDUCE ? 600 : M.outMs, REDUCE ? 'ease' : M.outEase).then(function(){
        HERO.out = HERO.out.filter(function(o){ return o !== old; });
        if (url){ if (old.parentNode) old.parentNode.removeChild(old); }
        else { old.hidden = true; old.getAnimations().forEach(function(a){ a.cancel(); }); old.style.opacity = ''; old.style.transform = ''; old.style.transition = ''; }
      });
    }
    if (!url) return;
    var next = old ? img.cloneNode(false) : img;
    if (old){ next.removeAttribute('style'); next.removeAttribute('fetchpriority'); old.parentNode.insertBefore(next, old.nextSibling); }
    next.style.transition = 'none'; next.style.opacity = '0';
    heroSet(next, h); next.hidden = false; HERO.el = next;
    heroAnim(next, [{opacity:0, transform:heroFrames(M, from, true), offset:0}, {opacity:1, offset: M.style === 'fade' ? 1 : .85}, {opacity:1, transform:'none', offset:1}], REDUCE ? 600 : M.inMs, REDUCE ? 'ease' : M.ease, REDUCE ? 0 : old ? M.delay : 0).then(function(a){
      if (seq !== HERO.seq && HERO.el !== next) return;
      // hand over from the animation to the normal style WITHOUT the page's opening fade: Safari took "invisible" (the inline
      // starting value) as the fade's start when both changed at once, so the picture vanished and faded in again. The
      // style is applied (offsetWidth) while transitions are still off — and they stay off: only the first picture fades in.
      next.style.opacity = ''; next.style.transform = ''; if (a) a.cancel(); void next.offsetWidth; next.style.transition = 'none';
    });
  });
}
// warm the other partners' pictures: when someone reaches for the switcher, or anyway once the page has settled
(function(){ var box = $('partners'); if (!box || !HERO.el) return; function warm(){ if (HERO.preloaded) return; HERO.preloaded = true; BRANDS.forEach(function(b){ var h = heroOf(b); if (h){ var i = new Image(); i.decoding = 'async'; i.src = h.url; } }); } box.addEventListener('pointerenter', warm); box.addEventListener('focusin', warm); box.addEventListener('touchstart', warm, {passive:true}); window.addEventListener('load', function(){ setTimeout(function(){ (window.requestIdleCallback || function(f){ setTimeout(f, 1); })(warm); }, 2500); }); })();
function brandFromHash(){ var m = /^#b-([a-z0-9-]+)$/.exec(location.hash); return m && brandById(m[1]) ? m[1] : null; }
window.addEventListener('hashchange', function(){ var id = brandFromHash(); if (id) setBrand(id, {fromHash:true}); });
function safeUrl(u){ return typeof u === 'string' && /^https:\/\//.test(u) ? u : ''; }
function applySite(){
  document.querySelectorAll('.js-bookmaker').forEach(function(e){ e.textContent = SITE.bookmaker; });
  document.querySelectorAll('.js-code').forEach(function(e){ e.textContent = SITE.promo; });
  document.querySelectorAll('.js-bonus').forEach(function(e){ e.textContent = SITE.bonus; });
  document.querySelectorAll('.js-pay').forEach(function(e){ e.textContent = SITE.payments; });
  var su = safeUrl(SITE.signupUrl), tu = safeUrl(SITE.termsUrl);
  document.querySelectorAll('.js-signup').forEach(function(a){ if (su){ a.href = su; a.target = '_blank'; a.rel = 'noopener sponsored'; } else { a.href = '#join'; a.removeAttribute('target'); } });
  document.querySelectorAll('.js-terms').forEach(function(a){ if (tu){ a.href = tu; a.target = '_blank'; a.rel = 'noopener'; } });
  // nothing from the back office → no empty box, no placeholder, no dead link: whatever needs it is hidden
  var have = {code: !!SITE.promo, bonus: !!SITE.bonus, pay: !!SITE.payments, signup: !!su, terms: !!tu};
  document.querySelectorAll('[data-need]').forEach(function(e){ e.hidden = !e.getAttribute('data-need').split(' ').some(function(k){ return k.charAt(0) === '!' ? !have[k.slice(1)] : have[k]; }); });
  var n = 0; document.querySelectorAll('.steps > li').forEach(function(li){ var s = li.querySelector('.n'); if (!li.hidden && s) s.textContent = String(++n); });
  LIVE.dirty = true;
}
document.addEventListener('click', function(e){
  var b = e.target.closest && e.target.closest('[data-copy-code]'); if (!b) return;
  var code = SITE.promo;
  try { navigator.clipboard.writeText(code).then(function(){ toast(S('toast.codeCopied', {code: code}), true); }, function(){ selectCode(b); }); } catch(err){ selectCode(b); }
});
function selectCode(b){ var t = b.querySelector('.js-code') || document.querySelector('.cc-code'); try { var r = document.createRange(); r.selectNodeContents(t); var s = getSelection(); s.removeAllRanges(); s.addRange(r); } catch(e){} toast(S('toast.selectCode')); }
setBrand(brandFromHash() || store('ps_brand') || cfg.defaultPartner || (BRANDS[0] && BRANDS[0].id), {fromHash:true});
function statusLabel(m){ if (m.status === 'live') return {cls:'live', text: m.ph === 'HT' ? S('match.halfTime') : m.minute ? m.minute + "'" : S('match.live')}; if (m.status === 'ft') return {cls:'ft', text:S('match.fullTime')}; return {cls:'', text: m.kickoff || S('match.upcoming')}; }
// the team's logo when the match has one (API-Football), else its initials on a colour made from the name
/** a team's round badge: its logo (API-Football) on a light disc, else its initials on a colour made from the name */
function teamBadge(name, logo){ var b = el('span', 'badge', initials(name)); b.style.background = teamColor(name);
  if (logo){ var im = el('img'); im.alt = ''; im.loading = 'lazy'; im.decoding = 'async'; im.src = logo; im.onerror = function(){ im.remove(); b.classList.remove('has-logo'); }; b.classList.add('has-logo'); b.appendChild(im); }
  return b; }
function teamEl(name, away, logo){ var t = el('div', 'team' + (away ? ' away' : '')), b = teamBadge(name, logo); var n = el('span', null, name || S('match.tbc')); if (away){ t.appendChild(n); t.appendChild(b); } else { t.appendChild(b); t.appendChild(n); } return t; }
/* The board on the home page shows the first BOARD_MAX matches of the chosen tab; "See all matches" opens the
   All matches page (filters, every match) on the same tab. */
var BOARD_MAX = 5;
function renderMatches(){
  var box = $('matches'); box.textContent = '';
  var list = LIVE.matches.filter(function(m){ return BOARD.sport === 'all' || sportOf(m) === BOARD.sport; });
  var more = $('seeAll');
  if (more && MP){ more.hidden = !list.length; more.textContent = S('board.seeAll', {n: list.length}); more.setAttribute('href', mpHref({sport: BOARD.sport})); }
  if (!list.length){ box.appendChild(el('div', 'empty', S('board.emptyEvents'))); }
  else list.slice(0, BOARD_MAX).forEach(function(m){ box.appendChild(matchCard(m, prevOdds)); });
  if (MP && MP.open) mpRender(true);   // (live scores reach the All matches page through here too)
}
/** One match card (board and All matches page). `prev` remembers each price to show ▲ / ▼ when it moves. */
function matchCard(m, prev){
    var card = el('article', 'match'); card.dataset.id = m.id; var top = el('div', 'm-top'), st = statusLabel(m), s = el('span', 'm-status ' + st.cls);
    var lg = el('span', 'lg'); lg.appendChild(svg(SPORTS[sportOf(m)].p)); lg.appendChild(el('span', null, (m.league || SPORTS[sportOf(m)].label))); top.appendChild(lg);
    if (st.cls === 'live'){ var d = el('span', 'live-dot'); d.setAttribute('aria-hidden','true'); s.appendChild(d); }
    s.appendChild(document.createTextNode(st.text)); top.appendChild(s); card.appendChild(top);
    var teams = el('div', 'm-teams'), has = m.status === 'live' || m.status === 'ft';
    teams.appendChild(teamEl(m.home, false, m.hl));
    var sc = el('div', 'score' + (has ? '' : ' pending'), has ? (Number(m.hs)||0) + ' – ' + (Number(m.as)||0) : S('match.vs'));
    teams.appendChild(sc); teams.appendChild(teamEl(m.away, true, m.al)); card.appendChild(teams);
    // the current odds; once it started without live odds: the odds before kick-off (finished: the outcome that came true)
    var cur = Number(m.o1) > 0 || Number(m.ox) > 0 || Number(m.o2) > 0, pre = !cur && m.status !== 'upcoming' && (Number(m.p1) > 0 || Number(m.p2) > 0);
    var src = pre ? {o1: m.p1, ox: m.px, o2: m.p2} : m, won = pre && m.status === 'ft' ? (Number(m.hs) > Number(m.as) ? 'o1' : Number(m.hs) < Number(m.as) ? 'o2' : 'ox') : '';
    var two = !(Number(src.ox) > 0), odds = el('div', 'odds' + (two ? ' two' : '') + (pre ? ' pre' : ''));
    (two ? [['1','o1'],['2','o2']] : [['1','o1'],['X','ox'],['2','o2']]).forEach(function(o){
      var cell = el('div', 'odd' + (won === o[1] ? ' won' : '')); cell.appendChild(el('small', null, o[0]));
      var v = el('b', null, fmtOdd(src[o[1]])), key = m.id + o[1], before = prev[key], now = Number(src[o[1]]);
      if (!pre && before != null && now !== before){ v.className = now > before ? 'up' : 'down'; v.textContent = (now > before ? '▲ ' : '▼ ') + fmtOdd(now); }
      if (!pre) prev[key] = now; cell.appendChild(v); odds.appendChild(cell); });
    if (pre) card.appendChild(el('div', 'odds-cap', S('md.preOdds')));
    if (cur || pre) card.appendChild(odds);   // no prices yet: no empty boxes
    var a = el('div', 'm-actions');
    if (m.dt){   // statistics, line-ups… (API-Football)
      var st = el('button', 'btn-text md-open'); st.type = 'button'; st.appendChild(svg('<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>')); st.appendChild(document.createTextNode(S('md.open')));
      st.onclick = function(){ mdOpen(m.id); }; a.appendChild(st);
    }
    if (a.children.length) card.appendChild(a);
    return card;
}
/* ---------- Hero ring: live & upcoming matches circling the 3D phone ----------
   The board's own match cards (matchCard, without its chat / stats buttons) on a tilted ring around the phone, live first
   then the most popular (heroMatches). Under the phone's canvas: the far side passes behind it (smaller, fainter), the near
   side in front of the headline. It turns slowly (one card's place every 6 s, 4 s on phones: RING_SECS); held while pointed at, focused, or while the
   phone is dragged; still with reduced motion. A card reached with the keyboard turns to the front. Each card → its match on the board
   (goToMatch). The ring follows the phone's slot (#dragZone): around it on desktop, behind it on phones. */
var HRG = {sig: '', cards: [], t: 2.5, hold: false, geo: null, prev: {}, bound: false};
var RING_FRONT = 2.5;   // the angle of the first card: front-left of the phone, large and not hidden by it
var RING_SECS = {desk: 6, phone: 4};   // seconds for the ring to move one card's place (phones: faster, the ring is small)
var RING_MQ = window.matchMedia('(max-width:760px), (max-width:1100px) and (orientation:portrait)');
function updateTicker(){   // (called wherever the matches change)
  var box = $('hRing'), all = $('hRingAll'); if (!box) return;
  var list = heroMatches().slice(0, 6);
  box.hidden = !list.length; if (all) all.hidden = !list.length;
  if (!list.length){ box.textContent = ''; HRG.cards = []; HRG.sig = ''; return; }
  var sig = JSON.stringify(list.map(function(m){ return [m.id, m.status, m.minute, m.ph, m.hs, m.as, m.o1, m.ox, m.o2, m.p1, m.p2, m.startsAt, m.home, m.away, m.league, m.hl, m.al]; }));
  if (sig === HRG.sig) return; HRG.sig = sig;
  var focused = document.activeElement && box.contains(document.activeElement) ? document.activeElement.dataset.id : null;
  box.textContent = '';
  HRG.cards = list.map(function(m, i){
    var c = matchCard(m, HRG.prev), act = c.querySelector('.m-actions'); if (act) act.remove();
    c.tabIndex = 0; c.setAttribute('role', 'link'); c.setAttribute('aria-label', S('hero.railShow', {home: m.home, away: m.away}));
    c.addEventListener('click', function(){ goToMatch(m.id); });
    c.addEventListener('keydown', function(e){ if (e.key === 'Enter' || e.key === ' '){ e.preventDefault(); goToMatch(m.id); } });
    c.addEventListener('focus', function(){   // keyboard focus only (a click focuses too: the card must stay under the pointer)
      var kb = true; try { kb = c.matches(':focus-visible'); } catch(e){}
      if (kb){ HRG.t = RING_FRONT - i * Math.PI * 2 / HRG.cards.length; heroRingPlace(); } });
    c.addEventListener('pointerenter', function(){ HRG.hold = true; }); c.addEventListener('pointerleave', function(){ HRG.hold = false; });
    box.appendChild(c); return c;
  });
  heroRingGeo(); heroRingPlace();
  if (focused){ var f = box.querySelector('.match[data-id="' + focused + '"]'); if (f) f.focus({preventScroll: true}); }
  if (!HRG.bound){ HRG.bound = true;
    box.addEventListener('focusin', function(){ HRG.hold = true; }); box.addEventListener('focusout', function(){ HRG.hold = false; });
    window.addEventListener('resize', function(){ heroRingGeo(); heroRingPlace(); });
    if (document.fonts && document.fonts.ready) document.fonts.ready.then(function(){ heroRingGeo(); heroRingPlace(); });
    if (!REDUCE) G.ticker.add(heroRingTick); else setTimeout(function(){ heroRingGeo(); heroRingPlace(); }, 800);
  }
}
// the ring's size and centre: around the phone as drawn (desktop: its projected outline, followed smoothly while it
// tilts), or its slot (#dragZone, phones: the phone sits in it); each card's size for centring it
function heroRingGeo(snap){
  var box = $('hRing'), z = $('dragZone'); if (!box || !z || box.hidden) return;
  var hero = box.closest('.hero'), hr = hero.getBoundingClientRect(), r = z.getBoundingClientRect(), mob = RING_MQ.matches;
  if (snap !== false) HRG.cards.forEach(function(c){ c._w = c.offsetWidth; c._h = c.offsetHeight; });
  var cw = HRG.cards.length ? HRG.cards[0]._w : (mob ? 220 : 340), side = cw / 2 * 0.81;   // (a card at the sides is drawn at ~0.81)
  var pb = !mob && window.scrollY < 40 && window.__phoneBox ? window.__phoneBox() : null;
  var to = {
    cx: (pb ? (pb.left + pb.right) / 2 : r.left + r.width / 2) - hr.left,
    cy: (pb ? pb.top + (pb.bottom - pb.top) * 0.55 : r.top + r.height * (mob ? 0.42 : 0.52)) - hr.top,
    rx: mob ? Math.max(40, hr.width / 2 - side - 10) : Math.max(200, Math.min(560, hr.width / 2 - side - 24)),
    ry: mob ? 110 : Math.min(120, (pb ? pb.bottom - pb.top : r.height) * 0.25),
    all: mob ? null : (pb ? pb.bottom + 14 : r.bottom + 40) - hr.top
  };
  if (!mob && !pb && HRG.geo && snap === false) return;   // (scrolled away: keep where it was)
  if (snap === false && HRG.geo){ var g = HRG.geo; ['cx', 'cy', 'rx', 'ry', 'all'].forEach(function(k){ g[k] = to[k] == null || g[k] == null ? to[k] : g[k] + (to[k] - g[k]) * 0.15; }); }
  else HRG.geo = to;
  var all = $('hRingAll'); if (all) all.style.top = HRG.geo.all == null ? '' : HRG.geo.all.toFixed(1) + 'px';
}
// a hero ring card under this point that the phone doesn't cover (for taps landing on the phone's drag zone)
function ringCardBeside(x, y){
  if (window.__phoneAt && window.__phoneAt(x, y)) return null;
  var list = document.elementsFromPoint ? document.elementsFromPoint(x, y) : [];
  for (var i = 0; i < list.length; i++){ var c = list[i].closest && list[i].closest('#hRing .match'); if (c) return c; }
  return null;
}
function heroRingPlace(){
  var g = HRG.geo, n = HRG.cards.length; if (!g || !n) return;
  HRG.cards.forEach(function(c, i){
    var a = HRG.t + i * Math.PI * 2 / n, s = Math.sin(a), k = (s + 1) / 2;   // k: 0 = far side, 1 = nearest
    c.style.transform = 'translate(' + (g.cx + Math.cos(a) * g.rx - c._w / 2).toFixed(1) + 'px,' + (g.cy + s * g.ry - c._h / 2).toFixed(1) + 'px) scale(' + (0.62 + 0.38 * k).toFixed(3) + ')';
    c.style.zIndex = String(Math.round(k * 100)); c.style.opacity = (0.45 + 0.55 * k).toFixed(3);
    c.style.filter = k < 0.5 ? 'blur(' + ((0.5 - k) * 3).toFixed(2) + 'px)' : '';
  });
}
function heroRingTick(time, dt){   // (GSAP ticker: dt in ms)
  if (!HRG.cards.length || HRG.hold || document.hidden || window.scrollY > window.innerHeight) return;   // (held: a card stays under the pointer)
  if (!RING_MQ.matches) heroRingGeo(false);   // follow the phone (intro, tilt)
  var z = $('dragZone');
  if (!(z && z.classList.contains('grabbing'))) HRG.t -= (Math.PI * 2 / HRG.cards.length) / (RING_MQ.matches ? RING_SECS.phone : RING_SECS.desk) * Math.min(dt || 16, 100) / 1000;
  heroRingPlace();
}

/* ---------- Springs (Motion) + the stretchy pill: used by the segmented tabs (match details) ---------- */
function SpringValue(v, response, damping, eps){ this.v = v; this.t = v; this.vel = 0; this.eps = eps || 0.05; this.cbs = []; this.anim = null; this.config(response || .5, damping || .85); }
SpringValue.prototype.config = function(response, damping){ this.stiffness = Math.pow(2 * Math.PI / response, 2); this.damping = 4 * Math.PI * damping / response; return this; };
SpringValue.prototype.on = function(f){ this.cbs.push(f); return this; };
SpringValue.prototype.emit = function(){ for (var i = 0; i < this.cbs.length; i++) this.cbs[i](this.v); };
SpringValue.prototype.set = function(v){ if (this.anim){ this.anim.stop(); this.anim = null; } this.v = this.t = v; this.vel = 0; this.emit(); return this; };
SpringValue.prototype.to = function(t, done){
  var self = this; this.t = t;
  if (REDUCE){ this.set(t); if (done) done(); return this; }
  if (this.anim) this.anim.stop();
  var last = performance.now();
  this.anim = motionAnimate(this.v, t, {type:'spring', stiffness:this.stiffness, damping:this.damping, mass:1, velocity:this.vel, restDelta:this.eps, restSpeed:this.eps * 4,
    onUpdate:function(x){ var now = performance.now(), dt = (now - last) / 1000; if (dt > 0) self.vel = (x - self.v) / dt; last = now; self.v = x; self.emit(); },
    onComplete:function(){ self.anim = null; self.v = t; self.vel = 0; self.emit(); if (done) done(); }});
  return this;
};
function Spring(v, response, damping, eps){ return new SpringValue(v, response, damping, eps); }
/* A pill whose two edges are separate springs: the leading edge moves first, so it stretches like liquid. */
function LiquidPill(pill, axis){
  var a = Spring(0, .45, .85, .1), b = Spring(0, .45, .85, .1), ready = false;
  function draw(){ var len = Math.max(0, b.v - a.v);
    if (axis === 'x'){ pill.style.transform = 'translateX(' + a.v + 'px)'; pill.style.width = len + 'px'; }
    else { pill.style.transform = 'translateY(' + a.v + 'px)'; pill.style.height = len + 'px'; } }
  a.on(draw); b.on(draw);
  return {
    move: function(start, end, show){
      pill.style.opacity = show ? 1 : 0;
      if (!ready || !show){ a.set(start); b.set(end); ready = show; return; }
      if (start > a.t){ b.config(.28, .74); a.config(.5, .88); } else { a.config(.28, .74); b.config(.5, .88); }
      a.to(start); b.to(end);
    }
  };
}

/** Segmented tabs with the gliding pill — the one tab component of the site (chat list filters, Match stats tabs, line-up
    teams). `box`: a .seg element holding <button data-f="…">; `onPick(value)` on a click / arrow key. opts.tabs: ARIA tabs
    (role tab, aria-selected, ← → keys) instead of toggle buttons (aria-pressed). The pill follows the chosen button and is
    placed again whenever the box is shown or changes size (a hidden tab, a phone turned sideways…). */
function Seg(box, onPick, opts){
  opts = opts || {};
  var pill = box.querySelector('.pill'); if (!pill){ pill = el('span', 'pill'); box.insertBefore(pill, box.firstChild); } pill.setAttribute('aria-hidden', 'true');
  var lp = LiquidPill(pill, 'x'), self = {value: null, el: box};
  var btns = function(){ return Array.prototype.slice.call(box.querySelectorAll('button[data-f]')); };
  self.place = function(){ var b = box.querySelector('button[data-f].on'); if (b && b.offsetWidth) lp.move(b.offsetLeft, b.offsetLeft + b.offsetWidth, true); };
  self.set = function(v, focus){ self.value = v;
    btns().forEach(function(x){ var on = x.dataset.f === v; x.classList.toggle('on', on);
      if (opts.tabs){ x.setAttribute('aria-selected', String(on)); x.tabIndex = on ? 0 : -1; } else x.setAttribute('aria-pressed', String(on));
      if (on && focus) x.focus(); });
    self.place(); };
  var pick = function(v, focus){ if (v === self.value) return; self.set(v, focus); onPick(v); };
  if (opts.tabs) box.setAttribute('role', 'tablist');
  btns().forEach(function(b){ b.type = 'button'; if (opts.tabs) b.setAttribute('role', 'tab');
    b.addEventListener('click', function(){ pick(b.dataset.f); });
    if (opts.tabs) b.addEventListener('keydown', function(e){ var d = e.key === 'ArrowRight' ? 1 : e.key === 'ArrowLeft' ? -1 : 0; if (!d) return; e.preventDefault();
      var l = btns(), j = (l.indexOf(b) + d + l.length) % l.length; pick(l[j].dataset.f, true); }); });
  if (window.ResizeObserver) new ResizeObserver(function(){ self.place(); }).observe(box);
  var start = btns().filter(function(b){ return b.getAttribute('aria-pressed') === 'true' || b.getAttribute('aria-selected') === 'true'; })[0];
  if (opts.value != null) self.set(opts.value); else if (start) self.set(start.dataset.f);
  return self;
}
var toastTimer = 0;
function toast(msg, ok){ var t = $('toast'); $('toastText').textContent = msg; t.classList.toggle('ok', !!ok); t.classList.add('show'); clearTimeout(toastTimer); toastTimer = setTimeout(function(){ t.classList.remove('show'); }, 2800); }

/* ---------- Page panels (All matches, Biography): title + the site behind made inert while one is open ---------- */
var CH = {site: '/' + cfg.locale, title: cfg.siteName || document.title};
function setTitle(t){ document.title = t; setTimeout(function(){ document.title = t; }, 0); setTimeout(function(){ document.title = t; }, 400); }
function siteInert(on){ ['.nav', 'main#top', 'footer', '.to-top'].forEach(function(q){ var e = document.querySelector(q); if (e){ if (on) e.setAttribute('inert', ''); else e.removeAttribute('inert'); } }); }

/* ---------- All matches page (/<locale>/matches) ----------
   Every match on the board with filters (search, sport, live / upcoming / finished, country, competition), grouped by
   competition. A page over the site: its own address (filters in the query: ?sport=&status=&country=
   &league=&q=, so a filtered list can be shared), refresh-safe, Back returns where the visitor was. Live scores update it
   (renderMatches calls mpRender). */
var MP = {base: '/' + cfg.locale + '/matches', open: false, f: {q: '', sport: 'all', status: 'all', country: '', league: ''}, prev: {}, scroll: 0};
var MP_STATUS = ['all', 'live', 'upcoming', 'ft'];
function mpHref(f){
  var u = new URLSearchParams(); f = f || {};
  if (f.q) u.set('q', f.q); if (f.sport && f.sport !== 'all') u.set('sport', f.sport); if (f.status && f.status !== 'all') u.set('status', f.status);
  if (f.country) u.set('country', f.country); if (f.league) u.set('league', f.league);
  var qs = u.toString(); return MP.base + (qs ? '?' + qs : '');
}
function mpFromUrl(){ var u = new URLSearchParams(location.search); MP.f = {q: u.get('q') || '', sport: u.get('sport') || 'all', status: MP_STATUS.indexOf(u.get('status')) > 0 ? u.get('status') : 'all', country: u.get('country') || '', league: u.get('league') || ''}; }
function mpToUrl(){ try { history.replaceState(history.state, '', mpHref(MP.f)); } catch(e){} }
function mpFold(t){ return String(t || '').normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase(); }
function mpUniq(a){ var o = []; a.forEach(function(x){ if (x && o.indexOf(x) < 0) o.push(x); }); return o; }
/** a filter <select>: rebuilt only when its choices change (keeps it open / focused while scores tick) */
function mpSelect(sel, all, opts, value){
  var sig = all + '|' + opts.map(function(o){ return o[0] + '=' + o[1]; }).join('|');
  if (sel._sig !== sig){ sel._sig = sig; sel.textContent = ''; [['', all]].concat(opts).forEach(function(o){ var op = document.createElement('option'); op.value = o[0]; op.textContent = o[1]; sel.appendChild(op); }); }
  sel.value = value; sel.hidden = !opts.length || (opts.length < 2 && !value);   // nothing to choose between: no select
}
function mpRender(fromLive){
  var f = MP.f, all = LIVE.matches, sportLabel = function(k){ return (SPORTS[k] || SPORTS.other).label; }, hist = f.status === 'ft';
  if (hist && fromLive) return;   // finished matches come from the server: a live score elsewhere changes nothing here
  // each filter offers only what the ones before it leave (sport → country → competition). Finished: the server's choices.
  var sports = mpUniq(all.map(sportOf)); if (!hist && f.sport !== 'all' && sports.indexOf(f.sport) < 0) f.sport = 'all';
  var a1 = all.filter(function(m){ return f.sport === 'all' || sportOf(m) === f.sport; });
  var countries = mpUniq(a1.map(function(m){ return m.co; })).sort(function(x, y){ return x.localeCompare(y); }); if (!hist && f.country && countries.indexOf(f.country) < 0) f.country = '';
  var a2 = a1.filter(function(m){ return !f.country || m.co === f.country; });
  var leagues = mpUniq(a2.map(function(m){ return m.league; })).sort(function(x, y){ return x.localeCompare(y); }); if (!hist && f.league && leagues.indexOf(f.league) < 0) f.league = '';
  var a3 = a2.filter(function(m){ return !f.league || m.league === f.league; });
  var words = mpFold(f.q).split(/\s+/).filter(Boolean);
  var a4 = a3.filter(function(m){ var hay = mpFold([m.home, m.away, m.league, m.co, sportLabel(sportOf(m))].join(' ')); return words.every(function(w){ return hay.indexOf(w) >= 0; }); });
  var c = hist && HIST.choices ? HIST.choices : {sports: sports, countries: countries, leagues: leagues};
  mpSelect($('mpSport'), S('board.allSports'), c.sports.map(function(k){ return [k, sportLabel(k)]; }), f.sport === 'all' ? '' : f.sport);
  mpSelect($('mpCountry'), S('mp.countryAll'), c.countries.map(function(x){ return [x, x]; }), f.country);
  mpSelect($('mpLeague'), S('mp.leagueAll'), c.leagues.map(function(l){ return [l, l]; }), f.league);
  // status chips with their counts (a status with no match is left out, unless it's the one chosen; Finished: always, the
  // server keeps every finished match)
  var cnt = {all: a4.length, live: 0, upcoming: 0, ft: 0}; a4.forEach(function(m){ cnt[m.status] = (cnt[m.status] || 0) + 1; });
  if (hist && HIST.total != null && HIST.key === histKey(f)) cnt.ft = HIST.total;
  var chips = $('mpStatus'); chips.textContent = '';
  MP_STATUS.forEach(function(k){
    if (k !== 'all' && k !== 'ft' && !cnt[k] && f.status !== k) return;
    var b = el('button', 'stab' + (k === 'live' ? ' is-live' : '')); b.type = 'button'; b.setAttribute('aria-pressed', f.status === k ? 'true' : 'false');
    if (k === 'live'){ var d = el('span', 'live-dot'); d.setAttribute('aria-hidden', 'true'); b.appendChild(d); }
    b.appendChild(document.createTextNode(S('mp.status.' + k))); b.appendChild(el('i', null, k === 'ft' && hist && HIST.total == null ? '…' : String(cnt[k] || 0)));
    b.onclick = function(){ MP.f.status = k; mpToUrl(); mpRender(); }; chips.appendChild(b);
  });
  if (hist){ mpRenderHist(); return; }
  var list = a4.filter(function(m){ return f.status === 'all' || m.status === f.status; });
  $('mpCount').textContent = list.length === 1 ? S('mp.countOne') : S('mp.count', {n: list.length});
  // grouped by competition (in board order: the group with the first live match comes first)
  var box = $('mpList'), groups = [], byKey = {};
  list.forEach(function(m){ var k = (m.co || '') + '|' + (m.league || sportLabel(sportOf(m))); if (!byKey[k]){ byKey[k] = {m: m, list: []}; groups.push(byKey[k]); } byKey[k].list.push(m); });
  box.textContent = '';
  if (!list.length){
    var e = el('div', 'empty mp-empty'); e.appendChild(el('p', null, all.length ? S('mp.empty') : S('board.emptyEvents')));
    if (f.q || f.sport !== 'all' || f.status !== 'all' || f.country || f.league){ var r = el('button', 'btn btn-secondary', S('mp.reset')); r.type = 'button'; r.onclick = function(){ MP.f = {q: '', sport: 'all', status: 'all', country: '', league: ''}; $('mpQ').value = ''; mpToUrl(); mpRender(); }; e.appendChild(r); }
    box.appendChild(e); return;
  }
  groups.forEach(function(g){
    var sec = el('section', 'mp-group'), h = el('header', 'mp-ghead'), m = g.m;
    if (m.ll){ var im = el('img'); im.alt = ''; im.loading = 'lazy'; im.src = m.ll; im.onerror = function(){ im.remove(); }; h.appendChild(im); } else h.appendChild(svg(SPORTS[sportOf(m)].p));
    var t = el('div', 'mp-gtitle'); t.appendChild(el('b', null, m.league || sportLabel(sportOf(m)))); if (m.co) t.appendChild(el('span', null, m.co)); h.appendChild(t);
    h.appendChild(el('i', null, String(g.list.length))); sec.appendChild(h);
    var grid = el('div', 'matches'); g.list.forEach(function(x){ grid.appendChild(matchCard(x, MP.prev)); }); sec.appendChild(grid);
    box.appendChild(sec);
  });
}
/* ---------- Finished: every finished match the site has (/match-api/list), newest first, a page at a time ---------- */
var HIST = {key: null, items: [], page: 0, pages: 0, total: null, more: false, loading: false, err: false, choices: null, timer: 0};
function histKey(f){ return [f.q, f.sport, f.country, f.league].join('|'); }
function histLoad(more){
  var f = MP.f, key = histKey(f);
  if (more ? (HIST.loading || !HIST.more) : HIST.key === key) return;
  if (!more){ HIST.key = key; HIST.items = []; HIST.page = 0; HIST.pages = 0; HIST.total = null; HIST.more = false; }
  HIST.loading = true; HIST.err = false;
  // next page; past the stored ones the server first fetches older days (same page number again: it filled up)
  var next = more && HIST.page >= HIST.pages && HIST.items.length % 24 ? HIST.page : HIST.page + 1;
  var u = new URLSearchParams({status: 'ft', page: String(Math.max(1, next)), limit: '24'});
  if (f.q) u.set('q', f.q); if (f.sport !== 'all') u.set('sport', f.sport); if (f.country) u.set('country', f.country); if (f.league) u.set('league', f.league);
  var redraw = function(){ if (MP.open && MP.f.status === 'ft') mpRender(); };
  fetch('/match-api/list?' + u.toString(), more ? {cache: 'no-store'} : undefined).then(function(r){ if (!r.ok) throw new Error(String(r.status)); return r.json(); }).then(function(d){
    if (HIST.key !== key) return;   // the filters changed meanwhile
    d.items.forEach(function(m){ m.kickoff = kickoffLabel(m.startsAt); });
    var seen = {}; HIST.items.forEach(function(m){ seen[m.id] = 1; });
    HIST.items = HIST.items.concat(d.items.filter(function(m){ return !seen[m.id]; })); HIST.page = d.page; HIST.more = !!d.more; HIST.pages = d.pages; HIST.total = d.total; HIST.choices = d.choices; HIST.loading = false; redraw();
  }, function(){ if (HIST.key !== key) return; HIST.loading = false; HIST.err = true; redraw(); });   // (no automatic retry: the button)
}
function mpRenderHist(){
  var f = MP.f, box = $('mpList');
  if (histKey(f) !== HIST.key){ clearTimeout(HIST.timer); HIST.timer = setTimeout(function(){ histLoad(false); mpRender(); }, f.q ? 300 : 0); }   // (typing: wait for a pause)
  $('mpCount').textContent = HIST.total == null ? '' : HIST.total === 1 ? S('mp.countOne') : S('mp.count', {n: HIST.total});
  box.textContent = '';
  var stale = histKey(f) !== HIST.key;
  if (!HIST.items.length || stale){
    var e = el('div', 'empty mp-empty');
    if (HIST.err && !stale){ e.appendChild(el('p', null, S('md.error'))); var again = el('button', 'btn btn-secondary', S('mp.retry')); again.type = 'button'; again.onclick = function(){ HIST.key = null; mpRender(); }; e.appendChild(again); }
    else if (HIST.loading || stale || HIST.total == null){ var d = el('span', 'dots3'); d.innerHTML = '<i></i><i></i><i></i>'; e.appendChild(d); e.setAttribute('aria-busy', 'true'); }
    else {
      e.appendChild(el('p', null, S('mp.empty')));
      if (f.q || f.sport !== 'all' || f.country || f.league){ var r = el('button', 'btn btn-secondary', S('mp.reset')); r.type = 'button'; r.onclick = function(){ MP.f = {q: '', sport: 'all', status: 'ft', country: '', league: ''}; $('mpQ').value = ''; mpToUrl(); mpRender(); }; e.appendChild(r); }
    }
    box.appendChild(e); return;
  }
  // by day, newest first
  var groups = [], byDay = {};
  HIST.items.forEach(function(m){ var k = m.startsAt ? dayjs(m.startsAt).format('YYYY-MM-DD') : '?'; if (!byDay[k]){ byDay[k] = {ts: m.startsAt, list: []}; groups.push(byDay[k]); } byDay[k].list.push(m); });
  groups.forEach(function(g){
    var sec = el('section', 'mp-group'), h = el('header', 'mp-ghead mp-day'), t = el('div', 'mp-gtitle');
    t.appendChild(el('b', null, g.ts ? dayLabel(g.ts) : S('mp.status.ft'))); if (g.ts) t.appendChild(el('span', null, dayjs(g.ts).format('dddd')));
    h.appendChild(t); h.appendChild(el('i', null, String(g.list.length))); sec.appendChild(h);
    var grid = el('div', 'matches'); g.list.forEach(function(x){ grid.appendChild(matchCard(x, {})); }); sec.appendChild(grid);
    box.appendChild(sec);
  });
  if (HIST.more){
    var left = HIST.total - HIST.items.length;
    var more = el('button', 'btn btn-secondary mp-more', HIST.loading ? S('md.loading') : left > 0 ? S('mp.more', {n: left}) : S('mp.older')); more.type = 'button'; more.disabled = HIST.loading;
    more.onclick = function(){ histLoad(true); mpRender(); }; box.appendChild(more);
  }
}

/* ---------- Match details: statistics, line-ups, timeline, odds before kick-off (/match-api/detail) ----------
   A panel over the page (All matches, Finished cards → "Match stats"). Esc / the backdrop / ✕ close it. */
var MD = {ask: 0, back: null, tab: null, side: null};   // (tab, side: the last ones chosen)
function mdOpen(id){
  var w = $('mdSheet'); if (!w) return;
  var ask = ++MD.ask, body = $('mdBody'); MD.back = document.activeElement;
  body.textContent = ''; var ld = el('div', 'md-loading'); var dots = el('span', 'dots3'); dots.innerHTML = '<i></i><i></i><i></i>'; ld.appendChild(dots); body.appendChild(ld);
  w.classList.add('open'); w.setAttribute('aria-hidden', 'false'); document.documentElement.classList.add('md-open'); $('mdClose').focus();
  fetch('/match-api/detail?id=' + encodeURIComponent(id)).then(function(r){ if (!r.ok) throw new Error(String(r.status)); return r.json(); }).then(function(d){ if (ask === MD.ask) mdRender(d); },
    function(){ if (ask !== MD.ask) return; body.textContent = ''; body.appendChild(el('div', 'md-loading', S('md.error'))); });
}
function mdClose(){
  var w = $('mdSheet'); if (!w || !w.classList.contains('open')) return;
  MD.ask++; w.classList.remove('open'); w.setAttribute('aria-hidden', 'true'); document.documentElement.classList.remove('md-open');
  if (MD.back && MD.back.isConnected && MD.back.focus) MD.back.focus();
}
function mdSection(title){ var s = el('section', 'md-sec'); s.appendChild(el('h3', null, title)); return s; }
var MD_EV = {goal: '⚽', own: '⚽', pen: '⚽', miss: '✕', yellow: '', red: '', red2: '', sub: '⇄', var: 'VAR'};
function mdRender(d){
  var m = d.m, x = d.details || {}, body = $('mdBody'), sportLabel = (SPORTS[sportOf(m)] || SPORTS.other).label;
  body.textContent = ''; m.kickoff = kickoffLabel(m.startsAt);
  // head: competition, round, date · teams and score · stadium, referee
  var head = el('header', 'md-head'), lg = el('div', 'md-league');
  if (m.ll){ var li = el('img'); li.alt = ''; li.src = m.ll; li.onerror = function(){ li.remove(); }; lg.appendChild(li); }
  var lt = el('div'); lt.appendChild(el('b', null, m.league || sportLabel)); lt.appendChild(el('span', null, [x.round, m.startsAt ? dayjs(m.startsAt).format('dddd D MMMM YYYY · HH:mm') : ''].filter(Boolean).join(' · '))); lg.appendChild(lt); head.appendChild(lg);
  var sc = el('div', 'md-score'), has = m.status !== 'upcoming';
  var side = function(name, logo){ var t = el('div', 'md-team'); t.appendChild(teamBadge(name, logo)); t.appendChild(el('b', null, name)); return t; };
  sc.appendChild(side(m.home, m.hl));
  var mid = el('div', 'md-mid'); mid.appendChild(el('div', 'md-big', has ? (Number(m.hs) || 0) + ' – ' + (Number(m.as) || 0) : S('match.vs')));
  var stl = statusLabel(m), stEl = el('span', 'm-status ' + stl.cls); if (stl.cls === 'live'){ var dt = el('span', 'live-dot'); dt.setAttribute('aria-hidden', 'true'); stEl.appendChild(dt); } stEl.appendChild(document.createTextNode(stl.text)); mid.appendChild(stEl);
  var sub = []; if (x.ht) sub.push(S('md.ht') + ' ' + x.ht[0] + '–' + x.ht[1]); if (x.et) sub.push(S('md.et') + ' ' + x.et[0] + '–' + x.et[1]); if (x.pen) sub.push(S('md.pen') + ' ' + x.pen[0] + '–' + x.pen[1]);
  if (sub.length) mid.appendChild(el('small', null, sub.join(' · ')));
  sc.appendChild(mid); sc.appendChild(side(m.away, m.al)); head.appendChild(sc);
  var info = [x.venue ? x.venue + (x.city ? ', ' + x.city : '') : '', x.referee ? S('md.referee', {name: x.referee}) : ''].filter(Boolean);
  if (info.length) head.appendChild(el('p', 'md-info', info.join(' · ')));
  $('mdTitle').textContent = m.home + ' – ' + m.away;
  body.appendChild(head);
  // odds before kick-off (the outcome that came true is marked)
  if (Number(m.p1) > 0 || Number(m.p2) > 0){
    var os = mdSection(S('md.preOdds')), two = !(Number(m.px) > 0), od = el('div', 'odds' + (two ? ' two' : '') + ' pre');
    var won = m.status === 'ft' ? (Number(m.hs) > Number(m.as) ? 'p1' : Number(m.hs) < Number(m.as) ? 'p2' : 'px') : '';
    (two ? [['1', 'p1'], ['2', 'p2']] : [['1', 'p1'], ['X', 'px'], ['2', 'p2']]).forEach(function(o){ var cell = el('div', 'odd' + (won === o[1] ? ' won' : '')); cell.appendChild(el('small', null, o[0])); cell.appendChild(el('b', null, fmtOdd(m[o[1]]))); od.appendChild(cell); });
    os.appendChild(od); body.appendChild(os);
  }
  // statistics · timeline · line-ups: one tab each (only the ones with something to show)
  var panes = [];
  // timeline
  var evs = (x.events || []).filter(function(e){ return e.detail !== 'shootout'; });
  if (evs.length){
    var ul = el('ol', 'md-tl');
    evs.forEach(function(e){
      var li = el('li', 'md-ev ' + e.side + ' t-' + e.t), ic = el('span', 'md-ic ' + (e.t === 'yellow' ? 'yellow' : e.t === 'red' || e.t === 'red2' ? 'red' : e.t), MD_EV[e.t] || '');
      li.appendChild(el('span', 'md-min', e.min + (e.x ? '+' + e.x : '') + "'")); li.appendChild(ic);
      var tx = el('span', 'md-evt'), who = el('b', 'notranslate', e.player || S('ev.' + (e.t === 'miss' ? 'goal' : e.t === 'sub' || e.t === 'var' ? 'goal' : e.t)));
      if (e.t === 'sub'){ tx.appendChild(el('span', 'md-in notranslate', '↑ ' + (e.other || '?'))); tx.appendChild(el('span', 'md-out notranslate', '↓ ' + (e.player || '?'))); }
      else {
        tx.appendChild(who);
        var note = e.t === 'own' ? S('ev.own') : e.t === 'pen' ? S('ev.pen') : e.t === 'miss' ? S('md.missed') : e.t === 'red2' ? S('ev.red2') : e.t === 'var' ? (e.detail || '') : e.other && e.t === 'goal' ? S('ev.assist', {name: e.other}) : '';
        if (note) tx.appendChild(el('small', null, note));
      }
      li.appendChild(tx); ul.appendChild(li);
    });
    panes.push({k: 'timeline', t: S('md.timeline'), node: ul});
  }
  // statistics: home value · bar · away value
  if (x.stats && x.stats.length){
    var list = el('div', 'md-stats');
    x.stats.forEach(function(r){
      var hv = parseFloat(r.h) || 0, av = parseFloat(r.a) || 0, tot = hv + av, row = el('div', 'md-stat');
      var top = el('div', 'md-stat-top'); top.appendChild(el('b', hv > av ? 'lead' : null, r.h == null ? '–' : String(r.h))); top.appendChild(el('span', null, S('st.' + r.k))); top.appendChild(el('b', av > hv ? 'lead' : null, r.a == null ? '–' : String(r.a))); row.appendChild(top);
      var bar = el('div', 'md-bar'), bh = el('i', 'h'), ba = el('i', 'a'); bh.style.width = (tot ? hv / tot * 100 : 50) + '%'; ba.style.width = (tot ? av / tot * 100 : 50) + '%'; bar.appendChild(bh); bar.appendChild(ba); row.appendChild(bar);
      list.appendChild(row);
    });
    panes.unshift({k: 'stats', t: S('md.stats'), node: list});   // (first)
  }
  // line-ups: starting eleven + substitutes, each with number, rating, goals, cards
  if (x.lineups && x.lineups.length){
    var lw = el('div', 'md-luwrap'), cols = el('div', 'md-lineups'), sides = el('div', 'seg md-sides');
    // small phones: one team at a time (the same tabs as everywhere); wider screens: side by side
    sides.setAttribute('role', 'group'); sides.setAttribute('aria-label', S('md.lineups'));
    var have = ['home', 'away'].filter(function(sd){ return x.lineups.some(function(z){ return z.side === sd; }); });
    cols.dataset.side = have.indexOf(MD.side) >= 0 ? MD.side : have[0];
    have.forEach(function(sd){ var sb = el('button'); sb.dataset.f = sd;
      sb.appendChild(teamBadge(sd === 'home' ? m.home : m.away, sd === 'home' ? m.hl : m.al)); sb.appendChild(el('span', null, sd === 'home' ? m.home : m.away));
      sides.appendChild(sb); });
    Seg(sides, function(sd){ MD.side = cols.dataset.side = sd; }, {value: cols.dataset.side});
    lw.appendChild(sides); lw.appendChild(cols);
    ['home', 'away'].forEach(function(sd){
      var l = x.lineups.filter(function(z){ return z.side === sd; })[0]; if (!l) return;
      var c = el('div', 'md-lu ' + sd), h = el('header'); h.appendChild(teamBadge(sd === 'home' ? m.home : m.away, sd === 'home' ? m.hl : m.al));
      var ht = el('div'); ht.appendChild(el('b', null, sd === 'home' ? m.home : m.away)); ht.appendChild(el('span', null, [l.formation, l.coach ? S('md.coach', {name: l.coach}) : ''].filter(Boolean).join(' · '))); h.appendChild(ht); c.appendChild(h);
      var pl = function(p){ var li = el('li'); li.appendChild(el('span', 'num', p.num != null ? String(p.num) : ''));
        var nm = el('span', 'pn notranslate', p.n); if (p.c) nm.appendChild(el('i', 'cap', 'C')); li.appendChild(nm);
        var tags = el('span', 'tags'); for (var i = 0; i < (p.g || 0); i++) tags.appendChild(el('i', 'g', '⚽')); if (p.y) tags.appendChild(el('i', 'yc')); if (p.rc) tags.appendChild(el('i', 'rc')); li.appendChild(tags);
        if (p.r){ var rt = el('span', 'rt ' + (p.r >= 7.5 ? 'hi' : p.r >= 6.5 ? 'mid' : 'lo'), p.r.toFixed(1)); li.appendChild(rt); }
        return li; };
      var xi = el('ol', 'md-xi'); (l.xi || []).forEach(function(p){ xi.appendChild(pl(p)); }); c.appendChild(xi);
      var played = (l.subs || []).filter(function(p){ return p.min; }), bench = (l.subs || []).filter(function(p){ return !p.min; });
      if (played.length || bench.length){ c.appendChild(el('h4', null, S('md.subs'))); var sb = el('ol', 'md-xi subs'); played.concat(bench).forEach(function(p){ var li = pl(p); if (!p.min) li.classList.add('bench'); sb.appendChild(li); }); c.appendChild(sb); }
      cols.appendChild(c);
    });
    panes.push({k: 'lineups', t: S('md.lineups'), node: lw});
  }
  if (panes.length){
    var tabs = el('div', 'seg md-tabs'), box = el('div', 'md-panes'), cur = panes.some(function(p){ return p.k === MD.tab; }) ? MD.tab : panes[0].k;
    tabs.setAttribute('aria-label', S('md.open'));
    var show = function(k){ MD.tab = k; panes.forEach(function(p){ p.pane.hidden = p.k !== k; }); };
    panes.forEach(function(p){
      var b = el('button', null, p.t); b.dataset.f = p.k; b.id = 'mdTab-' + p.k; b.setAttribute('aria-controls', 'mdPane-' + p.k);
      var pane = el('div', 'md-pane'); pane.id = 'mdPane-' + p.k; pane.setAttribute('role', 'tabpanel'); pane.setAttribute('aria-labelledby', b.id); pane.tabIndex = 0; pane.appendChild(p.node);
      p.pane = pane; tabs.appendChild(b); box.appendChild(pane);
    });
    body.appendChild(tabs); body.appendChild(box);
    Seg(tabs, show, {tabs: true, value: cur}); show(cur);
  }
  if (!evs.length && !(x.stats && x.stats.length) && !(x.lineups && x.lineups.length)) body.appendChild(el('p', 'md-none', S('md.none')));
}
(function(){
  var w = $('mdSheet'); if (!w) return;
  $('mdClose').addEventListener('click', mdClose);
  w.addEventListener('click', function(e){ if (e.target === w) mdClose(); });
  document.addEventListener('keydown', function(e){ if (e.key === 'Escape' && w.classList.contains('open')){ e.stopPropagation(); mdClose(); } }, true);
})();

/** Open / close from the address (on load, Back / Forward). */
function mpApply(){
  var e = $('allMatches'); if (!e) return;
  var open = location.pathname.replace(/\/+$/, '') === MP.base;
  if (open){
    mpFromUrl();
    if (!MP.open){ MP.open = true; e.classList.add('open'); e.setAttribute('aria-hidden', 'false'); document.documentElement.classList.add('mp-open'); document.body.classList.add('mp-open'); e.scrollTop = 0; }
    { siteInert(true); if (lenis) lenis.stop(); setTitle(S('mp.title') + ' · ' + (cfg.siteName || '')); }
    $('mpQ').value = MP.f.q; mpRender();
  } else if (MP.open){
    MP.open = false; e.classList.remove('open'); e.setAttribute('aria-hidden', 'true');
    var bioOn = typeof BIO !== 'undefined' && BIO.open && location.pathname.replace(/\/+$/, '') === BIO.base;
    if (!bioOn){ document.documentElement.classList.remove('mp-open'); document.body.classList.remove('mp-open'); }
    if (!bioOn){ siteInert(false); setTitle(CH.title); if (lenis){ lenis.start(); lenis.scrollTo(MP.scroll, {immediate: true}); } else window.scrollTo(0, MP.scroll); }
  }
}
window.addEventListener('popstate', mpApply);
document.addEventListener('click', function(e){
  if (e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
  var a = e.target.closest && e.target.closest('a[href]'); if (!a) return;
  var href = a.getAttribute('href') || '';
  if (a.id === 'mpBack'){   // back where the visitor came from (the site), or the home page when the page was opened directly
    e.preventDefault(); var st = history.state || {};
    if (st.mp && st.fromSite) history.back(); else { history.pushState(null, '', CH.site); mpApply(); }
    return;
  }
  if (href === MP.base || href.indexOf(MP.base + '?') === 0){
    e.preventDefault();
    if (!MP.open) MP.scroll = window.scrollY || 0;
    history.pushState({mp: 1, fromSite: !MP.open}, '', href); mpApply();
  }
});
$('mpQ').addEventListener('input', function(){ MP.f.q = this.value.slice(0, 80); mpToUrl(); mpRender(); });
[['mpSport', 'sport'], ['mpCountry', 'country'], ['mpLeague', 'league']].forEach(function(x){
  $(x[0]).addEventListener('change', function(){ MP.f[x[1]] = this.value || (x[1] === 'sport' ? 'all' : ''); if (x[1] !== 'league') MP.f.league = x[1] === 'sport' ? '' : MP.f.league; if (x[1] === 'sport') MP.f.country = ''; mpToUrl(); mpRender(); });
});
document.addEventListener('keydown', function(e){ if (e.key === 'Escape' && MP.open && document.activeElement !== $('mpQ')) $('mpBack').click(); });
/* ---------- Biography page (/<locale>/about) ----------
   The owner's biography (server-rendered in Site.tsx from the back office → Biography). A page over the site like All
   matches: own address, refresh-safe, Back returns where the visitor was; its section links scroll inside it. */
var BIO = {base: '/' + cfg.locale + '/about', open: false, scroll: 0};
function bioApply(){
  var e = $('bio'); if (!e) return;
  var open = location.pathname.replace(/\/+$/, '') === BIO.base;
  if (open){
    if (!BIO.open){ BIO.open = true; e.classList.add('open'); e.setAttribute('aria-hidden', 'false'); document.documentElement.classList.add('mp-open'); document.body.classList.add('mp-open'); if (!location.hash) e.scrollTop = 0; }
    { siteInert(true); if (lenis) lenis.stop(); var h = e.querySelector('#bioName'); setTitle((h ? h.textContent + ' · ' : '') + (cfg.siteName || '')); }
    if (location.hash && location.hash.indexOf('#bio-') === 0){ var t = e.querySelector(location.hash); if (t) t.scrollIntoView(); }
  } else if (BIO.open){
    BIO.open = false; e.classList.remove('open'); e.setAttribute('aria-hidden', 'true');
    if (!MP.open){ document.documentElement.classList.remove('mp-open'); document.body.classList.remove('mp-open'); }
    if (!MP.open){ siteInert(false); setTitle(CH.title); if (lenis){ lenis.start(); lenis.scrollTo(BIO.scroll, {immediate: true}); } else window.scrollTo(0, BIO.scroll); }
  }
}
window.addEventListener('popstate', bioApply);
document.addEventListener('click', function(e){
  if (e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
  var a = e.target.closest && e.target.closest('a[href]'); if (!a) return;
  var href = a.getAttribute('href') || '';
  if (a.id === 'bioBack'){ e.preventDefault(); var st = history.state || {}; if (st.bio && st.fromSite) history.back(); else { history.pushState(null, '', CH.site); bioApply(); } return; }
  if (href === BIO.base && $('bio')){ e.preventDefault(); if (!BIO.open) BIO.scroll = window.scrollY || 0; history.pushState({bio: 1, fromSite: !BIO.open}, '', href); bioApply(); return; }
  // a section link inside the page: smooth scroll there (address unchanged, so Back still leaves the page)
  if (href.indexOf('#bio-') === 0 && a.closest('#bio')){ e.preventDefault(); var t = $('bio').querySelector(href); if (t) t.scrollIntoView({behavior: REDUCE ? 'auto' : 'smooth', block: 'start'}); }
});
document.addEventListener('keydown', function(e){ if (e.key === 'Escape' && BIO.open) $('bioBack').click(); });
/* ================= Data: the matches come with the page, then live from the server (engine/live.ts) ================= */
LIVE.matches = (cfg.matches || []).map(function(m){ var o = Object.assign({}, m); o.kickoff = kickoffLabel(m.startsAt); return o; });
renderSportTabs(); renderMatches(); updateTicker(); LIVE.dirty = true; mpApply(); bioApply();
connectLive(cfg, function(list){
  LIVE.matches = list.map(function(m){ var o = Object.assign({}, m); o.kickoff = kickoffLabel(m.startsAt); return o; });
  renderSportTabs(); renderMatches(); updateTicker(); LIVE.dirty = true;
});

/* ================= 3D phone ================= */
(function(){
  var canvas = $('phone3d'), renderer;
  // three r150+ changed colour management and light units; these two settings keep the prototype's (r128) look
  THREE.ColorManagement.enabled = false;
  var LIGHT_K = Math.PI;
  try { renderer = new THREE.WebGLRenderer({canvas:canvas, antialias:true, alpha:true}); }
  catch(e){ document.documentElement.classList.add('no-gl'); canvas.style.display = 'none'; return; }
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.outputColorSpace = THREE.SRGBColorSpace; renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = 1.05; renderer.setClearColor(0x000000, 0);
  var scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(30, 1, 0.1, 100); camera.position.set(0, 0, 12);

  var pmrem = new THREE.PMREMGenerator(renderer), env = new THREE.Scene();
  env.add(new THREE.Mesh(new THREE.BoxGeometry(20,20,20), new THREE.MeshBasicMaterial({color:0x12233d, side:THREE.BackSide})));
  function panel(w,h,c,x,y,z,ry,rx){ var m = new THREE.Mesh(new THREE.PlaneGeometry(w,h), new THREE.MeshBasicMaterial({color:c, side:THREE.DoubleSide})); m.position.set(x,y,z); m.rotation.set(rx||0, ry||0, 0); env.add(m); }
  panel(10,3,0xffffff,0,8,2,0,Math.PI/2); panel(3,8,0x7CC242,-8,0,2,Math.PI/2); panel(3,8,0x4C9BFF,8,0,2,-Math.PI/2); panel(8,2,0xffffff,0,-2,9,0);
  scene.environment = pmrem.fromScene(env, 0.04).texture;
  scene.add(new THREE.AmbientLight(0xffffff, 0.25 * LIGHT_K));
  var key = new THREE.DirectionalLight(0xffffff, 1.2 * LIGHT_K); key.position.set(-4,5,6); scene.add(key);
  var rimA = new THREE.DirectionalLight(0x4C9BFF, 1.6 * LIGHT_K); rimA.position.set(6,2,-4); scene.add(rimA);
  var rimB = new THREE.DirectionalLight(0x7CC242, 1.0 * LIGHT_K); rimB.position.set(-6,-3,-3); scene.add(rimB);

  function rrShape(w,h,r){ var s = new THREE.Shape(), x = -w/2, y = -h/2; s.moveTo(x+r,y); s.lineTo(x+w-r,y); s.quadraticCurveTo(x+w,y,x+w,y+r); s.lineTo(x+w,y+h-r); s.quadraticCurveTo(x+w,y+h,x+w-r,y+h); s.lineTo(x+r,y+h); s.quadraticCurveTo(x,y+h,x,y+h-r); s.lineTo(x,y+r); s.quadraticCurveTo(x,y,x+r,y); return s; }
  function planarUV(geo,w,h){ var p = geo.attributes.position, uv = new Float32Array(p.count*2); for (var i=0;i<p.count;i++){ uv[i*2]=p.getX(i)/w+0.5; uv[i*2+1]=p.getY(i)/h+0.5; } geo.setAttribute('uv', new THREE.BufferAttribute(uv,2)); return geo; }
  var W = 1.44, Hh = 3.04, R = 0.24, DEPTH = 0.14, BT = 0.05, BS = 0.05, FRONT = DEPTH/2 + BT;
  var phone = new THREE.Group(), spin = new THREE.Group(); spin.add(phone); scene.add(spin);
  var bodyGeo = new THREE.ExtrudeGeometry(rrShape(W,Hh,R), {depth:DEPTH, bevelEnabled:true, bevelThickness:BT, bevelSize:BS, bevelSegments:6, curveSegments:24}); bodyGeo.translate(0,0,-DEPTH/2);
  var frameMat = new THREE.MeshPhysicalMaterial({color:0x8a96a8, metalness:1, roughness:0.28, clearcoat:0.3});
  phone.add(new THREE.Mesh(bodyGeo, frameMat));
  var front = new THREE.Mesh(new THREE.ShapeGeometry(rrShape(W+0.06,Hh+0.06,R+0.02),24), new THREE.MeshPhysicalMaterial({color:0x050707, roughness:0.08, clearcoat:1, clearcoatRoughness:0.05})); front.position.z = FRONT+0.002; phone.add(front);
  var SW = W-0.1, SH = Hh-0.1, sc = document.createElement('canvas'); sc.width = 640; sc.height = Math.round(640*SH/SW);
  var tex = new THREE.CanvasTexture(sc); tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = renderer.capabilities.getMaxAnisotropy();
  var screen = new THREE.Mesh(planarUV(new THREE.ShapeGeometry(rrShape(SW,SH,R-0.05),24),SW,SH), new THREE.MeshBasicMaterial({map:tex, toneMapped:false})); screen.position.z = FRONT+0.004; phone.add(screen);
  var sheen = new THREE.Mesh(new THREE.ShapeGeometry(rrShape(SW,SH,R-0.05),24), new THREE.MeshPhysicalMaterial({color:0xffffff, transparent:true, opacity:0.05, roughness:0.05, clearcoat:1})); sheen.position.z = FRONT+0.006; phone.add(sheen);
  var back = new THREE.Mesh(new THREE.ShapeGeometry(rrShape(W+0.06,Hh+0.06,R+0.02),24), new THREE.MeshPhysicalMaterial({color:0x123A6E, metalness:0.25, roughness:0.35, clearcoat:0.8, clearcoatRoughness:0.25}));
  back.position.z = -FRONT-0.002; back.rotation.y = Math.PI; phone.add(back);
  var plate = new THREE.Mesh(new THREE.ExtrudeGeometry(rrShape(0.62,0.66,0.16), {depth:0.03, bevelEnabled:true, bevelThickness:0.02, bevelSize:0.02, bevelSegments:4, curveSegments:16}), new THREE.MeshPhysicalMaterial({color:0x1A4C8C, metalness:0.3, roughness:0.2, clearcoat:1}));
  plate.position.set(0.33,1.0,-FRONT-0.005); plate.rotation.y = Math.PI; phone.add(plate);
  var ringMat = new THREE.MeshPhysicalMaterial({color:0xc4cedb, metalness:1, roughness:0.2}), lensMat = new THREE.MeshPhysicalMaterial({color:0x020404, roughness:0.05, clearcoat:1});
  [[0.18,1.15],[0.18,0.85],[0.47,1.0]].forEach(function(p){ var ring = new THREE.Mesh(new THREE.CylinderGeometry(0.11,0.115,0.07,40), ringMat); ring.rotation.x = Math.PI/2; ring.position.set(p[0],p[1],-FRONT-0.07); phone.add(ring);
    var lens = new THREE.Mesh(new THREE.CircleGeometry(0.08,40), lensMat); lens.position.set(p[0],p[1],-FRONT-0.106); lens.rotation.y = Math.PI; phone.add(lens); });
  var flash = new THREE.Mesh(new THREE.CircleGeometry(0.035,24), new THREE.MeshBasicMaterial({color:0xFFF1D6})); flash.position.set(0.47,1.22,-FRONT-0.041); flash.rotation.y = Math.PI; phone.add(flash);
  var logo = new THREE.Mesh(new THREE.RingGeometry(0.1,0.16,48), new THREE.MeshPhysicalMaterial({color:0x7CC242, metalness:0.5, roughness:0.25})); logo.position.set(0,0,-FRONT-0.004); logo.rotation.y = Math.PI; phone.add(logo);
  [[W/2+BS+0.01,0.7,0.42],[-W/2-BS-0.01,0.95,0.22],[-W/2-BS-0.01,0.55,0.36],[-W/2-BS-0.01,0.12,0.36]].forEach(function(b){ var m = new THREE.Mesh(new THREE.BoxGeometry(0.03,b[2],0.07), frameMat); m.position.set(b[0],b[1],0); phone.add(m); });

  var C = {bg:'#081A30', card:'#10305A', line:'#1D4170', light:'#F2F7FF', mute:'#9DB3CF', blue:'#1F6FE0', green:'#7CC242', ink:'#0B1F05', yellow:'#FFC93C', live:'#FF4D4D', wall:'#0A2140', bin:'#14385F', bout:'#1F5FB8'};
  var g = sc.getContext('2d'), X = sc.width, Y = sc.height;
  function rr(x,y,w,h,r){ g.beginPath(); g.moveTo(x+r,y); g.arcTo(x+w,y,x+w,y+h,r); g.arcTo(x+w,y+h,x,y+h,r); g.arcTo(x,y+h,x,y,r); g.arcTo(x,y,x+w,y,r); g.closePath(); }
  function txt(s,x,y,size,w,c,al){ g.font = (w||600)+' '+size+'px Manrope, "Segoe UI", sans-serif'; g.fillStyle = c; g.textAlign = al||'left'; g.fillText(s,x,y); }
  function disp(s,x,y,size,c,al){ g.font = size+'px Anton, Impact, sans-serif'; g.fillStyle = c; g.textAlign = al||'left'; g.fillText(String(s).toUpperCase(),x,y); }
  function fit(s,max,size,w){ g.font = (w||700)+' '+size+'px Manrope, sans-serif'; s = String(s||''); while (s.length > 3 && g.measureText(s).width > max) s = s.slice(0,-2); return s; }
  // team logos for the phone screen (the logo host allows cross-origin use, so the WebGL texture stays usable);
  // drawn once loaded (the screen redraws), initials until then or if one fails
  var LOGOS = {};
  function logoImg(url){ if (!url) return null; var im = LOGOS[url];
    if (!im){ im = LOGOS[url] = new Image(); im.crossOrigin = 'anonymous'; im.decoding = 'async'; im.onload = function(){ LIVE.dirty = true; }; im.onerror = function(){ im.bad = true; }; im.src = url; }
    return im.complete && im.naturalWidth && !im.bad ? im : null; }
  function badge(n,x,y,r,logo){ var im = logoImg(logo); g.beginPath(); g.arc(x,y,r,0,Math.PI*2); g.fillStyle = im ? '#fff' : teamColor(n); g.fill();
    if (im){ var k = Math.min((r*1.5)/im.naturalWidth, (r*1.5)/im.naturalHeight), w = im.naturalWidth*k, h = im.naturalHeight*k; g.drawImage(im, x-w/2, y-h/2, w, h); }
    else txt(initials(n), x, y+r*0.35, r*0.9, 800, '#fff', 'center'); }
  function status(){ txt('9:41',54,62,26,700,C.light); rr(X/2-90,24,180,52,26); g.fillStyle='#000'; g.fill(); for (var i=0;i<4;i++){ g.fillStyle=C.light; g.fillRect(X-150+i*10,56-i*5,6,8+i*5); } rr(X-96,42,46,22,6); g.strokeStyle=C.light; g.lineWidth=2.5; g.stroke(); g.fillStyle=C.light; g.fillRect(X-92,46,32,14); }
  function header(t,s){ g.fillStyle = C.bg; g.fillRect(0,0,X,Y); status(); disp(t,48,174,64,C.light); if (s) txt(s,48,222,26,700,C.mute); }
  // the selected partner's name as a big wordmark at the top of the app
  var BA = {t:1}, phoneName = null;                       // the name on the phone only changes while its back faces you
  function eo(x){ x = Math.max(0, Math.min(1, x)); return 1 - Math.pow(1 - x, 3); }
  function brandHead(sub){
    g.fillStyle = C.bg; g.fillRect(0,0,X,Y); status();
    var nm = String(phoneName || SITE.bookmaker || '').toUpperCase(), sz = 176; g.font = sz + 'px Anton, Impact, sans-serif';
    while (sz > 60 && g.measureText(nm).width > X - 92){ sz -= 4; g.font = sz + 'px Anton, Impact, sans-serif'; }
    var base = 104 + Math.round(sz * 0.9), t = BA.t;
    if (t >= 1) disp(nm, 46, base, sz, C.light);
    else {
      // letters rise out of a mask one after another
      g.save(); g.beginPath(); g.rect(30, base - sz * 1.02, X - 60, sz * 1.1); g.clip();
      g.font = sz + 'px Anton, Impact, sans-serif'; g.textAlign = 'left'; g.fillStyle = C.light;
      var x = 46, n = nm.length;
      for (var i = 0; i < n; i++){ var ch = nm[i], w = g.measureText(nm.slice(0, i + 1)).width - g.measureText(nm.slice(0, i)).width;
        var p = eo((t - i * (0.45 / Math.max(1, n))) / 0.55); g.globalAlpha = Math.min(1, p * 1.4); g.fillText(ch, x, base + (1 - p) * sz * 1.05); x += w; }
      g.restore(); g.globalAlpha = 1;
    }
    var bw = 96 * eo((t - 0.35) / 0.65); if (bw > 1){ rr(48, base + 22, bw, 11, 5.5); g.fillStyle = C.green; g.fill(); }
    if (sub){ g.globalAlpha = eo((t - 0.45) / 0.55); txt(sub, 162 - (1 - g.globalAlpha) * 24, base + 36, 26, 700, C.mute); g.globalAlpha = 1; }
    return base + 74;
  }
  function revealBrand(delay){ if (REDUCE){ BA.t = 1; return; } G.killTweensOf(BA); BA.t = 0;
    G.to(BA, {t:1, duration:1.05, delay:delay || 0, ease:'none', onUpdate:function(){ if (shown === 0 || shown === 2) showScreen(shown, true); }, onComplete:function(){ showScreen(shown, true); }}); }
  var TABS = [S('phone.tab.live'), S('phone.tab.odds'), S('phone.tab.chat'), S('phone.tab.promo')];
  function tabbar(a){ var y = Y-150; rr(36,y,X-72,104,26); g.fillStyle = C.card; g.fill(); TABS.forEach(function(l,i){ var x = 36+(X-72)*(i+0.5)/4; if (i===a){ rr(x-62,y+18,124,68,18); g.fillStyle=C.green; g.fill(); txt(l,x,y+62,24,800,C.ink,'center'); } else txt(l,x,y+62,24,700,C.mute,'center'); }); rr(X/2-80,Y-26,160,8,4); g.fillStyle=C.light; g.fill(); }
  function matches(){ var h = heroMatches(); return h.length ? h : LIVE.matches.length ? LIVE.matches : [{home:S('phone.home'), away:S('phone.away'), status:'upcoming', kickoff:S('phone.soon'), league:S('phone.matchday')}]; }
  // where the match cards are on the Live screen (canvas px), so a tap on the phone can open that match on the board
  var HITS = [];
  var screens = [
    function live(){ var cy = brandHead(S('phone.liveSub')); var ms = matches(), m = ms[0];   // live first, then the most popular; an upcoming one if nothing is live
      HITS = [];
      cy = Math.min(cy, 380); HITS.push({id: m.id, x: 36, y: cy, w: X-72, h: 350}); rr(36,cy,X-72,350,30); var gr = g.createLinearGradient(0,cy,0,cy+350); gr.addColorStop(0,C.blue); gr.addColorStop(1,C.card); g.fillStyle = gr; g.fill();
      g.strokeStyle = 'rgba(255,255,255,.14)'; g.lineWidth = 2; g.beginPath(); g.arc(X/2,cy+175,100,0,Math.PI*2); g.stroke(); g.beginPath(); g.moveTo(X/2,cy); g.lineTo(X/2,cy+350); g.stroke();
      var isLive = m.status === 'live'; rr(X/2-95,cy+22,190,50,14); g.fillStyle = isLive ? C.live : 'rgba(0,0,0,.3)'; g.fill();
      txt(isLive ? S('phone.liveBadge') + ' ' + (m.minute ? m.minute + "'" : '') : (m.status === 'ft' ? S('phone.fullTime') : String(m.kickoff||S('phone.soonUpper'))), X/2, cy+56, 26, 800, '#fff', 'center');
      badge(m.home,138,cy+165,58,m.hl); badge(m.away,X-138,cy+165,58,m.al);
      disp((m.status==='upcoming'||!m.status) ? S('match.vs') : (Number(m.hs)||0)+' - '+(Number(m.as)||0), X/2, cy+205, 108, C.light, 'center');
      txt(fit(m.home,210,30,800),138,cy+266,30,800,C.light,'center'); txt(fit(m.away,210,30,800),X-138,cy+266,30,800,C.light,'center');
      txt(fit(SPORTS[sportOf(m)].label + ' · ' + (m.league||''),500,24,700),X/2,cy+318,24,700,'rgba(255,255,255,.8)','center');
      var y = cy + 400; txt(S('phone.alsoToday'),44,y,30,800,C.light); y += 24;
      ms.filter(function(x){ return x !== m; }).slice(0,3).forEach(function(o){
        HITS.push({id: o.id, x: 36, y: y, w: X-72, h: 118}); rr(36,y,X-72,118,22); g.fillStyle = C.card; g.fill();
        badge(o.home,80,y+38,20,o.hl); txt(fit(o.home,300,27,700),112,y+47,27,700,C.light);
        badge(o.away,80,y+84,20,o.al); txt(fit(o.away,300,27,700),112,y+93,27,700,C.light);
        var s2 = (o.status==='live'||o.status==='ft') ? (Number(o.hs)||0)+' - '+(Number(o.as)||0) : String(o.kickoff||'');
        txt(s2,X-60,y+58,32,800,o.status==='live' ? C.green : C.light,'right'); txt(SPORTS[sportOf(o)].label.toUpperCase(),X-60,y+92,18,800,C.mute,'right');
        y += 132; });
      tabbar(0); },
    function bonus(){ header(S('phone.bonusTitle'), SITE.bookmaker);
      rr(36,250,X-72,520,34); var gr = g.createLinearGradient(0,250,X,770); gr.addColorStop(0,'#1F6FE0'); gr.addColorStop(1,'#123E85'); g.fillStyle = gr; g.fill();
      g.beginPath(); g.arc(36,560,22,0,Math.PI*2); g.arc(X-36,560,22,0,Math.PI*2); g.fillStyle = C.bg; g.fill();
      // only what the partner has (no code / bonus / sign-up link → that part isn't drawn)
      if (SITE.promo) txt(S('phone.promoCode'), 76, 320, 22, 800, '#D7E6FF');
      var code = String(SITE.promo || SITE.bookmaker); var size = 92; g.font = size + 'px Anton, Impact, sans-serif'; while (size > 40 && g.measureText(code.toUpperCase()).width > X - 160){ size -= 4; g.font = size + 'px Anton, Impact, sans-serif'; }
      disp(code, 76, 320 + size + 10, size, C.light);   // no code: the partner's name in its place
      if (SITE.promo){ rr(76, 470, 220, 66, 14); g.strokeStyle = 'rgba(255,255,255,.7)'; g.lineWidth = 3; g.stroke(); txt(S('phone.copyCode'), 186, 512, 22, 800, C.light, 'center'); }
      g.setLineDash([10,10]); g.beginPath(); g.moveTo(76,600); g.lineTo(X-76,600); g.strokeStyle = 'rgba(255,255,255,.35)'; g.lineWidth = 3; g.stroke(); g.setLineDash([]);
      if (SITE.bonus){ txt(S('phone.welcomeBonus'), 76, 650, 22, 700, '#D7E6FF'); txt(fit(SITE.bonus, X-160, 32, 800), 76, 696, 32, 800, C.light); }
      if (safeUrl(SITE.signupUrl)){ rr(36, 800, X-72, 96, 18); g.fillStyle = C.green; g.fill(); txt(SITE.promo ? S('phone.signUp') : S('join.signupNoCode'), X/2, 858, 28, 800, C.ink, 'center'); }
      txt(S('phone.terms'), X/2, 940, 20, 600, C.mute, 'center');
      tabbar(3); },
    function odds(){ var y = Math.min(brandHead(S('phone.oddsSub')), 380);
      matches().slice(0,4).forEach(function(m){ rr(36,y,X-72,196,24); g.fillStyle = C.card; g.fill(); txt(fit(S('chat.matchTitle', {home: m.home, away: m.away}),X-160,24,800),66,y+50,24,800,C.light);
        txt(m.status==='live' ? S('match.live') : (m.kickoff||''), X-66, y+50, 20, 800, m.status==='live' ? C.live : C.mute, 'right');
        var two = !(Number(m.ox) > 0), cols = two ? [['1','o1'],['2','o2']] : [['1','o1'],['X','ox'],['2','o2']], bw = (X-72-60-12*(cols.length-1))/cols.length; if (!(Number(m.o1) > 0 || Number(m.ox) > 0 || Number(m.o2) > 0)) cols = []; cols.forEach(function(o,i){ var bx = 66+i*(bw+12); rr(bx,y+80,bw,88,14); g.fillStyle = C.oddBg || C.bg; g.fill(); txt(o[0],bx+22,y+134,22,700,C.yellow); txt(fmtOdd(m[o[1]]),bx+bw-22,y+136,30,800,C.yellow,'right'); });
        y += 214; }); tabbar(1); },
    /* the "community" screen: the chat is in the mobile app now, so the phone shows the "Get the app" card (#app) */
    function chatS(){ g.fillStyle = C.wall; g.fillRect(0,0,X,Y); status();
      rr(0,88,X,110,0); g.fillStyle = C.card; g.fill(); g.beginPath(); g.arc(84,143,34,0,Math.PI*2); g.fillStyle = C.green; g.fill();
      txt(S('chat.lounge'),134,138,26,800,C.light); txt(S('phone.communityChat'),134,172,20,600,C.mute);
      var card = $('app'), title = card && card.querySelector('.who b'), body = card && card.querySelector('.who div > span');
      function wrap(s, max, size, w){ g.font = (w||600)+' '+size+'px Manrope, sans-serif'; var out = [], cur = ''; String(s||'').split(/\s+/).forEach(function(x){ var tt = cur ? cur+' '+x : x; if (g.measureText(tt).width > max){ if (cur) out.push(cur); cur = x; } else cur = tt; }); if (cur) out.push(cur); return out; }
      var tl = wrap(title ? title.textContent : '', X-150, 34, 800).slice(0,3), bl = wrap(body ? body.textContent : '', X-150, 24).slice(0,5);
      var h = 70 + tl.length*44 + 20 + bl.length*34 + 40 + 2*96, y = Math.max(240, (Y - h) / 2 + 40);
      rr(36,y,X-72,h,28); g.fillStyle = C.card; g.fill(); y += 70;
      tl.forEach(function(l){ txt(l, X/2, y, 34, 800, C.light, 'center'); y += 44; }); y += 20;
      bl.forEach(function(l){ txt(l, X/2, y, 24, 600, C.mute, 'center'); y += 34; }); y += 10;
      ['App Store', 'Google Play'].forEach(function(n){ rr(96,y,X-192,76,18); g.fillStyle = '#000'; g.fill(); txt(n, X/2, y+49, 28, 800, '#fff', 'center'); y += 96; });
      rr(X/2-80,Y-26,160,8,4); g.fillStyle=C.light; g.fill(); },
    function safe(){ header(S('phone.safeTitle'), S('phone.safeSub')); g.beginPath(); g.arc(X/2,420,120,0,Math.PI*2); g.strokeStyle = C.green; g.lineWidth = 10; g.stroke(); disp('18+',X/2,460,110,C.green,'center');
      [[S('phone.safe1.title'),S('phone.safe1.body')],[S('phone.safe2.title'),S('phone.safe2.body')],[S('phone.safe3.title'),S('phone.safe3.body')]].forEach(function(t,i){ var y = 600 + i*136; rr(36,y,X-72,120,22); g.fillStyle = C.card; g.fill(); txt(t[0],72,y+54,26,800,C.light); txt(t[1],72,y+92,20,600,C.mute);
        g.beginPath(); g.arc(X-90,y+60,22,0,Math.PI*2); g.strokeStyle = C.green; g.lineWidth = 5; g.stroke(); }); tabbar(-1); }
  ];
  /* Tap on the phone: which match card of the Live screen is under the pointer? A ray from the camera through the pointer;
     it must hit the screen's face (only its front counts, so not when the phone is turned away), then the texture point
     picks the card. (Tested against the screen alone: the glass sheen lies on top of it.)
     null = not on a card (or the Live screen isn't the one shown). */
  // the phone's outline on screen (viewport px), for the hero ring around it
  var pBox = new THREE.Box3(), pV = new THREE.Vector3();
  window.__phoneBox = function(){
    spin.updateMatrixWorld(true); pBox.setFromObject(phone); if (pBox.isEmpty()) return null;
    var r = canvas.getBoundingClientRect(), o = {left: Infinity, top: Infinity, right: -Infinity, bottom: -Infinity};
    for (var i = 0; i < 8; i++){
      pV.set(i & 1 ? pBox.max.x : pBox.min.x, i & 2 ? pBox.max.y : pBox.min.y, i & 4 ? pBox.max.z : pBox.min.z).project(camera);
      var x = r.left + (pV.x + 1) / 2 * r.width, y = r.top + (1 - pV.y) / 2 * r.height;
      o.left = Math.min(o.left, x); o.right = Math.max(o.right, x); o.top = Math.min(o.top, y); o.bottom = Math.max(o.bottom, y);
    }
    return o;
  };
  var ray = new THREE.Raycaster(), ndc = new THREE.Vector2();
  window.__phoneHit = function(cx, cy){
    if (shown !== 0 || !HITS.length) return null;
    var r = canvas.getBoundingClientRect(); if (!r.width || !r.height) return null;
    ndc.set((cx - r.left) / r.width * 2 - 1, -((cy - r.top) / r.height) * 2 + 1); ray.setFromCamera(ndc, camera);
    var hit = ray.intersectObject(screen, false)[0]; if (!hit || !hit.uv) return null;
    var px = hit.uv.x * X, py = (1 - hit.uv.y) * Y;
    for (var i = 0; i < HITS.length; i++){ var h = HITS[i]; if (px >= h.x && px <= h.x + h.w && py >= h.y && py <= h.y + h.h) return h; }
    return null;
  };
  // is the phone itself (body, screen, glass) under this point? (the drag zone is wider than the phone: beside it, a tap
  // reaches what's behind, e.g. the hero ring's cards)
  window.__phoneAt = function(cx, cy){
    var r = canvas.getBoundingClientRect(); if (!r.width || !r.height) return false;
    ndc.set((cx - r.left) / r.width * 2 - 1, -((cy - r.top) / r.height) * 2 + 1); ray.setFromCamera(ndc, camera);
    return ray.intersectObject(spin, true).length > 0;
  };
  var shown = -1; function showScreen(i, force){ if (i === shown && !force) return; shown = i; screens[i](); tex.needsUpdate = true; }
  showScreen(0, true); if (document.fonts && document.fonts.ready) document.fonts.ready.then(function(){ showScreen(shown, true); });

  var size = {w:1,h:1}, mobile = false;
  // phones and portrait tablets use the stacked layout (same query as the CSS)
  var MQ = window.matchMedia ? window.matchMedia('(max-width:760px), (max-width:1100px) and (orientation:portrait)') : null;
  function resize(){ var de = document.documentElement; size.w = de.clientWidth || window.innerWidth; size.h = window.innerHeight || de.clientHeight; mobile = MQ ? MQ.matches : size.w < 761; renderer.setSize(size.w,size.h,false); camera.aspect = size.w/size.h; camera.updateProjectionMatrix(); }
  resize(); window.addEventListener('resize', resize);
  var mouse = {x:0,y:0}; window.addEventListener('pointermove', function(e){ mouse.x = e.clientX/size.w*2-1; mouse.y = -(e.clientY/size.h*2-1); }, {passive:true});
  function slotPose(){ var dz = document.getElementById('dragZone'), upp = 2 * camera.position.z * Math.tan(camera.fov * Math.PI / 360) / size.h;
    if (!dz || !dz.offsetHeight) return {x:0,y:0.85,rx:0.08,ry:-0.3,rz:0.06,s:0.86};
    var r = dz.getBoundingClientRect(), top = r.top + (window.scrollY || 0), hgt = Math.max(200, dz.offsetHeight - 50), cy = top + hgt / 2;
    var s = Math.min(hgt * upp / (Hh + 0.12), size.w * 0.6 * upp / W);
    return {x:0, y:(size.h / 2 - cy) * upp, rx:0.08, ry:-0.3, rz:0.06, s:s}; }
  function poseA(){ return mobile ? slotPose() : {x:0,y:-0.15,rx:0.14,ry:-0.45,rz:0.1,s:1.2}; }
  // phones: the phone ends the hero exactly in the first feature block's slot (see flowPose)
  function flowScale(){ var upp = 2 * camera.position.z * Math.tan(camera.fov * Math.PI / 360) / size.h; return Math.min(Math.max(160, flowSlotH * 0.8) * upp / (Hh + 0.12), size.w * 0.58 * upp / W); }
  function poseB(){
    if (!mobile) return {x:0,y:-0.35,rx:0.06,ry:0,rz:0,s:1.0};
    flowMeasure();
    var upp = 2 * camera.position.z * Math.tan(camera.fov * Math.PI / 360) / size.h, c0 = flowCallouts[0];
    var off = c0 ? c0.getBoundingClientRect().top - feat.getBoundingClientRect().top + flowSlotH / 2 : size.h * FLOW_R;   // slot 0 centre when the features reach the top
    return {x:0, y:(size.h / 2 - off) * upp, rx:0.05, ry:0, rz:0, s:flowScale()};
  }
  // phones, past the hero: the phone's place comes from the feature blocks (rides / glides down / rests on the rest line)
  function flowPose(fi){ var upp = 2 * camera.position.z * Math.tan(camera.fov * Math.PI / 360) / size.h; return {x:0, y:(size.h / 2 - fi.y) * upp, rx:0.05, ry:Math.PI * 2, rz:0, s:flowScale()}; }   // ry = where the hero's scroll turn ends
  var P = Object.assign({}, poseA());                       // scroll pose (GSAP, scrubbed)
  var O = {iy:0, iry:0, is:1, lean:0, leanX:0, flip:0, mx:0, my:0, ey:0, erx:0, es:1, drag:0, sa:0};   // sa = scroll-driven feature spin   // intro, lean, flip, pointer, exit
  var tls = [];
  function buildScroll(){
    tls.forEach(function(t){ if (t.scrollTrigger) t.scrollTrigger.kill(); t.kill(); }); tls = [];
    var A = poseA(), B = poseB(); G.set(P, A);
    var midRx = (A.rx + B.rx) / 2 + 0.5, midY = (A.y + B.y) / 2 - 0.4, midRz = (A.rz + B.rz) / 2 - 0.25;
    // one phone, one continuous move: it stays on screen and spins from the hero into the features section
    // (text scrolls over it, like on desktop). Phones use the stacked hero slot as the start pose.
    var t1 = G.timeline({scrollTrigger:{trigger:hero, start:'top top', end:'bottom top', scrub:1}, defaults:{ease:'sine.inOut'}});
    t1.to(P, {x:B.x, s:B.s, ry:B.ry + Math.PI * 2, duration:1, ease:'power2.inOut'}, 0)
      .to(P, {rx:midRx, y:midY, rz:midRz, duration:.5}, 0).to(P, {rx:B.rx, y:B.y, rz:B.rz, duration:.5}, .5);
    // after the features the phone no longer flies away: tailPose() keeps it turning with the scroll down to the footer
    tls.push(t1);
  }
  var lastH = 0;
  var lastW = -1; function relayout(force){ var de = document.documentElement, w = de.clientWidth || window.innerWidth, h = window.innerHeight; if (force !== true && w === lastW && Math.abs(h - size.h) < 2) return; lastW = w; var was = mobile; resize(); if (was !== mobile || mobile){ lastH = size.h; buildScroll(); } ScrollTrigger.refresh(); }
  var roT; if (window.ResizeObserver) new ResizeObserver(function(){ clearTimeout(roT); roT = setTimeout(relayout, 60); }).observe(document.documentElement);
  if (MQ && MQ.addEventListener) MQ.addEventListener('change', function(){ relayout(true); });
  buildScroll(); if (document.fonts && document.fonts.ready) document.fonts.ready.then(function(){ if (mobile){ buildScroll(); ScrollTrigger.refresh(); } }); lastH = size.h; window.addEventListener('resize', function(){ var was = mobile; resize(); if (was !== mobile || (mobile && Math.abs(size.h - lastH) > 120)){ lastH = size.h; buildScroll(); } ScrollTrigger.refresh(); });
  // intro: the phone drops in spinning
  if (!REDUCE) G.from(O, {iy:6, iry:-Math.PI * 2, is:0.75, duration:2, ease:'expo.out', delay:.1});
  // pointer tilt, smoothed by GSAP
  var qx = G.quickTo(O, 'mx', {duration:.9, ease:'power3'}), qy = G.quickTo(O, 'my', {duration:.9, ease:'power3'});
  window.addEventListener('pointermove', function(){ if (!REDUCE){ qx(mouse.x); qy(mouse.y); } }, {passive:true});
  // features: lean toward the active callout and flip to its screen
  var lastF = -1;
  // Features: the rotation is driven by the scroll itself. Each feature keeps the phone facing you for the first
  // part of its scroll range, then the phone turns a full 360° as you keep scrolling; the screen swaps while its back
  // faces you, so the next screen arrives exactly as the next callout appears. Scroll back and it turns back.
  // share of each feature's scroll range where the phone just faces you before it starts turning (short on phones,
  // where every bit of scroll counts)
  function FACE(){ return mobile ? 0.08 : 0.14; }
  function spinPart(f, local){ if (REDUCE || f < 0 || f > 3) return 0;   // every feature turns once, the last one too
     var fc = FACE(), x = Math.max(0, Math.min(1, (local - fc) / (1 - fc))); return x * x * (3 - 2 * x); }
  var FEAT_SCREENS = [1, 2, 3, 4];
  // Below the features the phone simply keeps going with the scroll, behind the content: it stays where the features
  // left it and turns one full 360° per section (Join → promo screen, Matchday → odds screen, footer → live screen),
  // linearly with the scroll position. The screen swaps while its back faces you. No docking, no scroll hijacking.
  var TAIL = [['#join', 1], ['#matchday', 2], ['footer', 0]].map(function(x){ return {el:document.querySelector(x[0]), screen:x[1]}; }).filter(function(x){ return x.el; });
  function tailPose(){
    if (!TAIL.length) return null;
    var h = size.h, sy = window.scrollY || 0, s0 = sy + feat.getBoundingClientRect().bottom - h;
    if (sy <= s0) return null;
    var maxS = Math.max(s0, document.documentElement.scrollHeight - h);
    // anchor k = scroll position where section k's middle reaches the middle of the screen (clamped to the page end)
    var at = [s0], scr = [FEAT_SCREENS[3]];
    TAIL.forEach(function(x){ if (x.el.hidden) return; /* (the bonus section is hidden when the partner has nothing to offer) */ var r = x.el.getBoundingClientRect(); at.push(Math.max(at[at.length - 1], Math.min(maxS, sy + r.top + r.height / 2 - h / 2))); scr.push(x.screen); });
    var k = 0; while (k < at.length - 1 && at[k + 1] <= sy) k++;
    var den = (at[k + 1] || at[k]) - at[k], u = k + (k < at.length - 1 && den >= 1 ? Math.min(1, (sy - at[k]) / den) : 0);
    return {u:u, spin: REDUCE ? 0 : u * Math.PI * 2, screen: scr[Math.min(scr.length - 1, Math.round(u))], scr:scr};
  }
  window.onFeatureChange = function(f){
    G.to(O, {lean: (f >= 0 && !mobile) ? (f % 2 === 0 ? -0.38 : 0.38) : 0, leanX: f >= 0 ? 0.04 : 0, duration:.9, ease:'power3.out'});
    if (REDUCE && f >= 0) showScreen(FEAT_SCREENS[f], true);
  };
  var t0 = performance.now(), lastDraw = 0, flipping = false, settling = false;
  window.__phoneFlipping = function(v){ flipping = v; };
  // jump state (back-to-top / nav links) and footer fade
  var jumpUntil = 0, shownPose = [0, 0, 0, 0, 0, 1], lastFrame = performance.now(), footEl = document.querySelector('footer'), lastOp = '';
  /* Menu links / back to top: the page flies past several sections. The phone stays visible and travels with the page,
     but doesn't spin: over ~½ s it settles from wherever it was into a calm upright pose facing you, keeps that pose for
     the flight, and on arrival glides (shortest way) into the destination's pose — one turn there if the screen must
     change. The callouts step aside for the flight instead of flashing through every feature. */
  var wasJumping = false, jumpFrom = null, jumpT0 = 0, landFrom = null, landK = 0, jumpFace = 0;
  window.__phoneJump = function(ms){
    jumpUntil = performance.now() + ms + 80; JUMP.until = jumpUntil;
    if (REDUCE) return;
    if (!wasJumping){ jumpFrom = shownPose.slice(); jumpT0 = performance.now(); landFrom = null; jumpFace = Math.round(jumpFrom[3] / (Math.PI * 2)) * Math.PI * 2; }   // facing you, the nearest way
    if (feat) feat.classList.add('jumping');
  };
  function blendPose(a, b, k){   // angles the shortest way round (ry carries whole turns)
    return b.map(function(v, i){ var d = v - a[i]; if (i >= 2 && i <= 4) d = Math.atan2(Math.sin(d), Math.cos(d)); return a[i] + d * k; });
  }
  // Screen changes: normally they happen while the phone's back faces you (mid-turn), so you never see a cut. When the phone is
  // facing you and the screen must change anyway (e.g. arriving at the top after "back to top"), it turns once and swaps
  // at the half turn.
  var turning = false, turnTo = -1, TWO_PI = Math.PI * 2;
  function turnToScreen(i){
    turnTo = i; if (turning) return;
    turning = true; flipping = true;
    var start = O.flip, target = (Math.round(start / TWO_PI) + 1) * TWO_PI, swapped = false;
    function done(){ if (!swapped) showScreen(turnTo, true); turning = false; flipping = false; }
    G.to(O, {flip: target, duration: 1.25, ease: 'power3.inOut', overwrite: 'auto',
      onUpdate: function(){ if (!swapped && O.flip - start >= Math.PI){ swapped = true; showScreen(turnTo, true); } }, onComplete: done, onInterrupt: done});
  }
  function wantScreen(i, facingAngle){
    if (i === shown || (turning && turnTo === i)) return;
    if (turning){ turnTo = i; return; }
    if (REDUCE || flipping || Math.cos(facingAngle) < 0.2) showScreen(i, true);   // back (or edge) towards you: swap unseen
    else turnToScreen(i);
  }
  ['wheel', 'touchstart', 'keydown'].forEach(function(ev){ window.addEventListener(ev, function(){ jumpUntil = 0; JUMP.until = 0; }, {passive:true}); });   // the user took over: the jump ends here
  /* Steady rhythm: whatever the scroll speed, the phone turns at most one turn per SPIN_SEC and its position eases after the
     scroll instead of snapping. A hard flick plays the same calm turns one after another (screens still change mid-turn).
     When it is far behind (several turns owed) it may go a little faster — 35 % more per extra turn — so it catches up
     smoothly instead of spinning on for seconds. */
  var SPIN_SEC = 0.8, tailU = null, flowY = null;
  // per-turn tumble [rx, rz, x] at the half turn, cycling — and the resting angle [ry, rz] of each stop on phones
  var TUMBLE = [[0.42, 0.24, 0.30], [-0.32, -0.36, -0.34], [0.30, 0.40, 0.26], [-0.40, -0.22, -0.28], [0.36, -0.30, 0.32]];
  var STANCE = [[-0.30, 0.07], [0.28, -0.07], [-0.24, 0.05], [0.30, -0.06], [-0.26, 0.06]];
  // eased chase with a speed limit; unit = one turn (2π for angles, 1 for tail turns); boost = extra speed per turn owed
  function steady(cur, target, dt, unit, boost){
    var d = target - cur, behind = Math.abs(d) / unit;
    var step = d * (1 - Math.exp(-dt * 9)), max = unit / SPIN_SEC * (1 + (boost == null ? 0.6 : boost) * Math.max(0, behind - 1)) * dt;
    if (Math.abs(step) > max) step = step > 0 ? max : -max;
    cur += step; return Math.abs(target - cur) < unit * 1e-4 ? target : cur;
  }
  function frame(){
    if (document.body.classList.contains('mp-open')) return;   // covered by the All matches / Biography page
    var now = performance.now(), t = (now - t0) / 1000, jumping = !REDUCE && now < jumpUntil;
    if (S2.feature < 0){
      if (jumping){}
      else if (S2.pA < 0.5 && shown !== 0 && !turning && Math.abs(Math.sin(O.flip / 2)) < 0.01) wantScreen(0, O.flip + O.drag + O.sa);
      else if (S2.pA >= 0.5 && S2.pC <= 0 && shown === 0) showScreen(1);
    }
    if (LIVE.dirty && now - lastDraw > 500){ LIVE.dirty = false; lastDraw = now; showScreen(shown, true); }
    if (!flipping && !settling && !document.querySelector('.drag-zone.grabbing')){
      var turnW = Math.PI * 2, restW = Math.round(O.flip / turnW) * turnW;
      if (Math.abs(O.flip - restW) > 0.003 && !G.isTweening(O)){ settling = true; G.to(O, {flip:restW, duration:.8, ease:'power3.out', onComplete:function(){ settling = false; }, onInterrupt:function(){ settling = false; }}); }
    }
    // scroll-driven feature spin (smoothed a little on top of Lenis)
    var TURN = Math.PI * 2, f = S2.feature;
    // phones: hand over from the hero's (smoothed) scroll pose to the feature blocks over the end of that animation, so it never jumps
    var t1p = mobile && tls[0] ? tls[0].progress() : 0, fk = Math.max(0, Math.min(1, (t1p - 0.8) / 0.2));
    var flow = mobile && fk > 0, fi = flow ? flowInfo() : null;
    if (!flow) flowY = null;
    var saTarget = flow ? (REDUCE ? 0 : (fi.k + fi.e) * TURN)   // phones: one turn per glide to the next block
      : f >= 0 ? (f + spinPart(f, S2.local)) * TURN : (S2.pC > 0 || S2.pB > 0.5 ? 4 * TURN : 0);   // after the section: the 4 turns are done (never unwind)
    var dt = Math.min(0.05, Math.max(0, (now - lastFrame) / 1000));
    if (jumping || REDUCE) O.sa = saTarget;   // during back-to-top / nav jumps the phone is held still: just follow (no turns owed afterwards)
    // inside the features: calm turns, one after another. Once a flick has carried the page past them, the turns still
    // owed finish quickly (≈ half a second) instead of the phone spinning on for seconds over the next section.
    else O.sa = steady(O.sa, saTarget, dt, TURN, f < 0 ? 4 : 0.6);
    var Dk = tailPose(), Q = P;
    // below the features: the turn per section follows the same steady rhythm
    if (Dk){ tailU = (tailU == null || jumping) ? Dk.u : steady(tailU, Dk.u, dt, 1); Dk.spin = REDUCE ? 0 : tailU * TURN; Dk.screen = Dk.scr[Math.max(0, Math.min(Dk.scr.length - 1, Math.round(tailU)))]; Dk.u = tailU; }
    else tailU = null;
    if (flow){ var FP = flowPose(fi), upp0 = 2 * camera.position.z * Math.tan(camera.fov * Math.PI / 360) / size.h;
      if (flowY == null || jumping) flowY = FP.y; else { var dy = FP.y - flowY, stepY = dy * (1 - Math.exp(-dt * 10)), maxY = size.h * upp0 * 2.4 * dt; flowY += Math.abs(stepY) > maxY ? (stepY > 0 ? maxY : -maxY) : stepY; }
      FP.y = flowY; Q = fk >= 1 ? FP : {x:P.x + (FP.x - P.x) * fk, y:P.y + (FP.y - P.y) * fk, rx:P.rx + (FP.rx - P.rx) * fk, ry:P.ry + (FP.ry - P.ry) * fk, rz:P.rz + (FP.rz - P.rz) * fk, s:P.s + (FP.s - P.s) * fk}; }   // below the features: same place, scroll-linked turn (see tailPose)
    if (wasJumping && !jumping){
      // arrived: glide from the calm flight pose into the live one (see below); the callouts come back once
      landFrom = shownPose.slice(); landK = 0; jumpFrom = null;
      if (feat){ feat.classList.remove('jumping'); animateCallouts(S2.feature, -1); }   // the arrival feature's entrance, once
    }
    wasJumping = jumping;
    if (jumping || landFrom){}   // screen changes wait for the landing glide (then: one turn if needed)
    else if (Dk){ if (Dk.screen !== shown) wantScreen(Dk.screen, O.flip + O.drag + O.sa + Dk.spin); }
    else if (f >= 0 && !REDUCE){ var si = FEAT_SCREENS[Math.max(0, Math.min(3, Math.round(O.sa / TURN)))]; if (si !== shown) wantScreen(si, O.flip + O.drag + O.sa); }
    var idle = REDUCE ? 0 : 1, exitK = 1 - Math.min(1, O.ey / 7);
    var lean = Dk ? O.lean * Math.max(0, 1 - Dk.u) : O.lean, dSpin = Dk ? Dk.spin : 0;
    var spinK = Math.max(Math.sin(O.sa % TURN / 2), Math.sin(dSpin / 2));   // 0 when facing, 1 at the half turn
    // Scroll turns are not a flat spin: mid-turn the phone also tips (rx), leans (rz) and drifts sideways (x), with a
    // different mix every turn, like the free movement on the first screen. 0 when facing you, full at the half turn.
    var turnsNow = (O.sa + dSpin) / TURN, ti = Math.floor(turnsNow + 1e-6), fr = turnsNow - ti, arc = REDUCE ? 0 : Math.sin(Math.max(0, Math.min(1, fr)) * Math.PI);
    var tb = TUMBLE[((ti % TUMBLE.length) + TUMBLE.length) % TUMBLE.length], swayX = mobile ? 0.45 : 1;
    // phones (past the hero): each stop has its own resting angle, alternating sides, instead of standing flat
    var stRy = 0, stRz = 0;
    if (flow && !REDUCE){ var sa0 = STANCE[((ti % STANCE.length) + STANCE.length) % STANCE.length], sa1 = STANCE[(((ti + 1) % STANCE.length) + STANCE.length) % STANCE.length], sm = fr * fr * (3 - 2 * fr);
      stRy = (sa0[0] + (sa1[0] - sa0[0]) * sm) * fk; stRz = (sa0[1] + (sa1[1] - sa0[1]) * sm) * fk; }
    var live = [Q.x + tb[2] * arc * swayX, Q.y + O.iy + O.ey + Math.sin(t * 1.3) * 0.06 * idle,
      Q.rx + O.leanX + O.erx - O.my * 0.12 * exitK - spinK * 0.12 + tb[0] * arc, Q.ry + O.iry + lean + stRy + O.flip + O.drag + O.sa + dSpin + O.mx * 0.22 * exitK, Q.rz + stRz + tb[1] * arc + Math.sin(t * 0.9) * 0.02 * idle,
      Q.s * O.is * O.es * (1 + Math.abs(spinK) * 0.06)];
    // jumps: during the flight a calm pose (live position, no spin / tumble / sway); then the landing glide into the live pose
    var out = live;
    if (jumping){
      // a fixed upright pose facing you (the scroll-driven pose itself turns as the page flies, so it isn't used here);
      // only the position and size follow the page
      var calm = [Q.x, Q.y + O.iy + O.ey, -0.06, jumpFace, 0, Q.s * O.is * O.es];
      var kIn = Math.min(1, (now - jumpT0) / 500); kIn = 1 - Math.pow(1 - kIn, 3);
      out = jumpFrom ? blendPose(jumpFrom, calm, kIn) : calm;
    } else if (landFrom){
      landK = Math.min(1, landK + Math.min(50, now - lastFrame) / 900); var kL = 1 - Math.pow(1 - landK, 3);
      out = blendPose(landFrom, live, kL);
      if (landK >= 1) landFrom = null;
    }
    shownPose = out; lastFrame = now;
    spin.position.set(out[0], out[1], 0); spin.rotation.set(out[2], out[3], out[4]); spin.scale.setScalar(out[5]);
    // fade a little as the footer comes into view
    var ft = footEl ? footEl.getBoundingClientRect().top : size.h, fv = Math.max(0, Math.min(1, (size.h - ft) / (size.h * 0.45)));
    var op = (1 - 0.6 * fv * fv * (3 - 2 * fv)).toFixed(3); if (op !== lastOp){ lastOp = op; canvas.style.opacity = op; }
    renderer.render(scene, camera);
  }
  function setPalette(c){ C.bg = c.night; C.card = c.panel; C.line = c.navy2; C.blue = c.blue; C.green = c.cta; C.ink = c.ink; C.yellow = c.odds; C.oddBg = c.oddBg; C.wall = c.navy; C.bin = c.navy2; C.bout = c.blue; }
  var brandMats = [[back.material, 'navy2'], [plate.material, 'blue'], [logo.material, 'cta'], [rimA, 'sky'], [rimB, 'cta']];
  window.phoneBrand = function(b, instant){
    var to = brandMats.map(function(m){ return new THREE.Color(b.c[m[1]]); });
    if (instant || REDUCE){ phoneName = b.name; brandMats.forEach(function(m, i){ m[0].color.copy(to[i]); }); setPalette(b.c); showScreen(shown, true); return; }
    var from = brandMats.map(function(m){ return m[0].color.clone(); }), k = {t:0}, dir = window.__flipDir || 1, fromDrag = window.__flipFrom != null;
    var start = fromDrag ? window.__flipFrom : O.flip, swapped = false; window.__flipDir = 1; window.__flipFrom = null;
    var target = (Math.round(start / (Math.PI * 2)) + dir) * Math.PI * 2; while (dir * (target - O.flip) < 0.4) target += dir * Math.PI * 2;
    var remaining = Math.abs(target - O.flip), dur = fromDrag ? Math.max(.45, Math.min(1.1, remaining / (Math.PI * 2) * 1.1)) : 1.15;
    G.to(k, {t:1, duration:dur, ease:fromDrag ? 'power2.out' : 'power2.inOut', onUpdate:function(){ brandMats.forEach(function(m, i){ m[0].color.copy(from[i]).lerp(to[i], k.t); }); }});
    function swapNow(){ swapped = true; phoneName = b.name; setPalette(b.c); BA.t = 0; showScreen(shown, true); revealBrand(dur * 0.22); }
    if (fromDrag && Math.cos(O.flip) < 0) swapNow();
    if (window.__phoneFlipping) window.__phoneFlipping(true);
    G.to(O, {flip: target, duration:dur, ease: fromDrag ? 'power2.out' : 'power3.inOut', overwrite:'auto', onComplete:function(){ if (window.__phoneFlipping) window.__phoneFlipping(false); if (!swapped) swapNow(); }, onInterrupt:function(){ if (window.__phoneFlipping) window.__phoneFlipping(false); if (!swapped) swapNow(); }, onUpdate:function(){ if (!swapped && Math.cos(O.flip) < 0) swapNow(); }});
  };
  if (CUR_BRAND) window.phoneBrand(CUR_BRAND, true);
  window.__phoneO = O;
  window.__phonePose = function(){ return shownPose.slice(); };   // read-only: the pose drawn last (for checks)
  G.ticker.add(frame);
})();
  // drag the phone: it follows your finger; let go past the threshold and it spins into the next partner
  (function(){
    var O = window.__phoneO || {drag:0};
    var zone = $('dragZone'), hint = $('dragHint'); if (!zone || !BRANDS.length) return;
    var K = 0.011, TH = 70;
    function step(dir){ var i = BRANDS.indexOf(CUR_BRAND), n = BRANDS.length; return BRANDS[(i + dir + n) % n].id; }
    function press(){ zone.classList.add('grabbing'); G.killTweensOf(O, 'drag,flip'); if (hint) hint.classList.add('gone'); }
    function move(dx){ O.drag = (dx * K) / (1 + Math.abs(dx) / 600); }
    function release(dx){
      zone.classList.remove('grabbing');
      if (Math.abs(dx) > TH){ var dir = O.drag < 0 ? -1 : 1; G.killTweensOf(O, 'flip'); var base = O.flip; O.flip = base + O.drag; O.drag = 0;
        window.__flipDir = dir; window.__flipFrom = base; setBrand(step(dx < 0 ? 1 : -1), {from: dx < 0 ? 1 : -1}); }
      else { var turn = Math.PI * 2, total = O.flip + O.drag, rest = Math.round(total / turn) * turn; O.flip = total; O.drag = 0;
        G.to(O, {flip: rest, duration:1.2, ease:'elastic.out(1, .45)'}); }
    }
    var proxy = document.createElement('div');
    Draggable.create(proxy, {trigger:zone, type:'x', lockAxis:true, allowNativeTouchScrolling:true, zIndexBoost:false,
      onPress:press, onDrag:function(){ move(this.x); }, onRelease:function(){ var dx = this.x; G.set(proxy, {x:0}); this.update(); release(dx); },
      // a tap (no drag) on a match card of the phone's Live screen → that match on the board
      // beside the phone (the zone is wider than it): a hero ring card under the tap → that match
      onClick:function(e){ var p = (e && e.changedTouches && e.changedTouches[0]) || e; if (!p) return;
        var h = window.__phoneHit && window.__phoneHit(p.clientX, p.clientY); if (h){ goToMatch(h.id); return; }
        var c = ringCardBeside(p.clientX, p.clientY); if (c) goToMatch(c.dataset.id); }});
    // a hand cursor over a match card, grab elsewhere (inline: Draggable sets the zone's cursor inline too)
    zone.addEventListener('pointermove', function(e){ if (e.pointerType !== 'mouse' || zone.classList.contains('grabbing')) return;
      var side = ringCardBeside(e.clientX, e.clientY); HRG.hold = !!side;   // (a ring card under the zone: hold the ring like a hover on it)
      zone.style.cursor = side || (window.__phoneHit && window.__phoneHit(e.clientX, e.clientY)) ? 'pointer' : 'grab'; }, {passive: true});
    zone.addEventListener('pointerleave', function(){ HRG.hold = false; });
  })();
}
