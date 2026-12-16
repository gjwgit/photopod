/// Gathering photos and videos into albums, and looking after the albums.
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

part of 'media_browser.dart';

/// Everything to do with albums: putting the selection into one, making,
/// renaming and deleting them, and laying them out in the Albums section.
///
/// Favourites is treated as one more album when adding to or removing from an
/// album, the only one that cannot be renamed or deleted. It is not listed in
/// the Albums section, though, as it has a section of its own.
///
/// Sharing an album shares the photos and videos in it, and every change to
/// what a shared album holds, or to who it is shared with, goes through
/// [_syncSharing] so that the photos keep up. Albums other people have shared
/// with the user are listed after the user's own, and are theirs to change,
/// not the user's.

extension MediaBrowserAlbums on MediaBrowserState {
  /// Every album as the Albums section lists it: the user's own albums in
  /// alphabetical order, then those shared with the user. Favourites is left
  /// out as it has its own section. Each holds only what is still in the Pod,
  /// sorted as the user has chosen, and narrowed to what the filter bar is
  /// searching for.

  List<AlbumEntry> _albumEntries(BuildContext context) {
    final option = context.read<ViewPrefs>().sortOption;
    final albums = context.read<Albums>();
    final sharing = context.read<AlbumSharing>();
    final shared = context.read<SharedWithMe>();
    final all = context.read<MediaIndex>().items;

    List<MediaItem> resolve(Set<String> paths) {
      final items = _filtered(
        all.where((item) => paths.contains(item.path)).toList(),
      );
      MediaBrowserState._sortInPlace(items, option);
      return items;
    }

    final titles = sharedAlbumTitles(shared.albums, albums.names);

    // While the filter bar is searching, an album with nothing that matches
    // is left out rather than shown empty.

    final searching = context.read<MediaFilter>().isActive;

    return [
      for (final name in albums.names)
        AlbumEntry(
          name: name,
          items: resolve(albums.pathsOf(name)),
          isSharedOut: sharing.isShared(name),
        ),
      for (final album in shared.albums)
        AlbumEntry(
          id: album.url,
          name: album.name,
          title: titles[album.url],
          items: resolve(album.itemUrls),
          sharedBy: album.ownerWebId,
        ),
    ].where((entry) => !searching || entry.items.isNotEmpty).toList();
  }

  /// Handle a tap on [item] in the album whose [AlbumEntry.id] is [album].
  ///
  /// The selection belongs to one album at a time, so a tap in a different
  /// album starts a new selection there rather than adding to the old one.

  void _handleAlbumTap(String album, MediaItem item, List<MediaItem> visible) {
    if (_selectedAlbum != album) {
      updateState(() {
        _selected.clear();
        _anchor = 0;
        _selectedAlbum = album;
      });
    }
    _handleTap(item, visible, siblings: visible);
  }

  /// Put [items] into the album called [album], which may be Favourites.

  Future<void> _addToAlbum(
    BuildContext context,
    String album,
    List<MediaItem> items,
  ) async {
    if (items.isEmpty) return;

    if (album == favouritesAlbumName) {
      final favourites = context.read<Favourites>();

      // The heart button toggles, but Add to album only ever adds, so only
      // the items without a heart are handed over.

      final missing = items.where((item) => !favourites.contains(item));
      if (missing.isEmpty) return;
      final saved = await favourites.toggleAll(missing);
      if (!context.mounted) return;
      if (!saved) {
        await _albumSaveFailed(context, favourites.error);
        return;
      }
      await _syncSharing(context);
      return;
    }

    final albums = context.read<Albums>();
    final saved = await albums.add(album, items);
    if (!context.mounted) return;
    if (!saved) {
      await _albumSaveFailed(context, albums.error);
      return;
    }
    await _syncSharing(context);
  }

  /// Ask for a name, make the album, and put [items] into it.

  Future<void> _createAlbum(BuildContext context, List<MediaItem> items) async {
    final albums = context.read<Albums>();
    final name = await showAlbumNameDialog(
      context,
      existing: albums.names,
      selectedCount: items.length,
    );
    if (name == null || !context.mounted) return;

    if (!await albums.create(name)) {
      if (context.mounted) await _albumSaveFailed(context, albums.error);
      return;
    }
    if (items.isEmpty || !context.mounted) return;
    await _addToAlbum(context, name, items);
  }

