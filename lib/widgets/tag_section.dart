/// One tag in the Tags section, with every photo that carries it.
///
// Time-stamp: <Tuesday 2026-12-08 06:56:56 +1100 Graham Williams>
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
/// Authors: Tony Chen

library;

import 'package:gap/gap.dart';
import 'package:markdown_tooltip/markdown_tooltip.dart';
import 'package:material_ui/material_ui.dart';

import 'package:photopod/services/tags.dart';
import 'package:photopod/widgets/person_section.dart';

/// The icon of each category the Analyser files tags under, and of any
/// category it adds later.

IconData categoryIcon(String category) => switch (category) {
  'Nature' => Icons.landscape_outlined,
  'Places' => Icons.location_city_outlined,
  'People' => Icons.groups_outlined,
  'Animals' => Icons.pets_outlined,
  'Food and drink' => Icons.restaurant_outlined,
  'Things' => Icons.category_outlined,
  'Occasions' => Icons.celebration_outlined,
  'Documents' => Icons.description_outlined,
  yourTagsCategory => Icons.person_outline,
  sharedTagsCategory => Icons.people_outline,
  _ => Icons.sell_outlined,
};

/// A tag's name, category and photo count, above a row of its photos that
/// scrolls sideways ([TileRow]). The tiles select and preview as the
/// Library's do, and the preview steps through this tag's photos.

class TagSection extends StatelessWidget {
  const TagSection({
    super.key,
    required this.entry,
    required this.tileExtent,
    required this.selection,
  });

  final TagEntry entry;

  /// The size of a tile, from the user's View preferences.

  final double tileExtent;

  /// How the tiles are selected and opened.

  final TileSelection selection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = entry.items.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MarkdownTooltip(
                message:
                    '''

                **${entry.category}**

                The kind of thing this tag is.

                ''',
                child: Icon(
                  categoryIcon(entry.category),
                  color: theme.colorScheme.primary,
                ),
              ),
              const Gap(12),
              Flexible(
                child: Text(
                  entry.tag,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const Gap(8),
              Text(
                '$count ${count == 1 ? 'photo' : 'photos'}',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const Gap(8),
          TileRow(
            items: entry.items,
            tileExtent: tileExtent,
            selection: selection,
          ),
        ],
      ),
    );
  }
}
