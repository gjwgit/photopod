/// The files PhotoPod keeps on this device, as the web build sees them: not
/// there.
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

/// A platform with neither files nor a browser's store has nowhere for
/// PhotoPod to keep photos, so it keeps everything in the Pod. See
/// device_files_io.dart and device_files_web.dart.

class DeviceFiles {
  DeviceFiles._();

  static const bool isSupported = false;

  static const bool inBrowser = false;

  static Never _unsupported() =>
      throw UnsupportedError('A browser has no folder to keep photos in.');

  static set rootOverride(String? root) {}

  static Future<String> rootPath() async => _unsupported();

  static Future<Uint8List> readBytes(String relative) async => _unsupported();

  static Future<void> writeBytes(String relative, Uint8List bytes) async =>
      _unsupported();

  static Future<String?> readText(String relative) async => null;

  static Future<void> writeText(String relative, String text) async =>
      _unsupported();

  static Future<bool> exists(String relative) async => false;

  static Future<void> delete(String relative) async {}

  static Future<List<DeviceFile>> list(String relative) async => const [];
}

/// One file in a folder PhotoPod keeps on this device.

typedef DeviceFile = ({String name, int size, DateTime modified});
