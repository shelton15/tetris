{{flutter_js}}
{{flutter_build_config}}

// No serviceWorkerSettings: Flutter's own service worker is deprecated and
// unregisters itself, which would also remove Cairn's offline worker
// (web/offline_worker.js, registered in index.html).
_flutter.loader.load();
