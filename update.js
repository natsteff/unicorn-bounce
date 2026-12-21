(() => {
  const workers = navigator.serviceWorker;
  if (!workers) return;

  let registration;
  let safe = true;
  let previousController = workers.controller;
  let reloadPending = false;
  let activating = false;
  let reloading = false;
  let lastCheck = -Infinity;

  function applyWhenSafe() {
    if (!safe || document.hidden || reloading) return;
    if (reloadPending) {
      reloading = true;
      window.location.reload();
    } else if (registration?.waiting && !activating) {
      // Godot's claim message activates without navigating other open tabs.
      activating = true;
      registration.waiting.postMessage("claim");
    }
  }

  window.unicornUpdater = {
    setSafe(value) {
      safe = value;
      applyWhenSafe();
    },
  };

  workers.addEventListener("controllerchange", () => {
    if ((previousController || activating) && workers.controller !== previousController) {
      reloadPending = true;
    }
    activating = false;
    previousController = workers.controller;
    applyWhenSafe();
  });

  function watchInstallingWorker() {
    const installing = registration.installing;
    if (installing) installing.addEventListener("statechange", applyWhenSafe);
    applyWhenSafe();
  }

  async function check() {
    if (document.hidden || performance.now() - lastCheck < 30000) return;
    lastCheck = performance.now();
    try {
      if (!registration) {
        registration = await workers.getRegistration()
          || await workers.register("index.service.worker.js");
        registration.addEventListener("updatefound", watchInstallingWorker);
        watchInstallingWorker();
      }
      await registration.update();
      applyWhenSafe();
    } catch (_) {
      // A failed network check should leave the current game running.
    }
  }

  document.addEventListener("visibilitychange", () => {
    applyWhenSafe();
    check();
  });
  window.addEventListener("focus", check);
  window.setInterval(check, 120000);
  check();
})();
