/// Selecting items, and everything the toolbar does to them.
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

/// Selecting items, and everything the toolbar does to them.

extension MediaBrowserActions on MediaBrowserState {
  /// The callbacks handed to the toolbar.

  MediaActions _actions(BuildContext context) => MediaActions(
    onAddFiles: () => _addFiles(context),
    onDelete: () => _delete(context),
    onDuplicate: () => _duplicate(context),
    onRename: () => _rename(context),
    onShare: () => _share(context),
    onShareCopy: (route, origin) =>
        shareCopies(context, _selectedFiles, route, origin: origin),
    onView: () => showViewOptionsDialog(context),
    onPreview: () => _previewFirst(context),
    onSlideshow: () => _slideshow(context),
    onGetInfo: () => _getInfo(context),
    onDownload: () => downloadMedia(context, _selectedFiles),
    onExport: () => _export(context),
    onImport: () => _import(context),
    onMoveToPod: () => _moveToPod(context),
    onMoveToDevice: () => _moveToDevice(context),
    onIdentifyPeople: () => _identifyPeople(context, _selectedFiles),
    onTagPhotos: () => _tagPhotos(context, _selectedFiles),
    onNamePlaces: () => _namePlaces(context, _selectedFiles),
    onToggleFavourite: () => _toggleFavourite(context, _selectedFiles),
    onAddToAlbum: (album) => _addToAlbum(context, album, _selectedFiles),
    onTakeOutOfAlbum: (album) =>
        _removeItemsFromAlbum(context, album, _selectedFiles),
    onCreateAlbum: () => _createAlbum(context, _selectedFiles),
    onRemoveFromAlbum: () => _removeFromAlbum(context),
    onRefresh: () => reload(force: true),
    onToggleMultiSelect: _toggleMultiSelect,
    onSort: (option) {
      context.read<ViewPrefs>().setSortOption(option);
      updateState(() => _page = 0);
    },
  );

  /// What the preview offers to do to the photo or video it shows, which is
  /// what the toolbar offers to do to a selection of one.
  ///
  /// The dialogues these open are pushed above the preview, so the preview
  /// stays open behind them, except for Delete: the preview closes first,
  /// since what it shows is about to go.

  PreviewActions _previewActions(BuildContext context) => PreviewActions(
    onToggleFavourite: (item) => _toggleFavourite(context, [item]),
    onIdentifyPeople: (item) => _identifyPeople(context, [item]),
    onTagPhotos: (item) => _tagPhotos(context, [item]),
    onPodShare: (item) => _share(context, [item]),
    onDelete: (item) => _delete(context, [item]),
  );

  /// Share [items] on the Pod, the selected items unless told otherwise, then
  /// read the permission log again so that what was just shared carries the
  /// two-people mark straight away.

  Future<void> _share(BuildContext context, [List<MediaItem>? items]) async {
    if (await _needsPod(context, 'share photos and videos')) return;
    if (!context.mounted) return;
    final chosen = items ?? _selectedItems;

    // Only what is in the Pod can be shared from it.

    final onDevice = chosen.where((item) => item.isOnDevice).toList();
    if (onDevice.isNotEmpty) {
      final move = await showConfirmDialog(
        context,
        title: 'Move to your Pod to share',
        message:
            '${onDevice.length == 1 ? '"${onDevice.first.name}" is' : '${onDevice.length} of these are'} '
            'kept on this device, and only what is in your Pod can be '
            'shared. Move ${onDevice.length == 1 ? 'it' : 'them'} into your '
            'Pod, then share again.',
        confirmLabel: 'Move to Pod',
        destructive: false,
      );
      if (move && context.mounted) await _moveToPod(context, onDevice);
      return;
    }
    final shared = context.read<SharedWithMe>();
    await showShareDialog(context, chosen);
    await shared.load(force: true);
  }

  /// Have the PhotoPod Analyser find the people in the photos among [items].

  Future<void> _identifyPeople(BuildContext context, List<MediaItem> items) =>
      _askAnalyser(
        context,
        context.read<People>(),
        items,
        what: 'People are found',
        doing: 'Identifying the people in',
        shownIn: 'People, and in Get Info,',
      );

