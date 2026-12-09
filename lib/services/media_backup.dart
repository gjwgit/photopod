/// Export the album to a folder on this device, and import one back.
///
// Time-stamp: <Thursday 2026-12-10 05:24:58 +1100 Graham Williams>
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

import 'dart:convert';

import 'package:photopod/models/catalog_entry.dart';
import 'package:photopod/services/media_backup_stub.dart'
    if (dart.library.io) 'package:photopod/services/media_backup_io.dart';
import 'package:photopod/utils/resource_name.dart' show safeFileName;

// Other Pod apps back up into a single encrypted file, but an album of photos
// and videos runs to gigabytes, far too much to gather into one file in
// memory. An export is instead a plain folder on this device holding each
// original under the name the user knows it by, which any other app can
// open, beside a manifest, [backupManifestName], of what PhotoPod knows about
// each: its title, place, date, tags and the people in it, and the albums
// and hearts it is in. Import reads the folder back, photos and manifest
// alike. The folder is not encrypted: it holds the photos themselves.

export 'package:photopod/services/media_backup_stub.dart'
    if (dart.library.io) 'package:photopod/services/media_backup_io.dart';

/// Whether this platform has folders to export an album into and import one
/// from, as a browser does not.

bool get backupSupported => BackupFolder.isSupported;

/// The manifest written beside the photos in an export.

const String backupManifestName = 'photopod_backup.json';

/// The faces found in the photos of an export, when the user chose to keep
/// them, in the form of the faces file in the Pod, keyed by the names in the
/// folder. Import takes them in only beside a [backupManifestName], which is
/// what says where each photo has gone in the Pod.

const String backupFacesName = 'photopod_faces.json';

/// The folder an export goes into unless the user names another:
/// `photopod_backup_yyyymmdd_hhmm`, for the time it was made.

String backupFolderName(DateTime when) {
  String two(int n) => n.toString().padLeft(2, '0');
  return 'photopod_backup_${when.year}${two(when.month)}${two(when.day)}'
      '_${two(when.hour)}${two(when.minute)}';
}

/// [name], made safe for this device's file system, or the first of
/// `name_2.ext`, `name_3.ext` and so on not already in [taken], which it is
/// added to. Two photos may share a name in the album, and neither should be
/// written over the other. Names are compared ignoring case, as macOS and
/// Windows do, so [taken] holds them lower cased.

String uniqueFileName(String name, Set<String> taken) {
  final safe = safeFileName(name);
  final dot = safe.lastIndexOf('.');
  final stem = dot > 0 ? safe.substring(0, dot) : safe;
  final ext = dot > 0 ? safe.substring(dot) : '';
  var candidate = safe;
  for (var n = 2; taken.contains(candidate.toLowerCase()); n++) {
    candidate = '${stem}_$n$ext';
  }
  taken.add(candidate.toLowerCase());
  return candidate;
}

/// What PhotoPod knows about the photos and videos in an export, keyed by
/// the name each was written under in the folder.

class BackupManifest {
  /// The catalog entry of each file, with the file's name in the folder as
  /// its path, and the SHA-256 digest of the original, which is how Import
  /// finds the photo in the Pod again whatever it is stored under there.

  final Map<String, CatalogEntry> files;

  /// The files in each album, by name.

  final Map<String, List<String>> albums;

  /// The files carrying a heart.

  final List<String> favourites;

  /// When the export was made.

  final DateTime? exported;

  const BackupManifest({
    required this.files,
    this.albums = const {},
    this.favourites = const [],
    this.exported,
  });

  static const _format = 'photopod-backup';

  String encode() => const JsonEncoder.withIndent('  ').convert({
    'format': _format,
    'version': 1,
    'exported': ?exported?.toUtc().toIso8601String(),
    'files': {
      for (final MapEntry(key: name, value: entry) in files.entries)
        name: (entry.toJson()..remove('path')),
    },
    'albums': albums,
    'favourites': favourites,
  });

  /// The manifest [encode] wrote, or null when [text] is not one. Anything
  /// in it that is the wrong shape is passed over rather than losing the
  /// rest.

  static BackupManifest? decode(String text) {
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      return null;
    }
    if (json is! Map<String, dynamic> || json['format'] != _format) {
      return null;
    }
    final files = json['files'];
    final albums = json['albums'];
    final favourites = json['favourites'];
    final exported = json['exported'];
    List<String> names(Object? list) => [
      if (list is List)
        for (final each in list)
          if (each is String) each,
    ];
    return BackupManifest(
      files: {
        if (files is Map<String, dynamic>)
          for (final MapEntry(key: name, value: entry) in files.entries)
            if (entry is Map<String, dynamic>)
              name: ?CatalogEntry.fromJson({...entry, 'path': name}),
      },
      albums: {
        if (albums is Map<String, dynamic>)
          for (final MapEntry(key: name, value: list) in albums.entries)
            name: names(list),
      },
      favourites: names(favourites),
      exported: exported is String ? DateTime.tryParse(exported) : null,
    );
  }

  /// Where each file in the manifest now is in the Pod, keyed by its name in
  /// the folder, found by its digest among [catalog]. A file the Pod does
  /// not hold, as when it was skipped or could not be added, is left out.

  Map<String, String> placesIn(Iterable<CatalogEntry> catalog) {
    final byHash = <String, String>{
      for (final entry in catalog)
        if (entry.hash != null) entry.hash!: entry.path,
    };
    return {
      for (final MapEntry(key: name, value: entry) in files.entries)
        if (entry.hash != null && byHash[entry.hash] != null)
          name: byHash[entry.hash]!,
    };
  }
}
