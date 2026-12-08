import 'package:flutter/foundation.dart';

import 'install_bridge_stub.dart' if (dart.library.js_interop) 'install_bridge_web.dart' as bridge;

/// What "Add to Home Screen" can do in the current browser.
enum InstallOption {
  /// Not a browser that can install web apps (or not a browser at all).
  none,

  /// The browser offered installation; [HomeScreenInstall.install] shows its
  /// own install dialog.
  prompt,

  /// iPhone and iPad: there is no install dialog, the player adds it from
  /// the Share menu, so the app explains how.
  instructions,

  /// Already running from the home screen.
  installed,
}

/// Lets the web build be added to the home screen. The browser side lives
/// in web/index.html; outside the web this always reports [InstallOption.none].
class HomeScreenInstall extends ChangeNotifier {
  HomeScreenInstall._() {
    bridge.onChange(notifyListeners);
  }

  /// For tests, which supply their own [option] and [install].
  @visibleForTesting
  HomeScreenInstall.forTesting();

  /// One per app: it reflects the page the app is running in.
  static final instance = HomeScreenInstall._();

  InstallOption get option => switch (bridge.state()) {
    'prompt' => InstallOption.prompt,
    'instructions' => InstallOption.instructions,
    'installed' => InstallOption.installed,
    _ => InstallOption.none,
  };

  /// Shows the browser's install dialog; true when the player accepted.
  Future<bool> install() async => await bridge.prompt() == 'accepted';
}
