/// The badges drawn over a tile, and what each says on hover.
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
/// Authors: Tony Chen

part of 'media_grid.dart';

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
