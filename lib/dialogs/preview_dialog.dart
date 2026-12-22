/// Show a photo or play a video full size.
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

import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'package:gap/gap.dart';
import 'package:markdown_tooltip/markdown_tooltip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:photopod/constants/app.dart' show isTouchPlatform, podShareIcon;
import 'package:photopod/constants/media.dart';
import 'package:photopod/dialogs/download_media.dart';
import 'package:photopod/dialogs/info_dialog.dart';
import 'package:photopod/dialogs/share_media.dart';
import 'package:photopod/models/favourites.dart';
import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/media_catalog.dart';
import 'package:photopod/services/pod_media_service.dart';
import 'package:photopod/services/thumbnail_cache.dart';
import 'package:photopod/utils/formatting.dart';
import 'package:photopod/widgets/media_grid.dart' show favouriteTooltip;
import 'package:photopod/widgets/media_thumbnail.dart';
import 'package:photopod/widgets/tip_icon_button.dart';
import 'package:photopod/widgets/video_preview.dart';

part 'preview_full_screen.dart';
part 'preview_header.dart';
part 'preview_route.dart';
part 'preview_tooltips.dart';

/// Preview [item].
///
/// Photos can be pinched or scrolled to zoom; videos get playback controls.
/// A photo is shown from its large rendition, big enough to fill the screen
/// and far quicker to fetch than the original, with the grid's thumbnail
/// standing in until it arrives. Once the photo is zoomed in, the original is
/// fetched as well and drawn over the rendition, so that the detail stays
/// sharp. A video needs the whole file to play, so it is fetched in full.
///
/// How it is shown depends on how the user points:
///
/// - With a mouse, as on the desktop and on the web, it opens in a dialogue
///   over the album. When [items] is given, arrows either side of the
///   preview (and the left and right arrow keys) step to the previous and
///   next photo or video in it. When [item]'s thumbnail is on screen the
///   dialogue grows out of it as it opens. Stepping between files inside the
///   dialogue is not animated.
/// - On a phone or tablet ([isTouchPlatform]) it fills the screen, keeping a
///   bar along the top with the photo's name and a bar along the bottom with
///   what can be done to it. Swiping left or right steps to the next or
///   previous photo or video in [items] without leaving the preview.
///
/// Either way, folders and files PhotoPod cannot show are skipped.

Future<void> showPreviewDialog(
  BuildContext context,
  MediaItem item, {
  List<MediaItem>? items,
  PreviewActions? actions,
}) {
  final playable = (items ?? const <MediaItem>[])
      .where((each) => each.kind != null)
      .toList();
  var index = playable.indexWhere((each) => each.id == item.id);
  if (index < 0) {
    playable
      ..clear()
      ..add(item);
    index = 0;
  }

  final navigator = Navigator.of(context, rootNavigator: true);

  if (isTouchPlatform) {
    return navigator.push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => _FullScreenPreview(
          items: playable,
          initialIndex: index,
          actions: actions,
        ),
      ),
    );
  }

  // What showDialog would do, but with a route of PhotoPod's own so that the
  // dialogue can grow out of the tile that was opened.

  final contentKey = GlobalKey();
  return navigator.push(
    _PreviewRoute(
      context: context,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      barrierColor:
          DialogTheme.of(context).barrierColor ??
          Theme.of(context).dialogTheme.barrierColor ??
          Colors.black54,
      origin: MediaThumbnail.rectOf(item),
      contentKey: contentKey,
      builder: (context) => _PreviewDialog(
        items: playable,
        initialIndex: index,
        contentKey: contentKey,
        actions: actions,
      ),
    ),
  );
}

/// The preview in a dialogue, as shown with a mouse.

class _PreviewDialog extends StatefulWidget {
  const _PreviewDialog({
    required this.items,
    required this.initialIndex,
    required this.contentKey,
    this.actions,
  });

  /// The files the arrows step through, in display order.

  final List<MediaItem> items;

  /// Where in [items] the preview starts.

  final int initialIndex;

  /// Marks the panel the opening transition grows.

  final GlobalKey contentKey;

  /// What can be done to the file on show, beyond looking at it.

  final PreviewActions? actions;

  @override
  State<_PreviewDialog> createState() => _PreviewDialogState();
}

class _PreviewDialogState extends State<_PreviewDialog> {
  late int _index = widget.initialIndex;

  MediaItem get _item => widget.items[_index];

  bool get _hasPrevious => _index > 0;

  bool get _hasNext => _index < widget.items.length - 1;

  /// Move [step] places through the list. The file found there is fetched
  /// by a preview of its own ([_PreviewBody]), which starts unzoomed.

