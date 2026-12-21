/// The details shown in, and copied from, the info dialogue.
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

import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';

import 'package:photopod/constants/media.dart';
import 'package:photopod/models/albums.dart';
import 'package:photopod/models/media_item.dart';
import 'package:photopod/models/photo_metadata.dart';
import 'package:photopod/services/device_store.dart' show DeviceFiles;
import 'package:photopod/services/shared_with_me.dart' show webIdLabel;
import 'package:photopod/utils/formatting.dart';

/// What the Solid server says about [item], and the [albums] it is in, as
/// label and value pairs.

List<(String, String)> podDetails(MediaItem item, Albums albums) {
  final inAlbums = [
    for (final name in albums.names)
      if (albums.contains(name, item)) name,
  ];

  if (item.isShared) {
    return [
      ('Kind', kindLabel(item)),
      ('Shared by', '${webIdLabel(item.sharedBy!)} (${item.sharedBy})'),
      (
        'Storage',
        item.isEncrypted
            ? 'Encrypted, with the key shared with you'
            : 'Plain, unencrypted resource',
      ),
      ('Address', item.url),
    ];
  }

  return [
    ('Kind', kindLabel(item)),
    ('Albums', inAlbums.isEmpty ? 'None' : inAlbums.join(', ')),
    if (item.size != null) ('Size', formatBytes(item.size)),
    ('Modified', formatDateTime(item.modified)),
    (
      'Storage',
      item.isOnDevice
          ? DeviceFiles.inBrowser
                ? 'Kept in this browser only, and lost if its site data is '
                      'cleared'
                : 'Kept on this device only, in PhotoPod\'s own folder'
          : item.isEncrypted
          ? 'Encrypted with your security key'
          : 'Plain, unencrypted resource',
    ),
    if (!item.isOnDevice) ('Address', item.url),
  ];
}

/// A heading with [title] and a row for each of [rows].

List<Widget> infoSection(
  BuildContext context,
  String title,
  List<(String, String)> rows,
) => [
  Text(title, style: Theme.of(context).textTheme.labelLarge),
  const Gap(8),
  for (final row in rows) InfoRow(label: row.$1, value: row.$2),
  const Gap(4),
];

/// What the photo [item] says about itself, from its [metadata], or that it
/// is still [reading] it.
///
/// Videos carry no EXIF block that PhotoPod can read without decoding the
/// whole file, so they get nothing here rather than an empty heading.

List<Widget> photoSection(
  BuildContext context,
  MediaItem item,
  PhotoMetadata? metadata, {
  required bool reading,
}) {
  if (!item.isPhoto) return const [];

  if (reading) {
    return [
      const Gap(20),
      Row(
        children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const Gap(12),
          Text(
            'Reading the photo...',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    ];
  }

  if (metadata == null || metadata.isEmpty) {
    return [
      const Gap(20),
      Text(
        'This photo carries no camera or location information.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
  }

  final rows = <(String, String)>[
    if (metadata.width != null && metadata.height != null)
      ('Dimensions', formatDimensions(metadata)),
    if (metadata.taken != null) ('Taken', formatDateTime(metadata.taken)),
    if (metadata.camera != null) ('Camera', metadata.camera!),
    if (metadata.lens != null) ('Lens', metadata.lens!),
    if (metadata.exposure != null) ('Exposure', metadata.exposure!),
    if (metadata.coordinates != null) ('Location', metadata.coordinates!),
    if (metadata.altitude != null)
      ('Altitude', '${metadata.altitude!.round()} m'),
  ];

  return infoSection(context, 'In the photo', rows);
}

/// The width and height of a photo, and its megapixels when there are any
/// to speak of.

String formatDimensions(PhotoMetadata metadata) {
  final width = metadata.width!;
  final height = metadata.height!;
  final megapixels = width * height / 1000000;
  return megapixels >= 0.1
      ? '$width × $height  (${megapixels.toStringAsFixed(1)} MP)'
      : '$width × $height';
}

/// The kind of [item], as "JPG photo".

String kindLabel(MediaItem item) {
  final extension = extensionOf(item.name).toUpperCase();
  final noun = item.kind?.noun ?? 'file';
  return extension.isEmpty ? noun : '$extension $noun';
}

/// One label and its value, which may be selected and copied.

class InfoRow extends StatelessWidget {
  const InfoRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.outline,
            ),
          ),
        ),
        Expanded(
          child: SelectableText(
            value,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    ),
  );
}
