/// The photos and videos the user has marked with a heart.
///
// Time-stamp: <Tuesday 2026-12-08 14:59:22 +1100 Graham Williams>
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
/// Authors: Tony Chen

library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:solidpod/solidpod.dart' show isUserLoggedIn;

import 'package:photopod/models/albums.dart' show favouritesAlbumName;
import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/device_store.dart';
import 'package:photopod/services/encrypted_json_file.dart';
import 'package:photopod/services/media_catalog.dart';
import 'package:photopod/services/pod_keys.dart';
import 'package:photopod/services/shared_details.dart';

/// The name of the list of favourites, inside the album folder. It is JSON,
/// stored encrypted as `favourites.json.enc.ttl`; see [EncryptedJsonFile].

const String favouritesFileName = 'favourites.json';

/// The encrypted file the favourites are kept in. It has an access list of
/// its own, since Favourites can be shared like any other album.

const EncryptedJsonFile _file = EncryptedJsonFile(
  favouritesFileName,
  createAcl: true,
);

/// Render [paths] as the JSON the Pod holds.
///
/// The list is sorted so that the same set of favourites always produces the
/// same bytes, which keeps a Pod's version history readable.

String encodeFavourites(
  Iterable<String> paths, {
  Map<String, Object>? details,
}) {
  final sorted = paths.toList()..sort();
  return const JsonEncoder.withIndent('  ').convert({
    'version': 1,
    'favourites': sorted,
    if (details != null && details.isNotEmpty) detailsKey: details,
  });
}

/// Read back what [encodeFavourites] wrote.
///
/// Anything that is not the expected shape yields an empty set rather than an
/// error: a corrupt or hand-edited file should cost the user their hearts, not
/// their access to the album.

Set<String> decodeFavourites(String text) {
  try {
    final decoded = jsonDecode(text);
    final list = decoded is Map<String, dynamic>
        ? decoded['favourites']
        : decoded;
    if (list is! List) return <String>{};
    return {
      for (final entry in list)
        if (entry is String && entry.isNotEmpty) entry,
    };
  } on FormatException {
    return <String>{};
  }
}

/// Which items carry a heart, held in the Pod so that the marks follow the
/// user from one device to the next.
///
/// Items are identified by their Pod-relative path, which is what survives
/// being read on another machine, where the absolute URL's host may differ.
/// A path that no longer resolves to anything is simply never matched, so a
/// file deleted outside PhotoPod leaves no visible trace.
///
/// The hearts on photos kept on this device rather than in a Pod are kept on
/// this device too, beside them, logged in or not; see [DeviceStore]. Those
/// on the photos in the Pod are kept in the Pod.

class Favourites extends ChangeNotifier {
  final Set<String> _paths = <String>{};

  bool _loaded = false;
  String? _error;

  // Whether the list has actually been read from the Pod. Until it has, it
  // is never written, or the hearts already there would be lost.

  bool _fromPod = false;

  // Whether nobody is logged in, so the hearts are those on this device
  // alone: there is no Pod to read or write.

  bool _loggedOut = false;

  /// Writes are chained rather than issued in parallel, so that two quick
  /// taps on two hearts cannot race and leave the Pod holding the older of
  /// the two lists.

  Future<void> _writes = Future<void>.value();

  /// Whether the list has been read from the Pod yet.

  bool get isLoaded => _loaded;

  /// What went wrong the last time the Pod was read or written, if anything.

  String? get error => _error;

  /// How many items carry a heart.

  int get length => _paths.length;

  /// The Pod-relative paths of every favourite.

  Set<String> get paths => Set.unmodifiable(_paths);

  /// Whether [item] carries a heart.

  bool contains(MediaItem item) => _paths.contains(item.path);

  /// Whether every one of [items] carries a heart. An empty selection is not
  /// "all favourited", which is what makes the toolbar's heart offer to add
  /// rather than to remove.

  bool containsAll(Iterable<MediaItem> items) =>
      items.isNotEmpty && items.every(contains);

  /// Read the list from the Pod, leaving the set empty when the user has
  /// never favourited anything.
  ///
  /// The list is encrypted. Without the security key it stays unread, and is
  /// read as soon as the key is entered.

