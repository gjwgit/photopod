/// Where a photo was taken: shown, typed in and looked up.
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
/// Authors: Graham Williams

library;

import 'package:gap/gap.dart';
import 'package:markdown_tooltip/markdown_tooltip.dart';
import 'package:material_ui/material_ui.dart';

import 'package:photopod/models/catalog_entry.dart';
import 'package:photopod/services/geocoder.dart';
import 'package:photopod/widgets/tip_icon_button.dart';

/// Looks up the places a name could mean; see [geocode].

typedef PlaceLookup = Future<List<PhotoPlace>> Function(String text);

/// Names the place at a point; see [reverseGeocode].

typedef PlaceNaming =
    Future<PhotoPlace?> Function(double latitude, double longitude);

/// The place a photo was taken, with a field to type another.
///
/// What is typed is looked up when the user presses Enter or the search
/// button, never while they type, and the places found are offered to choose
/// from, since a name such as `Richmond` means many places. Coordinates
/// typed as `latitude, longitude` are taken as they stand.
///
/// A photo that carries its own coordinates but has no place yet offers to
/// name where it was taken, looked up only when the user asks, since it sends
/// the photo's coordinates to the geocoder. The name is kept with the photo,
/// and so travels with it to whoever it is shared with, rather than each of
/// them looking it up again.

class PlaceEditor extends StatefulWidget {
  const PlaceEditor({
    super.key,
    required this.place,
    required this.onChanged,
    this.photoLocation,
    this.photoPoint,
    this.lookup = _geocode,
    this.naming = reverseGeocode,
  });

  /// The place the user gave, if any.

  final PhotoPlace? place;

  /// Where the photo itself says it was taken, if it does, which the place
  /// the user gives stands in for.

  final String? photoLocation;

  /// The same as [photoLocation], as numbers, for naming the place.

  final (double, double)? photoPoint;

  /// Called with the place chosen, or null when it is taken away.

  final ValueChanged<PhotoPlace?> onChanged;

  final PlaceLookup lookup;

  final PlaceNaming naming;

  static Future<List<PhotoPlace>> _geocode(String text) => geocode(text);

  @override
  State<PlaceEditor> createState() => _PlaceEditorState();
}

class _PlaceEditorState extends State<PlaceEditor> {
  final TextEditingController _field = TextEditingController();
  List<PhotoPlace> _found = const [];
  bool _searching = false;
  String? _problem;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  // Name the place the photo says it was taken, and keep that as its place.

  Future<void> _name() async {
    final point = widget.photoPoint;
    if (point == null || _searching) return;
    setState(() {
      _searching = true;
      _problem = null;
      _found = const [];
    });
    try {
      final place = await widget.naming(point.$1, point.$2);
      if (!mounted) return;
      if (place == null) {
        setState(() => _problem = '$geocoderName has no name for this place');
        return;
      }
      _choose(place);
    } on Object catch (e) {
      if (mounted) setState(() => _problem = '$e');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _search() async {
    final text = _field.text.trim();
    if (text.isEmpty || _searching) return;
    setState(() {
      _searching = true;
      _problem = null;
      _found = const [];
    });
    try {
      final found = await widget.lookup(text);
      if (!mounted) return;

      // Coordinates need no choosing between.

      if (found.length == 1 && placeFromCoordinates(text) != null) {
        _choose(found.single);
        return;
      }
      setState(() {
        _found = found;
        if (found.isEmpty) _problem = 'No place called "$text" was found';
      });
    } on Object catch (e) {
      if (mounted) setState(() => _problem = '$e');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _choose(PhotoPlace place) {
    setState(() {
      _found = const [];
      _problem = null;
      _field.clear();
    });
    widget.onChanged(place);
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final small = Theme.of(context).textTheme.bodySmall;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (place != null)
          Row(
            children: [
              const Icon(Icons.place_outlined, size: 20),
              const Gap(8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(place.name),
                    Text(_coordinates(place), style: small),
                  ],
                ),
              ),
              TipIconButton(
                icon: const Icon(Icons.close, size: 18),
                label: 'Forget this place',
                tooltip: '''

                **Forget this place**

                Take away the place given here, so the place the photo itself
                records, if any, is used again.

                ''',
                onPressed: () => widget.onChanged(null),
              ),
            ],
          )
        else if (widget.photoLocation != null) ...[
          Text(
            'The photo says it was taken at ${widget.photoLocation}. A place '
            'given here is used in its stead.',
            style: small,
          ),
          if (widget.photoPoint != null)
            Align(
              alignment: Alignment.centerLeft,
              child: MarkdownTooltip(
                message:
                    '''

                **Name this place**

                Ask $geocoderName for the name of the suburb or town at the
                coordinates the photo carries, and keep it as the photo's
                place. Only the coordinates are sent. The name is saved with
                the photo, so it travels to anyone the photo is shared with.

                ''',
                child: TextButton.icon(
                  icon: const Icon(Icons.travel_explore, size: 18),
                  label: const Text('Name this place'),
                  onPressed: _searching ? null : _name,
                ),
              ),
            ),
        ],
        const Gap(8),
        TextField(
          controller: _field,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            isDense: true,
            border: const OutlineInputBorder(),
            prefixIcon: const Icon(Icons.add_location_alt_outlined),
            hintText: place == null ? 'Add a place' : 'Change the place',
            helperText:
                'A place name, looked up with $geocoderName, or latitude, '
                'longitude',
            errorText: _problem,
            errorMaxLines: 3,
            suffixIcon: _searching
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : TipIconButton(
                    icon: const Icon(Icons.search),
                    label: 'Look up this place',
                    tooltip: '''

                    **Look up this place**

                    Search for the place typed here, then pick the right one from
                    the list.

                    ''',
                    onPressed: _search,
                  ),
          ),
        ),
        for (final found in _found)
          ListTile(
            dense: true,
            leading: const Icon(Icons.place_outlined),
            title: Text(found.name),
            subtitle: Text(_coordinates(found)),
            onTap: () => _choose(found),
          ),
      ],
    );
  }

  static String _coordinates(PhotoPlace place) =>
      '${place.latitude.toStringAsFixed(5)}, '
      '${place.longitude.toStringAsFixed(5)}';
}
