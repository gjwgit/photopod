/// Ask where photos and videos being added should go.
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

import 'package:photopod/dialogs/message_dialog.dart'
    show messageDialogConstraints;
import 'package:photopod/services/device_store.dart' show DeviceFiles;

/// Ask whether [subject], the photos and videos being added, should go to
/// the Pod or be kept on this device, or in a browser, in this browser.
/// Returns true for this device, false for the Pod, and null when the user
/// cancels.

Future<bool?> showDestinationDialog(BuildContext context, String subject) {
  final here = DeviceFiles.inBrowser ? 'this browser' : 'this device';
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      constraints: messageDialogConstraints,
      title: Text('Add to your Pod or $here?'),
      content: Text(
        'Add $subject to your Pod, where they are encrypted, can be shared, '
        'and can be looked at by an analyser to find the people in them '
        'and tag them, or keep them in $here only.\n\n'
        'They can be moved between the two later, with Move to Pod or Move '
        'to this device in the More menu.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(
            DeviceFiles.inBrowser ? Icons.web : Icons.phone_android,
          ),
          label: const Text(
            DeviceFiles.inBrowser ? 'This browser' : 'This device',
          ),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(false),
          icon: const Icon(Icons.cloud_upload_outlined),
          label: const Text('Your Pod'),
        ),
      ],
    ),
  );
}
