/// The photos in the album, shown where they were taken.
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

library;

import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:gap/gap.dart';
import 'package:latlong2/latlong.dart';
import 'package:markdown_tooltip/markdown_tooltip.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:solidpod/solidpod.dart' show KeyManager;
import 'package:solidui/solidui.dart' show getKeyFromUserIfRequired;

import 'package:photopod/constants/app.dart';
import 'package:photopod/dialogs/map_settings_dialog.dart';
import 'package:photopod/dialogs/preview_dialog.dart';
import 'package:photopod/models/library_section.dart';
import 'package:photopod/models/map_source.dart';
import 'package:photopod/models/media_filter.dart';
import 'package:photopod/models/media_item.dart';
import 'package:photopod/models/photo_metadata.dart';
import 'package:photopod/services/media_catalog.dart';
import 'package:photopod/services/media_index.dart';
import 'package:photopod/services/pod_keys.dart';
import 'package:photopod/services/thumbnail_cache.dart';
import 'package:photopod/utils/formatting.dart';
import 'package:photopod/widgets/filter_bar.dart';
import 'package:photopod/widgets/media_grid.dart' show mediaTooltipMarkdown;
import 'package:photopod/widgets/media_thumbnail.dart';
import 'package:photopod/widgets/tip_icon_button.dart';

part 'map_view_widgets.dart';

/// How many photos the map will read before it stops looking.
///
/// Finding a photo's coordinates means fetching it from the Pod, decrypting
/// it and decoding it, so a very large album would otherwise keep the network
/// busy for a long time. The map says when it has stopped early.

const int maxMappedPhotos = 600;

/// Coordinates rounded to this many decimal places count as the same place.
/// Four places is about eleven metres, which is close enough that two markers
/// would sit on top of one another.

const int _clusterPrecision = 4;

/// The Maps section: every geotagged photo in the album on one map.
///
/// The album index says which photos there are; their coordinates come from
/// each photo's own EXIF block, which is read through the same cache that
/// feeds the grid, so a photo already looked at costs nothing to place.

class MapView extends StatefulWidget {
  const MapView({super.key});

  @override
  State<MapView> createState() => _MapViewState();
}

class _MapViewState extends State<MapView> {
  final MapController _map = MapController();

  /// The provider the tiles are drawn from, as chosen in Map Settings.
  ///
  /// 20261008 gjw Null until [MapSource.load] answers, and no tiles are drawn
  /// until then. It used to start as OpenStreetMap, so the first frame built
  /// an OSM tile layer, and requested its tiles, before the saved choice was
  /// read from SharedPreferences — whatever provider had been chosen.

  MapSource? _source;

  /// The photos that turned out to carry coordinates, grouped by place.

  List<_Place> _places = const [];

  /// The places as shown, holding only the photos that match the filter
  /// bar's search, and leaving out any place where none do.

  List<_Place> get _shown {
    final search = context.read<MediaFilter>().search;
    if (search.isEmpty) return _places;
    return [
      for (final place in _places)
        if (place.items
                .where(
                  (item) =>
                      search.matches(item, MediaCatalog.entryOf(item.path)),
                )
                .toList()
            case final items when items.isNotEmpty)
          _Place(point: place.point, items: items),
    ];
  }

  /// How many photos have been read so far, and how many there are to read.

  int _read = 0;
  int _toRead = 0;

  bool _scanning = false;
  bool _disposed = false;
  bool _fitted = false;
  String? _error;

  /// Which scan of the album the current markers belong to, so that the
  /// photos are not read again until the album itself has changed.

  DateTime? _scannedAt;

