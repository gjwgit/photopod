/// Catalog codec — the keys and the JSON the photo catalog is stored as.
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

library;

import 'dart:convert';

import 'package:photopod/models/catalog_entry.dart';
import 'package:photopod/services/media_names.dart';

const int catalogVersion = 2;

/// The key the item at Pod-relative [path] is catalogued under: the random
/// part of its stored name, which stays the same wherever the item is moved,
/// or for an item from before random names, its path.

String catalogKeyOf(String path) {
  final stored = path.substring(path.lastIndexOf('/') + 1);
  return randomKeyOf(stored) ?? (isRandomFolderName(stored) ? stored : path);
}

/// Render [entries], keyed as [catalogKeyOf] keys them, as the JSON the Pod
/// holds, sorted so that the same catalog always produces the same bytes.

String encodeCatalog(Map<String, CatalogEntry> entries) {
  final keys = entries.keys.toList()..sort();
  return const JsonEncoder.withIndent('  ').convert({
    'version': catalogVersion,
    'items': {for (final key in keys) key: entries[key]!.toJson()},
  });
}

/// Read back what [encodeCatalog] wrote. Anything that is not the expected
/// shape yields an empty catalog rather than an error, so the files show
/// under their stored names instead of not at all.

Map<String, CatalogEntry> decodeCatalog(String text) {
  try {
    final decoded = jsonDecode(text);
    final items = decoded is Map<String, dynamic> ? decoded['items'] : null;
    if (items is! Map<String, dynamic>) return {};
    return {
      for (final item in items.entries)
        item.key: ?CatalogEntry.fromJson(item.value),
    };
  } on FormatException {
    return {};
  }
}

/// The catalog the table of names [text] amounts to: one entry for each path
/// it names or dates.

Map<String, CatalogEntry> catalogFromNames(String text) {
  final names = decodeNames(text);
  final dates = decodeDates(text);
  return {
    for (final path in {...names.keys, ...dates.keys})
      catalogKeyOf(path): CatalogEntry(
        path,
        name: names[path],
        taken: dates[path],
      ),
  };
}