  /// Take the selected files out of the album they were selected in.

  Future<void> _removeFromAlbum(BuildContext context) async {
    final album = _selectedAlbum;
    if (album == null || !_inOwnAlbum) return;
    await _removeItemsFromAlbum(context, album, _selectedFiles);
  }

  /// Take [items] out of the album called [album], which may be Favourites.
  ///
  /// Whatever is taken out is also dropped from the selection, so the toolbar
  /// never offers to act on an item that is no longer in view.

  Future<void> _removeItemsFromAlbum(
    BuildContext context,
    String album,
    List<MediaItem> items,
  ) async {
    if (items.isEmpty) return;

    final bool saved;
    final String? error;
    if (album == favouritesAlbumName) {
      final favourites = context.read<Favourites>();
      saved = await favourites.forget(items.map((item) => item.path));
      error = favourites.error;
    } else {
      final albums = context.read<Albums>();
      saved = await albums.remove(album, items);
      error = albums.error;
    }

    if (!context.mounted) return;
    if (saved) {
      if (_selectedAlbum == album) {
        updateState(() {
          for (final item in items) {
            _selected.remove(item.id);
          }
        });
      }
      await _syncSharing(context);
      return;
    }
    await _albumSaveFailed(context, error);
  }

  /// Share the album called [album], which holds [items], with other Solid
  /// users, through the same dialogue as sharing photos, and then bring the
  /// photos and videos in it into line with whatever the dialogue changed.

  Future<void> _shareAlbum(
    BuildContext context,
    String album,
    List<MediaItem> items,
  ) async {
    if (await _needsPod(context, 'share albums')) return;
    if (!context.mounted) return;

    final String fileUrl;
    try {
      fileUrl = await _albumFileUrl(album);
    } on Object catch (e) {
      if (context.mounted) {
        await showErrorDialog(
          context,
          'Cannot share',
          'The album could not be found in your Pod.\n\n$e',
        );
      }
      return;
    }
    if (!context.mounted) return;

    // solidpod will not grant access to anything without the security key,
    // so it is asked for now rather than failing inside the dialogue.

    if (!await _ensureSecurityKey(context)) return;
    if (!context.mounted) return;

    // An album shared before its file moved is shared again through the new
    // file first, so the dialogue shows who it is really shared with.

    await context.read<AlbumSharing>().carryAlbumFiles({album: fileUrl});
    if (!context.mounted) return;

    // Only the user's own photos can be shared on, so anything in the album
    // that was itself shared with the user is not counted.

    await showAlbumShareDialog(
      context,
      albumName: album,
      albumFileUrl: fileUrl,
      itemCount: items
          .where((item) => !item.isShared && !item.isOnDevice)
          .length,
    );
    if (!context.mounted) return;

    await context.read<AlbumSharing>().refresh(album, fileUrl);
    if (!context.mounted) return;
    await _syncSharing(context);
  }

  /// Share and unshare photos and videos until each is shared with exactly
  /// the people its albums are shared with.
  ///
  /// Nothing is asked of the Pod, and no security key is needed, when
  /// nothing has to change, which is the case for everyone who has never
  /// shared an album.
  ///
  /// Sharing many photos means a request or two to the Pod for each, which
  /// can take a while, so it runs in the background, with a banner over the
  /// photos saying how far it has got, and returns at once. A change made
  /// while it runs is caught up straight after, planned afresh from what was
  /// just done, rather than running alongside it.

  Future<void> _syncSharing(BuildContext context) async {
    // Without a login there is nothing to share.

    if (_loggedOut) return;

    if (MediaBrowserState._sharingProgress.value != null) {
      MediaBrowserState._syncAgain = true;
      return;
    }
    MediaBrowserState._sharingProgress.value = 'Checking sharing...';
    unawaited(_syncSharingInBackground(context));
  }

