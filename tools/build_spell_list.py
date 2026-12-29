#!/usr/bin/env python3
"""Собирает автономную страницу «Список заклинаний» для фиксации новых названий.

Источники: data/balance.json, src/ui/strongholds/atlas.gd и assets/strongholds/spells.png.
Результат: spell_list.html в корне проекта. Страница работает без сервера и сети,
предложения сохраняются в localStorage браузера и выгружаются в CSV.
"""
from __future__ import annotations

import base64
import json
import re
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BALANCE = ROOT / "data" / "balance.json"
ATLAS_GD = ROOT / "src" / "ui" / "strongholds" / "atlas.gd"
ATLAS_PNG = ROOT / "assets" / "strongholds" / "spells.png"
OUTPUT = ROOT / "spell_list.html"

# Порядок карт внутри групп повторяет привычный обзор заклинаний.
# Новые id, которых здесь нет, добавляются в конец своей группы по алфавиту.
GROUPS = [
    ("target", "На поле", [
        "meteor", "burst", "fire_wall", "poison", "ice", "gravity", "wall",
        "dome", "heal_area", "summon_demon", "summon_necromancer",
    ]),
    ("instant", "По нажатию", [
        "lightning", "freeze_all", "polymorph", "shuffle", "rage",
        "summon_lancer", "summon_3", "summon_5", "summon_8",
        "revive_1", "revive_2", "revive_3",
    ]),
    ("passive", "Пассивные", [
        "armor_1", "armor_2", "armor_3",
        "crit_1", "crit_2", "crit_3",
        "haste_1", "haste_2", "haste_3",
        "healing_2", "healing_3", "healing_4",
        "xp_2", "xp_3", "xp_4",
        "loot_boost",
    ]),
]

