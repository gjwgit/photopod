/// Every photo and video in the album, wherever it is filed.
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

import 'package:flutter/foundation.dart';

import 'package:solidpod/solidpod.dart' show isUserLoggedIn;

import 'package:photopod/constants/media.dart';
import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/device_store.dart';
import 'package:photopod/services/media_catalog.dart';
import 'package:photopod/services/media_store.dart';
import 'package:photopod/services/pod_media_service.dart';
import 'package:photopod/services/shared_with_me.dart';

/// How many containers one scan will ask the server for.
///
/// Each folder is a separate round trip, so a deeply nested album could keep
/// the app waiting for a long time. The limit is generous enough for any
/// album a person has organised by hand, and the sections say plainly when
/// they have run into it.

const int maxScannedFolders = 400;

/// How deep the scan follows subfolders below the album root.

const int maxScanDepth = 12;

/// The whole album as one flat list.
///
/// Every section is a view over the whole album, so they share this index,
/// which is scanned once and then reused, and invalidated whenever something
/// on the Pod changes. The scan lists the [MediaStore], and walks any folders
/// an earlier build left at the top of the album until they are moved into
/// the store; see [StoreMigration].
///
/// The photos and videos kept on this device rather than in a Pod are part
/// of the album too, logged in or not: without a login they are the whole
/// of it. See [DeviceStore].
///
/// What other people have shared with the user is part of the album too, so
/// the index folds in [SharedWithMe] after its own walk: a shared photo shows
/// up among the Videos, on the Map and in Favourites just as the user's own
/// do.

class MediaIndex extends ChangeNotifier {
  MediaIndex([SharedWithMe? shared]) : _shared = shared ?? SharedWithMe() {
    // Whatever changes what is shared with the user changes the album too.

    _shared.addListener(notifyListeners);
  }

  final SharedWithMe _shared;

  List<MediaItem> _items = const [];
  bool _loggedOut = false;
  bool _loading = false;
  bool _stale = true;
  bool _truncated = false;
  String? _error;
  DateTime? _scannedAt;

  /// Every photo and video found, in the order the folders were walked,
  /// followed by everything shared with the user.

  List<MediaItem> get items =>
      _loggedOut ? _items : [..._items, ..._shared.items];

  /// Whether nobody is logged in, so the album holds only what is kept on
  /// this device.

  bool get isLoggedOut => _loggedOut;

  /// Whether a scan is running now.

  bool get isLoading => _loading;

  /// Whether the album has not been scanned yet, or has changed since.

  bool get isStale => _stale;

  /// Whether the scan gave up before it had seen every folder.

  bool get isTruncated => _truncated;

  /// What went wrong during the last scan, if anything.

  String? get error => _error;

  /// When the album was last walked.

  DateTime? get scannedAt => _scannedAt;

  /// Every video in the album.

  List<MediaItem> get videos =>
      items.where((item) => item.isVideo).toList(growable: false);

  /// Every photo in the album.

  List<MediaItem> get photos =>
      items.where((item) => item.isPhoto).toList(growable: false);

  /// Every photo and video kept on this device rather than in a Pod.

  List<MediaItem> get onDevice =>
      _items.where((item) => item.isOnDevice).toList(growable: false);

  /// Take up the dates [MediaCatalog] now holds for items that had none when
  /// the album was walked, without walking it again.

  void applyDates() {
    _items = List.unmodifiable(
      _items.map((item) => item.withTaken(MediaCatalog.takenOf(item.path))),
    );
    notifyListeners();
  }

  /// Note that the album on the Pod has changed, so that the next section to
  /// ask for it walks the folders again.

  void invalidate() {
    _stale = true;
  }

  /// Walk the album, unless a scan is already running or the last one is
  /// still good and [force] was not asked for.

  Future<void> refresh({bool force = false}) async {
    if (_loading) return;

    // Logging in or out adds a Pod to the album or takes it away, so
    // whatever was scanned before belongs to the other and is scanned again.

    final loggedOut = !await isUserLoggedIn();
    if (loggedOut != _loggedOut) force = true;

    // The user's own album is walked again only when it has changed, but
    // someone may have shared something since the last visit, so that is
    // looked at every time. It is one read unless it has changed.

    if (!force && !_stale && _error == null) {
      await _shared.load();
      return;
    }

    _loading = true;
    _error = null;
    notifyListeners();

    try {
      DeviceStore.besidePod = !loggedOut;
      if (loggedOut) {
        _items = List.unmodifiable(await DeviceStore.list());
        _loggedOut = true;
        _truncated = false;
        _stale = false;
        _scannedAt = DateTime.now();
        return;
      }
      _loggedOut = false;

      final root = await PodMediaService.rootPath();
      final found = <MediaItem>[
        ...await DeviceStore.list(),
        ...await MediaStore.list(),
      ];
      var scanned = 0;
      var truncated = false;

      // Breadth first, so that a limit reached in a very deep album still
      // leaves the user with everything near the top of it.

      final queue = <({String path, int depth})>[(path: root, depth: 0)];

      while (queue.isNotEmpty) {
        if (scanned >= maxScannedFolders) {
          truncated = true;
          break;
        }

        final folder = queue.removeAt(0);
        scanned++;

        final entries = await PodMediaService.listFolder(
          folder.path,
          kinds: const {MediaKind.photo, MediaKind.video},
        );

        for (final entry in entries) {
          if (!entry.isFolder) {
            found.add(entry);
          } else if (folder.depth < maxScanDepth) {
            queue.add((path: entry.path, depth: folder.depth + 1));
          } else {
            truncated = true;
          }
        }
      }

      // What is shared with the user is read after the user's own album, and
      // a failure there is kept apart from a failure of the album itself:
      // SharedWithMe records it, and the user's own photos still show.

      await _shared.load(force: force);

      _items = List.unmodifiable(found);
      _truncated = truncated;
      _stale = false;
      _scannedAt = DateTime.now();
    } on Object catch (e) {
      _error = '$e';
      _stale = true;
      debugPrint('PhotoPod: could not scan the album: $e');
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _shared.removeListener(notifyListeners);
    super.dispose();
  }
}
