/// The photos and videos kept in this browser rather than in a Pod.
///
// Time-stamp: <Saturday 2026-12-13 12:00:00 +1100 Graham Williams>
///
/// Copyright (C) 2026, Togaware Pty Ltd.
///
/// Licensed under the GNU General Public License, Version 3 (the "License").
///
/// License: https://opensource.org/license/gpl-3-0
//
// This program is free software: you can redistribute it and/or modify it under
// the terms of the GNU General Public License as published by the Free Software
// Foundation, either version 3 of the License, or (at your option) any later
// version.
//
// This program is distributed in the hope that it will be useful, but WITHOUT
// ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
// FOR A PARTICULAR PURPOSE. See the GNU General Public License for more
// details.
//
// You should have received a copy of the GNU General Public License along with
// this program. If not, see <https://opensource.org/license/gpl-3-0>.
///
/// Authors: Graham Williams

library;

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;

import 'package:web/web.dart' as web;

/// The browser's own store, in IndexedDB, for the photos and videos kept in
/// this browser rather than in a Pod, and PhotoPod's own record of them: the
/// catalog, the hearts and the albums. It stands in for the folder the other
/// platforms keep them in (see device_files_io.dart), path for path.
///
/// Each file is kept under its path, relative and with `/` between its
/// parts, in two object stores: one for its content, bytes or text, and one
/// for its size and when it was written, so that a folder can be listed
/// without reading every photo in it. Both are written in one transaction,
/// so a write cut short never leaves half a photo, or a photo with no size.
///
/// What is kept here belongs to this browser and this profile alone, and
/// goes when the user clears the site's data. The browser is asked, once, to
/// keep it rather than clear it when the disk runs short of space.

class DeviceFiles {
  DeviceFiles._();

  static const bool isSupported = true;

  /// Whether what is kept here is kept in a browser, which can lose it, and
  /// so should be said differently from a folder on the device.

  static const bool inBrowser = true;

  static const String _database = 'photopod-library';
  static const String _content = 'content';
  static const String _details = 'details';

  static Future<web.IDBDatabase>? _opened;

  /// There is no folder to move elsewhere in a browser.

  static set rootOverride(String? root) {}

  /// Where everything is kept, as something to show.

  static Future<String> rootPath() async => 'indexeddb:$_database';

  /// The bytes of the file at [relative]. Throws when there is none.

  static Future<Uint8List> readBytes(String relative) async {
    final value = await _get(_content, relative);
    if (value == null) throw StateError('There is no file at $relative.');
    if (value.typeofEquals('string')) {
      return utf8.encode((value as JSString).toDart);
    }
    return (value as JSUint8Array).toDart;
  }

  /// Write [bytes] to [relative].

  static Future<void> writeBytes(String relative, Uint8List bytes) =>
      _put(relative, bytes.toJS, bytes.length);

  /// The text of the file at [relative], or null when there is none.

  static Future<String?> readText(String relative) async {
    final value = await _get(_content, relative);
    if (value == null) return null;
    if (value.typeofEquals('string')) return (value as JSString).toDart;
    return utf8.decode((value as JSUint8Array).toDart);
  }

  /// Write [text] to [relative], as [writeBytes] writes bytes.

  static Future<void> writeText(String relative, String text) =>
      _put(relative, text.toJS, utf8.encode(text).length);

  /// Whether there is a file at [relative].

  static Future<bool> exists(String relative) async {
    final db = await _open();
    final store = db
        .transaction(_details.toJS, 'readonly')
        .objectStore(_details);
    final count = await _result(store.count(_key(relative).toJS));
    return (count as JSNumber).toDartInt > 0;
  }

  /// Remove the file at [relative]. One already gone counts as removed.

  static Future<void> delete(String relative) async {
    final db = await _open();
    final key = _key(relative).toJS;
    final transaction = db.transaction(
      [_content.toJS, _details.toJS].toJS,
      'readwrite',
    );
    transaction.objectStore(_content).delete(key);
    transaction.objectStore(_details).delete(key);
    await _done(transaction);
  }

  /// The files directly inside the folder at [relative], or none when there
  /// is no such folder.

