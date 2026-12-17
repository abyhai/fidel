// Advice only: the browser still activates updates after all scoped tabs close.
// Observation must never delay Flutter startup or change saved learning data.
export function observeWaitingUpdate({ serviceWorker, scopeUrl, onWaiting }) {
  let disposed = false;
  let registration;
  const workers = new Set();
  const scope = new URL(scopeUrl).href;

  function check() {
    if (disposed) return;
    const waiting = registration?.waiting;
    onWaiting(registration?.active && waiting?.state === 'installed' ? waiting : null);
  }

  function watchWorker(worker) {
    if (!worker || workers.has(worker)) return;
    workers.add(worker);
    worker.addEventListener('statechange', changed);
  }

  function changed() {
    if (disposed) return;
    watchWorker(registration?.installing);
    watchWorker(registration?.waiting);
    check();
    // The waiting slot may be assigned immediately after a statechange event.
    queueMicrotask(check);
  }

  function observe(candidate) {
    if (disposed || !candidate || candidate.scope !== scope) return;
    if (registration !== candidate) {
      registration?.removeEventListener('updatefound', changed);
      for (const worker of workers) worker.removeEventListener('statechange', changed);
      workers.clear();
      registration = candidate;
      registration.addEventListener('updatefound', changed);
    }
    changed();
  }

  function discover() {
    if (disposed) return;
    try {
      Promise.resolve(serviceWorker.getRegistration(scope)).then(observe).catch(() => {});
    } catch {
      // Unavailable/private/offline registration must not block the application.
    }
  }

  serviceWorker?.addEventListener('controllerchange', discover);
  if (serviceWorker) {
    discover();
    // Covers the first registration created later by the unchanged Flutter loader.
    try {
      Promise.resolve(serviceWorker.ready).then(observe).catch(() => {});
    } catch {
      // Some browser privacy policies throw even when reading this getter.
    }
  }
  return () => {
    disposed = true;
    serviceWorker?.removeEventListener('controllerchange', discover);
    registration?.removeEventListener('updatefound', changed);
    for (const worker of workers) worker.removeEventListener('statechange', changed);
    workers.clear();
  };
}

export function createUpdateNotice(document) {
  let panel;
  let currentWorker;
  let dismissedWorker;
  const element = (tag, text, language) => {
    const node = document.createElement(tag);
    if (text) node.textContent = text;
    if (language) node.lang = language;
    return node;
  };
  function remove() {
    panel?.remove();
    panel = undefined;
  }
  return {
    show(worker) {
      if (!worker || worker === dismissedWorker) { remove(); return; }
      if (worker === currentWorker && panel) return;
      remove();
      currentWorker = worker;
      panel = element('aside');
      panel.id = 'fidel-update-advisory';
      panel.setAttribute('role', 'region');
      panel.setAttribute('aria-labelledby', 'fidel-update-title');
      const content = element('div');
      content.className = 'fidel-update-content';
      const title = element('strong', 'An update is ready');
      title.id = 'fidel-update-title';
      title.setAttribute('role', 'status');
      const amharic = element('span', 'ዝማኔ ዝግጁ ነው', 'am');
      amharic.className = 'fidel-update-amharic';
      const details = element('details');
      const summary = element('summary', 'How to update · እንዴት ማዘመን ይቻላል');
      details.append(summary,
        element('p', 'Finish this activity. Then close ALL Fidel tabs and reopen Fidel to use the update. Your saved learning data stays here.', 'en'),
        element('p', 'ይህን እንቅስቃሴ ይጨርሱ። ከዚያ ሁሉንም የፊደል ትሮች ይዝጉና ፊደልን እንደገና ይክፈቱ። የተቀመጠ የትምህርት መረጃዎ እዚሁ ይቆያል።', 'am'));
      content.append(title, amharic, details);
      const dismiss = element('button', '×');
      dismiss.type = 'button';
      dismiss.className = 'fidel-update-dismiss';
      dismiss.setAttribute('aria-label', 'Dismiss update notice · የዝማኔ ማስታወቂያውን ዝጋ');
      dismiss.addEventListener('click', () => { dismissedWorker = worker; remove(); });
      panel.append(content, dismiss);
      document.body.append(panel);
    },
    dispose: remove,
  };
}

export function startUpdateAdvisory({ document, navigator }) {
  if (!document?.body || !navigator?.serviceWorker) return () => {};
  const notice = createUpdateNotice(document);
  const disposeObserver = observeWaitingUpdate({
    serviceWorker: navigator.serviceWorker,
    scopeUrl: new URL('./', document.baseURI).href,
    onWaiting: (worker) => notice.show(worker),
  });
  return () => { disposeObserver(); notice.dispose(); };
}

if (typeof document !== 'undefined' && typeof navigator !== 'undefined') {
  startUpdateAdvisory({ document, navigator });
}