  void _go(int step) {
    final next = _index + step;
    if (next < 0 || next >= widget.items.length) return;
    setState(() => _index = next);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context).size;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(1),
      },
      child: Focus(
        autofocus: true,
        child: Dialog(
          insetPadding: const EdgeInsets.all(24),

          // solidui's dark theme caps every dialogue at 500 pixels wide while
          // PhotoPod's light theme does not, so the preview would be wide in
          // one and narrow in the other. It sizes itself from the screen
          // below instead, in both.
          constraints: const BoxConstraints(minWidth: 280),
          child: ConstrainedBox(
            key: widget.contentKey,
            constraints: BoxConstraints(
              maxWidth: media.width * 0.9,
              maxHeight: media.height * 0.9,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _PreviewHeader(
                  item: _item,
                  position: widget.items.length > 1
                      ? '${_index + 1} of ${widget.items.length}'
                      : null,
                  actions: widget.actions,
                  onChanged: () {
                    if (mounted) setState(() {});
                  },
                ),
                const Divider(height: 1),
                Flexible(child: _buildNavigable(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The preview with an arrow either side, when there is more than one file
  /// to step through.
  ///
  /// The arrows sit in their own columns rather than over the picture, so
  /// they never hide part of a photo or cover the video's controls.

  Widget _buildNavigable(BuildContext context) {
    final body = _PreviewBody(key: ValueKey(_item.id), item: _item);
    if (widget.items.length < 2) return body;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildArrow(
          icon: Icons.chevron_left,
          label: 'Previous',
          tooltip: '''

          **Previous**

          Show the photo or video before this one.

          ''',
          onPressed: _hasPrevious ? () => _go(-1) : null,
        ),
        Flexible(child: body),
        _buildArrow(
          icon: Icons.chevron_right,
          label: 'Next',
          tooltip: '''

          **Next**

          Show the photo or video after this one.

          ''',
          onPressed: _hasNext ? () => _go(1) : null,
        ),
      ],
    );
  }

  Widget _buildArrow({
    required IconData icon,
    required String label,
    required String tooltip,
    required VoidCallback? onPressed,
  }) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: TipIconButton(
      icon: Icon(icon, size: 36),
      label: label,
      tooltip: tooltip,
      onPressed: onPressed,
    ),
  );
}

/// One photo or video, fetched and shown: the picture itself, which can be
/// zoomed, or the video with its controls. Each file gets a preview of its
/// own, keyed by the file, so stepping to another starts afresh.

class _PreviewBody extends StatefulWidget {
  const _PreviewBody({super.key, required this.item, this.onZoomed});

  /// The photo or video on show.

  final MediaItem item;

  /// Called with true once the photo is zoomed in, and with false once it is
  /// back to its own size, so that the full-screen preview can stop a swipe
  /// from stepping to another photo while the user is panning this one.

  final ValueChanged<bool>? onZoomed;

  @override
  State<_PreviewBody> createState() => _PreviewBodyState();
}

class _PreviewBodyState extends State<_PreviewBody> {
  Uint8List? _bytes;
  String? _error;

  /// The original photo, fetched once the preview is first zoomed in.

  Uint8List? _original;
  bool _originalRequested = false;
  bool _zoomed = false;

  final _transform = TransformationController();

  MediaItem get _item => widget.item;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_onTransform);
    _load();
  }

  @override
  void dispose() {
    _transform
      ..removeListener(_onTransform)
      ..dispose();
    super.dispose();
  }

  // Say when the photo is zoomed in or back out, and fetch the original the
  // first time it is zoomed in. An animated GIF is already previewed from its
  // original, so it needs nothing more.

  void _onTransform() {
    final zoomed = _transform.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _zoomed) {
      _zoomed = zoomed;
      widget.onZoomed?.call(zoomed);
    }
    if (!zoomed || _originalRequested || _bytes == null) return;
    if (_item.isVideo || isGif(_item.name)) return;
    _originalRequested = true;
    _loadOriginal();
  }

  Future<void> _loadOriginal() async {
    final item = _item;
    try {
      final bytes = await ThumbnailCache.instance.original(item);
      if (mounted) setState(() => _original = bytes);
    } on Object catch (e) {
      // The large rendition is still on screen, so the zoom carries on with
      // that rather than reporting an error.

      debugPrint('PhotoPod: could not read the original of ${item.url}: $e');
    }
  }

  Future<void> _load() async {
    final item = _item;
    try {
      final bytes = item.isVideo
          ? await PodMediaService.readBytes(item)
          : await ThumbnailCache.instance.preview(item);
      if (bytes == null) {
        throw const PodMediaException('This photo could not be decoded.');
      }
      if (mounted) setState(() => _bytes = bytes);
    } on Object catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Center(
          child: Text(
            'This ${_item.kind?.noun ?? 'file'} could not be opened.'
            '\n\n$_error',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final bytes = _bytes;
    if (bytes == null) {
      // The grid has almost always fetched the thumbnail already, so it is
      // shown, stretched and softened, while the large rendition comes.

      final thumbnail = ThumbnailCache.instance.cached(_item)?.thumbnail;
      const spinner = Center(child: CircularProgressIndicator());
      if (thumbnail == null) {
        return const Padding(padding: EdgeInsets.all(64), child: spinner);
      }
      return Stack(
        alignment: Alignment.center,
        children: [
          Image.memory(
            thumbnail,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
          ),
          spinner,
        ],
      );
    }

    if (_item.isVideo) {
      // No aspect ratio is imposed here: the player sizes its own viewport
      // once the frame size is known, so a portrait clip is shown upright
      // rather than letterboxed into a widescreen box.

      return VideoPreview(
        key: ValueKey(_item.id),
        bytes: bytes,
        fileName: _item.name,
      );
    }

    // The large rendition always sets the size of the picture, so the
    // preview does not jump when the original arrives. The original is drawn
    // over it, filling the same box; should it fail to decode, the rendition
    // simply stays visible beneath.

    final original = _original;
    return InteractiveViewer(
      transformationController: _transform,
      maxScale: 8,
      child: Center(
        child: Stack(
          children: [
            Image.memory(
              bytes,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stack) => const Padding(
                padding: EdgeInsets.all(32),
                child: Text('This photo could not be displayed.'),
              ),
            ),
            if (original != null)
              Positioned.fill(
                child: Image.memory(
                  original,
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (context, error, stack) =>
                      const SizedBox.shrink(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
