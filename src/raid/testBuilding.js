// The test location for M1: the boiler house plus two side rooms,
// with a few cables lying around to pick up, and the yard with your car.
import { createBoilerRoom } from '../testRoom/boilerRoom.js';
import { createAnnex } from './annexRooms.js';
import { createYard, EXITS } from './yard.js';
import { parkVehicle } from './exits.js';
import { createSpotLoot } from './spotLoot.js';
import { LOOT } from '../data/loot.js';
import * as THREE from 'three';
import { makeSign, makePoster, hang } from '../ui/decor/place.js'; // invented sign and poster (#38)

// Possible spots (src/raid/cableSpots.js); y is the surface (0 = floor). Every raid some of them get a piece.
// `snap`: the rough x, z slides onto the nearest wall (or machine) face of the building's colliders.
const SPOTS = [
  { kind: 'machine', x: -4.6, z: 2.2, snap: true },     // boiler house, the boiler
  { kind: 'wall', x: -0.3, z: -7.2, snap: true },       // boiler house, back wall behind the boiler (outside the exit ring)
  { kind: 'wall', x: -6.4, z: -5.6, snap: true },       // boiler house, left wall: heavy, three metals
  { kind: 'wall', x: 3.4, z: 0.6, snap: true },         // boiler house, by the pipes: looks like the copper one
  { kind: 'loose', x: 13, y: 0.8, z: 6.6, turn: 1.1 },  // office, on the desk
  { kind: 'inWall', x: 9.6, z: 7.1, snap: true },       // office, a groove in the plaster in the corner
  { kind: 'rubble', x: 10.2, z: 0.2, turn: 0.7 },       // storeroom floor
  { kind: 'loose', x: 14.55, y: 1.04, z: 1.2, turn: 0 }, // storeroom shelf
];

export function createTestBuilding() {
  const group = new THREE.Group();
  const boilerRoom = createBoilerRoom();
  const annex = createAnnex();
  const yard = createYard();
  group.add(boilerRoom, annex.group, yard.group);
  hang(group, makeSign('boiler', 2.2), -1, 3.4, -7.83, 'n'); // КОТЕЛЬНАЯ on the back wall
  hang(group, makePoster(1, 0.9), -5.4, 2.0, -7.83, 'n', 0.04);

  const colliders = [...boilerRoom.userData.colliders, ...annex.colliders, ...yard.colliders];
  const pickups = new Set();
  const spotLoot = createSpotLoot({ placeId: 'building', parent: group, pickups, colliders });
  const reroll = () => spotLoot.reroll([{ spots: SPOTS, count: LOOT.testBuilding.count, table: LOOT.testBuilding.cables }]);
  reroll();
  // You start inside the building (the location's own spawn); only the vehicle in the yard follows state.vehicle.
  const parkExit = () => parkVehicle({ car: yard.car, spots: EXITS, spawn: { position: new THREE.Vector3(), lookAt: new THREE.Vector3() }, colliders });
  parkExit();

  return {
    group,
    colliders,
    pickups,
    onEnter() { parkExit(); reroll(); }, // new pieces every raid (same Set, rebuilt in place) and the vehicle you own now
    car: yard.car,
  };
}
