/// Export and import as the web build sees them: not there.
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

import 'dart:typed_data';

/// A browser cannot write into, or list, a folder on the device, so the web
/// build offers neither Export nor Import. See media_backup_io.dart.

class BackupFolder {
  BackupFolder._();

  static const bool isSupported = false;

  static Never _unsupported() =>
      throw UnsupportedError('A browser cannot reach a folder on the device.');

  static String join(String parent, String name) => _unsupported();

  static Future<Set<String>> prepare(String folder) async => _unsupported();

  static Future<void> write(
    String folder,
    String name,
    Uint8List bytes, {
    DateTime? modified,
  }) async => _unsupported();

  static Future<void> writeText(
    String folder,
    String name,
    String text,
  ) async => _unsupported();

  static Future<String?> readText(String folder, String name) async =>
      _unsupported();

  static Future<List<BackupFile>> mediaIn(String folder) async =>
      _unsupported();
}

/// A photo or video found in a folder being imported.

typedef BackupFile = ({
  String name,
  Future<Uint8List> Function() read,
  Future<DateTime> Function() modified,
});
