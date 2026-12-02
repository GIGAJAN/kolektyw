// Entry point: sets up the renderer, camera and the test room.
// Later milestones will replace the room with real scenes (raid, cellar, scrapyard).
import * as THREE from 'three';
import { createBoilerRoom } from './testRoom/boilerRoom.js';
import { createPlayerControls } from './raid/playerControls.js';

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
renderer.setSize(window.innerWidth, window.innerHeight);
document.body.appendChild(renderer.domElement);

const scene = new THREE.Scene();
const fogColor = 0x2b2d27; // dusty greenish grey, like damp concrete
scene.background = new THREE.Color(fogColor);
scene.fog = new THREE.Fog(fogColor, 7, 26);

const camera = new THREE.PerspectiveCamera(70, window.innerWidth / window.innerHeight, 0.1, 100);

const room = createBoilerRoom();
scene.add(room);

// Start near the front wall, facing the boiler.
camera.position.set(-0.5, 1.7, 5.5);
camera.lookAt(-1.6, 1.8, -2.5);
const player = createPlayerControls(camera, room.userData.colliders);

window.addEventListener('resize', () => {
  camera.aspect = window.innerWidth / window.innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(window.innerWidth, window.innerHeight);
});

const clock = new THREE.Clock();
renderer.setAnimationLoop(() => {
  player.update(clock.getDelta());
  renderer.render(scene, camera);
});