  Future<void> load() async {
    try {
      _loggedOut = !await isUserLoggedIn();
      final onDevice = await _readDevice();
      if (_loggedOut) {
        _paths
          ..clear()
          ..addAll(onDevice);
        _fromPod = false;
        _error = null;
        return;
      }
      final content = await _file.read();
      _paths
        ..clear()
        ..addAll(onDevice);
      if (content != null) {
        _paths.addAll(decodeFavourites(content).where(_inPod));
      }
      _carried = content == null
          ? ''
          : SharedDetails.digestOf(SharedDetails.rawOf(content));
      _fromPod = true;
      _error = null;
    } on SecurityKeyNeeded {
      unawaited(PodKeys.unlocked().then((_) => load()));
    } on Object catch (e) {
      _error = '$e';
      debugPrint('PhotoPod: could not read the favourites: $e');
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  // Read the list before changing it, if that has not yet been possible.

  Future<void> _ensureRead() async {
    if (!_loaded || (!_fromPod && !_loggedOut)) await load();
  }

  /// Add a heart to [items], or take it away from all of them.
  ///
  /// Every selected item ends up in the same state: if any one of them is not
  /// yet a favourite the whole selection becomes one, which is what a single
  /// heart button on a mixed selection should do. Returns false when the Pod
  /// refused the write, in which case the change is rolled back so that what
  /// is on screen still matches what is stored.

  Future<bool> toggleAll(Iterable<MediaItem> items) async {
    final files = items.where((item) => !item.isFolder).toList();
    if (files.isEmpty) return true;
    await _ensureRead();

    final before = Set<String>.from(_paths);
    final adding = !containsAll(files);

    for (final item in files) {
      if (adding) {
        _paths.add(item.path);
      } else {
        _paths.remove(item.path);
      }
    }
    notifyListeners();
    return _save(before);
  }

  /// Put a heart on the items at the Pod-relative [added] paths, as an
  /// import does for those that carried one. Returns false when the Pod
  /// refused the write, and the hearts are taken off again.

  Future<bool> addPaths(Iterable<String> added) async {
    await _ensureRead();
    final before = Set<String>.from(_paths);
    _paths.addAll(added);
    if (_paths.length == before.length) return true;
    notifyListeners();
    return _save(before);
  }

  /// Forget [paths] and anything filed beneath them, for items that have just
  /// been deleted. Folders are given as a path with no trailing slash, the
  /// same shape [MediaItem.path] uses.

  Future<bool> forget(Iterable<String> paths) async {
    await _ensureRead();
    final before = Set<String>.from(_paths);
    for (final path in paths) {
      _paths.removeWhere((each) => each == path || each.startsWith('$path/'));
    }
    if (_paths.length == before.length) return true;
    notifyListeners();
    return _save(before);
  }

  /// Follow items that have moved, so that a favourite stays a favourite
  /// after a move or a rename.
  ///
  /// [moves] maps the old Pod-relative path to the new one. A folder that has
  /// moved carries everything beneath it, so a path that merely starts with
  /// an old folder path is rewritten too.

  Future<bool> retarget(Map<String, String> moves) async {
    if (moves.isEmpty) return true;
    await _ensureRead();

    final before = Set<String>.from(_paths);
    final updated = <String>{};

    for (final path in _paths) {
      var moved = path;
      for (final entry in moves.entries) {
        if (path == entry.key) {
          moved = entry.value;
          break;
        }
        if (path.startsWith('${entry.key}/')) {
          moved = '${entry.value}${path.substring(entry.key.length)}';
          break;
        }
      }
      updated.add(moved);
    }

    if (setEquals(updated, _paths)) return true;
    _paths
      ..clear()
      ..addAll(updated);
    notifyListeners();
    return _save(before);
  }

  // Write the current set to the Pod, putting [before] back if the write is
  // refused so that the screen never claims more than the Pod holds.

  //
  // Only what has changed is written: the hearts on this device beside the
  // photos kept here, and those in the Pod to the Pod.

  Future<bool> _save(Set<String> before) {
    final write = _writes.then((_) async {
      try {
        final device = _paths.where(isDevicePath).toSet();
        final pod = _paths.where(_inPod).toSet();
        if (!setEquals(device, before.where(isDevicePath).toSet())) {
          await DeviceStore.writeJson(
            favouritesFileName,
            encodeFavourites(device),
          );
        }
        if (!setEquals(pod, before.where(_inPod).toSet())) {
          if (!_fromPod) throw SecurityKeyNeeded(favouritesFileName);
          await _writePod(pod);
        }
        _error = null;
        return true;
      } on Object catch (e) {
        _error = '$e';
        _paths
          ..clear()
          ..addAll(before);
        notifyListeners();
        return false;
      }
    });

    // The chain itself must never carry the failure forward, or one refused
    // write would poison every write after it.

    _writes = write.then((_) {});
    return write;
  }

  // Write the hearts on the photos in the Pod, [pod], to the Pod, with the
  // details of those photos when Favourites is shared.

  Future<void> _writePod(Set<String> pod) async {
    final details = SharedDetails.of(favouritesAlbumName, pod);
    await _file.write(encodeFavourites(pod, details: details));
    _carried = SharedDetails.digestOf(details);
  }

  // What the file in the Pod carries of the details of its photos, as
  // [SharedDetails.digestOf] puts it.

  String _carried = '';

  /// Bring the details the file carries of the photos with a heart up to
  /// date, as [Albums.carryDetails] does for the albums.

  Future<bool> carryDetails() async {
    if (_loggedOut || !_fromPod || !MediaCatalog.isPodRead) return true;
    final pod = _paths.where(_inPod).toSet();
    final want = SharedDetails.digestOf(
      SharedDetails.of(favouritesAlbumName, pod),
    );
    if (want == _carried) return true;
    final write = _writes.then((_) async {
      try {
        await _writePod(pod);
        return true;
      } on Object catch (e) {
        _error = '$e';
        return false;
      }
    });
    _writes = write.then((_) {});
    return write;
  }

  /// The URL of the file that holds the favourites, which is what is shared
  /// when Favourites is shared as an album.

  static Future<String> fileUrl() => _file.url();

  static bool _inPod(String path) => !isDevicePath(path);

  // The hearts on the photos kept on this device.

  static Future<Set<String>> _readDevice() async {
    final content = await DeviceStore.readJson(favouritesFileName);
    if (content == null) return <String>{};
    return decodeFavourites(content).where(isDevicePath).toSet();
  }
}
