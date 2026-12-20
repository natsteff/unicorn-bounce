extends RefCounted

# The web browser owns sensor permissions. Request them from the Tilt button
# gesture, then calibrate against the player's current holding position.
const SETUP := """
(() => {
  if (window.unicornMotion) return;
  const motion = { state: 0, axis: 0, neutral: null, direction: null, lastSample: 0, generation: 0 };
  window.unicornMotion = motion;
  window.addEventListener('deviceorientation', event => {
    if (motion.state !== 1 && motion.state !== 2) return;
    const direction = ((screen.orientation?.angle ?? window.orientation ?? 0) + 360) % 360;
    let tilt = event.gamma;
    if (direction === 90 || direction === 270) {
      if (event.beta === null) return;
      tilt = event.beta * (direction === 90 ? 1 : -1);
    } else if (direction === 180 && tilt !== null) {
      tilt = -tilt;
    }
    if (!Number.isFinite(tilt)) return;
    if (motion.neutral === null || motion.direction !== direction) {
      motion.neutral = tilt;
      motion.direction = direction;
    }
    motion.lastSample = performance.now();
    const offset = ((tilt - motion.neutral + 540) % 360) - 180;
    const value = Math.sign(offset) * Math.min(1, Math.max(0, (Math.abs(offset) - 3) / 20));
    motion.axis += (value - motion.axis) * 0.4;
    motion.state = 2;
  });
  motion.start = async () => {
    const generation = ++motion.generation;
    motion.state = 0;
    motion.axis = 0;
    motion.neutral = null;
    try {
      if (!window.DeviceOrientationEvent) throw new Error('No orientation sensor API');
      if (typeof DeviceOrientationEvent.requestPermission === 'function') {
        if (await DeviceOrientationEvent.requestPermission() !== 'granted') throw new Error('Permission denied');
      }
      if (motion.generation !== generation) return;
      motion.state = 1;
      setTimeout(() => {
        if (motion.generation === generation && motion.state === 1) motion.state = -1;
      }, 3500);
    } catch (_) {
      if (motion.generation === generation) motion.state = -1;
    }
  };
  motion.stop = () => { ++motion.generation; motion.state = 0; motion.axis = 0; };
})();
"""

func enable() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(SETUP, true)
		JavaScriptBridge.eval("window.unicornMotion.start()", true)

func disable() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.unicornMotion?.stop()", true)

func status() -> int:
	if OS.has_feature("web"):
		return int(JavaScriptBridge.eval("window.unicornMotion?.state ?? 0", true))
	return -1

func axis() -> float:
	if OS.has_feature("web"):
		return float(JavaScriptBridge.eval(
			"window.unicornMotion && performance.now() - window.unicornMotion.lastSample < 500 ? window.unicornMotion.axis : 0", true))
	return 0.0