TEMPLATE = r"""<!doctype html>
<!-- Сгенерировано tools/build_spell_list.py из data/balance.json, src/ui/strongholds/atlas.gd и assets/strongholds/spells.png. -->
<html lang="ru">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Властелин Хаоса — список заклинаний и предложения по названиям</title>
<style>
:root {
  color-scheme: dark;
  --bg: #0a1019;
  --panel: #121d2d;
  --panel-2: #172538;
  --line: #293b54;
  --line-soft: #223147;
  --line-strong: #3d5575;
  --text: #e9edf4;
  --muted: #91a4be;
  --faint: #6f839d;
  --gold: #e0bc7a;
  --gold-bright: #f4d7a0;
  --target: #e28c72;
  --instant: #86b9e8;
  --passive: #92c8a4;
  --danger: #df8a7e;
  --radius: 10px;
  --shadow: 0 10px 30px rgba(0, 0, 0, .28);
}
* { box-sizing: border-box; }
[hidden] { display: none !important; }
html { scrollbar-color: var(--line-strong) var(--bg); }
body {
  margin: 0;
  background:
    radial-gradient(1100px 500px at 86% -180px, rgba(192, 148, 72, .12), transparent 65%),
    radial-gradient(900px 520px at -10% 0, rgba(57, 75, 104, .28), transparent 60%),
    var(--bg);
  color: var(--text);
  font: 15px/1.5 -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
  -webkit-font-smoothing: antialiased;
}
button, input { font: inherit; }
.wrap { width: min(1500px, calc(100% - 40px)); margin: 0 auto; }
.sr-only {
  position: absolute; width: 1px; height: 1px; padding: 0; margin: -1px;
  overflow: hidden; clip: rect(0, 0, 0, 0); white-space: nowrap; border: 0;
}

.hero { padding: 34px 0 24px; border-bottom: 1px solid var(--line-soft); }
.hero-row { display: flex; align-items: flex-end; justify-content: space-between; gap: 28px; flex-wrap: wrap; }
.hero-copy { flex: 1 1 560px; min-width: 0; }
.eyebrow { color: var(--gold); font-size: 11px; font-weight: 700; letter-spacing: .18em; text-transform: uppercase; margin-bottom: 8px; }
h1 {
  margin: 0 0 12px;
  font: 700 clamp(30px, 3.2vw, 44px)/1.08 Georgia, "PT Serif", serif;
  color: var(--gold-bright);
  letter-spacing: .01em;
}
.lead { margin: 0; max-width: 840px; color: #c6d2e2; }
.lead code, .foot code {
  font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
  font-size: .9em;
  color: #d9c59e;
  background: rgba(192, 148, 72, .1);
  border: 1px solid rgba(192, 148, 72, .2);
  padding: 1px 5px;
  border-radius: 4px;
}
.note { margin: 8px 0 0; color: var(--muted); font-size: 13px; max-width: 840px; }
.stats { display: flex; gap: 8px; flex-wrap: wrap; flex: 0 0 auto; }
.stat {
  min-width: 108px;
  padding: 12px 14px 10px;
  background: linear-gradient(180deg, rgba(30, 45, 67, .78), rgba(18, 29, 45, .9));
  border: 1px solid var(--line);
  border-radius: var(--radius);
  text-align: center;
  box-shadow: var(--shadow);
}
.stat strong {
  display: block;
  font: 700 28px/1.1 Georgia, "PT Serif", serif;
  color: var(--gold-bright);
  font-variant-numeric: tabular-nums;
}
.stat span { display: block; margin-top: 4px; color: var(--muted); font-size: 12px; }

.toolbar {
  position: sticky;
  top: 0;
  z-index: 20;
  background: rgba(10, 16, 25, .93);
  backdrop-filter: blur(10px);
  border-bottom: 1px solid var(--line);
  box-shadow: 0 8px 20px rgba(0, 0, 0, .25);
}
.toolbar .wrap { padding: 12px 0; display: flex; flex-direction: column; gap: 10px; }
.toolbar-row { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
.search { flex: 1 1 300px; min-width: 240px; display: flex; }
.search input {
  width: 100%;
  padding: 10px 14px;
  border: 1px solid var(--line-strong);
  border-radius: 8px;
  background: #0d1623;
  color: var(--text);
  outline: none;
}
.search input::placeholder, .add-input::placeholder { color: var(--faint); }
.search input:focus-visible, .add-input:focus-visible {
  border-color: var(--gold);
  box-shadow: 0 0 0 3px rgba(224, 188, 122, .16);
}
.filters { display: flex; gap: 6px; flex-wrap: wrap; }
.filter {
  display: inline-flex;
  align-items: center;
  gap: 7px;
  border: 1px solid var(--line);
  background: #101a29;
  color: #c2d0e2;
  border-radius: 8px;
  padding: 8px 12px;
  font-size: 14px;
  cursor: pointer;
}
.filter span { color: var(--faint); font-size: 12px; font-variant-numeric: tabular-nums; }
.filter:hover { border-color: var(--line-strong); }
.filter.active {
  background: rgba(224, 188, 122, .14);
  border-color: rgba(224, 188, 122, .58);
  color: var(--gold-bright);
}
.filter.active span { color: var(--gold); }
.check {
  display: inline-flex;
  align-items: center;
  gap: 8px;
  color: #c2d0e2;
  font-size: 14px;
  cursor: pointer;
  user-select: none;
  padding: 4px 2px;
}
.check input { width: 16px; height: 16px; accent-color: var(--gold); cursor: pointer; }
.view-info { color: var(--muted); font-size: 13px; margin-right: auto; }
.actions { display: flex; gap: 8px; flex-wrap: wrap; margin-left: auto; }
.btn {
  border: 1px solid var(--line-strong);
  background: #162438;
  color: var(--text);
  border-radius: 8px;
  padding: 9px 14px;
  font-size: 14px;
  cursor: pointer;
  transition: border-color .12s, background .12s, color .12s;
}
.btn:hover:not(:disabled) { border-color: var(--gold); color: var(--gold-bright); }
.btn:focus-visible { outline: 2px solid var(--gold); outline-offset: 2px; }
.btn:disabled { opacity: .42; cursor: not-allowed; }
.btn-primary {
  background: linear-gradient(180deg, #e8c88a, #cf9f5b);
  border-color: #efd39d;
  color: #2a1a0d;
  font-weight: 650;
}
.btn-primary:hover:not(:disabled) { background: linear-gradient(180deg, #f3d8a3, #daad68); color: #21130a; border-color: #f7e2b6; }
.btn-danger:hover:not(:disabled) { border-color: var(--danger); color: #ffb9ae; }

main { padding: 6px 0 44px; min-height: 50vh; }
.group { margin-top: 26px; }
.group-head { display: flex; align-items: center; gap: 12px; margin: 0 0 12px; }
.group-head h2 { margin: 0; font: 700 22px/1.2 Georgia, "PT Serif", serif; color: var(--gold-bright); }
.group-count {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  min-width: 30px;
  padding: 2px 8px;
  border-radius: 999px;
  border: 1px solid var(--line);
  background: #111b2a;
  color: var(--muted);
  font-size: 12px;
  font-variant-numeric: tabular-nums;
}
.group-head::after { content: ""; height: 1px; flex: 1; background: var(--line-soft); }
.grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(min(100%, 470px), 1fr));
  gap: 14px;
  align-items: stretch;
}
.spell {
  display: grid;
  grid-template-columns: __ART_W__px minmax(0, 1fr);
  gap: 16px;
  padding: 14px;
  background: linear-gradient(180deg, rgba(23, 37, 56, .94), rgba(17, 29, 45, .96));
  border: 1px solid var(--line);
  border-radius: 12px;
  box-shadow: 0 6px 18px rgba(0, 0, 0, .22);
  transition: border-color .15s, box-shadow .15s;
}
.spell.has-proposals {
  border-color: rgba(224, 188, 122, .48);
  box-shadow: 0 6px 22px rgba(0, 0, 0, .28), inset 0 0 0 1px rgba(224, 188, 122, .08);
}
.art {
  width: __ART_W__px;
  height: __ART_H__px;
  border-radius: 6px;
  background-image: var(--spell-atlas);
  background-repeat: no-repeat;
  background-size: __ATLAS_W__px __ATLAS_H__px;
  image-rendering: pixelated;
  box-shadow: 0 6px 16px rgba(0, 0, 0, .46);
}
.body { min-width: 0; display: flex; flex-direction: column; }
.card-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; flex-wrap: wrap; margin-bottom: 6px; }
.type {
  display: inline-flex;
  align-items: center;
  padding: 2px 8px;
  border-radius: 999px;
  border: 1px solid var(--line);
  font-size: 11px;
  font-weight: 650;
  letter-spacing: .06em;
  text-transform: uppercase;
}
.type-target { color: var(--target); border-color: rgba(226, 140, 114, .35); background: rgba(226, 140, 114, .08); }
.type-instant { color: var(--instant); border-color: rgba(134, 185, 232, .35); background: rgba(134, 185, 232, .08); }
.type-passive { color: var(--passive); border-color: rgba(146, 200, 164, .35); background: rgba(146, 200, 164, .08); }
.card-meta { display: inline-flex; align-items: baseline; gap: 7px; color: var(--muted); font-size: 12px; white-space: nowrap; }
.card-meta code { font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace; color: #c9b48b; font-size: 11.5px; }
.spell-name { margin: 0 0 6px; font: 700 21px/1.18 Georgia, "PT Serif", serif; color: #fff2de; overflow-wrap: anywhere; }
.spell-desc { margin: 0; color: #bfcde0; font-size: 13.5px; line-height: 1.45; }
.proposal-box { margin-top: auto; padding-top: 12px; }
.proposal-head { display: flex; align-items: center; justify-content: space-between; gap: 10px; margin-bottom: 6px; }
.proposal-label { color: var(--gold); font-size: 12px; font-weight: 700; letter-spacing: .08em; text-transform: uppercase; }
.proposal-count { color: var(--faint); font-size: 12px; }
.spell.has-proposals .proposal-count { color: var(--gold); }
.chips { display: flex; flex-wrap: wrap; gap: 6px; margin-bottom: 8px; }
.chip {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  max-width: 100%;
  padding: 4px 5px 4px 9px;
  border-radius: 7px;
  border: 1px solid rgba(224, 188, 122, .4);
  background: rgba(224, 188, 122, .1);
  color: #f6e3bf;
  font-size: 13.5px;
  line-height: 1.3;
}
.chip-name { overflow-wrap: anywhere; }
.chip-fit { font-size: 10.5px; color: #b9a880; white-space: nowrap; font-variant-numeric: tabular-nums; }
.chip.tight { border-color: rgba(226, 140, 114, .55); background: rgba(226, 140, 114, .1); }
.chip.tight .chip-fit { color: #e7a28b; }
.chip-remove {
  border: 0;
  background: transparent;
  color: #b9a889;
  width: 20px;
  height: 20px;
  padding: 0;
  border-radius: 5px;
  font-size: 17px;
  line-height: 1;
  cursor: pointer;
  flex: 0 0 auto;
  display: inline-flex;
  align-items: center;
  justify-content: center;
}
.chip-remove:hover, .chip-remove:focus-visible { background: rgba(226, 140, 114, .2); color: #ffd2c5; outline: none; }
.add-form { display: flex; gap: 6px; }
.add-input {
  flex: 1;
  min-width: 0;
  border: 1px solid var(--line-strong);
  border-radius: 7px;
  background: #0d1624;
  color: var(--text);
  padding: 8px 10px;
  font-size: 13.5px;
  outline: none;
}
.add-input.flash-error { border-color: var(--danger); box-shadow: 0 0 0 2px rgba(223, 138, 126, .18); }
.btn-add {
  border: 1px solid var(--line-strong);
  background: #1b2c43;
  color: #e7ecf3;
  border-radius: 7px;
  padding: 8px 12px;
  font-size: 13.5px;
  cursor: pointer;
  white-space: nowrap;
}
.btn-add:hover:not(:disabled) { border-color: var(--gold); color: var(--gold-bright); }
.btn-add:focus-visible { outline: 2px solid var(--gold); outline-offset: 2px; }
.btn-add:disabled { opacity: .42; cursor: not-allowed; }
.fit-hint { min-height: 17px; margin-top: 5px; color: var(--faint); font-size: 11.5px; line-height: 1.35; }
.fit-hint.ok { color: #8fc7a2; }
.fit-hint.warn { color: #e6a07a; }

.empty {
  margin: 30px 0 0;
  padding: 38px 20px;
  text-align: center;
  color: var(--muted);
  border: 1px dashed var(--line-strong);
  border-radius: 12px;
  background: rgba(18, 29, 45, .55);
}
.foot { padding: 18px 0 36px; border-top: 1px solid var(--line-soft); color: var(--faint); font-size: 12.5px; }
.foot p { margin: 4px 0; }

.toast {
  position: fixed;
  right: 18px;
  bottom: 18px;
  z-index: 50;
  max-width: min(420px, calc(100% - 36px));
  padding: 11px 16px;
  border: 1px solid rgba(224, 188, 122, .5);
  border-radius: 9px;
  background: #1a2940;
  color: #f5e6c7;
  box-shadow: 0 14px 34px rgba(0, 0, 0, .45);
  font-size: 13.5px;
  opacity: 0;
  transform: translateY(10px);
  pointer-events: none;
  transition: opacity .18s, transform .18s;
}
.toast.show { opacity: 1; transform: translateY(0); }

@media (max-width: 900px) {
  .toolbar { position: static; }
  .hero { padding-top: 22px; }
  .hero-row { align-items: flex-start; }
  .stats { width: 100%; flex: 1 1 100%; }
  .stat { flex: 1; min-width: 100px; }
}
@media (max-width: 560px) {
  .wrap { width: calc(100% - 24px); }
  .search { min-width: 100%; flex-basis: 100%; }
  .view-info { width: 100%; }
  .actions { margin-left: 0; width: 100%; }
  .actions .btn { flex: 1; }
  .spell { grid-template-columns: 1fr; }
  .art { justify-self: center; }
}
@media print {
  body { background: #fff; color: #111; }
  .hero, .group-head h2, .group-count { color: #111; }
  .toolbar, .proposal-box form, .proposal-head, .chip-remove, .toast, .foot { display: none !important; }
  .spell { break-inside: avoid; background: #fff; border-color: #888; box-shadow: none; }
  .spell-name, .spell-desc, .chip { color: #111; }
  .art { box-shadow: none; }
}
</style>
</head>
<body>
<header class="hero">
  <div class="wrap hero-row">
    <div class="hero-copy">
      <div class="eyebrow">Властелин Хаоса · Три твердыни</div>
      <h1>Список заклинаний</h1>
      <p class="lead">__TOTAL__ карт из <code>data/balance.json</code>. Записывайте сюда варианты новых названий — они сохраняются в этом браузере. Страница ничего не меняет в игре и балансе.</p>
      <p class="note">Подпись на карте занимает 138 px, шрифт уменьшается автоматически. Сейчас самое длинное название — «__LONGEST__» (__MAXLEN__ знаков).</p>
    </div>
    <div class="stats" aria-label="Сводка по предложениям">
      <div class="stat"><strong id="stat-spells">__TOTAL__</strong><span>заклинаний</span></div>
      <div class="stat"><strong id="stat-with">0</strong><span>с предложениями</span></div>
      <div class="stat"><strong id="stat-total">0</strong><span>вариантов</span></div>
    </div>
  </div>
</header>

<div class="toolbar" id="toolbar">
  <div class="wrap">
    <div class="toolbar-row">
      <label class="search">
        <span class="sr-only">Поиск по заклинаниям</span>
        <input id="search" type="search" placeholder="Поиск: название, описание, ID или предложение…" autocomplete="off">
      </label>
      <div class="filters" id="filters" role="group" aria-label="Тип заклинания"></div>
      <label class="check"><input type="checkbox" id="only-proposed"> <span>Только с предложениями</span></label>
    </div>
    <div class="toolbar-row">
      <span id="view-info" class="view-info" aria-live="polite">Показаны все __TOTAL__ карт</span>
      <div class="actions">
        <button type="button" id="copy" class="btn btn-primary" disabled>Скопировать для чата</button>
        <button type="button" id="csv" class="btn">Скачать CSV</button>
        <button type="button" id="reset" class="btn btn-danger" disabled>Очистить</button>
      </div>
    </div>
  </div>
</div>

<main class="wrap" id="content">
  <div id="empty" class="empty" hidden>Ничего не найдено. Измените запрос или сбросьте фильтр «Только с предложениями».</div>
  <div id="sections"></div>
</main>

<footer class="wrap foot">
  <p>Предложения автоматически сохраняются в <code>localStorage</code> этого браузера. «Скопировать для чата» формирует список только по заклинаниям с предложениями, CSV — по всем картам.</p>
  <p>Собрано из <code>data/balance.json</code>, <code>src/ui/strongholds/atlas.gd</code> и <code>assets/strongholds/spells.png</code> скриптом <code>tools/build_spell_list.py</code>.</p>
</footer>

<div id="toast" class="toast" role="status" aria-live="polite"></div>

<script>
const SPELLS = __SPELLS__;
const GROUPS = __GROUPS__;
const ATLAS = "__ATLAS__";
const ART = __ART__;
const STORAGE_KEY = "kuznitsa-legend-spell-name-proposals-v2";
const MAX_DRAFT_LENGTH = 60;

const SPELL_BY_ID = Object.fromEntries(SPELLS.map((spell) => [spell.id, spell]));
const cardById = new Map();
const measureContext = document.createElement("canvas").getContext("2d");
let storageFailed = false;

function plural(n, one, few, many) {
  const n10 = n % 10;
  const n100 = n % 100;
  if (n10 === 1 && n100 !== 11) return one;
  if (n10 >= 2 && n10 <= 4 && (n100 < 12 || n100 > 14)) return few;
  return many;
}

function normalizeName(value) {
  return String(value ?? "").replace(/\s+/g, " ").trim();
}

function loadState() {
  const empty = { proposals: {}, drafts: {} };
  let raw;
  try {
    raw = JSON.parse(localStorage.getItem(STORAGE_KEY) || "{}");
  } catch (_) {
    return empty;
  }
  if (!raw || typeof raw !== "object") return empty;
  const state = { proposals: {}, drafts: {} };
  if (raw.proposals && typeof raw.proposals === "object") {
    for (const [id, list] of Object.entries(raw.proposals)) {
      if (!SPELL_BY_ID[id] || !Array.isArray(list)) continue;
      const seen = new Set();
      const clean = [];
      for (const item of list) {
        const name = normalizeName(item);
        if (!name) continue;
        const key = name.toLocaleLowerCase("ru");
        if (seen.has(key)) continue;
        seen.add(key);
        clean.push(name);
      }
      if (clean.length) state.proposals[id] = clean;
    }
  }
  if (raw.drafts && typeof raw.drafts === "object") {
    for (const [id, value] of Object.entries(raw.drafts)) {
      if (!SPELL_BY_ID[id] || typeof value !== "string" || !value) continue;
      state.drafts[id] = value;
    }
  }
  return state;
}

const state = loadState();

function saveState() {
  const payload = { proposals: {}, drafts: {} };
  for (const [id, list] of Object.entries(state.proposals)) {
    if (list && list.length) payload.proposals[id] = list;
  }
  for (const [id, value] of Object.entries(state.drafts)) {
    if (value) payload.drafts[id] = value;
  }
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(payload));
    storageFailed = false;
  } catch (_) {
    if (!storageFailed) {
      storageFailed = true;
      showToast("Браузер не разрешил сохранение — выгрузите CSV до закрытия страницы.");
    }
  }
}

function estimateCaption(text) {
  const clean = normalizeName(text);
  if (!clean) return null;
  for (let px = 17; px > 11; px--) {
    measureContext.font = `700 ${px}px Georgia, "PT Serif", serif`;
    const width = measureContext.measureText(clean).width;
    if (width <= 138) return { px, width, fits: true };
  }
  measureContext.font = '700 12px Georgia, "PT Serif", serif';
  const width = measureContext.measureText(clean).width;
  return { px: 12, width, fits: width <= 138 };
}

function totalProposalCount() {
  return SPELLS.reduce((sum, spell) => sum + (state.proposals[spell.id]?.length || 0), 0);
}

function draftCount() {
  return Object.values(state.drafts).filter(Boolean).length;
}

let toastTimer = 0;
function showToast(message) {
  const toast = document.getElementById("toast");
  toast.textContent = message;
  toast.classList.add("show");
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => toast.classList.remove("show"), 2800);
}

function buildFilters() {
  const host = document.getElementById("filters");
  const options = [{ key: "all", title: "Все", count: SPELLS.length }];
  for (const group of GROUPS) {
    options.push({
      key: group.key,
      title: group.title,
      count: SPELLS.filter((spell) => spell.type === group.key).length,
    });
  }
  for (const option of options) {
    const button = document.createElement("button");
    button.type = "button";
    button.className = "filter" + (option.key === "all" ? " active" : "");
    button.dataset.filter = option.key;
    button.setAttribute("aria-pressed", option.key === "all" ? "true" : "false");
    button.append(document.createTextNode(option.title + " "));
    const count = document.createElement("span");
    count.textContent = option.count;
    button.append(count);
    button.addEventListener("click", () => {
      activeFilter = option.key;
      host.querySelectorAll(".filter").forEach((el) => {
        const on = el.dataset.filter === option.key;
        el.classList.toggle("active", on);
        el.setAttribute("aria-pressed", on ? "true" : "false");
      });
      applyFilters();
    });
    host.append(button);
  }
}

let activeFilter = "all";

function createCard(spell) {
  const card = document.createElement("article");
  card.className = "spell";
  card.dataset.id = spell.id;
  card.dataset.type = spell.type;

  const art = document.createElement("div");
  art.className = "art";
  art.setAttribute("role", "img");
  art.setAttribute("aria-label", "Карта заклинания «" + spell.name + "»");
  const col = spell.art % ART.cols;
  const row = Math.floor(spell.art / ART.cols);
  art.style.backgroundPosition = `${-col * ART.w * ART.zoom}px ${-row * ART.h * ART.zoom}px`;

  const body = document.createElement("div");
  body.className = "body";

  const top = document.createElement("div");
  top.className = "card-top";
  const badge = document.createElement("span");
  badge.className = "type type-" + spell.type;
  badge.textContent = spell.typeLabel;
  const meta = document.createElement("span");
  meta.className = "card-meta";
  const code = document.createElement("code");
  code.textContent = spell.id;
  meta.append(code, document.createTextNode(" · " + spell.priceText));
  top.append(badge, meta);

  const heading = document.createElement("h3");
  heading.className = "spell-name";
  heading.textContent = spell.name;

  const desc = document.createElement("p");
  desc.className = "spell-desc";
  desc.textContent = spell.description;

  const proposalBox = document.createElement("div");
  proposalBox.className = "proposal-box";

  const proposalHead = document.createElement("div");
  proposalHead.className = "proposal-head";
  const label = document.createElement("label");
  label.className = "proposal-label";
  label.htmlFor = "proposal-" + spell.id;
  label.textContent = "Новые названия";
  const count = document.createElement("span");
  count.className = "proposal-count";
  count.dataset.count = "";
  count.textContent = "нет";
  proposalHead.append(label, count);

  const chips = document.createElement("div");
  chips.className = "chips";
  chips.dataset.chips = "";
  chips.hidden = true;

  const form = document.createElement("form");
  form.className = "add-form";
  form.noValidate = true;
  const input = document.createElement("input");
  input.className = "add-input";
  input.id = "proposal-" + spell.id;
  input.type = "text";
  input.maxLength = MAX_DRAFT_LENGTH;
  input.autocomplete = "off";
  input.spellcheck = false;
  input.placeholder = "Введите вариант названия…";
  input.setAttribute("aria-describedby", "hint-" + spell.id);
  const addButton = document.createElement("button");
  addButton.type = "submit";
  addButton.className = "btn-add";
  addButton.textContent = "Добавить";
  addButton.disabled = true;
  form.append(input, addButton);

  const hint = document.createElement("div");
  hint.className = "fit-hint";
  hint.id = "hint-" + spell.id;
  hint.dataset.hint = "";
  hint.textContent = "До 60 знаков · подпись на карте 138 px";

  proposalBox.append(proposalHead, chips, form, hint);
  body.append(top, heading, desc, proposalBox);
  card.append(art, body);

  const spellId = spell.id;
  input.value = state.drafts[spellId] || "";
  input.addEventListener("input", () => {
    input.classList.remove("flash-error");
    if (input.value.trim()) state.drafts[spellId] = input.value;
    else delete state.drafts[spellId];
    saveState();
    updateAddButton(spellId);
    updateHint(spellId);
    refreshSummary();
  });
  input.addEventListener("keydown", (event) => {
    if (event.key === "Escape" && input.value) {
      input.value = "";
      delete state.drafts[spellId];
      saveState();
      updateAddButton(spellId);
      updateHint(spellId);
      refreshSummary();
    }
  });
  form.addEventListener("submit", (event) => {
    event.preventDefault();
    addProposal(spellId);
  });

  cardById.set(spellId, card);
  return card;
}

function renderSections() {
  const host = document.getElementById("sections");
  for (const group of GROUPS) {
    const spells = SPELLS.filter((spell) => spell.type === group.key);
    if (!spells.length) continue;
    const section = document.createElement("section");
    section.className = "group";
    section.dataset.group = group.key;
    const head = document.createElement("div");
    head.className = "group-head";
    const title = document.createElement("h2");
    title.textContent = group.title;
    const count = document.createElement("span");
    count.className = "group-count";
    count.textContent = spells.length;
    head.append(title, count);
    const grid = document.createElement("div");
    grid.className = "grid";
    for (const spell of spells) grid.append(createCard(spell));
    section.append(head, grid);
    host.append(section);
  }
}

function updateAddButton(spellId) {
  const card = cardById.get(spellId);
  const input = card.querySelector(".add-input");
  const button = card.querySelector(".btn-add");
  button.disabled = !normalizeName(input.value);
}

function updateHint(spellId, overrideMessage = "") {
  const card = cardById.get(spellId);
  const hint = card.querySelector("[data-hint]");
  hint.classList.remove("ok", "warn");
  if (overrideMessage) {
    hint.textContent = overrideMessage;
    hint.classList.add("warn");
    return;
  }
  const text = normalizeName(card.querySelector(".add-input").value);
  if (!text) {
    hint.textContent = "До 60 знаков · подпись на карте 138 px";
    return;
  }
  const chars = text.length + " " + plural(text.length, "знак", "знака", "знаков");
  const estimate = estimateCaption(text);
  if (!estimate.fits) {
    hint.textContent = `${chars} · не поместится на карту`;
    hint.classList.add("warn");
  } else if (estimate.px === 17) {
    hint.textContent = `${chars} · на карте 17 px`;
    hint.classList.add("ok");
  } else {
    hint.textContent = `${chars} · на карте шрифт ≈ ${estimate.px} px`;
    if (estimate.px <= 12) hint.classList.add("warn");
  }
}

function flashInputError(spellId, message) {
  const card = cardById.get(spellId);
  const input = card.querySelector(".add-input");
  input.classList.add("flash-error");
  updateHint(spellId, message);
  setTimeout(() => {
    if (input.classList.contains("flash-error")) {
      input.classList.remove("flash-error");
      updateHint(spellId);
    }
  }, 2200);
}

function addProposal(spellId) {
  const spell = SPELL_BY_ID[spellId];
  const card = cardById.get(spellId);
  const input = card.querySelector(".add-input");
  const name = normalizeName(input.value);
  if (!name) return;
  const key = name.toLocaleLowerCase("ru");
  if (key === spell.name.toLocaleLowerCase("ru")) {
    flashInputError(spellId, "Это текущее название карты");
    return;
  }
  const list = state.proposals[spellId] || [];
  if (list.some((item) => item.toLocaleLowerCase("ru") === key)) {
    flashInputError(spellId, "Такой вариант уже записан");
    return;
  }
  state.proposals[spellId] = [...list, name];
  delete state.drafts[spellId];
  input.value = "";
  input.classList.remove("flash-error");
  saveState();
  renderChips(spellId);
  updateAddButton(spellId);
  updateHint(spellId);
  refreshSummary();
  applyFilters();
  input.focus();
}

function removeProposal(spellId, index) {
  const list = state.proposals[spellId];
  if (!list || index < 0 || index >= list.length) return;
  list.splice(index, 1);
  if (!list.length) delete state.proposals[spellId];
  saveState();
  renderChips(spellId);
  refreshSummary();
  applyFilters();
}

function renderChips(spellId) {
  const card = cardById.get(spellId);
  const list = state.proposals[spellId] || [];
  const box = card.querySelector("[data-chips]");
  const count = card.querySelector("[data-count]");
  box.replaceChildren();
  box.hidden = list.length === 0;
  count.textContent = list.length
    ? `${list.length} ${plural(list.length, "вариант", "варианта", "вариантов")}`
    : "нет";
  card.classList.toggle("has-proposals", list.length > 0);

  list.forEach((text, index) => {
    const estimate = estimateCaption(text);
    const chip = document.createElement("span");
    chip.className = "chip";
    if (!estimate.fits || estimate.px <= 12) chip.classList.add("tight");

    const nameEl = document.createElement("span");
    nameEl.className = "chip-name";
    nameEl.textContent = text;

    const fitEl = document.createElement("span");
    fitEl.className = "chip-fit";
    if (estimate.fits) {
      fitEl.textContent = "≈ " + estimate.px + " px";
      fitEl.title = `Оценка: при шрифте ${estimate.px} px название занимает ${Math.round(estimate.width)} px из 138`;
    } else {
      fitEl.textContent = "не влезет";
      fitEl.title = `Не помещается в 138 px даже при 12 px (${Math.round(estimate.width)} px)`;
    }

    const remove = document.createElement("button");
    remove.type = "button";
    remove.className = "chip-remove";
    remove.textContent = "×";
    remove.title = "Удалить вариант";
    remove.setAttribute("aria-label", `Удалить вариант «${text}»`);
    remove.addEventListener("click", () => removeProposal(spellId, index));

    chip.append(nameEl, fitEl, remove);
    box.append(chip);
  });
}

function refreshSummary() {
  let withProposals = 0;
  let total = 0;
  for (const spell of SPELLS) {
    const size = state.proposals[spell.id]?.length || 0;
    if (size) {
      withProposals += 1;
      total += size;
    }
  }
  document.getElementById("stat-with").textContent = withProposals;
  document.getElementById("stat-total").textContent = total;
  document.getElementById("copy").disabled = total === 0;
  document.getElementById("reset").disabled = total === 0 && draftCount() === 0;
}

function applyFilters() {
  const query = document.getElementById("search").value.trim().toLocaleLowerCase("ru");
  const onlyProposed = document.getElementById("only-proposed").checked;
  let shown = 0;
  for (const spell of SPELLS) {
    const card = cardById.get(spell.id);
    const proposals = state.proposals[spell.id] || [];
    const haystack = [
      spell.name,
      spell.id,
      spell.description,
      spell.typeLabel,
      spell.priceText,
      ...proposals,
    ].join(" ").toLocaleLowerCase("ru");
    const visible =
      (activeFilter === "all" || spell.type === activeFilter) &&
      (!onlyProposed || proposals.length > 0) &&
      (!query || haystack.includes(query));
    card.hidden = !visible;
    if (visible) shown += 1;
  }
  for (const section of document.querySelectorAll(".group")) {
    section.hidden = !section.querySelector(".spell:not([hidden])");
  }
  document.getElementById("empty").hidden = shown > 0;
  const info = document.getElementById("view-info");
  info.textContent = shown === SPELLS.length
    ? `Показаны все ${SPELLS.length} ${plural(SPELLS.length, "карта", "карты", "карт")}`
    : `Найдено ${shown} из ${SPELLS.length}`;
}

function proposalsText() {
  const lines = ["Предложения по названиям заклинаний («Властелин Хаоса»):", ""];
  for (const spell of SPELLS) {
    const list = state.proposals[spell.id];
    if (list && list.length) lines.push(`${spell.name} (${spell.id}): ${list.join("; ")}`);
  }
  return lines.join("\n");
}

async function copyText(text) {
  try {
    await navigator.clipboard.writeText(text);
    return true;
  } catch (_) {}
  const area = document.createElement("textarea");
  area.value = text;
  area.setAttribute("readonly", "");
  area.style.position = "fixed";
  area.style.opacity = "0";
  document.body.append(area);
  area.select();
  let ok = false;
  try {
    ok = document.execCommand("copy");
  } catch (_) {}
  area.remove();
  return ok;
}

function csvCell(value) {
  return '"' + String(value ?? "").replaceAll('"', '""') + '"';
}

function downloadCsv() {
  const rows = [["ID", "Текущее название", "Тип", "Цена", "Описание", "Новые названия"]];
  for (const spell of SPELLS) {
    rows.push([
      spell.id,
      spell.name,
      spell.typeLabel,
      spell.priceText,
      spell.description,
      (state.proposals[spell.id] || []).join("; "),
    ]);
  }
  const csv = "\ufeff" + rows.map((row) => row.map(csvCell).join(",")).join("\r\n") + "\r\n";
  const blob = new Blob([csv], { type: "text/csv;charset=utf-8" });
  const link = document.createElement("a");
  link.href = URL.createObjectURL(blob);
  link.download = "spell_list_proposals.csv";
  document.body.append(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(link.href), 1000);
  showToast("CSV скачан: все " + SPELLS.length + " карт");
}

function resetAll() {
  const total = totalProposalCount();
  const drafts = draftCount();
  if (!total && !drafts) return;
  const parts = [];
  if (total) parts.push(`${total} ${plural(total, "вариант", "варианта", "вариантов")}`);
  if (drafts) parts.push(`${drafts} ${plural(drafts, "черновик", "черновика", "черновиков")}`);
  if (!confirm(`Удалить все предложения и черновики (${parts.join(" и ")})?`)) return;
  state.proposals = {};
  state.drafts = {};
  try {
    localStorage.removeItem(STORAGE_KEY);
  } catch (_) {}
  for (const spell of SPELLS) {
    const card = cardById.get(spell.id);
    card.querySelector(".add-input").value = "";
    card.querySelector(".add-input").classList.remove("flash-error");
    renderChips(spell.id);
    updateAddButton(spell.id);
    updateHint(spell.id);
  }
  refreshSummary();
  applyFilters();
  showToast("Все предложения удалены");
}

document.documentElement.style.setProperty("--spell-atlas", `url("${ATLAS}")`);
buildFilters();
renderSections();

for (const spell of SPELLS) {
  const card = cardById.get(spell.id);
  card.querySelector(".add-input").value = state.drafts[spell.id] || "";
  renderChips(spell.id);
  updateAddButton(spell.id);
  updateHint(spell.id);
}

document.getElementById("search").addEventListener("input", applyFilters);
document.getElementById("only-proposed").addEventListener("change", applyFilters);
document.getElementById("copy").addEventListener("click", async () => {
  const total = totalProposalCount();
  const withProposals = SPELLS.filter((spell) => state.proposals[spell.id]?.length).length;
  const ok = await copyText(proposalsText());
  if (ok) {
    showToast(`Скопировано: ${withProposals} ${plural(withProposals, "заклинание", "заклинания", "заклинаний")}, ${total} ${plural(total, "вариант", "варианта", "вариантов")}`);
  } else {
    showToast("Не удалось скопировать — скачайте CSV");
  }
});
document.getElementById("csv").addEventListener("click", downloadCsv);
document.getElementById("reset").addEventListener("click", resetAll);
saveState();
refreshSummary();
applyFilters();
</script>
</body>
</html>
"""


