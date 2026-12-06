// What the new depot looks like to its guards (#314, 3b): the obstacle lists (what they walk round, what hides you), the walkable-points
// map, the obstacle grids for sight rays, and the ground height under their boots (platform, steps, ditch, hut floor, office floors).
// All made once at load. See obstacles.js for how the ~800 colliders are sorted.
import { sortObstacles } from './obstacles.js';
import { buildNavGraph } from '../navGraph.js';
import { buildGrid, box3Bounds } from '../obstacleGrid.js';
import { AI_LEVELS } from '../../data/aiLevels.js';
import { GUARD_TUNING } from '../../data/guards.js';
import { PLACES as P } from '../../data/depot2.js';
import { WALKABLE as W } from '../../data/depot2Guards.js';

const rect = (x0, x1, z0, z1) => ({ x0, x1, z0, z1 });
const around = (o) => rect(o.x - o.w / 2, o.x + o.w / 2, o.z - o.d / 2, o.z + o.d / 2);

/**
 * parts: { colliders, hut, tower, officeBlock, groundAt }
 * Returns { nav, sight, blockers, navGraph, sightGrid, blockerGrid, heightSources, roughSources, stats }.
 */
export function createGuardWorld({ colliders, extraSight = [], hut, tower, officeBlock, groundAt }) {
  const { office, substation } = officeBlock;
  const h = P.hall;
  const blocks = [
    { rect: P.station }, { rect: P.wing }, { rect: P.signalBox }, { rect: P.warehouse }, { rect: P.garages },
    { rect: h.nave }, { rect: h.saw }, { rect: h.annex }, { rect: around(P.boiler) },
    { rect: office.navBox, nav: [office.navBox], sight: office.sightBoxes },               // the office: its own sealed box (door, panes)
    { rect: substation.navBox, nav: [substation.navBox], sight: substation.sightBoxes },
    { rect: hut.navBox, nav: [hut.navBox], sight: [] },                                   // the hut's walls are its own business (GuardPost.hut)
    { rect: rect(tower.navBoxes.reduce((m, b) => Math.min(m, b.x0), Infinity), tower.navBoxes.reduce((m, b) => Math.max(m, b.x1), -Infinity),
      tower.navBoxes.reduce((m, b) => Math.min(m, b.z0), Infinity), tower.navBoxes.reduce((m, b) => Math.max(m, b.z1), -Infinity)), nav: tower.navBoxes, sight: tower.sightBoxes },
  ];
  const sorted = sortObstacles({ colliders, blocks, skip: W.skip, extraNav: W.ditch, extraSight });

  const navGraph = buildNavGraph(sorted.nav, { margin: GUARD_TUNING.navMargin });
  const sightGrid = buildGrid(sorted.sight, { cell: AI_LEVELS.gridCell });
  const blockerGrid = buildGrid(sorted.blockers, { cell: AI_LEVELS.gridCell, bounds: box3Bounds });

  // Ground height under a boot: the platform (0.76) and its two steps; null elsewhere ("nothing of mine here").
  const pl = P.platform;
  const platformAt = (x, z) => {
    if (z < W.stepsZ[0] - 0.6 || z > pl.z1 + 0.01) return null;
    if (x >= pl.x0 && x <= pl.x1 && z >= pl.z0 && z <= pl.z1) return pl.h;
    if (z >= W.stepsZ[0] && z <= W.stepsZ[1]) for (const [a, b, y] of W.platformSteps) if (x >= a && x < b) return y;
    return null;
  };
  // Rails and ballast across the station slow him down.
  const trackRough = (x, z) => (z > W.track.z0 && z < W.track.z1 && !(x >= pl.x0 && x <= pl.x1 && z < pl.z1 + 0.1) ? W.track.slow : 0);

  return {
    ...sorted, navGraph, sightGrid, blockerGrid, platformAt, trackRough,
    groundAt,
    heightSources: [groundAt, platformAt, hut.heightAt, tower.heightAt],   // the office floors are added with its map (officeNav.floorAt)
    roughSources: [trackRough, hut.roughAt],
  };
}
