/// A browser has no files to hand to code that reads from a path.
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

import 'dart:typed_data';

/// A browser has no temporary files; see [TempFiles.isSupported].

class TempFiles {
  TempFiles._();

  /// Whether this platform has files to write bytes to.

  static const bool isSupported = false;

  /// Unavailable in a browser; check [isSupported] first.

  static Future<T> withFile<T>(
    Uint8List bytes,
    Future<T> Function(String path) use,
  ) async => throw UnsupportedError('A browser has no temporary files.');
}