def read_atlas_meta() -> tuple[list[str], int, int, int]:
    source = ATLAS_GD.read_text(encoding="utf-8")
    match = re.search(r'"spells"\s*:\s*\{(.*?)\n\t\}', source, re.S)
    if not match:
        raise SystemExit("Не найден раздел spells в src/ui/strongholds/atlas.gd")
    block = match.group(1)
    ids_match = re.search(r'"ids"\s*:\s*\[(.*?)\]', block, re.S)
    if not ids_match:
        raise SystemExit("Не найден список ids для spells в atlas.gd")
    ids = re.findall(r'"([^"]+)"', ids_match.group(1))

    def number(name: str) -> int:
        found = re.search(rf'"{name}"\s*:\s*(\d+)', block)
        if not found:
            raise SystemExit(f"Не найден параметр {name} для spells в atlas.gd")
        return int(found.group(1))

    return ids, number("columns"), number("w"), number("h")


def png_size(data: bytes) -> tuple[int, int]:
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise SystemExit("assets/strongholds/spells.png не является PNG")
    return struct.unpack(">II", data[16:24])


def format_price(value: object) -> str:
    number = float(value)
    if number.is_integer():
        return f"{int(number)} зол."
    return f"{number:.2f}".rstrip("0").rstrip(".").replace(".", ",") + " зол."


