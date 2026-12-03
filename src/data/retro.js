// Tunables for the optional PS1 look (src/ui/retroPass.js).
export const RETRO = {
  scale: 0.42,    // the 3D picture is drawn at this fraction of the window size, then blown up with hard pixels
  levels: 28,     // brightness steps per colour channel (fewer = more banding)
  dither: 0.85,   // 0 = plain banding, 1 = full ordered dither
};
