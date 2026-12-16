/// The wall of tiles the album is presented as.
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
/// Authors: Tony Chen

library;

import 'package:markdown_tooltip/markdown_tooltip.dart';
import 'package:material_ui/material_ui.dart';

import 'package:photopod/constants/app.dart' show isTouchPlatform;
import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/device_store.dart' show DeviceStore;
import 'package:photopod/services/shared_with_me.dart' show webIdLabel;
import 'package:photopod/widgets/media_thumbnail.dart';

/// Lay [items] out as square tiles, photos and videos mixed together.
///
/// File names are deliberately absent. An album is looked at, not read, and
/// a caption under every tile turns a wall of pictures into a list of
/// filenames; the name is in Get Info, a tap on a tile's info button away.
/// Folders are the exception — a folder tile with no name says nothing at
/// all — so those keep their label.

class MediaGrid extends StatelessWidget {
  const MediaGrid({
    super.key,
    required this.items,
    required this.isSelected,
    required this.isFavourite,
    required this.onTap,
    required this.onActivate,
    required this.onToggleFavourite,
    this.onInfo,
    this.isSharedOut = _never,
    this.multiSelect = false,
    this.tileExtent = 140,
  });

  /// The folders and files on the current page.

  final List<MediaItem> items;

  /// Whether an item is part of the current selection.

  final bool Function(MediaItem) isSelected;

  /// Whether an item carries a heart.

  final bool Function(MediaItem) isFavourite;

  /// Called on a single tap, which changes the selection.

  final void Function(MediaItem) onTap;

  /// Called on a double tap, which opens a folder or previews a file.

  final void Function(MediaItem) onActivate;

  /// Called when the heart on a tile is tapped.

  final void Function(MediaItem) onToggleFavourite;

  /// Called when the info button on a tile is tapped. Tiles have no info
  /// button when this is null.

  final void Function(MediaItem)? onInfo;

  /// Whether one of the user's own items is shared with someone else.

  final bool Function(MediaItem) isSharedOut;

  /// Whether several items can be selected at once, in which case each
  /// selected tile is ticked as well as outlined.

  final bool multiSelect;

  /// The widest a tile may be, from the user's View preferences.

  final double tileExtent;

  @override
  Widget build(BuildContext context) => GridView.builder(
    padding: const EdgeInsets.all(12),
    gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
      maxCrossAxisExtent: tileExtent,
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
    ),
    itemCount: items.length,
    itemBuilder: (context, index) {
      final item = items[index];
      final selected = isSelected(item);
      return MediaTile(
        item: item,
        selected: selected,
        sharedOut: isSharedOut(item),
        showCheck: multiSelect && selected,
        favourite: isFavourite(item),
        onTap: () => onTap(item),
        onActivate: () => onActivate(item),
        onToggleFavourite: () => onToggleFavourite(item),
        onInfo: onInfo == null ? null : () => onInfo!(item),
      );
    },
  );
}

/// One square in the wall.
///
/// The picture fills the tile edge to edge and is cropped to the square, as
/// every photo application does, so the grid reads as a grid rather than as a
/// row of differently shaped pictures. Selection is shown by an outline, and
/// by a tick as well when several items can be selected at once. The heart
/// appears on hover, when the item is already a favourite, or when the tile
/// is selected, and beside it, on hover or when selected, a button that opens
/// Get Info. Anything shared with the user, and anything of the user's own
/// they have shared with someone, carries a two-people mark beside the
/// heart. A tile shown inside one of the
/// user's own albums also offers, on hover or when selected, to take the item
/// out of that album.

class MediaTile extends StatefulWidget {
  const MediaTile({
    super.key,
    required this.item,
    required this.selected,
    required this.favourite,
    required this.onTap,
    required this.onActivate,
    required this.onToggleFavourite,
    this.onInfo,
    this.onRemoveFromAlbum,
    this.sharedOut = false,
    this.showCheck = false,
  });

  /// The folder or file this tile stands for.

  final MediaItem item;

  /// Whether the item is part of the current selection.

  final bool selected;

  /// Whether the item carries a heart.

  final bool favourite;

  /// Called on a single tap.

  final VoidCallback onTap;

  /// Called on a double click. On a phone or tablet, where the tap itself
  /// previews, there is no double tap.

  final VoidCallback onActivate;

  /// Called when the heart is tapped.

  final VoidCallback onToggleFavourite;

  /// Called when the info button is tapped. The button appears only when
  /// this is set.

  final VoidCallback? onInfo;

  /// Called when the remove button is tapped. Only a tile shown inside an
  /// album has one, so the button appears only when this is set.

  final VoidCallback? onRemoveFromAlbum;

  /// Whether the item is one of the user's own that they have shared with
  /// someone.

  final bool sharedOut;

  /// Whether the tile carries a tick, which it does only while several items
  /// can be selected at once.

  final bool showCheck;

