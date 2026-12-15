/// Keeping the files of the shared albums carrying the details of their photos.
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

part of 'albums.dart';

/// Bringing what the album files carry of their photos up to date; see
/// [SharedDetails].

extension AlbumsDetails on Albums {
  /// Bring the details each album file carries of its photos up to date:
  /// those of a shared album as the catalog now has them, and none for an
  /// album no longer shared. Only the files that differ are written.

  Future<bool> carryDetails() async {
    if (_loggedOut || !_fromPod || !MediaCatalog.isPodRead) return true;
    final stale = [
      for (final entry in _albums.entries)
        if (_files[entry.key] != null &&
            SharedDetails.digestOf(
                  SharedDetails.of(entry.key, Albums._inPod(entry.value)),
                ) !=
                (_carried[entry.key] ?? ''))
          entry.key,
    ];
    if (stale.isEmpty) return true;
    return _chain(() async {
      for (final name in stale) {
        final paths = _albums[name];
        if (paths != null) await _write(name, paths);
      }
    });
  }
}
