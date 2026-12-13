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
      from: 'on this device',
      to: 'your Pod',
      at: 'in your Pod',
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
    final here = DeviceFiles.inBrowser ? 'this browser' : 'this device';
    final confirmed = await showConfirmDialog(
      context,
      title: 'Move to $here?',
      message:
          '$subject will be moved out of your Pod and kept in $here '
          'only, where only $here can see '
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

    // In a browser, warn once that what is kept there can be lost, as for
    // an upload kept there.

    if (!await warnOfBrowserStorage(context)) return;
    if (!context.mounted) return;
    if (!await _ensureSecurityKey(context)) return;
    if (!context.mounted) return;

    final sharing = context.read<AlbumSharing>();
    final moved = await _move(
      context,
      items,
      doing: 'Moving to $here',
      failedTitle: 'Some items were not moved to $here',
      from: 'in your Pod',
      to: here,
      at: DeviceFiles.inBrowser ? 'in this browser' : 'on this device',
      move: DeviceMoves.toDevice,
    );

    // As for a delete: the files are gone from the Pod, and with them
    // everyone's access to them.

    await sharing.forget(moved.keys);
  }

  // Move [items] with [move], from [from] to [to], where they will be [at],
  // showing how far it has got, then have the hearts and the albums follow
  // them, and report what could not be moved. A move the user cancelled is
  // summed up: how many moved, how many could not be, and how many were left
  // where they were. Those already [at] [to] as an exact copy are merged
  // into it, and said so. Returns the moves made.

  Future<Map<String, String>> _move(
    BuildContext context,
    List<MediaItem> items, {
    required String doing,
    required String failedTitle,
    required String from,
    required String to,
    required String at,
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
        merged: const <String>{},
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
    // across with the photo itself. A photo merged into a copy that has
    // been looked at already keeps what was found in that copy, so as not
    // to lose the names given to its faces; what was found in the photo
    // merged is forgotten with it.

    for (final section in analysed) {
      final follow = <String, String>{};
      final forget = <MediaItem>[];
      for (final MapEntry(key: old, value: now) in result.moves.entries) {
        if (result.merged.contains(old) && section.holdsAnythingFor(now)) {
          forget.addAll(items.where((item) => item.path == old));
        } else {
          follow[old] = now;
        }
      }
      await section.retarget(follow);
      if (forget.isNotEmpty) await section.forget(forget);
    }
    index.invalidate();
    await reload();

    if (!context.mounted) return result.moves;

    if (cancelled) {
      await _showMoveCancelled(context, items.length, result, from, to, at);
      return result.moves;
    }

    // A photo merged rather than moved no longer shows twice, which is
    // worth saying, so that it is not taken to have gone missing.

    final merged = result.merged.length;
    if (merged > 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            '${merged == 1 ? 'One was' : '$merged were'} already $at, so '
            '${merged == 1 ? 'it was' : 'they were'} merged into the copy '
            'there rather than added again.',
          ),
        ),
      );
    }

    if (result.failed.isNotEmpty) {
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

  // Sum up a move the user cancelled part way through [total] items: what
  // went to [to], what could not, and what was left in [from]. Each item is
  // moved whole or not at all, and the one under way when Cancel was
  // pressed is finished first.

  Future<void> _showMoveCancelled(
    BuildContext context,
    int total,
    DeviceMoveResult result,
    String from,
    String to,
    String at,
  ) {
    String count(int n) => MediaBrowserBackup._countOf(n).toLowerCase();
    final moved = result.moves.length;
    final merged = result.merged.length;
    final failed = result.failed.length;
    final left = total - moved - failed;

    final lines = [
      '${moved == 0 ? 'Nothing' : count(moved)} moved to $to.',
      if (merged > 0)
        '${merged == 1 ? 'Of these, one was' : 'Of these, $merged were'} '
            'already $at, and merged into the copy there.',
      if (failed > 0) '${count(failed)} could not be moved, and stayed $from.',
      if (left > 0) '${count(left)} not moved, and still $from.',
    ];
    final details = result.failed.entries
        .map((e) => '${e.key.name}: ${e.value}')
        .join('\n\n');

    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: messageDialogConstraints,
        icon: const Icon(Icons.info_outline),
        title: Text('Move cancelled after $moved of $total'),
        content: SingleChildScrollView(
          child: Text(
            '${lines.map((l) => l[0].toUpperCase() + l.substring(1)).join('\n')}\n\n'
            'Each one is moved whole or not at all, so nothing is left half '
            'moved. Move again to carry on with the rest.'
            '${details.isEmpty ? '' : '\n\n$details'}',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
