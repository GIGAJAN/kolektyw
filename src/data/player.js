// Tunable numbers for how the player moves. Change these to balance the feel.
export const PLAYER = {
  walkSpeed: 3.0,          // metres per second
  runSpeed: 5.5,           // while holding Shift
  eyeHeight: 1.7,          // camera height above the floor, in metres
  radius: 0.35,            // how close you can get to a wall
  mouseSensitivity: 1.0,   // 1 = default; higher turns faster
  bobAmount: 0.04,         // how much the view bounces while walking
  pickupRange: 2.2,        // how far away (metres) you can grab something with E
  bagCapacityKg: 20,       // how much your bag holds on a raid (all test cables = 21 kg, so one won't fit)
};
