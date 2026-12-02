// Entry point: sets up the renderer, camera and a placeholder grey room.
// Later milestones will replace the room with real scenes (raid, cellar, scrapyard).
import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
import { createGreyRoom } from './greyRoom.js';

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
renderer.setSize(window.innerWidth, window.innerHeight);
document.body.appendChild(renderer.domElement);

const scene = new THREE.Scene();
const fogColor = 0x1a1a1c;
scene.background = new THREE.Color(fogColor);
scene.fog = new THREE.Fog(fogColor, 4, 22);

const camera = new THREE.PerspectiveCamera(70, window.innerWidth / window.innerHeight, 0.1, 100);
camera.position.set(0, 1.7, 6); // roughly eye height of a person

// Temporary mouse camera so you can look around; M1 replaces it with WASD + mouse look.
const controls = new OrbitControls(camera, renderer.domElement);
controls.target.set(0, 1.2, 0);
controls.enableDamping = true;
controls.maxDistance = 9; // keep the camera inside the room
controls.update();

scene.add(createGreyRoom());

window.addEventListener('resize', () => {
  camera.aspect = window.innerWidth / window.innerHeight;
  camera.updateProjectionMatrix();
  renderer.setSize(window.innerWidth, window.innerHeight);
});

renderer.setAnimationLoop(() => {
  controls.update();
  renderer.render(scene, camera);
});
