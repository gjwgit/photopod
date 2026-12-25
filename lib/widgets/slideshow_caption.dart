/// The caption along the bottom of the slideshow.
///
// Time-stamp: <>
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

import 'package:material_ui/material_ui.dart';

import 'package:photopod/models/media_item.dart';
import 'package:photopod/utils/formatting.dart';

/// The album, the file name and the date of the photo on show, written
/// light on a band that darkens towards the bottom of the screen so that it
/// reads over any photo.

class SlideshowCaption extends StatelessWidget {
  const SlideshowCaption({super.key, required this.item, this.album});

  /// The photo on show.

  final MediaItem item;

  /// The album it is shown from, if known.

  final String? album;

  /// What the caption says: the album, the file name and the date, those
  /// that are known, between dots.

  static String textOf(MediaItem item, String? album) => [
    if (album != null && album.isNotEmpty) album,
    item.name,
    if (item.date != null) formatDateTime(item.date),
  ].join('  ·  ');

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black87],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 32, 72, 20),
        child: Text(
          textOf(item, album),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
      ),
    );
  }
}
