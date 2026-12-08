import 'dart:js_interop';

/// The `window.cairnInstall` object defined in web/index.html. Null if the
/// page was served without it, in which case installing is simply not offered.
@JS('cairnInstall')
external _Bridge? get _bridge;

extension type _Bridge._(JSObject _) implements JSObject {
  external JSString state();
  external JSPromise<JSString> prompt();
  external void onChange(JSFunction listener);
}

String state() => _bridge?.state().toDart ?? 'none';

Future<String> prompt() async {
  final bridge = _bridge;
  if (bridge == null) return 'dismissed';
  return (await bridge.prompt().toDart).toDart;
}

void onChange(void Function() listener) => _bridge?.onChange(listener.toJS);