  static Future<List<DeviceFile>> list(String relative) async {
    final db = await _open();
    final folder = _key(relative);
    final prefix = folder.isEmpty ? '' : '$folder/';
    final store = db
        .transaction(_details.toJS, 'readonly')
        .objectStore(_details);

    // Every key that starts with the folder's path sorts between it and the
    // same followed by the highest character there is.

    final request = store.openCursor(
      web.IDBKeyRange.bound(prefix.toJS, '$prefix\u{FFFF}'.toJS),
    );
    final found = <DeviceFile>[];
    final done = Completer<List<DeviceFile>>();
    request.onsuccess = ((web.Event _) {
      final cursor = request.result as web.IDBCursorWithValue?;
      if (cursor == null) {
        done.complete(found);
        return;
      }
      final name = (cursor.key! as JSString).toDart.substring(prefix.length);
      if (!name.contains('/')) {
        final details = (cursor.value.dartify()! as Map)
            .cast<String, Object?>();
        found.add((
          name: name,
          size: (details['size']! as num).toInt(),
          modified: DateTime.fromMillisecondsSinceEpoch(
            (details['modified']! as num).toInt(),
          ),
        ));
      }
      cursor.continue_();
    }).toJS;
    request.onerror = ((web.Event _) {
      if (!done.isCompleted) done.completeError(_failure(request.error));
    }).toJS;
    return done.future;
  }

  // The key a file is kept under: its path with empty parts, and so any
  // leading, trailing or doubled slash, left out.

  static String _key(String relative) =>
      relative.split('/').where((part) => part.isNotEmpty).join('/');

  // The value kept in [store] for the file at [relative], or null.

  static Future<JSAny?> _get(String store, String relative) async {
    final db = await _open();
    return _result(
      db
          .transaction(store.toJS, 'readonly')
          .objectStore(store)
          .get(_key(relative).toJS),
    );
  }

  // Keep [content], [size] bytes long, at [relative], with its details.

  static Future<void> _put(String relative, JSAny content, int size) async {
    final db = await _open();
    final key = _key(relative).toJS;
    final transaction = db.transaction(
      [_content.toJS, _details.toJS].toJS,
      'readwrite',
    );
    transaction.objectStore(_content).put(content, key);
    transaction
        .objectStore(_details)
        .put(
          {
            'size': size,
            'modified': DateTime.now().millisecondsSinceEpoch,
          }.jsify(),
          key,
        );
    await _done(transaction);
  }

  // The database, opened once, and set up the first time.

  static Future<web.IDBDatabase> _open() => _opened ??= _openDatabase();

  static Future<web.IDBDatabase> _openDatabase() {
    unawaited(_askToKeep());
    final request = web.window.indexedDB.open(_database, 1);
    final done = Completer<web.IDBDatabase>();
    request.onupgradeneeded = ((web.Event _) {
      final db = request.result! as web.IDBDatabase;
      for (final store in [_content, _details]) {
        if (!db.objectStoreNames.contains(store)) db.createObjectStore(store);
      }
    }).toJS;
    request.onsuccess = ((web.Event _) {
      done.complete(request.result! as web.IDBDatabase);
    }).toJS;
    request.onerror = ((web.Event _) {
      _opened = null;
      done.completeError(_failure(request.error));
    }).toJS;
    return done.future;
  }

  // Ask the browser to keep what is stored here rather than clear it when
  // the disk runs short of space. It may say no, or ask the user, and Safari
  // still clears the data of a site unvisited for a week unless it has been
  // added to the home screen. Nothing depends on the answer.

  static Future<void> _askToKeep() async {
    try {
      final storage = web.window.navigator.storage;
      if ((await storage.persisted().toDart).toDart) return;
      final kept = (await storage.persist().toDart).toDart;
      debugPrint(
        'PhotoPod: the browser will ${kept ? '' : 'not '}keep '
        'photos stored in it when space runs short',
      );
    } on Object catch (e) {
      debugPrint('PhotoPod: could not ask the browser to keep its store: $e');
    }
  }

  // The result of [request], once it has one.

  static Future<JSAny?> _result(web.IDBRequest request) {
    final done = Completer<JSAny?>();
    request.onsuccess = ((web.Event _) => done.complete(request.result)).toJS;
    request.onerror = ((web.Event _) {
      done.completeError(_failure(request.error));
    }).toJS;
    return done.future;
  }

  // Once [transaction] has been committed, or why it was not.

  static Future<void> _done(web.IDBTransaction transaction) {
    final done = Completer<void>();
    transaction.oncomplete = ((web.Event _) => done.complete()).toJS;
    transaction.onerror = ((web.Event _) {
      if (!done.isCompleted) done.completeError(_failure(transaction.error));
    }).toJS;
    transaction.onabort = ((web.Event _) {
      if (!done.isCompleted) done.completeError(_failure(transaction.error));
    }).toJS;
    return done.future;
  }

  static Exception _failure(web.DOMException? error) => Exception(
    'The browser could not store or read PhotoPod\'s files'
    '${error == null ? '' : ': ${error.name} ${error.message}'}',
  );
}

/// One file in a folder PhotoPod keeps on this device.

typedef DeviceFile = ({String name, int size, DateTime modified});
