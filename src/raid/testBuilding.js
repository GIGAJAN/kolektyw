// The test location for M1: the boiler house plus two side rooms,
// with a few cables lying around to pick up, and the yard with your car.
import { createBoilerRoom } from '../testRoom/boilerRoom.js';
import { createAnnex } from './annexRooms.js';
import { createYard } from './yard.js';
import { createSpotLoot } from './spotLoot.js';
import { LOOT } from '../data/loot.js';
import * as THREE from 'three';
import { makeSign, makePoster, hang } from '../ui/decor/place.js'; // invented sign and poster (#38)

// Possible spots [x, y, z, turn]; y is the surface (0 = floor). Every raid some of them get a piece.
const SPOTS = [
  [-4.6, 0, 2.2, 0.3],         // boiler house, left of the boiler
  [-0.3, 0, -7.2, 0.4],       // boiler house, behind the boiler (outside the exit ring)
  [-6.4, 0, -5.6, 1.4],   // boiler house, by the left wall: heavy, three metals
  [3.4, 0, 0.6, -0.5],  // boiler house, by the pipes: looks like the copper one
  [13, 0.8, 6.6, 1.1],         // office, on the desk
  [9.6, 0, 7.1, 0],                // office, in the corner
  [10.2, 0, 0.2, 0.7],     // storeroom floor
  [14.55, 1.04, 1.2, 0],        // storeroom shelf
];

export function createTestBuilding() {
  const group = new THREE.Group();
  const boilerRoom = createBoilerRoom();
  const annex = createAnnex();
  const yard = createYard();
  group.add(boilerRoom, annex.group, yard.group);
  hang(group, makeSign('boiler', 2.2), -1, 3.4, -7.83, 'n'); // КОТЕЛЬНАЯ on the back wall
  hang(group, makePoster(1, 0.9), -5.4, 2.0, -7.83, 'n', 0.04);

  const pickups = new Set();
  const spotLoot = createSpotLoot({ placeId: 'building', parent: group, pickups });
  const reroll = () => spotLoot.reroll([{ spots: SPOTS, count: LOOT.testBuilding.count, table: LOOT.testBuilding.cables }]);
  reroll();

  return {
    group,
    colliders: [...boilerRoom.userData.colliders, ...annex.colliders, ...yard.colliders],
    pickups,
    onEnter: reroll, // new pieces every raid (same Set, rebuilt in place)
    car: yard.car,
  };
}