  /// Have the PhotoPod Analyser tag the photos among [items].

  Future<void> _tagPhotos(BuildContext context, List<MediaItem> items) =>
      _askAnalyser(
        context,
        context.read<PhotoTags>(),
        items,
        what: 'Tags are found',
        doing: 'Tagging',
        shownIn: 'Tags, and in Get Info,',
      );

  /// Handle a tap or a click on [item], one of the items in [visible].
  ///
  /// With a mouse, as on the desktop and on the web, a click selects that
  /// one item in place of whatever was selected; holding Ctrl, or Command on
  /// a Mac, adds it to the selection or takes it out again, and holding
  /// shift selects everything between the last click and this one. A double
  /// click previews it ([_handleActivate]).
  ///
  /// With a finger, on a phone or tablet, a tap previews the item full
  /// screen, stepping through [siblings] when given. Items are selected only
  /// once **Select several** is on, when a tap adds the item to the
  /// selection or takes it out again.
  ///
  /// Clicking or tapping the background clears the selection either way.

  void _handleTap(
    MediaItem item,
    List<MediaItem> visible, {
    List<MediaItem>? siblings,
  }) {
    final index = visible.indexOf(item);

    if (isTouchPlatform) {
      if (!_multiSelect) {
        if (item.isFolder) {
          // A folder has nothing to preview, so it is selected as before,
          // ready for the toolbar.

          updateState(() {
            _selected
              ..clear()
              ..add(item.id);
            if (index >= 0) _anchor = index;
          });
        } else {
          unawaited(_handleActivate(item, siblings));
        }
        return;
      }
      updateState(() {
        if (!_selected.add(item.id)) _selected.remove(item.id);
        if (index >= 0) _anchor = index;
      });
      return;
    }

    final pressed = HardwareKeyboard.instance.logicalKeysPressed;
    final extend = pressed.any(
      (key) =>
          key == LogicalKeyboardKey.shiftLeft ||
          key == LogicalKeyboardKey.shiftRight,
    );
    final toggle = pressed.any(
      (key) =>
          key == LogicalKeyboardKey.controlLeft ||
          key == LogicalKeyboardKey.controlRight ||
          key == LogicalKeyboardKey.metaLeft ||
          key == LogicalKeyboardKey.metaRight,
    );

    updateState(() {
      if (extend && index >= 0) {
        final anchor = _anchor.clamp(0, visible.length - 1);
        final from = anchor < index ? anchor : index;
        final to = anchor < index ? index : anchor;
        if (!toggle) _selected.clear();
        _selected.addAll(visible.sublist(from, to + 1).map((each) => each.id));
        return;
      }
      if (toggle) {
        if (!_selected.add(item.id)) _selected.remove(item.id);
      } else {
        _selected
          ..clear()
          ..add(item.id);
      }
      if (index >= 0) _anchor = index;
    });
  }

  /// Turn **Select several** on or off, on a phone or tablet. Turning it
  /// off, with the same button or with Done, lets go of everything selected.

  void _toggleMultiSelect() {
    updateState(() {
      _multiSelect = !_multiSelect;
      if (!_multiSelect) _selected.clear();
    });
  }

  /// Whether the selected tiles are ticked as well as outlined: while
  /// selecting several on a phone or tablet, and whenever more than one item
  /// is selected with a mouse.

  bool get _showTicks => _multiSelect || _selected.length > 1;

  /// Handle a double click, or on a phone or tablet a tap: preview the file.
  ///
  /// The preview can step through [siblings], which defaults to every file
  /// this section shows, across all pages, in the order they are displayed.

  Future<void> _handleActivate(
    MediaItem item, [
    List<MediaItem>? siblings,
  ]) async {
    if (item.isFolder || !mounted) return;
    await showPreviewDialog(
      context,
      item,
      items: siblings ?? _sortedFiles,
      actions: _previewActions(context),
    );
    await _catchUpAnalysed();
  }

  /// Preview the first selected file, ignoring any selected folders.

