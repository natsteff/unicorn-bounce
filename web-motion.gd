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
    motion.state = 3;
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
  const button = document.createElement('button');
  button.type = 'button';
  button.textContent = 'Enable tilt';
  button.style.cssText = 'position:fixed;z-index:10;opacity:0;touch-action:manipulation';
  button.addEventListener('click', () => motion.start());
  motion.showButton = (x, y, w, h, width, height) => {
    const canvas = document.getElementById('canvas');
    if (!canvas) return;
    const bounds = canvas.getBoundingClientRect();
    const scale = Math.min(bounds.width / width, bounds.height / height);
    Object.assign(button.style, {
      left: bounds.left + (bounds.width - width * scale) / 2 + x * scale + 'px',
      top: bounds.top + (bounds.height - height * scale) / 2 + y * scale + 'px',
      width: w * scale + 'px',
      height: h * scale + 'px',
    });
    if (!button.isConnected) document.body.append(button);
  };
  motion.hideButton = () => button.remove();
  let wantsWake = false;
  let wakeLock = null;
  let requesting = false;
  async function refreshWakeLock() {
    if (!wantsWake || document.hidden) {
      if (wakeLock) {
        const old = wakeLock;
        wakeLock = null;
        await old.release().catch(() => {});
      }
      return;
    }
    if (requesting || (wakeLock && !wakeLock.released) || !navigator.wakeLock) return;
    requesting = true;
    try {
      const acquired = await navigator.wakeLock.request('screen');
      if (!wantsWake || document.hidden) {
        await acquired.release();
      } else {
        wakeLock = acquired;
      }
    } catch (_) {
      // Sleep remains under browser and system control when access is denied.
    } finally {
      requesting = false;
    }
  }
  motion.keepAwake = (enabled) => {
    wantsWake = enabled;
    refreshWakeLock();
  };
  document.addEventListener('visibilitychange', refreshWakeLock);
})();
"""

func show_button(rect: Rect2, viewport: Vector2) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(SETUP, true)
		JavaScriptBridge.eval("window.unicornMotion.showButton(%f,%f,%f,%f,%f,%f)" % [
			rect.position.x, rect.position.y, rect.size.x, rect.size.y, viewport.x, viewport.y], true)

func hide_button() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.unicornMotion?.hideButton()", true)

func keep_awake(enabled: bool) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.unicornMotion?.keepAwake(%s)" % ("true" if enabled else "false"), true)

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
