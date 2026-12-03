// The calendar: which date a game day is, sunrise and sunset, and the moon.
// Pure functions of the day number (state.day), so every scene, the radio and
// friends in a multiplayer room agree without sending anything.
import { TIME } from '../data/time.js';

const MS_DAY = 86400000;
const start = Date.UTC(TIME.startDate.year, TIME.startDate.month - 1, TIME.startDate.day);

const MONTHS = ['stycznia', 'lutego', 'marca', 'kwietnia', 'maja', 'czerwca', 'lipca', 'sierpnia', 'września', 'października', 'listopada', 'grudnia'];
const WEEKDAYS = ['niedziela', 'poniedziałek', 'wtorek', 'środa', 'czwartek', 'piątek', 'sobota'];

/** { year, month (1-12), day, weekday (0 = Sunday), text: '14 października 1997' } for a game day (1 = start). */
export function dateOf(gameDay) {
  const d = new Date(start + (gameDay - 1) * MS_DAY);
  const month = d.getUTCMonth() + 1, day = d.getUTCDate(), year = d.getUTCFullYear();
  return { year, month, day, weekday: d.getUTCDay(), weekdayName: WEEKDAYS[d.getUTCDay()], text: `${day} ${MONTHS[month - 1]} ${year}` };
}

/** [sunrise, sunset] in minutes after midnight, blended between months by the day of the month. */
export function sunTimes(gameDay) {
  const { month, day } = dateOf(gameDay);
  const a = TIME.sun[month - 1], b = TIME.sun[month % 12];
  const k = (day - 1) / 30;
  return [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k];
}

/** How light the sky is: 0 = deep night, 1 = full day, with twilight ramps around sunrise and sunset. */
export function daylight(gameDay, minutes) {
  const [rise, set] = sunTimes(gameDay);
  const tw = TIME.twilight;
  if (minutes < rise - tw || minutes > set + tw) return 0;
  if (minutes < rise + tw) return (minutes - (rise - tw)) / (2 * tw);
  if (minutes > set - tw) return ((set + tw) - minutes) / (2 * tw);
  return 1;
}

/** Sun height: -1 at midnight, 0 at sunrise / sunset, 1 at noon (a smooth curve, good enough for a sky). */
export function sunHeight(gameDay, minutes) {
  const [rise, set] = sunTimes(gameDay);
  const noon = (rise + set) / 2, half = (set - rise) / 2;
  let x = (minutes - noon) / 60; // hours from noon
  if (x > 12) x -= 24;
  if (x < -12) x += 24;
  const dayHalf = half / 60;
  return Math.abs(x) <= dayHalf ? Math.cos((x / dayHalf) * Math.PI / 2) : -Math.sin(((Math.abs(x) - dayHalf) / (12 - dayHalf)) * Math.PI / 2);
}

// A known new moon (6 January 2000, 18:14 UTC) and the length of a lunar month.
const NEW_MOON = Date.UTC(2000, 0, 6, 18, 14);
const SYNODIC = 29.530588853;

/** Moon phase 0..1: 0 = new, 0.25 = first quarter, 0.5 = full, 0.75 = last quarter. */
export function moonPhase(gameDay, minutes = 0) {
  const t = start + (gameDay - 1) * MS_DAY + minutes * 60000;
  const p = ((t - NEW_MOON) / MS_DAY / SYNODIC) % 1;
  return p < 0 ? p + 1 : p;
}

/** How much of the moon is lit, 0..1 (0 = new moon, 1 = full). */
export const moonLight = (phase) => (1 - Math.cos(phase * 2 * Math.PI)) / 2;

/** A short Polish name for the phase (for the radio, the calendar on the wall). */
export function moonName(phase) {
  if (phase < 0.03 || phase > 0.97) return 'nów';
  if (phase < 0.22) return 'przybywający sierp';
  if (phase < 0.28) return 'pierwsza kwadra';
  if (phase < 0.47) return 'przybywający księżyc';
  if (phase < 0.53) return 'pełnia';
  if (phase < 0.72) return 'ubywający księżyc';
  if (phase < 0.78) return 'ostatnia kwadra';
  return 'ubywający sierp';
}
