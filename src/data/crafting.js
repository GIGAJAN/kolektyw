// Things you can make from steel at the workbench (#342). Steel comes from the torch and anvil (#341)
// and is also what the space elevator needs, so every kg spent here is a kg the elevator waits for.
// Each recipe is made once and kept forever (state.crafted). Balance here, no logic.
export const CRAFTING = {
  window_bars: {
    name: 'Kraty w okienku piwnicy',
    steel: 15,
    desc: 'Grube kraty w oknach: milicja zabiera o 20% mniej przy nalocie.',
    shareMult: 0.8, // multiplies the share of scrap the militia takes (stacks with the others and the cabinets)
  },
  strong_chest: {
    name: 'Wzmocniona skrzynia',
    steel: 20,
    desc: 'Nitowana stalowa skrzynia przy szafie: milicja zabiera o 30% mniej przy nalocie.',
    shareMult: 0.7,
  },
  rope_ladder: {
    name: 'Haki i drabinka linowa',
    steel: 8,
    desc: 'Na wyprawie wejdziesz sam na wysoką półkę (2,2 m), na którą trzeba było się podsadzać.',
    reachM: 2.35, // how high above where you jumped from the rope lets you climb the "friends only" ledge
  },
  roof_rack: {
    name: 'Bagażnik dachowy do Łady',
    steel: 25,
    desc: 'Łada zabierze o 40 kg więcej na wyprawę.',
    vehicle: 'lada', // only this car gets it
    bonusKg: 40,
  },
};
