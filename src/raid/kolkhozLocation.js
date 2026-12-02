// Kolkhoz barn: the first GENERATED location. A new building every raid.
// How it is built: src/raid/generator/. Tunables: src/data/generator.js.
import { makeGeneratedLocation } from './generator/generatedLocation.js';

export const kolkhoz = makeGeneratedLocation({
  id: 'kolkhoz',
  name: 'Kołchoz: obora',
  tier: 1,
  blurb: 'Stara obora opuszczonego kołchozu: walające się przedłużacze i uzwojenia, a w ciemności węszą bezpańskie psy.',
  type: 'kolkhoz',
  soundsLike: 'building',
});
