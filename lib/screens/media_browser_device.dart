/// Moving photos and videos between this device and the Pod.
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
/// Authors: Graham Williams

part of 'media_browser.dart';

/// Whether the user has been offered, this session, to move what is on this
/// device into the Pod they just logged in to, so that they are asked once
/// rather than in every section.

bool _offeredMoveToPod = false;

/// Moving what is selected into the Pod, or out of it onto this device, and
/// offering to move everything on this device into the Pod after logging in.

extension MediaBrowserDevice on MediaBrowserState {
  /// Once logged in, offer to move everything kept on this device into the
  /// Pod, where it can be shared and analysed. Asked once a session, and
  /// only when there is something to move.

  Future<void> _offerMoveToPod(BuildContext context) async {
    if (_offeredMoveToPod || _loggedOut) return;
    final onDevice = context.read<MediaIndex>().onDevice;
    if (onDevice.isEmpty) return;
    _offeredMoveToPod = true;

    final count = MediaBrowserBackup._countOf(onDevice.length).toLowerCase();
    final move = await showConfirmDialog(
      context,
      title: 'Move your photos into your Pod?',
      message:
          'There ${onDevice.length == 1 ? 'is' : 'are'} $count kept on this '
          'device. Moved into your Pod, they are encrypted, can be shared, '
          'and can be looked at by an analyser to find the people in them '
          'and tag them. They keep their names, hearts and albums.\n\n'
          'You can also leave them here, and move them later, or only some '
          'of them, with Move to Pod in the More menu.',
      confirmLabel: 'Move to Pod',
      destructive: false,
    );
    if (move && context.mounted) await _moveToPod(context, onDevice);
  }

  /// Move [chosen], or the selected files kept on this device, or with
  /// nothing selected, everything kept on this device, into the Pod.

  Future<void> _moveToPod(
    BuildContext context, [
    List<MediaItem>? chosen,
  ]) async {
    final index = context.read<MediaIndex>();
    final items = [
      for (final item
          in chosen ?? (_selected.isEmpty ? index.onDevice : _selectedFiles))
        if (item.isOnDevice) item,
    ];
    if (items.isEmpty) return;
    if (await _needsPod(context, 'move photos into your Pod')) return;
    if (!context.mounted) return;
    if (!await _ensureSecurityKey(context)) return;
    if (!context.mounted) return;

    await _move(
      context,
      items,
      doing: 'Moving into your Pod',
      failedTitle: 'Some items were not moved into your Pod',
      move: DeviceMoves.toPod,
    );
  }

  /// Move the selected files, the user's own in the Pod, to this device,
  /// after checking that is really wanted: whoever they were shared with
  /// loses them.

  Future<void> _moveToDevice(BuildContext context) async {
    final items = [
      for (final item in _selectedFiles)
        if (!item.isOnDevice && !item.isShared) item,
    ];
    if (items.isEmpty || !DeviceStore.isSupported) return;

    final subject = items.length == 1
        ? '"${items.first.name}"'
        : MediaBrowserBackup._countOf(items.length).toLowerCase();
    final confirmed = await showConfirmDialog(
      context,
      title: 'Move to this device?',
      message:
          '$subject will be moved out of your Pod and kept on this device '
          'only, where only this device can see '
          '${items.length == 1 ? 'it' : 'them'}. Anyone '
          '${items.length == 1 ? 'it was' : 'they were'} shared with will '
          'no longer have ${items.length == 1 ? 'it' : 'them'}. The people '
          'and tags already found in ${items.length == 1 ? 'it' : 'them'} '
          'stay with ${items.length == 1 ? 'it' : 'them'}, but no more can '
          'be found until ${items.length == 1 ? 'it is' : 'they are'} moved '
          'back.',
      confirmLabel: 'Move',
      destructive: false,
    );
    if (!confirmed || !context.mounted) return;
    if (!await _ensureSecurityKey(context)) return;
    if (!context.mounted) return;

    final sharing = context.read<AlbumSharing>();
    final moved = await _move(
      context,
      items,
      doing: 'Moving to this device',
      failedTitle: 'Some items were not moved to this device',
      move: DeviceMoves.toDevice,
    );

    // As for a delete: the files are gone from the Pod, and with them
    // everyone's access to them.

    await sharing.forget(moved.keys);
  }

  // Move [items] with [move], showing how far it has got, then have the
  // hearts and the albums follow them, and report what could not be moved.
  // Returns the moves made.

  Future<Map<String, String>> _move(
    BuildContext context,
    List<MediaItem> items, {
    required String doing,
    required String failedTitle,
    required Future<DeviceMoveResult> Function(
      List<MediaItem> items, {
      void Function(int done, int total)? progress,
      bool Function()? cancelled,
    })
    move,
  }) async {
    final favourites = context.read<Favourites>();
    final albums = context.read<Albums>();
    final index = context.read<MediaIndex>();
    final analysed = [context.read<People>(), context.read<PhotoTags>()];

    final progress = ValueNotifier('$doing...');
    var cancelled = false;
    DeviceMoveResult result;
    try {
      result = await showWorking(
        context,
        '$doing...',
        progress: progress,
        onCancel: items.length > 1 ? () => cancelled = true : null,
        () => move(
          items,
          progress: (done, total) {
            if (total > 1) progress.value = '$doing: ${done + 1} of $total...';
          },
          cancelled: () => cancelled,
        ),
      );
    } on Object catch (e) {
      result = (
        moves: const <String, String>{},
        failed: {for (final item in items) item: '$e'},
      );
    } finally {
      progress.dispose();
    }

    for (final item in items) {
      ThumbnailCache.instance.evict(item.url);
    }
    await favourites.retarget(result.moves);
    await albums.retarget(result.moves);

    // What the analysers found in each photo goes with it, either way. The
    // catalog's copy, which Get Info and the filter read, was carried
    // across with the photo itself.

    for (final section in analysed) {
      await section.retarget(result.moves);
    }
    index.invalidate();
    await reload();

    if (context.mounted && result.failed.isNotEmpty) {
      await showErrorDialog(
        context,
        failedTitle,
        result.failed.entries
            .map((e) => '${e.key.name}: ${e.value}')
            .join('\n\n'),
      );
    }
    return result.moves;
  }
}
