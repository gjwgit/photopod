/// The labels shown on a photo shared with the user, in the info dialogue.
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

import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';

import 'package:photopod/models/catalog_entry.dart';
import 'package:photopod/utils/formatting.dart';

/// What the owner of a photo shared with the user says of it, carried with
/// the album it came in, to be read but not changed.

List<Widget> sharedLabels(
  BuildContext context, {
  required String? title,
  required List<PhotoTag> tags,
  required List<PhotoFace> faces,
  required DateTime? taken,
  required String? place,
}) {
  final style = Theme.of(context).textTheme.labelLarge;
  Widget chips(Iterable<String> labels, IconData icon) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final label in labels)
        Chip(avatar: Icon(icon, size: 18), label: Text(label)),
    ],
  );
  return [
    if (title != null) ...[
      const Gap(16),
      Text('Title', style: style),
      const Gap(8),
      Text(title),
    ],
    if (tags.isNotEmpty) ...[
      const Gap(16),
      Text('Tags', style: style),
      const Gap(8),
      chips(tags.map((tag) => tag.label), Icons.sell_outlined),
    ],
    if (faces.isNotEmpty) ...[
      const Gap(16),
      Text('People', style: style),
      const Gap(8),
      chips(faces.map((face) => face.name), Icons.person_outline),
    ],
    if (taken != null) ...[
      const Gap(16),
      Text('Date taken', style: style),
      const Gap(8),
      Text(formatDateTime(taken)),
    ],
    if (place != null) ...[
      const Gap(16),
      Text('Place', style: style),
      const Gap(8),
      Text(place),
    ],
    const Gap(20),
  ];
}
