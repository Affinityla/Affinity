{{flutter_js}}
{{flutter_build_config}}
(async () => {
  const attivaCache = async () => {
    if (!('serviceWorker' in navigator)) return;
    await navigator.serviceWorker.register('/sw.js', {scope: '/'});
    await navigator.serviceWorker.ready;
    if (!navigator.serviceWorker.controller) await new Promise(resolve => {
      navigator.serviceWorker.addEventListener('controllerchange', resolve, {once: true});
    });
  };
  await Promise.all([window.allusiveMigrazione, Promise.race([
    attivaCache().catch(() => {}), new Promise(resolve => setTimeout(resolve, 2000))
  ])]);
  await _flutter.loader.load({
    config: {canvasKitBaseUrl: new URL('canvaskit/', document.baseURI).href, entrypointBaseUrl: document.baseURI},
    onEntrypointLoaded: async engine => {
      const app = await engine.initializeEngine();
      await app.runApp();
      document.getElementById('avvio')?.remove();
    }
  });
})().catch(() => {
  const box = document.getElementById('avvio');
  if (box) {
    box.querySelector('p').textContent = 'Caricamento interrotto. Verifica la connessione.';
    const retry = document.createElement('button');
    retry.textContent = 'Riprova';
    retry.onclick = () => location.reload();
    box.append(retry);
  }
});