  @override
  State<MediaTile> createState() => _MediaTileState();
}

class _MediaTileState extends State<MediaTile> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final item = widget.item;

    // Nothing pops up over the tile on hover, where it would cover the heart
    // and the info button; the name, and who shared it, are in Get Info.

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTap: widget.onTap,

        // On a phone or tablet the tap itself previews, and waiting to see
        // whether a second tap follows would only slow it down.
        onDoubleTap: isTouchPlatform ? null : widget.onActivate,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Container(
                color: scheme.surfaceContainerHighest,
                child: item.isFolder
                    ? _buildFolder(context)
                    : MediaThumbnail(item: item),
              ),
            ),

            // The selection outline is drawn over the picture rather than
            // around it, so that selecting a tile never nudges its
            // neighbours.
            if (widget.selected)
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: scheme.primary, width: 3),
                ),
              ),

            if (item.isVideo)
              const Positioned(left: 4, bottom: 4, child: _VideoBadge()),

            if (widget.showCheck)
              Positioned(
                top: 4,
                left: 4,
                child: _Badge(
                  icon: Icons.check,
                  colour: scheme.onPrimary,
                  background: scheme.primary,
                ),
              ),

            // Something shared with the user always says so, beside the
            // heart, so that it is never mistaken for one of the user's own
            // photos, and so does a photo the user has shared.
            // A photo kept on this device, among those in the Pod, says so,
            // since it cannot be shared or analysed until it is moved.
            if (item.isOnDevice && DeviceStore.besidePod)
              const Positioned(left: 0, bottom: 0, child: DeviceBadge()),

            if (!item.isFolder &&
                (item.isShared ||
                    widget.sharedOut ||
                    widget.favourite ||
                    _hovering ||
                    widget.selected))
              Positioned(
                right: 0,
                bottom: 0,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (item.isShared)
                      SharedBadge(owner: item.sharedBy!)
                    else if (widget.sharedOut)
                      const SharedBadge(),
                    if (widget.onInfo != null && (_hovering || widget.selected))
                      _InfoButton(onPressed: widget.onInfo!),
                    if (widget.favourite || _hovering || widget.selected)
                      _HeartButton(
                        favourite: widget.favourite,
                        onPressed: widget.onToggleFavourite,
                      ),
                  ],
                ),
              ),

            if (!item.isFolder &&
                widget.onRemoveFromAlbum != null &&
                (_hovering || widget.selected))
              Positioned(
                top: 0,
                right: 0,
                child: _RemoveButton(onPressed: widget.onRemoveFromAlbum!),
              ),
          ],
        ),
      ),
    );
  }

  // A folder cannot be pictured, so its tile is a card with the name on it.

  Widget _buildFolder(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      color: scheme.secondaryContainer,
      padding: const EdgeInsets.all(6),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: FittedBox(
              child: Icon(Icons.folder, color: scheme.onSecondaryContainer),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            widget.item.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: scheme.onSecondaryContainer),
          ),
        ],
      ),
    );
  }
}

class _InfoButton extends StatelessWidget {
  const _InfoButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => MarkdownTooltip(
    message: '''

    **Get Info**

    See the details of this photo or video: its size, the albums it is in,
    where it was taken, its title, tags and people, and who shared it. Give
    one of your own a title or tags there too.

    ''',
    child: Semantics(
      label: 'Get Info',
      button: true,
      child: IconButton(
        iconSize: 18,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.all(4),
        constraints: const BoxConstraints(),
        icon: const Icon(
          Icons.info_outline,
          color: Colors.white,

          // As for the heart, the shadow keeps it legible on any photo.
          shadows: [Shadow(blurRadius: 4, color: Colors.black54)],
        ),
        onPressed: onPressed,
      ),
    ),
  );
}

class _HeartButton extends StatelessWidget {
  const _HeartButton({required this.favourite, required this.onPressed});

  final bool favourite;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => MarkdownTooltip(
    message: favouriteTooltip(favourite),
    child: Semantics(
      label: favourite ? 'Remove from Favourites' : 'Add to Favourites',
      button: true,
      child: IconButton(
        iconSize: 18,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.all(4),
        constraints: const BoxConstraints(),
        icon: Icon(
          favourite ? Icons.favorite : Icons.favorite_border,
          color: favourite ? const Color(0xFFE53935) : Colors.white,

          // Photos are rarely a uniform colour, so the heart carries its own
          // shadow rather than relying on the picture behind it.
          shadows: const [Shadow(blurRadius: 4, color: Colors.black54)],
        ),
        onPressed: onPressed,
      ),
    ),
  );
}

/// The mark on anything someone else has shared with the user, and on
/// anything of the user's own they have shared: two people, with who shared
/// it a hover away.

class SharedBadge extends StatelessWidget {
  const SharedBadge({super.key, this.owner, this.size = 18});

  /// The WebID of the person who shared it with the user, or null for one of
  /// the user's own items that they have shared.

