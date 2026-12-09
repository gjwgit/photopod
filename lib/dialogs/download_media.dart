/// Save the originals of photos and videos from the Pod onto this device.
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
/// Authors: Tony Chen

library;

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solidpod/solidpod.dart' show KeyManager;
import 'package:solidui/solidui.dart' show getKeyFromUserIfRequired;

import 'package:photopod/constants/media.dart';
import 'package:photopod/dialogs/message_dialog.dart';
import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/media_envelope.dart' show MediaContent;
import 'package:photopod/services/pod_keys.dart';
import 'package:photopod/services/pod_media_service.dart';
import 'package:photopod/utils/resource_name.dart' show safeFileName;

/// Make sure the security key is to hand when any of [items] is encrypted,
/// asking for it with [prompt] if need be. Returns false when the user did
/// not give it, and nothing can be read.

Future<bool> unlockToRead(
  BuildContext context,
  List<MediaItem> items,
  String prompt,
) async {
  if (!items.any((item) => item.isEncrypted)) return true;
  await getKeyFromUserIfRequired(context, Text(prompt));
  if (!await KeyManager.hasSecurityKey()) return false;
  await PodKeys.prime();
  return true;
}

/// The name the original of [item] goes out under, as read into [media].
///
/// That is the name the user knows it by, never the random one it is stored
/// under. A shared file carries its owner's name inside it, which may not
/// have been learnt when the list was drawn, and it is made safe for this
/// device's file system since it was written somewhere else.

String knownNameOf(MediaItem item, MediaContent media) =>
    item.isShared && media.name != null ? safeFileName(media.name!) : item.name;

/// Download the original of each of [items], asking where to save each one.
///
/// This is the one place PhotoPod fetches a photo at full size: the grid and
/// the preview show the smaller renditions kept beside it. Each file is
/// fetched and decrypted first, behind a progress dialogue, and then the save
/// dialogue offers its own name. Cancelling a save stops the rest. Folders
/// are passed over.

Future<void> downloadMedia(BuildContext context, List<MediaItem> items) async {
  final files = items.where((item) => !item.isFolder).toList();
  if (files.isEmpty) return;

  if (!await unlockToRead(
    context,
    files,
    'Please enter your security key to download your files',
  )) {
    return;
  }

  for (final item in files) {
    if (!context.mounted) return;
    try {
      final media = await showWorking(
        context,
        'Downloading "${item.name}"...',
        () => PodMediaService.readMedia(item),
      );

      final name = knownNameOf(item, media);
      final saved = await FilePicker.saveFile(
        fileName: name,
        bytes: media.bytes,
        mimeType: contentTypeOf(name),
        dialogTitle: 'Save "$name"',
      );

      // The browser saves a download without saying where, so on the web
      // there is no cancelled save to stop at.

      if (saved == null && !kIsWeb) return;
    } on Object catch (e) {
      if (context.mounted) {
        await showErrorDialog(
          context,
          'Could not download "${item.name}"',
          '$e',
        );
      }
      return;
    }
  }
}
