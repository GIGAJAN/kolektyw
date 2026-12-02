// Entry point: sets up the renderer, camera and the test room.
// Later milestones will replace the room with real scenes (raid, cellar, scrapyard).
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { createBoilerRoom } from './testRoom/boilerRoom.js';
import { maybeStartDepot } from './raid/depot.js';

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
renderer.setSize(window.innerWidth, window.innerHeight);
document.body.appendChild(renderer.domElement);

const scene = new THREE.Scene();
const fogColor = 0x2b2d27; // dusty greenish grey, like damp concrete
scene.background = new THREE.Color(fogColor);
scene.fog = new THREE.Fog(fogColor, 7, 26);

const camera = new THREE.PerspectiveCamera(70, window.innerWidth / window.innerHeight, 0.1, 100);
camera.position.set(-0.5, 1.7, 5.5); // roughly eye height of a person

// Temporary mouse camera so you can look around; M1 replaces it with WASD + mouse look.
const controls = new OrbitControls(camera, renderer.domElement);
controls.target.set(-1.6, 1.8, -2.5);
controls.enableDamping = true;
controls.maxDistance = 10; // keep the camera inside the room
controls.maxPolarAngle = Math.PI * 0.55; // don't dive under the floor
controls.update();

const room = createBoilerRoom();
scene.add(room);

// Optional raid scene, switched on by putting ?scene=depot in the address bar.
// Without it maybeStartDepot returns null and everything below runs exactly as before.
const depot = maybeStartDepot({ scene, camera, renderer, controls, room });

window.addEventListener('resize', () => {
  camera.aspect = window.innerWidth / window.innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(window.innerWidth, window.innerHeight);
});

renderer.setAnimationLoop(() => {
  if (depot) depot.update();
  else controls.update();
  renderer.render(scene, camera);
});
