/// The files PhotoPod keeps on this device.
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
/// Authors: Graham Williams

library;

import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart'
    show getApplicationSupportDirectory;

/// The folder on this device that holds the photos and videos kept here
/// rather than in a Pod, and PhotoPod's own record of them: the catalog,
/// the hearts and the albums.
///
/// It lives in the application support folder the platform gives PhotoPod,
/// which is private to the app and is not where a file manager would send
/// the user browsing. Every path handed in is relative to it, with `/`
/// between its parts whatever the platform.

class DeviceFiles {
  DeviceFiles._();

  static const bool isSupported = true;

  /// Whether what is kept here is kept in a browser; see
  /// device_files_web.dart.

  static const bool inBrowser = false;

  static String? _root;

  /// Keep everything under [root] instead, as the tests do.

  static set rootOverride(String? root) => _root = root;

  /// The folder everything is kept in, made if it is not there yet.

  static Future<String> rootPath() async {
    final root = _root ??= _join(
      (await getApplicationSupportDirectory()).path,
      ['library'],
    );
    await Directory(root).create(recursive: true);
    return root;
  }

  /// The bytes of the file at [relative].

  static Future<Uint8List> readBytes(String relative) async =>
      File(await _path(relative)).readAsBytes();

  /// Write [bytes] to [relative], making its folder if need be. The bytes go
  /// to a file beside it first and are moved into place only once they are
  /// all there, so that a write cut short never leaves half a photo.

  static Future<void> writeBytes(String relative, Uint8List bytes) async {
    final path = await _path(relative);
    await File(path).parent.create(recursive: true);
    final partial = File('$path.partial');
    await partial.writeAsBytes(bytes, flush: true);
    await partial.rename(path);
  }

  /// The text of the file at [relative], or null when there is none.

  static Future<String?> readText(String relative) async {
    final file = File(await _path(relative));
    return await file.exists() ? file.readAsString() : null;
  }

  /// Write [text] to [relative], as [writeBytes] writes bytes.

  static Future<void> writeText(String relative, String text) async {
    final path = await _path(relative);
    await File(path).parent.create(recursive: true);
    final partial = File('$path.partial');
    await partial.writeAsString(text, flush: true);
    await partial.rename(path);
  }

  /// Whether there is a file at [relative].

  static Future<bool> exists(String relative) async =>
      File(await _path(relative)).exists();

  /// Remove the file at [relative]. One already gone counts as removed.

  static Future<void> delete(String relative) async {
    final file = File(await _path(relative));
    if (await file.exists()) await file.delete();
  }

  /// The files directly inside the folder at [relative], or none when there
  /// is no such folder. A file still being written is passed over.

  static Future<List<DeviceFile>> list(String relative) async {
    final dir = Directory(await _path(relative));
    if (!await dir.exists()) return const [];
    final found = <DeviceFile>[];
    await for (final entity in dir.list()) {
      if (entity is! File || entity.path.endsWith('.partial')) continue;
      final stat = await entity.stat();
      found.add((
        name: entity.uri.pathSegments.last,
        size: stat.size,
        modified: stat.modified,
      ));
    }
    return found;
  }

  static Future<String> _path(String relative) async =>
      _join(await rootPath(), relative.split('/'));

  static String _join(String parent, List<String> parts) => [
    parent,
    ...parts.where((part) => part.isNotEmpty),
  ].join(Platform.pathSeparator);
}

/// One file in a folder PhotoPod keeps on this device.

typedef DeviceFile = ({String name, int size, DateTime modified});