  Future<void> _previewFirst(BuildContext context) async {
    final files = _selectedFiles;
    if (files.isEmpty) return;
    await showPreviewDialog(
      context,
      files.first,
      items: _sortedFiles,
      actions: _previewActions(context),
    );
    await _catchUpAnalysed();
  }

  /// Show the photos this section shows, one after another, filling the
  /// screen: from the first selected photo, or else from the first of them.
  ///
  /// In the Albums section, with a photo selected in an album, only that
  /// album is shown; with none, every album is shown in turn. Each photo
  /// carries the name of the album it is shown from, for the caption.

  Future<void> _slideshow(BuildContext context) async {
    final photos = <MediaItem>[];
    final albums = <String>[];

    if (widget.section == LibrarySection.albums) {
      final only = _selected.isEmpty ? null : _selectedAlbum;
      for (final entry in _albumEntries(context)) {
        if (only != null && entry.id != only) continue;
        for (final item in entry.items.where((item) => item.isPhoto)) {
          photos.add(item);
          albums.add(entry.title ?? entry.name);
        }
      }
    } else {
      photos.addAll(_sortedFiles.where((item) => item.isPhoto));
      albums.addAll(List.filled(photos.length, widget.section.label));
    }
    if (photos.isEmpty) return;

    final selected = _selectedFiles.where((item) => item.isPhoto);
    final start = selected.isEmpty
        ? 0
        : photos.indexWhere((item) => item.id == selected.first.id);
    await Slideshow.open(
      context,
      photos,
      albums: albums,
      initialIndex: start < 0 ? 0 : start,
    );
  }

  /// Describe the first selected file.
  ///
  /// The tiles carry no captions, so this is the one place the name, the
  /// size, the dates and the camera settings are all written out.

  Future<void> _getInfo(BuildContext context) async {
    final files = _selectedFiles;
    if (files.isEmpty) return;
    await _showInfo(context, files.first);
  }

  /// Show Get Info for [item], from the toolbar or from the button on its
  /// tile.

  Future<void> _showInfo(BuildContext context, MediaItem item) async {
    await showInfoDialog(context, item);
    await _catchUpAnalysed();
  }

  /// In People or Tags, take on what was said in Get Info, from the preview
  /// or on its own, such as a person named or a tag taken off, since that
  /// can move a photo from one group to another. Elsewhere, nothing.

  Future<void> _catchUpAnalysed() async {
    if (!mounted) return;
    final AnalyserSection? section = switch (widget.section) {
      LibrarySection.people => context.read<People>(),
      LibrarySection.tags => context.read<PhotoTags>(),
      _ => null,
    };
    if (section == null) return;
    final index = context.read<MediaIndex>();
    await section.refresh(
      index.photos,
      prune: !index.isTruncated && index.error == null,
    );
  }

  /// Add a heart to [items], or take it away from all of them.

  Future<void> _toggleFavourite(
    BuildContext context,
    List<MediaItem> items,
  ) async {
    if (items.isEmpty) return;

    final favourites = context.read<Favourites>();
    final saved = await favourites.toggleAll(items);
    if (!context.mounted) return;

    // Favourites can be shared like any other album, in which case the
    // photos given or losing a heart are shared or unshared to match.

    if (saved) {
      await _syncSharing(context);
      return;
    }

    await showErrorDialog(
      context,
      'Could not save your favourites',
      'The hearts are kept in a file in your Pod, and that file could not be '
          'written.\n\n${favourites.error ?? ''}',
    );
  }

  /// Have the analyser the user chose look at the selected photos, and only
  /// those, for [section]: the people in them, or their tags. The user is
  /// asked to choose one, with how private each keeps the photos, the first
  /// time. What it finds comes back in the background, and shows in the
  /// section and in Get Info as it does.

