// Tunable numbers for how the player moves. Change these to balance the feel.
export const PLAYER = {
  walkSpeed: 3.0,          // metres per second
  runSpeed: 5.5,           // while holding Shift
  eyeHeight: 1.7,          // camera height above the floor, in metres
  radius: 0.35,            // how close you can get to a wall
  mouseSensitivity: 1.0,   // 1 = default; higher turns faster
  bobAmount: 0.04,         // how much the view bounces while walking
  pickupRange: 2.2,        // how far away (metres) you can grab something with E
  bagCapacityKg: 20,       // how much your bag holds on a raid (far less than all the cable lying around)
  // Stealth movement (src/raid/playerControls.js, src/raid/stealth.js)
  crouchEyeHeight: 1.05,   // C: eyes this high while crouching
  crouchSpeed: 1.5,        // m/s while crouching
  crouchEase: 9,           // how fast you go down / up (higher = snappier)
  jumpSpeed: 4.0,          // Space: upward speed at take-off (about 0.6 m high)
  gravity: 13,             // m/s² pulling you back down
  stepHeight: 0.4,         // you walk up anything this low without jumping
  mantle: 0.8,             // mid-jump you pull yourself up onto anything this far above your feet
};

// Your own body in first person (src/raid/playerBody.js). Metres.
export const BODY = {
  behindEyes: 0.18,         // the body stands this far behind your eyes (so you see your chest, not inside it)
  behindWhenCrouched: 0,    // ...this much more when crouched (0: your knees come into view)
  hipStanding: 0.9,         // hip height standing
  hipCrouched: 0.5,         // ...and crouched (the knees bend to match)
};