  Future<void> _syncSharingInBackground(BuildContext context) async {
    // What is needed once the update is done is taken now, while the
    // context is sure to be good, since the user may well have moved to
    // another section by then.

    final sharing = context.read<AlbumSharing>();
    final favourites = context.read<Favourites>();
    final albums = context.read<Albums>();
    final shared = context.read<SharedWithMe>();
    final messenger = ScaffoldMessenger.maybeOf(context);
    final root = Navigator.of(context, rootNavigator: true).context;

    final failed = <String>[];
    final granted = <String>{};
    final unshared = <String>{};
    final through = <String>{};
    try {
      do {
        MediaBrowserState._syncAgain = false;
        MediaBrowserState._sharingProgress.value = 'Checking sharing...';

        final List<SharingChange> changes;
        final Map<String, String> moved;
        try {
          changes = await sharing.plan({
            favouritesAlbumName: favourites.paths,
            for (final name in albums.names) name: albums.pathsOf(name),
          });

          // A shared album whose file has moved has to be shared again
          // through the new one, or its recipients lose sight of the album
          // itself.

          moved = await sharing.albumFilesToCarry({
            for (final name in [favouritesAlbumName, ...albums.names])
              name: name == favouritesAlbumName
                  ? await Favourites.fileUrl()
                  : await albums.fileUrlOf(name),
          });
        } on Object catch (e) {
          debugPrint('PhotoPod: could not plan album sharing: $e');
          return;
        }

        // An album just shared, or unshared, or changed, carries the
        // details of its photos to match.

        SharedDetails.carrySoon(delay: Duration.zero);
        if (changes.isEmpty && moved.isEmpty) continue;

        // Sharing an encrypted photo shares its key, so the key has to be
        // in hand first.

        if (!root.mounted) return;
        if (!await _ensureSecurityKey(root)) return;

        MediaBrowserState._sharingProgress.value = 'Updating sharing...';
        failed.addAll(await sharing.carryAlbumFiles(moved));
        failed.addAll(
          await sharing.apply(
            changes,
            onProgress: (done, total) =>
                MediaBrowserState._sharingProgress.value =
                    'Updating sharing: $done of $total...',
          ),
        );
        // Which albums the newly shared photos were shared through: those
        // shared with the recipient that hold the photo.

        for (final change in changes) {
          if (change.ends) {
            unshared.add(change.path);
            continue;
          }
          granted.add(change.path);
          for (final name in [favouritesAlbumName, ...albums.names]) {
            final paths = name == favouritesAlbumName
                ? favourites.paths
                : albums.pathsOf(name);
            if (paths.contains(change.path) &&
                sharing.recipientsOf(name).containsKey(change.key)) {
              through.add(name);
            }
          }
        }

        // The photos just shared or unshared through their albums gain or
        // lose the two-people mark.

        await shared.load(force: true);
      } while (MediaBrowserState._syncAgain);
    } finally {
      MediaBrowserState._sharingProgress.value = null;
    }

    // Say what was done, since the update ran in the background and the
    // banner has now gone.

    if (failed.isEmpty) {
      final message = _sharingDoneMessage(
        granted: granted.length,
        unshared: unshared.length,
        through: through.toList()..sort(),
      );
      if (message != null) {
        messenger?.showSnackBar(SnackBar(content: Text(message)));
      }
      return;
    }

    if (!root.mounted) return;
    await showErrorDialog(
      root,
      'Some photos could not be shared or unshared',
      'The albums are as you left them, and PhotoPod will try these again '
          'the next time a shared album changes or you refresh the '
          'albums.\n\n${failed.join('\n\n')}',
    );
  }

  /// What to say once sharing has been brought up to date: how many photos
  /// were newly shared, and through which albums, and how many are no longer
  /// shared, or null when nothing changed. For example, `Sharing is up to
  /// date: shared 12 new photos through the "Holidays" album.`

  static String? _sharingDoneMessage({
    required int granted,
    required int unshared,
    required List<String> through,
  }) {
    String photos(int n) => n == 1 ? 'photo' : 'photos';
    final albums = through.map((name) => '"$name"').toList();
    final where = switch (albums.length) {
      0 => '',
      1 => ' through the ${albums.single} album',
      _ =>
        ' through the ${albums.sublist(0, albums.length - 1).join(', ')} '
            'and ${albums.last} albums',
    };
    final parts = [
      if (granted > 0) 'shared $granted new ${photos(granted)}$where',
      if (unshared > 0) 'unshared $unshared ${photos(unshared)}',
    ];
    if (parts.isEmpty) return null;
    return 'Sharing is up to date: ${parts.join(' and ')}.';
  }

  /// Keep the files of the shared albums carrying the details of their
  /// photos, from now on, once it is known which albums are shared.

  Future<void> _carryDetails(BuildContext context) async {
    final albums = context.read<Albums>();
    final favourites = context.read<Favourites>();
    await context.read<AlbumSharing>().load();
    SharedDetails.watch([albums.carryDetails, favourites.carryDetails]);
  }

