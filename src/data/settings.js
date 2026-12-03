// Player settings (src/ui/settings.js): what can be changed in the "Ustawienia" screen.
// Saved in the browser under storageKey, separate from the save game.
export const SETTINGS_KEY = 'zlomiarz-settings';

// Sliders: value in [min, max]; shown as a percentage of `shown` (the value that reads as 100%).
export const SLIDERS = [
  { key: 'master', label: 'Głośność ogólna', min: 0, max: 1, step: 0.05, shown: 1, def: 0.8 },
  { key: 'music', label: 'Muzyka', min: 0, max: 1, step: 0.05, shown: 1, def: 0.4 },
  { key: 'sfx', label: 'Efekty dźwiękowe', min: 0, max: 1.5, step: 0.05, shown: 1, def: 1 },
  { key: 'retroSharp', label: 'Ostrość retro', min: 0.6, max: 1.6, step: 0.05, shown: 1, def: 1 }, // retro picture size, src/ui/retroPass.js
  { key: 'mouse', label: 'Czułość myszy', min: 0.2, max: 3, step: 0.1, shown: 1, def: 1 },
];

// Switches.
export const TOGGLES = [
  { key: 'invertY', label: 'Odwróć oś Y myszy', def: false },
  { key: 'hint', label: 'Pokaż podpowiedź o sterowaniu', def: true },
  { key: 'retro', label: 'Styl retro (PS1)', def: true }, // low-res, dithered picture (src/ui/retroPass.js)
  { key: 'subtitles', label: 'Napisy z kwestiami strażników na ekranie', def: false }, // src/raid/depotHud.js (bubbles over heads always show)
  { key: 'crouchHold', label: 'Kucanie: trzymaj C (zamiast włącz/wyłącz)', def: false }, // src/raid/playerControls.js
];
