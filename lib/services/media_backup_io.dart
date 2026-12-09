/// Export and import on the desktop and on phones, through dart:io.
///
// Time-stamp: <Tuesday 2026-12-08 10:29:18 +1100 Graham Williams>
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

import 'dart:io';
import 'dart:typed_data';

import 'package:photopod/constants/media.dart';

/// The folder on this device an export is written into, or an import read
/// from. Each file is read or written on its own, so that an album of many
/// gigabytes never has to fit in memory at once.

class BackupFolder {
  BackupFolder._();

  static const bool isSupported = true;

  /// [parent] and [name] joined with this platform's separator.

  static String join(String parent, String name) {
    final sep = Platform.pathSeparator;
    return parent.endsWith(sep) ? '$parent$name' : '$parent$sep$name';
  }

  /// Make sure [folder] exists, returning the names already in it, lower
  /// cased, so that nothing there is written over.

  static Future<Set<String>> prepare(String folder) async {
    final dir = Directory(folder);
    await dir.create(recursive: true);
    return {
      await for (final entity in dir.list())
        _baseName(entity.path).toLowerCase(),
    };
  }

  /// Write [bytes] to [name] in [folder], dated [modified] when given, so
  /// that the file sorts by when the photo was taken in any file manager,
  /// and an import dates it the same way should the photo itself not say.

  static Future<void> write(
    String folder,
    String name,
    Uint8List bytes, {
    DateTime? modified,
  }) async {
    final file = File(join(folder, name));
    await file.writeAsBytes(bytes, flush: true);
    if (modified == null) return;
    try {
      await file.setLastModified(modified);
    } on FileSystemException {
      // Some file systems, as on a phone's shared storage, keep their own
      // dates. The photo is there all the same.
    }
  }

  static Future<void> writeText(String folder, String name, String text) =>
      File(join(folder, name)).writeAsString(text, flush: true);

  /// The text of [name] in [folder], or null when it is not there.

  static Future<String?> readText(String folder, String name) async {
    final file = File(join(folder, name));
    return await file.exists() ? file.readAsString() : null;
  }

  /// Every photo and video PhotoPod can hold in [folder] and the folders
  /// within it, in a steady order, passing over hidden files and folders
  /// such as `.DS_Store` and `.thumbnails`.

  static Future<List<BackupFile>> mediaIn(String folder) async {
    final dir = Directory(folder);
    final found = <File>[];
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final parts = entity.path
          .substring(dir.path.length)
          .split(RegExp(r'[/\\]'))
          .where((part) => part.isNotEmpty);
      if (parts.any((part) => part.startsWith('.'))) continue;
      if (kindOf(parts.last) == null) continue;
      found.add(entity);
    }
    found.sort((a, b) => a.path.compareTo(b.path));
    return [
      for (final file in found)
        (
          name: _baseName(file.path),
          read: file.readAsBytes,
          modified: file.lastModified,
        ),
    ];
  }

  static String _baseName(String path) =>
      path.split(RegExp(r'[/\\]')).lastWhere((part) => part.isNotEmpty);
}

/// A photo or video found in a folder being imported.

typedef BackupFile = ({
  String name,
  Future<Uint8List> Function() read,
  Future<DateTime> Function() modified,
});