  Future<String> _albumFileUrl(String album) => album == favouritesAlbumName
      ? Favourites.fileUrl()
      : context.read<Albums>().fileUrlOf(album);

  /// Give the album called [album] a new name.

  Future<void> _renameAlbum(BuildContext context, String album) async {
    final albums = context.read<Albums>();
    final name = await showAlbumNameDialog(
      context,
      existing: albums.names,
      current: album,
    );
    if (name == null || !context.mounted) return;

    // The album keeps its file, which holds its name, so it stays shared
    // with everyone it was; only the record of who that is follows the new
    // name.

    final sharing = context.read<AlbumSharing>();
    final renamed = await showWorking(context, 'Renaming...', () async {
      final ok = await albums.rename(album, name);
      if (ok) await sharing.renameAlbum(album, name);
      return ok;
    });
    if (!context.mounted) return;
    if (!renamed) {
      await _albumSaveFailed(context, albums.error);
      return;
    }
    if (_selectedAlbum == album) updateState(() => _selectedAlbum = name);
  }

  /// Delete the album called [album], after checking that is really wanted.

  Future<void> _deleteAlbum(BuildContext context, String album) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this album?',
      message:
          '"$album" will be deleted. The photos and videos in it stay in '
          'your Pod and in any other album they belong to.',
    );
    if (!confirmed || !context.mounted) return;

    final albums = context.read<Albums>();
    final sharing = context.read<AlbumSharing>();
    final failed = <String>[];
    final deleted = await showWorking(context, 'Deleting...', () async {
      // Unshared first, while the file is still there to say so to its
      // recipients.

      if (sharing.isShared(album)) {
        failed.addAll(
          await sharing.unshareAlbum(album, await albums.fileUrlOf(album)),
        );
      }
      return albums.delete(album);
    });
    if (!context.mounted) return;
    if (!deleted) {
      await _albumSaveFailed(context, albums.error);
      return;
    }
    if (_selectedAlbum == album) {
      updateState(() {
        _selected.clear();
        _selectedAlbum = null;
      });
    }
    if (failed.isNotEmpty) await _sharingFailed(context, failed);

    // The photos that were shared only through this album are unshared now.

    if (context.mounted) await _syncSharing(context);
  }

  /// Decline the album someone else shared with the user whose file is at
  /// [url], after checking that is really wanted. See
  /// [SharedWithMe.declineAlbum].

  Future<void> _declineSharedAlbum(BuildContext context, String url) async {
    final shared = context.read<SharedWithMe>();
    final album = shared.albums.where((each) => each.url == url).firstOrNull;
    if (album == null) return;

    final title = sharedAlbumTitles(
      shared.albums,
      context.read<Albums>().names,
    )[url];
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this album?',
      message:
          '"${title ?? album.name}" was shared with you by '
          '${webIdLabel(album.ownerWebId)}. It will no longer be shared with '
          'you, and nor will the photos and videos in it, unless another '
          'album shared with you holds them, and they are removed from your '
          'Library, your favourites and your albums. The owner keeps the '
          'album and can share it with you again.',
    );
    if (!confirmed || !context.mounted) return;

    final favourites = context.read<Favourites>();
    final albums = context.read<Albums>();
    final result = await showWorking(
      context,
      'Deleting...',
      () => shared.declineAlbum(album),
    );

    for (final url in result.gone) {
      ThumbnailCache.instance.evict(url);
    }
    await favourites.forget(result.gone);
    await albums.forget(result.gone);
    if (!context.mounted) return;

    if (_selectedAlbum == url) {
      updateState(() {
        _selected.clear();
        _selectedAlbum = null;
      });
    }
    if (result.failed.isNotEmpty) {
      await showErrorDialog(
        context,
        'Some items could not be deleted',
        result.failed.join('\n\n'),
      );
    }
  }

  Future<void> _sharingFailed(BuildContext context, List<String> failed) =>
      showErrorDialog(
        context,
        'Sharing could not be fully updated',
        failed.join('\n\n'),
      );

  Future<void> _albumSaveFailed(BuildContext context, String? error) =>
      showErrorDialog(
        context,
        'Could not save your albums',
        'Albums are kept as files in your Pod, and the file could not be '
            'written.\n\n${error ?? ''}',
      );
}