  final String? owner;

  /// How big the icon is drawn.

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: sharedLabel(owner),
    child: MarkdownTooltip(
      message: sharedTooltip(owner),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(
          Icons.people,
          size: size,
          color: Colors.white,
          shadows: const [Shadow(blurRadius: 4, color: Colors.black54)],
        ),
      ),
    ),
  );
}

/// The mark on a photo or video kept on this device rather than in the Pod.

class DeviceBadge extends StatelessWidget {
  const DeviceBadge({super.key, this.size = 18, this.colour = Colors.white});

  /// How big the icon is drawn.

  final double size;

  /// The colour of the icon, white with a shadow to stand out on a photo.

  final Color colour;

  static const String label =
      'Kept on this device only. Move it to your Pod to share it or have it '
      'analysed.';

  static const String tooltip = '''

  **On this device only**

  This photo or video is kept in this browser or on this device, not in your
  Pod. Move it to your Pod to share it with others, have it analysed for
  places, tags and people, or see it on your other devices.

  ''';

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: MarkdownTooltip(
      message: tooltip,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Icon(
          Icons.smartphone,
          size: size,
          color: colour,
          shadows: colour == Colors.white
              ? const [Shadow(blurRadius: 4, color: Colors.black54)]
              : null,
        ),
      ),
    ),
  );
}

class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => MarkdownTooltip(
    message: '''

    **Remove from album**

    Take this item out of the album. The photo or video itself stays in your
    Pod, and in any other album it belongs to.

    ''',
    child: Semantics(
      label: 'Remove from album',
      button: true,
      child: IconButton(
        iconSize: 18,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.all(4),
        constraints: const BoxConstraints(),
        icon: const Icon(
          Icons.remove_circle,
          color: Colors.white,
          shadows: [Shadow(blurRadius: 4, color: Colors.black54)],
        ),
        onPressed: onPressed,
      ),
    ),
  );
}

/// What hovering over [item] on the map shows, as Markdown: its [title]
/// when it has one, or failing that its file name, and who shared it for
/// anything shared with the user. All of it is escaped so that a name such
/// as `my_photo_1.jpg` is not taken for Markdown.

String mediaTooltipMarkdown(MediaItem item, {String? title}) {
  final heading = title == null || title.trim().isEmpty
      ? item.name
      : title.trim();
  final name = '**${escapeMarkdown(heading)}**';
  final owner = item.sharedBy;
  if (owner == null) return name;
  return '$name\n\n'
      'Shared by ${escapeMarkdown(webIdLabel(owner))}\n\n'
      '${escapeMarkdown(owner)}';
}

/// Escape the characters Markdown gives a meaning to, so that [text] is shown
/// exactly as it is written.

String escapeMarkdown(String text) => text.replaceAllMapped(
  RegExp(r'[\\`*_{}\[\]()#+\-.!|<>~]'),
  (m) => '\\${m[0]}',
);

class _VideoBadge extends StatelessWidget {
  const _VideoBadge();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      color: Colors.black45,
      borderRadius: BorderRadius.all(Radius.circular(10)),
    ),
    child: Padding(
      padding: EdgeInsets.all(3),
      child: Icon(Icons.play_arrow, size: 14, color: Colors.white),
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.icon,
    required this.colour,
    required this.background,
  });

  final IconData icon;
  final Color colour;
  final Color background;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: background, shape: BoxShape.circle),
    child: Padding(
      padding: const EdgeInsets.all(2),
      child: Icon(icon, size: 14, color: colour),
    ),
  );
}

/// What the two-people mark says: who shared an item with the user, or, for
/// [owner] null, that the user shared it.

String sharedLabel(String? owner) =>
    owner == null ? 'Shared by you' : 'Shared with you by ${webIdLabel(owner)}';

/// The Markdown tooltip for the two-people mark: a headline, then who shared
/// it and what that means, for [owner] the WebID of whoever shared it with
/// the user, or null for one of the user's own they have shared.

String sharedTooltip(String? owner) => owner == null
    ? '''

**Shared by you**

You have shared this photo or video, or an album it is in, with other Solid
users. They can see it from your Pod until you stop sharing it.

'''
    : '''

**Shared with you by ${escapeMarkdown(webIdLabel(owner))}**

This photo or video is kept on their Pod, not yours, and they have let you
see it. It stays theirs, and they can stop sharing it at any time.

${escapeMarkdown(owner)}

''';

/// The Markdown tooltip for the heart, which adds an item to Favourites or,
/// when it is already [favourite], takes it out again.

String favouriteTooltip(bool favourite) => favourite
    ? '''

**Remove from Favourites**

Take this out of your Favourites album. The photo or video itself stays where
it is.

'''
    : '''

**Add to Favourites**

Put this in your Favourites album, so that it is easy to find again. The heart
stays red on any photo or video you have added.

''';

bool _never(MediaItem item) => false;
