/// Naming the places the selected photos were taken, from their GPS.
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

/// How long to wait between lookups, since Nominatim asks for no more than
/// one request a second.

const Duration placeLookupInterval = Duration(milliseconds: 1100);

/// How many photos are named before what has been found is saved, so that a
/// long run stopped part way keeps what it had done.

const int placesSavedEvery = 10;

/// How many lookups in a row may fail before giving up, which is most likely
/// because the geocoder cannot be reached at all.

const int placeFailuresAllowed = 3;

/// **Name Places** in the toolbar: give each selected photo that carries GPS
/// coordinates, and has no place yet, the name of the suburb or town it was
/// taken in, as **Name this place** in Get Info does for one.
///
/// The coordinates go to [geocoderName], one photo a second as it asks, so a
/// large selection takes a while. It runs in the background, with a card
/// over the photos saying how far it has got. Photos taken within about a
/// hundred metres of one already looked up are given the same name without
/// asking again. The names are saved with the photos, and so travel with
/// them to anyone they are shared with.

extension MediaBrowserPlaces on MediaBrowserState {
  /// Ask naming places to stop once the photo being looked up now is done,
  /// for the Cancel on its progress card.

  void _stopNamingPlaces() {
    if (MediaBrowserState._placesProgress.value == null) return;
    MediaBrowserState._placesCancelled = true;
    MediaBrowserState._placesProgress.value = 'Stopping...';
  }

  Future<void> _namePlaces(BuildContext context, List<MediaItem> items) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (MediaBrowserState._placesProgress.value != null) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text(
            'Places are already being named. Ask again once that is done.',
          ),
        ),
      );
      return;
    }

    final photos = [
      for (final item in items)
        if (item.isPhoto &&
            !item.isShared &&
            MediaCatalog.placeOf(item.path) == null)
          item,
    ];
    if (photos.isEmpty) {
      await showErrorDialog(
        context,
        'No photos to name',
        'Places are named for your own photos that have none yet. Select '
            'one or more of them.',
      );
      return;
    }

    final count = photos.length == 1
        ? 'the selected photo'
        : 'each of the ${photos.length} selected photos';
    final go = await showConfirmDialog(
      context,
      title: 'Name places',
      message:
          'Ask $geocoderName for the name of the suburb or town where '
          '$count was taken, from the location the photo carries. Only the '
          'coordinates are sent, about one photo a second, and photos without '
          'a location are passed over. The names are saved with the photos, '
          'and go with them to anyone they are shared with.',
      confirmLabel: 'Name places',
      destructive: false,
    );
    if (!go || !context.mounted) return;

    MediaBrowserState._placesCancelled = false;
    MediaBrowserState._placesProgress.value = 'Naming places...';
    unawaited(_namePlacesInBackground(photos, messenger));
  }

  Future<void> _namePlacesInBackground(
    List<MediaItem> photos,
    ScaffoldMessengerState? messenger,
  ) async {
    final progress = MediaBrowserState._placesProgress;
    final pending = <String, PhotoPlace>{};
    final nearby = <String, PhotoPlace?>{};
    var named = 0;
    var noLocation = 0;
    var noName = 0;
    var failures = 0;
    var stopped = false;
    String? problem;
    DateTime? lastAsked;

    Future<void> save() async {
      if (pending.isEmpty) return;
      final batch = Map.of(pending);
      pending.clear();
      await MediaCatalog.setPlaces(batch);
      named += batch.length;
    }

    try {
      for (final (i, item) in photos.indexed) {
        if (MediaBrowserState._placesCancelled) {
          stopped = true;
          break;
        }
        progress.value = 'Naming places: $i of ${photos.length}...';

        final metadata =
            MediaCatalog.metadataOf(item.path) ??
            await ThumbnailCache.instance.metadata(item);
        final latitude = metadata?.latitude;
        final longitude = metadata?.longitude;
        if (latitude == null || longitude == null) {
          noLocation++;
          continue;
        }

        // Three decimal places is about a hundred metres, well within the
        // suburb a name is asked for.

        final key =
            '${latitude.toStringAsFixed(3)},${longitude.toStringAsFixed(3)}';
        final PhotoPlace? found;
        if (nearby.containsKey(key)) {
          found = nearby[key];
        } else {
          final since = lastAsked == null
              ? placeLookupInterval
              : DateTime.now().difference(lastAsked);
          if (since < placeLookupInterval) {
            await Future<void>.delayed(placeLookupInterval - since);
          }

          // Cancel may have been pressed while waiting for a turn.

          if (MediaBrowserState._placesCancelled) {
            stopped = true;
            break;
          }
          try {
            found = await reverseGeocode(latitude, longitude);
            failures = 0;
          } on Object catch (e) {
            problem = '$e';
            if (++failures >= placeFailuresAllowed) break;
            continue;
          } finally {
            lastAsked = DateTime.now();
          }
          nearby[key] = found;
        }
        if (found == null) {
          noName++;
          continue;
        }

        // Each photo keeps its own point, under the name of the place.

        pending[item.path] = PhotoPlace(
          found.name,
          latitude: latitude,
          longitude: longitude,
          source: found.source,
        );
        if (pending.length >= placesSavedEvery) await save();
      }
      await save();
    } on Object catch (e) {
      problem = '$e';
    } finally {
      progress.value = null;
      MediaBrowserState._placesCancelled = false;
    }

    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          _placesNamedMessage(
            named: named,
            noLocation: noLocation,
            noName: noName,
            problem: problem,
            stopped: stopped,
          ),
        ),
      ),
    );
  }

  /// What to say once places have been named, such as `Named the places of
  /// 12 photos. 3 carry no location.`

  static String _placesNamedMessage({
    required int named,
    required int noLocation,
    required int noName,
    String? problem,
    bool stopped = false,
  }) {
    String photos(int n) => n == 1 ? '1 photo' : '$n photos';
    return [
      if (stopped) 'Stopped naming places.',
      if (named > 0)
        'Named the ${named == 1 ? 'place' : 'places'} of ${photos(named)}.'
      else
        'No places were named.',
      if (noLocation > 0)
        '${photos(noLocation)} ${noLocation == 1 ? 'carries' : 'carry'} no '
            'location.',
      if (noName > 0)
        '$geocoderName has no name for where '
            '${photos(noName)} ${noName == 1 ? 'was' : 'were'} taken.',
      ?problem,
    ].join(' ');
  }
}
