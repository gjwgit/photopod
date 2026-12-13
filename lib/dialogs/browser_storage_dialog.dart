/// Warn that photos kept in a browser can be lost.
///
// Time-stamp: <Saturday 2026-12-13 13:00:00 +1100 Graham Williams>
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

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:photopod/dialogs/message_dialog.dart'
    show messageDialogConstraints;
import 'package:photopod/services/device_store.dart' show DeviceFiles;

// The preference that records the user has been told photos kept in a
// browser can be lost; see [warnOfBrowserStorage].

const String _warnedOfBrowserKey = 'warnedOfBrowserStorage';

/// The first time photos are to be kept in a browser rather than in a Pod,
/// say that the browser can delete them: when its site data is cleared, on
/// its own when the disk runs short, and in Safari after a week without a
/// visit. Returns whether to go ahead. The user is told once, remembered
/// in the browser's own preferences, so that clearing the site's data,
/// which takes the photos with it, also brings the warning back.

Future<bool> warnOfBrowserStorage(BuildContext context) async {
  if (!DeviceFiles.inBrowser) return true;
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(_warnedOfBrowserKey) ?? false) return true;
  if (!context.mounted) return false;

  final keep = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      constraints: messageDialogConstraints,
      icon: Icon(
        Icons.warning_amber_rounded,
        color: Theme.of(context).colorScheme.error,
      ),
      title: const Text('Photos kept in this browser can be lost'),
      content: const SingleChildScrollView(
        child: Text(
          'Without a Pod, PhotoPod keeps your photos and videos in this '
          'browser\'s own storage, on this computer only. The browser can '
          'delete them:\n\n'
          '•  when you clear its browsing or site data, or a clean-up tool '
          'does;\n'
          '•  on its own, when the disk is running short of space;\n'
          '•  in Safari, after 7 days without a visit to PhotoPod, unless '
          'it has been added to the Dock or Home Screen.\n\n'
          'To keep your photos permanently, log in to your Pod and move '
          'them into it, where they are kept safe, encrypted and private. '
          'Or install the PhotoPod app on your device, which keeps them in '
          'a folder of its own on the device rather than in the browser. '
          'Either way, keep the originals elsewhere until then.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Keep in this browser'),
        ),
      ],
    ),
  );
  if (keep != true) return false;
  await prefs.setBool(_warnedOfBrowserKey, true);
  return true;
}
