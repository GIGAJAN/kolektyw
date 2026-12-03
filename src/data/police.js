// The militia raid on the cellar (#29): when it happens, what they take.
// Logic is in src/cellar/police.js, the scene in src/cellar/policeRaid.js.
export const POLICE = {
  warnHeat: 50,           // from here the radio says "milicja kręci się po osiedlu"
  warnHeatScanner: 35,    // with the level-3 radio (police scanner) you hear it earlier
  raidHeat: 75,           // coming home with at least this much Heat (after the night's cooling) = raid
  heatAfter: 20,          // Heat right after a raid: they got what they came for
  shareAtRaidHeat: 0.25,  // share of your stored scrap taken when Heat is exactly raidHeat...
  shareAtMaxHeat: 0.6,    // ...and at 100 Heat
  cabinetLevel: 3,        // storage upgrade level ("locked metal cabinets")
  cabinetShareMult: 0.6,  // with cabinets they take less of the ordinary scrap...
  safeMetals: ['gold', 'silver', 'palladium', 'platinum'], // ...and never touch these
  radioLevelScanner: 3,   // radio upgrade level that is a police scanner
  // The summons (wezwanie na milicję): the old depot guard cuffs you and writes you up.
  summonsHeat: 20,        // Heat points added on top of the real Heat while the summons is unpaid (0-100 scale)
  summonsBribe: 150,      // rubles to pay at the Komisariat to make it go away
};

// The scene timeline, in seconds from the start.
export const POLICE_SCENE = {
  knocks: [0.6, 1.3, 2.0],
  shout: 2.6,        // "Milicja! Otwierać!"
  burst: 3.9,        // the door goes
  walkEnd: 8,        // the officers are inside, beams sweeping
  confiscate: 8.5,   // the summary panel opens
  officers: 3,
};

// Radio lines (Polish). {heat} hint only, no numbers are shown to the player.
export const POLICE_NEWS = {
  warning: {
    headline: 'Milicja kręci się po osiedlu.',
    detail: 'Sąsiadka widziała dwóch panów w czapkach przy waszej klatce. Lepiej nie palić kabli i schować, co cenne.',
  },
  scanner: {
    headline: 'Skaner milicyjny: „Sprawdzić piwnice przy starym bloku.”',
    detail: 'Złapałeś ich radio na krótkich falach. Mówią o dymie z komina. Czas przycichnąć, zanim zapukają.',
  },
};
