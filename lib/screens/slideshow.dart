/// The photos on show, one after another, filling the whole screen.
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

import 'dart:async';

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';
import 'package:solidui/solidui.dart' show isDesktop;
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:window_manager/window_manager.dart';

import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/thumbnail_cache.dart';
import 'package:photopod/widgets/slideshow_caption.dart';

/// How long each photo stays on screen before the next.

const slideshowInterval = Duration(seconds: 5);

/// The photos of [items] on black, each in turn for [slideshowInterval],
/// back to the first after the last, with the screen kept awake and the
/// window or the system bars out of the way, as TimePod's fullscreen clock
/// does.
///
/// A tap, Escape or Back returns to the album. The left and right arrow
/// keys, or a swipe, step back and forward, Space pauses and resumes, and
/// I shows or hides a caption along the bottom naming the album, the file,
/// the date and the place of the photo on show.
///
/// Each photo is shown from its large rendition, as the preview shows it,
/// and the next is fetched while the current one is on show. A photo that
/// cannot be read is passed over.

class Slideshow extends StatefulWidget {
  const Slideshow({
    super.key,
    required this.items,
    this.albums,
    this.initialIndex = 0,
  });

  /// The photos to cycle through, in display order.

  final List<MediaItem> items;

  /// The album each of [items] is shown from, in the same order, for the
  /// caption. Without it the caption names no album.

  final List<String>? albums;

  /// Where in [items] the slideshow starts.

  final int initialIndex;

  /// Show [items] full screen over the app, starting at [initialIndex].

  static Future<void> open(
    BuildContext context,
    List<MediaItem> items, {
    List<String>? albums,
    int initialIndex = 0,
  }) => Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) =>
          Slideshow(items: items, albums: albums, initialIndex: initialIndex),
    ),
  );

  @override
  State<Slideshow> createState() => _SlideshowState();
}

class _SlideshowState extends State<Slideshow> {
  late int _index = widget.initialIndex.clamp(0, widget.items.length - 1);

  /// The picture on show, null until the first has been read.

  Uint8List? _bytes;

  /// The photo [_bytes] is of, which keys the cross-fade.

  MediaItem? _shown;

  /// Where in the list [_shown] sits, for the album the caption names.

  int _shownAt = 0;

  Timer? _timer;
  bool _paused = false;

  /// Whether the caption along the bottom is on show.

  bool _caption = false;

  /// How many photos in a row could not be read. Once that is every one of
  /// them the slideshow stops trying and says so.

  int _failures = 0;

  /// Counts each request to show a photo, so that a slow read finishing
  /// after the user has stepped on is dropped rather than shown.

  int _request = 0;

  int get _count => widget.items.length;

  @override
  void initState() {
    super.initState();
    _fill(true);
    _show(_index);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _fill(false);
    super.dispose();
  }

  // Fill the screen and keep it awake, or put it all back. On a desktop the
  // window goes fullscreen, on a phone the system bars hide.

  void _fill(bool on) {
    unawaited(WakelockPlus.toggle(enable: on).catchError((Object _) {}));
    SystemChrome.setEnabledSystemUIMode(
      on ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
    if (isDesktop) unawaited(windowManager.setFullScreen(on));
  }

  /// Read the photo at [index] and show it, then wait the interval before
  /// moving on. The wait starts only once the photo is on screen, so a slow
  /// read does not cut short its time there.

  Future<void> _show(int index) async {
    _timer?.cancel();
    final request = ++_request;
    final item = widget.items[index];

    Uint8List? bytes;
    try {
      bytes = await ThumbnailCache.instance.preview(item);
    } on Object catch (e) {
      debugPrint('PhotoPod: slideshow could not read ${item.url}: $e');
    }
    if (!mounted || request != _request) return;

    if (bytes == null) {
      _failures++;
      if (_failures >= _count) {
        setState(() => _shown = null);
        return;
      }
      _index = (index + 1) % _count;
      unawaited(_show(_index));
      return;
    }

    _failures = 0;
    setState(() {
      _index = index;
      _bytes = bytes;
      _shown = item;
      _shownAt = index;
    });

    // Fetch the next photo now, so that it is ready when its turn comes.

    if (_count > 1) {
      final next = widget.items[(index + 1) % _count];
      unawaited(
        ThumbnailCache.instance
            .preview(next)
            .then<void>((_) {}, onError: (_) {}),
      );
    }

    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    if (_paused || _count < 2) return;
    _timer = Timer(slideshowInterval, () => _step(1));
  }

  void _step(int by) {
    if (_count < 2) return;
    _failures = 0;
    _index = (_index + by) % _count;
    _show(_index);
  }

  void _togglePause() {
    setState(() => _paused = !_paused);
    _paused ? _timer?.cancel() : _schedule();
  }

  void _toggleCaption() => setState(() => _caption = !_caption);

  void _exit() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): _exit,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _step(-1),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () => _step(1),
          const SingleActivator(LogicalKeyboardKey.space): _togglePause,
          const SingleActivator(LogicalKeyboardKey.keyI): _toggleCaption,
        },
        child: Focus(
          autofocus: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _exit,
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              if (velocity.abs() < 200) return;
              _step(velocity < 0 ? 1 : -1);
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 800),
                  child: _buildPhoto(),
                ),
                if (_caption && _shown != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: SlideshowCaption(
                      item: _shown!,
                      album: widget.albums?[_shownAt],
                    ),
                  ),
                if (_paused)
                  const Positioned(
                    right: 24,
                    bottom: 24,
                    child: Icon(Icons.pause, color: Colors.white54, size: 32),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhoto() {
    final bytes = _bytes;
    final shown = _shown;

    if (shown == null && _failures >= _count) {
      return const Center(
        key: ValueKey('failed'),
        child: Text(
          'None of these photos could be read.',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    if (bytes == null || shown == null) {
      // The grid has almost always fetched the thumbnail already, so it
      // stands in while the first photo comes.

      final thumbnail = ThumbnailCache.instance
          .cached(widget.items[_index])
          ?.thumbnail;
      return Stack(
        key: const ValueKey('loading'),
        fit: StackFit.expand,
        children: [
          if (thumbnail != null)
            Image.memory(
              thumbnail,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
            ),
          const Center(child: CircularProgressIndicator()),
        ],
      );
    }

    // Expanded to the screen, so that a photo smaller than it is scaled up
    // to fill it rather than shown at its own size.

    return SizedBox.expand(
      key: ValueKey(shown.id),
      child: Image.memory(
        bytes,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (context, error, stack) => const SizedBox.shrink(),
      ),
    );
  }
}
