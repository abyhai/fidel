{{flutter_js}}
{{flutter_build_config}}

// The generated app base supplies the canonical same-origin worker path. Keep
// an existing numeric Flutter query verbatim: it names the registration URL,
// not the payload revision that is currently active at that URL.
function fidelSelectWorkerUrl(canonicalUrl, controllerScriptUrl) {
  if (typeof controllerScriptUrl !== 'string') return canonicalUrl;
  if (controllerScriptUrl === canonicalUrl) return controllerScriptUrl;
  if (controllerScriptUrl.startsWith(canonicalUrl) &&
      /^\?v=[0-9]+$/.test(controllerScriptUrl.slice(canonicalUrl.length))) {
    return controllerScriptUrl;
  }
  return canonicalUrl;
}

_flutter.loader.load({
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}},
    serviceWorkerUrl: (() => {
      const canonicalUrl = new URL('flutter_service_worker.js', document.baseURI).href;
      let controllerScriptUrl;
      try {
        controllerScriptUrl = navigator.serviceWorker?.controller?.scriptURL;
      } catch (_) {
        // Storage/privacy restrictions must not prevent ordinary app startup.
      }
      return fidelSelectWorkerUrl(canonicalUrl, controllerScriptUrl);
    })()
  },
  onEntrypointLoaded: async function(engineInitializer) {
    try {
      const appRunner = await engineInitializer.initializeEngine();
      await appRunner.runApp();
    } catch (error) {
      window.fidelLoadFailed?.();
      throw error;
    }
  }
}).catch(function(error) {
  window.fidelLoadFailed?.();
  throw error;
});
