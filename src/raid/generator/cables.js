// Which cables lie in a room. For now a simple weighted table per location type
// (src/data/generator.js); room templates don't change the amount yet.
export function chooseCables(rng, typeCfg, room) {
  const [lo, hi] = typeCfg.cablesPerRoom;
  const n = rng.int(lo, hi);
  const out = [];
  for (let i = 0; i < n; i++) out.push(rng.weighted(typeCfg.cables));
  return out;
}
