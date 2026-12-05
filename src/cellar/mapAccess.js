// Which raid locations you can travel to, and what unlocks the rest.
// Tier 1 is open from the start; higher tiers need a better vehicle from the
// garage (src/data/vehicles.js, src/cellar/garage.js).
// Also: how long the trip takes and the night-only gate (#205).
import { canReachTier, vehicleForTier, currentVehicle } from './garage.js';
import { RAID, TRAVEL } from '../data/raid.js';
import { state } from '../state.js';
import { clockText } from '../world/clock.js';
import { sunTimes } from '../world/calendar.js';

export const tierOf = (loc) => loc.tier ?? 1;

// Returns { locked, need }: `need` is the cheapest vehicle that opens it ('' if none needed).
export function accessOf(loc) {
  if (loc.noVehicleNeeded) return { locked: false, need: '' }; // e.g. the depot: open from the start
  const tier = tierOf(loc);
  const need = tier <= 1 ? '' : (vehicleForTier(tier)?.name ?? '');
  return { locked: !canReachTier(tier), need };
}

/** Game minutes to get to a location with your vehicle (driving + loading). The same again to come home. */
export function travelMinutes(loc) {
  const km = TRAVEL.km[loc.id] ?? TRAVEL.defaultKm;
  return Math.round((km / currentVehicle().speedKmh) * 60 + TRAVEL.loadingMinutes);
}

/** Absolute game minute (days * 1440 + minutes), to compare times across midnight. */
export const absNow = () => state.day * 1440 + state.minutes;

/** Absolute minute by which a night-only raid that starts at `startAbs` must be over (sunrise - margin); null for other places. */
export function dawnDeadline(id, startAbs) {
  const rule = RAID.nightOnly[id];
  if (!rule) return null;
  const day = Math.floor(startAbs / 1440);
  const at = (d) => d * 1440 + sunTimes(d)[0] - rule.leaveBeforeSunrise;
  return startAbs < at(day) ? at(day) : at(day + 1); // the next dawn after you arrive
}

const clk = (abs) => clockText(((abs % 1440) + 1440) % 1440);

/** What the map shows about going to a location right now:
 *  { minutes, arrive: '21:40', blocked: '' or a Polish reason, windowText: '' or '21:00–04:00' } */
export function tripInfo(loc) {
  const minutes = travelMinutes(loc);
  const arriveAbs = absNow() + minutes;
  const info = { minutes, arriveAbs, arrive: clk(arriveAbs), blocked: '', windowText: '' };
  const rule = RAID.nightOnly[loc.id];
  if (!rule) return info;
  const arriveMin = arriveAbs % 1440;
  const deadline = dawnDeadline(loc.id, arriveAbs);
  const closes = Math.min(rule.to, deadline % 1440);
  info.windowText = `${clockText(rule.from)}–${clockText(closes)}`;
  const inWindow = arriveMin >= rule.from || arriveMin < closes;
  if (!inWindow) info.blocked = `tylko nocą (${info.windowText})`;
  else if (deadline - arriveAbs < 2 * RAID.warnMinutes) info.blocked = `dotarłbyś za późno, świta o ${clk(deadline + rule.leaveBeforeSunrise)}`;
  return info;
}
