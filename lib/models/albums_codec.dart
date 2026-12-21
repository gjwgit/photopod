/// The JSON the album files, and the albums kept on this device, are stored as.
///
// Time-stamp: <Monday 2026-12-21 10:00:00 +1100 Graham Williams>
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

part of 'albums.dart';

/// Render [paths] as the JSON an album file holds, with the album's [name]
/// when it has one: Favourites, whose file is named for what it is, does not
/// need it.
///
/// The same shape as the list of favourites, and for the same reason sorted,
/// so that the same album always produces the same bytes. The name is inside
/// the file, encrypted, rather than in its URL, which is also what lets
/// someone the album is shared with see it.

String encodeAlbum(
  Iterable<String> paths, {
  String? name,
  Map<String, Object>? details,
}) {
  final sorted = paths.toList()..sort();
  return const JsonEncoder.withIndent('  ').convert({
    'version': 1,
    'name': ?name,
    'items': sorted,
    if (details != null && details.isNotEmpty) detailsKey: details,
  });
}

/// The album name [encodeAlbum] wrote into [text], or null when there is
/// none, as in an album written before names were kept inside the file.

String? decodeAlbumName(String text) {
  try {
    final decoded = jsonDecode(text);
    final name = decoded is Map<String, dynamic> ? decoded['name'] : null;
    return name is String && name.trim().isNotEmpty ? name : null;
  } on FormatException {
    return null;
  }
}

/// Read back what [encodeAlbum] wrote.
///
/// A damaged file yields an empty album rather than an error, so one bad file
/// cannot keep the user away from every other album.

Set<String> decodeAlbum(String text) {
  try {
    final decoded = jsonDecode(text);
    final list = decoded is Map<String, dynamic> ? decoded['items'] : decoded;
    if (list is! List) return <String>{};
    return {
      for (final entry in list)
        if (entry is String && entry.isNotEmpty) entry,
    };
  } on FormatException {
    return <String>{};
  }
}

/// The file, on this device, that holds which photos kept on this device
/// are in which album; see [Albums].

const String deviceAlbumsFileName = 'albums.json';

/// Render the albums [albums], each a set of paths, as the JSON the file of
/// albums on this device holds, sorted so that the same albums always
/// produce the same bytes.

String encodeDeviceAlbums(Map<String, Set<String>> albums) {
  final names = albums.keys.toList()..sort();
  return const JsonEncoder.withIndent('  ').convert({
    'version': 1,
    'albums': {
      for (final name in names) name: (albums[name]!.toList()..sort()),
    },
  });
}

/// Read back what [encodeDeviceAlbums] wrote. Anything that is not the
/// expected shape is passed over.

Map<String, Set<String>> decodeDeviceAlbums(String text) {
  try {
    final decoded = jsonDecode(text);
    final albums = decoded is Map<String, dynamic> ? decoded['albums'] : null;
    if (albums is! Map<String, dynamic>) return {};
    return {
      for (final entry in albums.entries)
        if (entry.key.trim().isNotEmpty && entry.value is List)
          entry.key: {
            for (final path in entry.value as List)
              if (path is String && isDevicePath(path)) path,
          },
    };
  } on FormatException {
    return {};
  }
}
