import * as T from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';

export async function openCamera(canvas, url, panel) {
  const gltf = await new GLTFLoader().loadAsync(url);
  if (!canvas.isConnected) return;
  const scene = gltf.scene;
  scene.updateMatrixWorld();
  const bounds = new T.Box3().setFromObject(scene).getBoundingSphere(new T.Sphere());
  const size = bounds.radius || 1;
  const renderer = new T.WebGLRenderer({canvas, antialias:true});
  renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
  renderer.setClearColor(0xbecddd);
  scene.add(new T.HemisphereLight(0xffffff, 0xb7b4af, 1.8));
  const sun = new T.DirectionalLight(0xfff3dc, 2);
  sun.position.set(4, 7, 3);
  scene.add(sun);

  const camera = new T.PerspectiveCamera(42, 1, size / 10000, size * 30);
  const controls = new OrbitControls(camera, canvas);
  const presets = panel.querySelector('select');
  const fly = panel.querySelector('#fly');
  const views = [];
  scene.traverse(obj => { if (obj.isPerspectiveCamera) views.push(obj); });
  presets.replaceChildren(new Option('Overview', -1));
  for (const [i, c] of views.entries()) {
    const name = c.name.replaceAll('_',' ').replace(/^Camera *[|]? */i, '');
    presets.add(new Option(name || 'Camera ' + (i+1), i));
  }
  function draw() {
    renderer.render(scene,camera);
  }
  function resize() {
    const box = canvas.parentElement;
    const width = Math.min(box.clientWidth, box.clientHeight * camera.aspect);
    renderer.setSize(Math.floor(width), Math.floor(width / camera.aspect));
    draw();
  }
  function reset() {
    const c = views[+presets.value];
    camera.aspect = views[0]?.aspect || 1.5;
    camera.fov = c?.fov || 42;
    camera.updateProjectionMatrix();
    if (c) {
      c.getWorldPosition(camera.position);
      const forward = c.getWorldDirection(new T.Vector3());
      controls.target.copy(camera.position).addScaledVector(forward, camera.position.distanceTo(bounds.center) || size);
    } else {
      controls.target.copy(bounds.center);
      const distance = size * 1.1 / Math.sin(T.MathUtils.degToRad(camera.fov / 2));
      camera.position.copy(bounds.center).addScaledVector(new T.Vector3(.4,.6,1).normalize(), distance);
    }
    controls.update();
    resize();
  }
  presets.onchange = reset;
  panel.querySelector('#reset').onclick = reset;
  controls.addEventListener('change',draw);
  const observer = new ResizeObserver(resize);
  observer.observe(canvas.parentElement);
  reset();

  const events = new AbortController();
  const options = {signal:events.signal};
  function mode(flying) {
    controls.enabled = !flying;
    fly.setAttribute('aria-pressed', flying);
    fly.textContent = flying ? 'Fly ✓' : 'Fly';
  }
  mode(false);
  fly.onclick = () => mode(controls.enabled);
  let lastX, lastY;
  canvas.addEventListener('pointerdown', e => {
    if (controls.enabled || !e.isPrimary) return;
    lastX = e.clientX;
    lastY = e.clientY;
    canvas.setPointerCapture(e.pointerId);
  }, options);
  canvas.addEventListener('pointermove', e => {
    if (controls.enabled || !e.isPrimary || !canvas.hasPointerCapture(e.pointerId)) return;
    const distance = camera.position.distanceTo(controls.target);
    const angles = new T.Euler().setFromQuaternion(camera.quaternion, 'YXZ');
    angles.y -= (e.clientX - lastX) * .005;
    angles.x = T.MathUtils.clamp(angles.x - (e.clientY - lastY) * .005, -1.56, 1.56);
    lastX = e.clientX;
    lastY = e.clientY;
    camera.quaternion.setFromEuler(angles);
    controls.target.copy(camera.position).addScaledVector(camera.getWorldDirection(new T.Vector3()), distance);
    draw();
  }, options);

  const pressed = new Set();
  const keys = 'wasdqe';
  window.addEventListener('keydown', e => {
    if (!e.metaKey && !e.ctrlKey && !e.altKey && keys.includes(e.key.toLowerCase())) pressed.add(e.key.toLowerCase());
  }, options);
  window.addEventListener('keyup', e => pressed.delete(e.key.toLowerCase()), options);
  window.addEventListener('blur', () => pressed.clear(), options);
  for (const button of panel.querySelectorAll('[data-key]')) {
    button.onpointerdown = e => {
      button.setPointerCapture(e.pointerId);
      pressed.add(button.dataset.key);
    };
    button.onlostpointercapture = () => pressed.delete(button.dataset.key);
  }
  const mixer = new T.AnimationMixer(scene);
  if (gltf.animations.length) mixer.clipAction(gltf.animations[0]).play();
  let last = performance.now();
  renderer.setAnimationLoop(now => {
    const dt = Math.min((now-last)/1000,.1);
    last = now;
    if (canvas.hidden) return;
    if (pressed.size) {
      const step = size * dt * Number(panel.querySelector('input').value);
      const axis = (a,b) => Number(pressed.has(a)) - Number(pressed.has(b));
      const shift = new T.Vector3(axis('d','a'),0,axis('s','w')).applyQuaternion(camera.quaternion);
      shift.y += axis('e','q');
      camera.position.addScaledVector(shift, step);
      controls.target.addScaledVector(shift, step);
    }
    if (gltf.animations.length) mixer.update(dt);
    if (pressed.size || gltf.animations.length) draw();
  });
  return {
    pose: () => ({position:camera.position.toArray(), rotation:camera.quaternion.toArray(), fov:camera.fov}),
    close() {
      events.abort();
      observer.disconnect();
      controls.dispose();
      renderer.setAnimationLoop(null);
      scene.traverse(obj => {
        obj.geometry?.dispose();
        for (const mat of [].concat(obj.material || [])) {
          for (const val of Object.values(mat)) if (val?.isTexture) val.dispose();
          mat.dispose();
        }
      });
      renderer.dispose();
    }
  };
}