  Future<void> _askAnalyser(
    BuildContext context,
    AnalyserSection section,
    List<MediaItem> items, {
    required String what,
    required String doing,
    required String shownIn,
  }) async {
    // The analysers look only at what is in the Pod, so without a login
    // there is nothing they can be asked about.

    if (await _needsPod(context, 'find people and tags')) return;
    if (!context.mounted) return;

    final photos = [
      for (final item in items)
        if (item.isPhoto && !item.isShared && !item.isOnDevice) item,
    ];
    final onDevice = [
      for (final item in items)
        if (item.isPhoto && item.isOnDevice) item,
    ];
    if (photos.isEmpty && onDevice.isNotEmpty) {
      final move = await showConfirmDialog(
        context,
        title: 'Move to your Pod first',
        message:
            '$what only in the photos in your Pod, and '
            '${onDevice.length == 1 ? 'this one is' : 'these are'} kept on '
            'this device. Move ${onDevice.length == 1 ? 'it' : 'them'} into '
            'your Pod, then ask again.',
        confirmLabel: 'Move to Pod',
        destructive: false,
      );
      if (move && context.mounted) await _moveToPod(context, onDevice);
      return;
    }
    if (photos.isEmpty) {
      await showErrorDialog(
        context,
        'No photos selected',
        '$what in your own photos. Select one or more of them.',
      );
      return;
    }
    final backend = await chosenAnalyser(context);
    if (backend == null || !context.mounted) return;
    if (!await _ensureSecurityKey(context)) return;
    if (!context.mounted) return;

    // Say how it went once it is over, wherever the user is by then: the
    // section's own status line is seen only in People or Tags.

    final messenger = ScaffoldMessenger.maybeOf(context);
    unawaited(
      section.analyse(photos, backend: backend).then((_) {
        final outcome = section.outcome;
        if (outcome == null) return;
        messenger?.showSnackBar(SnackBar(content: Text(outcome)));
      }),
    );
    final count = photos.length == 1 ? 'one photo' : '${photos.length} photos';
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          '$doing $count with ${backend.label} (${backend.privacy.toLowerCase()}). '
          'They show in $shownIn as they are found.',
        ),
      ),
    );
  }

  /// Make sure the security key is available before reading or writing
  /// encrypted media, prompting for it once per session.
  ///
  /// Returns false when the key could not be obtained, in which case the
  /// caller should give up rather than fail on every file in turn.

  Future<bool> _ensureSecurityKey(BuildContext context) async {
    try {
      await getKeyFromUserIfRequired(
        context,
        const Text('Please enter your security key to unlock your album'),
      );
      if (!await KeyManager.hasSecurityKey()) return false;

      // Read the keys into memory now, while nothing else is asking for
      // them. See [PodKeys] for what happens when several callers do.

      await PodKeys.prime();
      return true;
    } on Object catch (e) {
      if (context.mounted) {
        await showErrorDialog(context, 'Security key needed', '$e');
      }
      return false;
    }
  }

  /// Whether nobody is logged in, in which case [what] cannot be done yet,
  /// and the user is offered the chance to log in.
  ///
  /// Sharing, and the analysers, work only on what is in the user's Pod, so
  /// they need a login. Logging in replaces the whole app frame, and the
  /// Library opens on the Pod, with what is on this device beside it.

  Future<bool> _needsPod(BuildContext context, String what) async {
    if (!_loggedOut) return false;
    final logIn = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Log in to $what'),
        content: const Text(
          'PhotoPod keeps your photos and videos private in your own Pod, '
          'where they can be shared and analysed. Log in to your Pod to '
          'carry on.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.login),
            label: const Text('Log in'),
          ),
        ],
      ),
    );
    if (logIn == true && context.mounted) {
      await SolidAuthHandler.instance.handleLogin(context);
    }
    return true;
  }

  /// Whether there is nowhere to keep photos and videos, in which case [what]
  /// cannot be done yet, and the user is offered the chance to log in.
  ///
  /// Without a login they are kept on this device, so this asks for a login
  /// only where there is no folder to keep them in, as in a browser.

  Future<bool> _needsSomewhere(BuildContext context, String what) async =>
      !DeviceStore.isSupported && await _needsPod(context, what);

  /// Run [action], reporting anything that goes wrong in a dialogue.

  Future<void> _guard(
    BuildContext context,
    String title,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on Object catch (e) {
      if (context.mounted) await showErrorDialog(context, title, '$e');
    }
  }
}
