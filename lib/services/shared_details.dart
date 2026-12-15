/// What is known about each photo in a shared album, carried with the album.
///
// Time-stamp: <Wednesday 2026-12-16 14:00:00 +1100 Graham Williams>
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

import 'package:photopod/models/catalog_entry.dart';
import 'package:photopod/models/media_item.dart' show isDevicePath;
import 'package:photopod/services/media_catalog.dart';

/// The key, in an album file and in the favourites file, under which the
/// details of each photo in the album are kept once the album is shared.

const String detailsKey = 'details';

/// The details of the photos in the user's shared albums, carried inside
/// each shared album's own file.
///
/// What is known about a photo — its name, title, date, place, what its EXIF
/// block says, its tags and the people in it — is kept in the user's catalog,
/// which is never shared. So that someone an album is shared with sees all of
/// that too, a shared album's file carries a copy of the catalog entry of
/// every photo in it. The album file is already shared with them, encrypted
/// with a key only they and the owner hold, so nothing more is opened up, and
/// unsharing the album takes the details away with it. The digest the
/// catalog keeps to recognise duplicates is left out.
///
/// Albums that are not shared carry no details.

class SharedDetails {
  SharedDetails._();

  static Set<String> _shared = const {};

  /// Note which albums, by name, are shared with anyone, which is what
  /// decides whether an album's file carries details.

  static set shared(Iterable<String> albums) => _shared = albums.toSet();

  /// Whether the album called [album] is shared with anyone.

  static bool isShared(String album) => _shared.contains(album);

  static StreamSubscription<void>? _watching;
  static Timer? _pending;
  static List<Future<bool> Function()> _carriers = const [];

  /// From now on, whenever the catalog changes, call each of [carriers] a
  /// few seconds later, once the changes have settled, to bring what the
  /// shared albums carry up to date: a newly named face or a tag taken off
  /// is seen by those the album is shared with. The first call also does so
  /// straight away.

  static void watch(List<Future<bool> Function()> carriers) {
    _carriers = carriers;
    _watching ??= MediaCatalog.changes.listen((_) => carrySoon());
    carrySoon(delay: Duration.zero);
  }

  /// Bring what the shared albums carry up to date after [delay], unless
  /// asked again meanwhile, when the wait starts over.

  static void carrySoon({Duration delay = const Duration(seconds: 5)}) {
    _pending?.cancel();
    _pending = Timer(delay, () async {
      for (final carry in _carriers) {
        await carry();
      }
    });
  }

  /// The details to write into the file of the album called [album], which
  /// holds [paths], or null when the album is not shared.

  static Map<String, Object>? of(String album, Iterable<String> paths) {
    if (!isShared(album) || !MediaCatalog.isPodRead) return null;
    return {
      for (final path in paths.toList()..sort())
        if (!isDevicePath(path) && !path.contains('://'))
          if (MediaCatalog.entryOf(path) case final entry?)
            path: entry.toJson()
              ..remove('path')
              ..remove('sha256'),
    };
  }

  /// [details] as text, for telling whether what an album file carries is
  /// still what it should, without writing it again when it is.

  static String digestOf(Map<String, Object>? details) =>
      details == null || details.isEmpty ? '' : jsonEncode(details);

  /// The details carried by an album file whose text is [text], as written
  /// there, or null when it carries none.

  static Map<String, Object>? rawOf(String text) {
    try {
      final decoded = jsonDecode(text);
      final details = decoded is Map<String, dynamic>
          ? decoded[detailsKey]
          : null;
      return details is Map<String, dynamic> ? details.cast() : null;
    } on FormatException {
      return null;
    }
  }

  /// The details carried by an album file whose text is [text], each as a
  /// catalog entry for the photo at the URL [urlOf] makes of its path in
  /// its owner's Pod.

  static Map<String, CatalogEntry> decode(
    String text,
    String Function(String path) urlOf,
  ) {
    final raw = rawOf(text);
    if (raw == null) return const {};
    final found = <String, CatalogEntry>{};
    for (final each in raw.entries) {
      final value = each.value;
      if (value is! Map<String, dynamic>) continue;
      final url = urlOf(each.key);
      final entry = CatalogEntry.fromJson({...value, 'path': url});
      if (entry != null) found[url] = entry;
    }
    return found;
  }
}
