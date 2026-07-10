import 'package:web/web.dart' as web;

import 'storage.dart';

Storage createStorage() => LocalStorage();

/// Browser persistence for the PWA build. localStorage is synchronous and
/// capped (~5MB), but letters are text-only in v0 and the whole archive is
/// one JSON doc; sync replaces this seam long before quota bites.
class LocalStorage implements Storage {
  LocalStorage([this._key = 'pulsar.doc']);

  final String _key;

  @override
  Future<String?> read() async => web.window.localStorage.getItem(_key);

  @override
  Future<void> write(String contents) async =>
      web.window.localStorage.setItem(_key, contents);
}
