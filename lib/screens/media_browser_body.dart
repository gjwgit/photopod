/// The visual side of the media browser.
///
// Time-stamp: <Thursday 2026-12-10 05:24:58 +1100 Graham Williams>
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

            // The content always sits in the same Stack, with a thin bar
            // over it while the album is read again, so that a reload after
            // a move, a delete or Refresh keeps the grid, and with it where
            // the user had scrolled to, rather than taking it down for a
            // spinner and building it again at the top.
            Stack(
              children: [
                Positioned.fill(
                  child: _buildContent(context, prefs, visible, sorted),
                ),
                if (_isLoading && _unfiltered.isNotEmpty)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(minHeight: 2),
                  ),

                // Sharing is updated, and places named, in the background,
                // so the photos stay usable meanwhile, with these saying
                // what is going on.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 16,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildProgressBanner(
                        context,
                        MediaBrowserState._placesProgress,
                        onCancel: _stopNamingPlaces,
                        cancelTooltip: '''

                        **Stop naming places**

                        Stop once the photo being looked up now is done. The
                        places already named are kept, and Name Places can be
                        asked again for the rest.

                        ''',
                      ),
                      _buildProgressBanner(
                        context,
                        MediaBrowserState._sharingProgress,
                      ),
                    ],
                  ),
                ),
              ],
            ),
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
    // The spinner is shown only while there is nothing yet to show. Once
    // there is, a reload keeps it in view; see the bar above it. Before the
    // album has been read even once, as at startup, an empty list says only
    // that it is still to come, so the spinner shows rather than the page
    // for an empty album flashing up before the photos appear.

    final unread =
        context.read<MediaIndex>().scannedAt == null && _errorText == null;
    if ((_isLoading || unread) && _unfiltered.isEmpty) {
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

  static int _pageCount(int total, int perPage) =>
      total == 0 ? 1 : ((total - 1) ~/ perPage) + 1;

  static List<MediaItem> _pageOf(List<MediaItem> items, int page, int perPage) {
    final start = page * perPage;
    if (start >= items.length) return const [];
    final end = start + perPage;
    return items.sublist(start, end > items.length ? items.length : end);
  }

  /// A small card saying what is going on in the background, and how far it
  /// has got, from [progress], such as sharing being updated. Nothing at all
  /// when [progress] is null. With [onCancel] it offers a Cancel button,
  /// explained by [cancelTooltip].

  Widget _buildProgressBanner(
    BuildContext context,
    ValueListenable<String?> progress, {
    VoidCallback? onCancel,
    String cancelTooltip = '',
  }) => ValueListenableBuilder<String?>(
    valueListenable: progress,
    builder: (context, message, _) {
      if (message == null) return const SizedBox.shrink();
      final scheme = Theme.of(context).colorScheme;
      return Semantics(
        liveRegion: true,
        label: message,

        // Kept apart from another such card above it.
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Material(
            elevation: 4,
            color: scheme.inverseSurface,
            borderRadius: BorderRadius.circular(24),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.onInverseSurface,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      message,
                      style: TextStyle(color: scheme.onInverseSurface),
                    ),
                  ),
                  if (onCancel != null) ...[
                    const SizedBox(width: 8),
                    MarkdownTooltip(
                      message: cancelTooltip,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: scheme.inversePrimary,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: onCancel,
                        child: const Text('Cancel'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
