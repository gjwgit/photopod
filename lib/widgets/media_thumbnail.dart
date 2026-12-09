/// The picture shown for one item.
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

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/thumbnail_cache.dart';

/// The image shown for [item]: the photo itself, the opening frame of a
/// video, or a folder icon.
///
/// Thumbnails arrive from the Pod a few requests at a time, so the
/// widget shows a quiet spinner in place of its own tile until the bytes are
/// there, and a broken-image glyph if they never are.

class MediaThumbnail extends StatefulWidget {
  const MediaThumbnail({super.key, required this.item});

  /// The folder or file to picture.

  final MediaItem item;

  /// The thumbnails on screen, by the URL of the file each pictures, most
  /// recently shown last.

  static final Map<String, List<_MediaThumbnailState>> _onScreen = {};

  /// Where [item]'s thumbnail sits on screen, in global coordinates, or null
  /// when none is showing. The preview grows out of this when it opens.

  static Rect? rectOf(MediaItem item) {
    for (final state in (_onScreen[item.url] ?? const []).reversed) {
      final box = state.context.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) {
        return box.localToGlobal(Offset.zero) & box.size;
      }
    }
    return null;
  }

  @override
  State<MediaThumbnail> createState() => _MediaThumbnailState();
}

class _MediaThumbnailState extends State<MediaThumbnail> {
  Future<Uint8List?>? _thumbnail;

  @override
  void initState() {
    super.initState();
    _register();
    _request();
  }

  @override
  void didUpdateWidget(MediaThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.url != widget.item.url) {
      _unregister(oldWidget.item.url);
      _register();
      _request();
    }
  }

  @override
  void dispose() {
    _unregister(widget.item.url);
    super.dispose();
  }

  void _register() =>
      (MediaThumbnail._onScreen[widget.item.url] ??= []).add(this);

  void _unregister(String url) {
    final states = MediaThumbnail._onScreen[url];
    if (states == null) return;
    states.remove(this);
    if (states.isEmpty) MediaThumbnail._onScreen.remove(url);
  }

  void _request() {
    _thumbnail = widget.item.isPhoto || widget.item.isVideo
        ? ThumbnailCache.instance.thumbnail(widget.item)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (widget.item.isFolder) {
      return _Glyph(icon: Icons.folder, colour: scheme.primary);
    }

    // A video's opening frame is captured when it is added to the Pod. One
    // added before that, or whose frame could not be read, keeps the film
    // glyph, which is also shown while the frame is on its way: pulling a
    // frame out of the video itself would mean downloading the whole file.

    final glyph = widget.item.isVideo
        ? _Glyph(icon: Icons.movie, colour: scheme.secondary)
        : null;

    return FutureBuilder<Uint8List?>(
      future: _thumbnail,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null && glyph != null) return glyph;
        if (bytes == null) {
          return Center(
            child: snapshot.connectionState == ConnectionState.done
                ? Icon(Icons.broken_image_outlined, color: scheme.outline)
                : SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.outlineVariant,
                    ),
                  ),
          );
        }

        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (context, error, stack) =>
              glyph ?? Icon(Icons.broken_image_outlined, color: scheme.outline),
        );
      },
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph({required this.icon, required this.colour});

  final IconData icon;
  final Color colour;

  @override
  Widget build(BuildContext context) => Center(
    child: LayoutBuilder(
      builder: (context, constraints) => Icon(
        icon,
        size: constraints.biggest.shortestSide * 0.5,
        color: colour,
      ),
    ),
  );
}
