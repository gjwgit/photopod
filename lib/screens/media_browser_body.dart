/// The visual side of the media browser.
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

/// The visual side of [MediaBrowserState], kept apart from the state it reads
/// so that neither file grows unwieldy.

extension MediaBrowserBody on MediaBrowserState {
  /// The whole section: the path or the section heading along the top, the
  /// items in the middle, and the page controls underneath.

  Widget _buildBrowser(BuildContext context) {
    // Watched here, at the top of the build, so that everything below can
    // simply read them: the album index feeds the sections that look across
    // the whole album, the hearts decide both what Favourites holds and which
    // tiles show one, and the albums decide what the Albums section lists.

    final prefs = context.watch<ViewPrefs>();
    context.watch<Favourites>();
    context.watch<Albums>();
    context.watch<MediaIndex>();
    context.watch<SharedWithMe>();
    context.watch<AlbumSharing>();
    final filter = context.watch<MediaFilter>();

    // A new search starts from the first page, and lets go of anything
    // selected that it hides, so that no action reaches what is not shown.

    if (filter.text != _filterText) {
      _filterText = filter.text;
      _page = 0;
      if (filter.isActive) {
        final shown = {for (final item in _source) item.id};
        _selected.removeWhere((id) => !shown.contains(id));
      }
    }

    // People and Tags arrange the photos into rows of their own, beneath the
    // same header and toolbar as every other section, with a status line of
    // their own in place of the filter bar and no pages.

    if (widget.section.isAnalysed) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: _buildHeader(context),
          ),
          const Divider(height: 1),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () {
                if (_selected.isNotEmpty) updateState(_selected.clear);
              },
              child: _buildAnalysed(context),
            ),
          ),
        ],
      );
    }

    // The timeline scrolls through everything at once, the way a camera
    // roll does, so it has no pages, and nor do the tiles grouped by place,
    // which would otherwise split a place across pages, nor the Albums
    // section, where each album scrolls on its own.

    final paged =
        widget.section != LibrarySection.albums &&
        !_isTimeline &&
        !_groupsByPlace;
    final sorted = _sorted;
    final pageCount = paged ? _pageCount(sorted.length, prefs.itemsPerPage) : 1;
    final page = _page.clamp(0, pageCount - 1);
    final visible = paged ? _pageOf(sorted, page, prefs.itemsPerPage) : sorted;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: _buildHeader(context),
        ),
        FilterBar(
          shown: widget.section == LibrarySection.albums ? null : sorted.length,
          total: widget.section == LibrarySection.albums
              ? null
              : _unfiltered.length,
        ),
        const Divider(height: 1),
        Expanded(
          child: _buildDropTarget(
            context,
            _buildContent(context, prefs, visible, sorted),
          ),
        ),

        if (paged) ...[
          const Divider(height: 1),
          PaginationBar(
            page: page,
            pageCount: pageCount,
            total: sorted.length,
            shown: visible.length,
            selected: _selected.length,
            onPage: (next) => updateState(() => _page = next),
          ),
        ],
      ],
    );
  }

  Widget _buildContent(
    BuildContext context,
    ViewPrefs prefs,
    List<MediaItem> visible,
    List<MediaItem> all,
  ) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final error = _errorText;
    if (error != null) {
      return _buildMessage(
        context,
        icon: Icons.cloud_off,
        title: 'Could not read your album',
        message: error,
        action: FilledButton.icon(
          onPressed: () => reload(force: true),
          icon: const Icon(Icons.refresh),
          label: const Text('Try again'),
        ),
      );
    }

    final favourites = context.read<Favourites>();

    // Favourites has its own section and is not listed among the albums, so
    // the Albums section is empty until the user makes an album or someone
    // shares one.

    if (widget.section == LibrarySection.albums) {
      if (context.read<Albums>().names.isEmpty &&
          context.read<SharedWithMe>().albums.isEmpty) {
        return _buildMessage(
          context,
          icon: widget.section.icon,
          title: 'No albums yet',
          message: _emptyMessage(),
        );
      }
      if (_albumEntries(context).isEmpty) return _buildNoMatches(context);
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          if (_selected.isNotEmpty) updateState(_selected.clear);
        },
        child: _buildAlbums(context, prefs, favourites),
      );
    }

    if (all.isEmpty && context.read<MediaFilter>().isActive) {
      return _buildNoMatches(context);
    }

    if (all.isEmpty && widget.section == LibrarySection.library) {
      return _buildDropZone(context);
    }

    if (all.isEmpty) {
      return _buildMessage(
        context,
        icon: widget.section.icon,
        title: 'Nothing here yet',
        message: _emptyMessage(),
      );
    }

    // Clicking or tapping the background is how the selection is cleared,
    // which matters most when several items are selected.

    final shared = context.read<SharedWithMe>();

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        if (_selected.isNotEmpty) updateState(_selected.clear);
      },
      child: _isTimeline
          ? _buildTimeline(context, prefs, favourites, all)
          : _groupsByPlace
          ? _buildPlaces(context, prefs, favourites, all)
          : prefs.viewMode == MediaViewMode.grid
          ? MediaGrid(
              items: visible,
              tileExtent: prefs.tileSize.extent,
              isSelected: (item) => _selected.contains(item.id),
              isFavourite: favourites.contains,
              isSharedOut: (item) => shared.isSharedOut(item.url),
              multiSelect: _showTicks,
              onTap: (item) => _handleTap(item, visible),
              onActivate: _handleActivate,
              onToggleFavourite: (item) => _toggleFavourite(context, [item]),
              onInfo: (item) => showInfoDialog(context, item),
            )
          : MediaList(
              items: visible,
              isSelected: (item) => _selected.contains(item.id),
              isFavourite: favourites.contains,
              isSharedOut: (item) => shared.isSharedOut(item.url),
              multiSelect: _showTicks,
              onTap: (item) => _handleTap(item, visible),
              onActivate: _handleActivate,
              onToggleFavourite: (item) => _toggleFavourite(context, [item]),
            ),
    );
  }

  // People or Tags, whose tiles are selected and previewed as the Library's
  // are. Each tile's row is what a shift click selects across and what the
  // preview steps through.

  Widget _buildAnalysed(BuildContext context) {
    final favourites = context.read<Favourites>();
    final shared = context.read<SharedWithMe>();
    final selection = TileSelection(
      isSelected: (item) => _selected.contains(item.id),
      isFavourite: favourites.contains,
      isSharedOut: (item) => shared.isSharedOut(item.url),
      showTicks: _showTicks,
      onTap: (item, row) => _handleTap(item, row, siblings: row),
      onActivate: _handleActivate,
      onToggleFavourite: (item) => _toggleFavourite(context, [item]),
      onInfo: (item) => _showInfo(context, item),
      selected: _selectedFiles,
    );
    return widget.section == LibrarySection.people
        ? PeopleView(selection: selection)
        : TagsView(selection: selection);
  }

  // The photos and videos are grouped under the day they are dated, the
  // latest day first, with the memories along the top.

  Widget _buildTimeline(
    BuildContext context,
    ViewPrefs prefs,
    Favourites favourites,
    List<MediaItem> all,
  ) {
    final files = all.where((item) => !item.isFolder).toList();

    return MediaTimeline(
      groups: groupByDay(files),
      memories: memoriesOf(files),
      tileExtent: prefs.tileSize.extent,
      isSelected: (item) => _selected.contains(item.id),
      isFavourite: favourites.contains,
      isSharedOut: (item) => context.read<SharedWithMe>().isSharedOut(item.url),
      multiSelect: _showTicks,
      onTap: (item) => _handleTap(item, all),
      onActivate: _handleActivate,
      onToggleFavourite: (item) => _toggleFavourite(context, [item]),
      onInfo: (item) => showInfoDialog(context, item),
      onOpenMemory: (memory) =>
          _handleActivate(memory.items.first, memory.items),
    );
  }

  // The photos and videos are grouped under the place they were taken, the
  // places from A to Z and Others, for those that do not say, at the end.
  // Memories belong to the timeline and are not shown here.

  Widget _buildPlaces(
    BuildContext context,
    ViewPrefs prefs,
    Favourites favourites,
    List<MediaItem> all,
  ) {
    final files = all.where((item) => !item.isFolder).toList();

    return MediaTimeline(
      groups: groupByPlace(files, MediaBrowserState.regionOfItem),
      memories: const [],
      tileExtent: prefs.tileSize.extent,
      isSelected: (item) => _selected.contains(item.id),
      isFavourite: favourites.contains,
      isSharedOut: (item) => context.read<SharedWithMe>().isSharedOut(item.url),
      multiSelect: _showTicks,
      onTap: (item) => _handleTap(item, all),
      onActivate: _handleActivate,
      onToggleFavourite: (item) => _toggleFavourite(context, [item]),
      onInfo: (item) => showInfoDialog(context, item),
      onOpenMemory: (_) {},
    );
  }

  Widget _buildAlbums(
    BuildContext context,
    ViewPrefs prefs,
    Favourites favourites,
  ) {
    final entries = _albumEntries(context);

    return AlbumList(
      albums: entries,
      tileExtent: prefs.tileSize.extent,
      isSelected: (album, item) =>
          album == _selectedAlbum && _selected.contains(item.id),
      isFavourite: favourites.contains,
      isSharedOut: (item) => context.read<SharedWithMe>().isSharedOut(item.url),
      multiSelect: _showTicks,
      onTap: (album, item) => _handleAlbumTap(
        album,
        item,
        entries.firstWhere((entry) => entry.id == album).items,
      ),
      onActivate: (album, item) => _handleActivate(
        item,
        entries.firstWhere((entry) => entry.id == album).items,
      ),
      onToggleFavourite: (item) => _toggleFavourite(context, [item]),
      onInfo: (item) => showInfoDialog(context, item),
      onShare: (album) => _shareAlbum(
        context,
        album,
        entries.firstWhere((entry) => entry.id == album).items,
      ),
      onRemoveFromAlbum: (album, item) =>
          _removeItemsFromAlbum(context, album, [item]),
      onRename: (album) => _renameAlbum(context, album),
      onDelete: (album) => _deleteAlbum(context, album),
      onDecline: (album) => _declineSharedAlbum(context, album),
    );
  }

  // The search hides everything, which says so, and offers to clear it,
  // rather than claim the section is empty.

  Widget _buildNoMatches(BuildContext context) => _buildMessage(
    context,
    icon: Icons.search_off,
    title: 'Nothing matches',
    message:
        'Nothing here matches "${context.read<MediaFilter>().text.trim()}".',
    action: FilledButton.icon(
      onPressed: context.read<MediaFilter>().clear,
      icon: const Icon(Icons.clear),
      label: const Text('Clear the filter'),
    ),
  );

  String _emptyMessage() => switch (widget.section) {
    LibrarySection.library =>
      'Your album holds no photos and no videos yet. Drag some here, or use '
          'Add, to put them in.',
    LibrarySection.albums =>
      'There are no albums yet. Select some photos or videos and use Add to '
          'album to make one.',
    LibrarySection.favourites =>
      'Nothing carries a heart yet. Select a photo or a video anywhere in '
          'your album and tap the heart to bring it here.',
    LibrarySection.people => 'Nobody to show.',
    LibrarySection.tags => 'No tags to show.',
    LibrarySection.maps => 'Nothing to map.',
  };

  // An empty Library, as it is when PhotoPod starts before anyone has logged
  // in, is one large place to drop photos and videos, outlined so that it
  // reads as somewhere to drop them, with the picker beside it for anyone
  // who would rather choose them.

  Widget _buildDropZone(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          border: Border.all(color: scheme.outlineVariant, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 72,
                  color: scheme.primary,
                ),
                const Gap(16),
                Text(
                  'Drop photos and videos here',
                  textAlign: TextAlign.center,
                  style: text.headlineSmall,
                ),
                const Gap(8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Text(
                    !_loggedOut
                        ? 'Drag them from your desktop to add them to your '
                              'album, encrypted and kept private in your Pod.'
                        : DeviceStore.isSupported
                        ? 'Drag them from your desktop to add them to your '
                              'album. They are kept on this device, and '
                              'everything works without logging in.\n\n'
                              'Log in to a Pod to move them into it, '
                              'encrypted and private, where you can share '
                              'them and have AI find the people in them and '
                              'tag them.'
                        : 'Drag them from your desktop to add them to your '
                              'album, kept private in your Pod. You will be '
                              'asked to log in first.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const Gap(24),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _addFiles(context),
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Choose files'),
                    ),
                    if (_loggedOut)
                      OutlinedButton.icon(
                        onPressed: () =>
                            SolidAuthHandler.instance.handleLogin(context),
                        icon: const Icon(Icons.login),
                        label: const Text('Log in to a Pod'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessage(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String message,
    Widget? action,
  }) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
          const Gap(16),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const Gap(8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(message, textAlign: TextAlign.center),
          ),
          if (action != null) ...[const Gap(20), action],
        ],
      ),
    ),
  );

  static int _pageCount(int total, int perPage) =>
      total == 0 ? 1 : ((total - 1) ~/ perPage) + 1;

  static List<MediaItem> _pageOf(List<MediaItem> items, int page, int perPage) {
    final start = page * perPage;
    if (start >= items.length) return const [];
    final end = start + perPage;
    return items.sublist(start, end > items.length ? items.length : end);
  }
}