  @override
  void initState() {
    super.initState();
    MapSource.load().then((source) {
      if (mounted) setState(() => _source = source);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _start() async {
    final index = context.read<MediaIndex>();
    await index.refresh();
    if (!mounted) return;
    await _readLocations();
  }

  /// Read the coordinates out of every photo the index knows about.

  Future<void> _readLocations({bool force = false}) async {
    final index = context.read<MediaIndex>();
    if (_scanning) return;
    if (!force && _scannedAt != null && _scannedAt == index.scannedAt) return;

    // Videos say nothing about where they were taken, except those the user
    // has given a place.

    final photos = [
      ...index.photos,
      ...index.videos.where(
        (video) => MediaCatalog.placeOf(video.path) != null,
      ),
    ].take(maxMappedPhotos).toList();

    // Whatever the catalog already says about a photo needs no reading at
    // all; only the photos it knows nothing about yet are fetched. A place
    // the user gave stands in for whatever the photo says.

    final located = <MediaItem, PhotoMetadata>{};
    final unknown = <MediaItem>[];
    for (final photo in photos) {
      final place = MediaCatalog.placeOf(photo.path);
      if (place != null) {
        located[photo] = PhotoMetadata(
          latitude: place.latitude,
          longitude: place.longitude,
        );
        continue;
      }
      final known = MediaCatalog.metadataOf(photo.path);
      if (known == null) {
        unknown.add(photo);
      } else if (known.hasLocation) {
        located[photo] = known;
      }
    }
    final alreadyRead = photos.length - unknown.length;

    setState(() {
      _scanning = true;
      _error = null;
      _read = alreadyRead;
      _toRead = photos.length;
      _places = force && located.isEmpty ? const [] : _group(located);
    });

    // Every photo PhotoPod wrote is encrypted, so the security key has to be
    // in hand before the first one can be decoded.

    if (unknown.any((photo) => photo.isEncrypted)) {
      try {
        await getKeyFromUserIfRequired(
          context,
          const Text('Please enter your security key to map your photos'),
        );
        if (!await KeyManager.hasSecurityKey()) {
          throw Exception('The security key is needed to read your photos.');
        }

        // Read the keys into memory before the batches start, so that four
        // concurrent reads do not each try to read them.

        await PodKeys.prime();
      } on Object catch (e) {
        if (mounted) {
          setState(() {
            _scanning = false;
            _error = '$e';
          });
        }
        return;
      }
    }

    // A few at a time, which is what the Pod answers best, and which lets the
    // map fill in as the photos come back rather than all at the end. What
    // is learnt about the user's own photos goes into the catalog, so the
    // next visit need not read them.

    final learnt = <String, PhotoMetadata>{};
    for (var start = 0; start < unknown.length; start += thumbnailConcurrency) {
      if (_disposed) break;

      final batch = unknown.skip(start).take(thumbnailConcurrency).toList();
      final results = await Future.wait(
        batch.map(ThumbnailCache.instance.metadata),
      );

      for (var i = 0; i < batch.length; i++) {
        final metadata = results[i];
        if (metadata == null) continue;
        final photo = batch[i];
        if (!photo.isShared) {
          learnt[photo.path] = metadata;
        }
        if (metadata.hasLocation) located[photo] = metadata;
      }

      if (_disposed || !mounted) break;
      setState(() {
        _read = alreadyRead + start + batch.length;
        _places = _group(located);
      });
    }

    if (learnt.isNotEmpty) {
      unawaited(
        MediaCatalog.setMetadata(learnt).catchError(
          (Object e) => debugPrint('PhotoPod: could not record places: $e'),
        ),
      );
    }

    if (_disposed || !mounted) return;
    setState(() {
      _scanning = false;
      _scannedAt = index.scannedAt;
    });
    _fit();
  }

  /// Bring every marker into view, once, when the first ones arrive.

  void _fit() {
    if (_fitted || _shown.isEmpty) return;
    _fitted = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _map.fitCamera(
        CameraFit.coordinates(
          coordinates: _shown.map((place) => place.point).toList(),
          padding: const EdgeInsets.all(56),
          maxZoom: 15,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final index = context.watch<MediaIndex>();
    context.watch<MediaFilter>();

    return Column(
      children: [
        _buildStatusBar(context, index),
        const FilterBar(),
        const Divider(height: 1),
        Expanded(child: _buildMap(context, index)),
      ],
    );
  }

  Widget _buildStatusBar(BuildContext context, MediaIndex index) {
    final photos = _shown.fold(0, (sum, place) => sum + place.items.length);
    final busy = _scanning || index.isLoading;
    final source = _source;

    final summary = busy
        ? 'Reading your photos...  $_read of $_toRead'
        : photos == 0
        ? 'No photos with a location yet'
        : '${formatCount(photos)} ${photos == 1 ? 'photo' : 'photos'} in '
              '${formatCount(_shown.length)} '
              '${_shown.length == 1 ? 'place' : 'places'}';
    final theme = Theme.of(context);

    // Headed like the other sections: its icon, its name, then the count.

    final title = Row(
      children: [
        Icon(
          LibrarySection.maps.icon,
          size: 20,
          color: theme.colorScheme.primary,
        ),
        const Gap(8),
        Text(LibrarySection.maps.label, style: theme.textTheme.titleSmall),
        const Gap(8),
        if (busy)
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        Expanded(
          child: Text(
            summary,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ),
      ],
    );

    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TipIconButton(
          icon: const Icon(Icons.fit_screen_outlined),
          label: 'Show every place',
          tooltip: '''

          **Show every place**

          Zoom the map out, or in, so every place with photos is in view.

          ''',
          onPressed: _shown.isEmpty
              ? null
              : () {
                  _fitted = false;
                  _fit();
                },
        ),
        TipIconButton(
          icon: const Icon(Icons.layers_outlined),
          label: 'Map Settings',
          tooltip: '''

          **Map Settings**

          Choose which map is drawn under your photos.

          ''',
          onPressed: source == null
              ? null
              : () => showMapSettingsDialog(
                  context,
                  current: source,
                  onChanged: _setSource,
                ),
        ),
        TipIconButton(
          icon: const Icon(Icons.refresh),
          label: 'Read the album again',
          tooltip: '''

          **Read the album again**

          Read your album from your Pod afresh, and the places its photos
          were taken.

          ''',
          onPressed: busy
              ? null
              : () async {
                  await index.refresh(force: true);
                  if (mounted) await _readLocations(force: true);
                },
        ),
      ],
    );

    // As in the other sections, the buttons share the line on a wide window
    // and go beneath the title on a narrow one.

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth >= wideHeaderWidth
            ? Row(
                children: [
                  Expanded(child: title),
                  buttons,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title,
                  Align(alignment: Alignment.centerRight, child: buttons),
                ],
              ),
      ),
    );
  }

  void _setSource(MapSource source) {
    setState(() => _source = source);
    source.save();
  }

  Widget _buildMap(BuildContext context, MediaIndex index) {
    final error = _error ?? index.error;
    if (error != null && _places.isEmpty) {
      return _buildMessage(
        context,
        icon: Icons.cloud_off,
        title: 'Could not read your album',
        message: error,
      );
    }

    // The map is always shown, even with nothing on it, so that the section
    // looks like what it is. Why it is empty is said in a notice over the
    // map rather than in place of it.

    final source = _source;
    final empty = _shown.isEmpty && !_scanning && !index.isLoading;
    final emptyMessage = _places.isNotEmpty
        ? 'None of the photos on the map match '
              '"${context.read<MediaFilter>().text.trim()}".'
        : index.photos.isEmpty
        ? 'Nothing to map yet. Add photos to your album and any that were '
              'taken with location services switched on will appear here.'
        : 'None of the photos currently in your album carry GPS '
              'coordinates. A camera only writes them when location services '
              'are switched on, and some applications (WhatsApp and Signal, '
              'for example) strip them out when a photo is exported or '
              'shared.';

    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: const MapOptions(
            initialCenter: LatLng(-35.2809, 149.13),
            initialZoom: 3,
            minZoom: 2,
            maxZoom: 18,
          ),
          children: [
            // Keyed on the provider so that tiles already drawn from the
            // previous one are dropped rather than left under the new ones.

            if (source != null)
              TileLayer(
                key: ValueKey(source),
                urlTemplate: source.urlTemplate,
                subdomains: source.subdomains,
                userAgentPackageName: 'au.solidcommunity.photopod',
                maxNativeZoom: source.maxNativeZoom,
              ),
            MarkerLayer(
              markers: [
                for (final place in _shown)
                  Marker(
                    point: place.point,
                    width: 54,
                    height: 54,
                    alignment: Alignment.center,
                    child: _PlaceMarker(
                      place: place,
                      onTap: () => _open(context, place),
                    ),
                  ),
              ],
            ),
            if (source != null)
              SimpleAttributionLayer(
                backgroundColor: Theme.of(context).colorScheme.surface,
                builder: (context) => Text(source.attribution),
              ),
          ],
        ),
        if (empty || index.isTruncated)
          Positioned(
            left: 12,
            top: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (empty)
                  _Notice(
                    icon: Icons.location_off_outlined,
                    text: emptyMessage,
                  ),
                if (empty && index.isTruncated) const Gap(8),
                if (index.isTruncated)
                  const _Notice(
                    text:
                        'Only the first $maxScannedFolders folders were read, '
                        'so some places may be missing.',
                  ),
              ],
            ),
          ),
      ],
    );
  }

  // Tapping a marker opens the photo taken there, or asks which one when
  // several share the spot.

  Future<void> _open(BuildContext context, _Place place) async {
    if (place.items.length == 1) {
      await showPreviewDialog(context, place.items.first);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => _PlaceDialog(place: place),
    );
  }

  Widget _buildMessage(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String message,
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
            constraints: const BoxConstraints(maxWidth: 460),
            child: Text(message, textAlign: TextAlign.center),
          ),
        ],
      ),
    ),
  );

  // Photos taken within about eleven metres of each other share a marker,
  // which is what keeps a whole afternoon in one garden from turning into a
  // pile of overlapping pins.

  static List<_Place> _group(Map<MediaItem, PhotoMetadata> located) {
    final groups = <String, List<MediaItem>>{};
    final points = <String, LatLng>{};

    for (final entry in located.entries) {
      final latitude = entry.value.latitude!;
      final longitude = entry.value.longitude!;
      final key =
          '${latitude.toStringAsFixed(_clusterPrecision)},'
          '${longitude.toStringAsFixed(_clusterPrecision)}';

      groups.putIfAbsent(key, () => <MediaItem>[]).add(entry.key);
      points[key] ??= LatLng(latitude, longitude);
    }

    return [
      for (final key in groups.keys)
        _Place(point: points[key]!, items: groups[key]!),
    ];
  }
}
