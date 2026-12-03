// Tunables for the optional PS1 look (src/ui/retroPass.js).
export const RETRO = {
  scale: 0.6,     // the 3D picture is drawn at this fraction of the window height, then blown up with hard pixels
  minHeight: 420, // ...but never lower than this many pixels tall (small laptops: signs stay readable)
  maxHeight: 720, // ...and never higher (big monitors keep the chunky PS1 pixels)
  levels: 32,     // brightness steps per colour channel (fewer = more banding)
  dither: 0.55,   // 0 = plain banding, 1 = full ordered dither
  maxAnisotropy: 8, // cap for texture sharpness at a slant (see sharpenTexture in src/ui/decor/textures.js)
};