def build() -> str:
    data = json.loads(BALANCE.read_text(encoding="utf-8"))
    spells = data.get("spells")
    if not isinstance(spells, dict) or not spells:
        raise SystemExit("В data/balance.json нет словаря spells")

    atlas_ids, columns, tile_w, tile_h = read_atlas_meta()
    atlas_png = ATLAS_PNG.read_bytes()
    image_w, image_h = png_size(atlas_png)
    rows = (len(atlas_ids) + columns - 1) // columns
    if image_w != columns * tile_w or image_h != rows * tile_h:
        raise SystemExit(
            f"Атлас {image_w}×{image_h} не совпадает с сеткой {columns}×{rows} "
            f"по {tile_w}×{tile_h} из atlas.gd"
        )

    ordered: list[dict] = []
    groups_payload = []
    placed: set[str] = set()

    for type_key, title, preferred in GROUPS:
        actual = [spell_id for spell_id, info in spells.items() if info.get("type") == type_key]
        preferred_present = [spell_id for spell_id in preferred if spell_id in actual]
        rest = sorted(spell_id for spell_id in actual if spell_id not in preferred_present)
        if not actual:
            continue
        groups_payload.append({"key": type_key, "title": title})
        for spell_id in preferred_present + rest:
            info = spells[spell_id]
            if spell_id in placed:
                continue
            placed.add(spell_id)
            art_index = atlas_ids.index(spell_id) if spell_id in atlas_ids else -1
            ordered.append({
                "id": spell_id,
                "name": str(info.get("name", spell_id)),
                "description": str(info.get("description", "")),
                "type": type_key,
                "typeLabel": title,
                "priceText": format_price(info.get("price", 0)),
                "art": art_index,
            })

    leftovers = sorted(set(spells) - placed)
    if leftovers:
        unknown = sorted({str(spells[spell_id].get("type", "?")) for spell_id in leftovers})
        raise SystemExit(
            "Неизвестный тип заклинаний: " + ", ".join(unknown) + ". Обновите GROUPS в скрипте."
        )

    missing_art = [spell["id"] for spell in ordered if spell["art"] < 0]
    if missing_art:
        raise SystemExit(
            "В атласе spells.png нет иллюстраций для: " + ", ".join(missing_art)
        )

    longest = max(ordered, key=lambda spell: len(spell["name"]))
    atlas_uri = "data:image/png;base64," + base64.b64encode(atlas_png).decode("ascii")
    art_meta = {"cols": columns, "w": tile_w, "h": tile_h, "zoom": 2}
    zoom = art_meta["zoom"]

    html = TEMPLATE
    replacements = {
        "__TOTAL__": str(len(ordered)),
        "__MAXLEN__": str(len(longest["name"])),
        "__LONGEST__": longest["name"],
        "__ART_W__": str(tile_w * zoom),
        "__ART_H__": str(tile_h * zoom),
        "__ATLAS_W__": str(image_w * zoom),
        "__ATLAS_H__": str(image_h * zoom),
        "__SPELLS__": json.dumps(ordered, ensure_ascii=False, indent=1).replace("</", "<\\/"),
        "__GROUPS__": json.dumps(groups_payload, ensure_ascii=False),
        "__ART__": json.dumps(art_meta, ensure_ascii=False),
        "__ATLAS__": atlas_uri,
    }
    for token, value in replacements.items():
        html = html.replace(token, value)
    if re.search(r"__[A-Z_]+__", html):
        leftover = sorted(set(re.findall(r"__[A-Z_]+__", html)))
        raise SystemExit("Не заменены шаблонные метки: " + ", ".join(leftover))
    OUTPUT.write_text(html, encoding="utf-8")
    return f"{OUTPUT.name}: {len(ordered)} заклинаний, {len(groups_payload)} группы, {len(html):,} байт".replace(",", " ")


if __name__ == "__main__":
    print(build())
