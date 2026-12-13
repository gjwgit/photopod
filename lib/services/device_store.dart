/// The photos and videos kept on this device rather than in a Pod.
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

import 'dart:typed_data';

import 'package:photopod/constants/media.dart';
import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/device_files_stub.dart'
    if (dart.library.io) 'package:photopod/services/device_files_io.dart'
    if (dart.library.js_interop) 'package:photopod/services/device_files_web.dart';
import 'package:photopod/services/media_catalog.dart';
import 'package:photopod/services/media_names.dart' show randomFolderName;
import 'package:photopod/services/media_store.dart'
    show storeFolderName, storeShards;

export 'package:photopod/services/device_files_stub.dart'
    if (dart.library.io) 'package:photopod/services/device_files_io.dart'
    if (dart.library.js_interop) 'package:photopod/services/device_files_web.dart'
    show DeviceFiles;

/// PhotoPod works without a Pod: photos and videos added before anyone logs
/// in are kept here, on this device, and can be browsed, favourited, put
/// into albums and exported just as those in a Pod can. Logging in to a Pod
/// adds what is in it, and anything here can be moved into it, which is
/// where it can be shared and looked at by an analyser. See [DeviceMoves].
///
/// The store is laid out as the Pod's is, `media/3/3f9c…e1.jpg`, a folder
/// for each hexadecimal digit a random name can start with. The files hold
/// the photos exactly as they arrived: the folder is the app's own, on the
/// user's own device, so they are not encrypted. Their names, dates and
/// details are kept in the catalog on this device, as [MediaCatalog]
/// describes.
///
/// A browser has no folder of its own to keep photos in, so on the web
/// [isSupported] is false and everything goes into the Pod.

class DeviceStore {
  const DeviceStore._();

  /// Whether photos can be kept on this device at all.

  static const bool isSupported = DeviceFiles.isSupported;

  /// Whether the album shows a Pod as well as this device, so that each
  /// photo kept on this device is marked as such: without a login
  /// everything is here, and marking every photo would say nothing. Set by
  /// `MediaIndex` each time it reads the album.

  static bool besidePod = false;

  /// The path, as an item kept here carries it, for a new file the user
  /// calls [displayName].

  static String newPath(String displayName) {
    final extension = extensionOf(displayName);
    final stored =
        '${randomFolderName()}${extension.isEmpty ? '' : '.$extension'}';
    return '$devicePathPrefix$storeFolderName/${stored[0]}/$stored';
  }

  /// Every photo and video kept on this device, none when there is nowhere
  /// to keep them.

  static Future<List<MediaItem>> list() async {
    if (!isSupported) return const [];
    await MediaCatalog.ensureLoaded();
    final items = <MediaItem>[];
    for (final shard in storeShards) {
      final folder = '$storeFolderName/$shard';
      for (final file in await DeviceFiles.list(folder)) {
        final item = _itemOf('$devicePathPrefix$folder/${file.name}', file);
        if (item.kind != null) items.add(item);
      }
    }
    return items;
  }

  /// The item kept at [path], as the album lists it.

  static MediaItem itemAt(String path, {int? size, DateTime? modified}) =>
      _itemOf(path, (
        name: path.substring(path.lastIndexOf('/') + 1),
        size: size ?? 0,
        modified: modified ?? DateTime.now(),
      ));

  /// The bytes of the photo or video kept at [path].

  static Future<Uint8List> read(String path) =>
      DeviceFiles.readBytes(_relative(path));

  /// Keep [bytes] at [path], as found by [newPath].

  static Future<void> write(String path, Uint8List bytes) =>
      DeviceFiles.writeBytes(_relative(path), bytes);

  /// Remove the photo or video kept at [path].

  static Future<void> delete(String path) =>
      DeviceFiles.delete(_relative(path));

  /// Whether there is a photo or video at [path].

  static Future<bool> exists(String path) =>
      DeviceFiles.exists(_relative(path));

  /// The text of PhotoPod's own file called [name], such as `catalog.json`,
  /// or null when there is none yet, or nowhere to keep one.

  static Future<String?> readJson(String name) async =>
      isSupported ? DeviceFiles.readText(name) : null;

  /// Store [text] as PhotoPod's own file called [name].

  static Future<void> writeJson(String name, String text) =>
      DeviceFiles.writeText(name, text);

  static String _relative(String path) {
    if (!isDevicePath(path)) {
      throw ArgumentError.value(path, 'path', 'is not kept on this device');
    }
    return path.substring(devicePathPrefix.length);
  }

  static MediaItem _itemOf(String path, DeviceFile file) {
    final name = MediaCatalog.nameOf(path) ?? file.name;
    return MediaItem(
      name: name,
      rawName: file.name,
      path: path,
      url: path,
      isFolder: false,
      modified: file.modified,
      taken: MediaCatalog.takenOf(path),
      size: file.size,
    );
  }
}
