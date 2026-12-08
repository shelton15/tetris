/// Outside the web there is nothing to install from.
String state() => 'none';

Future<String> prompt() async => 'dismissed';

void onChange(void Function() listener) {}
