/// Grant other WebIDs access to photos, videos and albums.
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

import 'package:material_ui/material_ui.dart';
import 'package:solidpod/solidpod.dart' show KeyManager, getWebId;
import 'package:solidui/solidui.dart'
    show GrantPermissionUi, getKeyFromUserIfRequired;

import 'package:photopod/constants/app.dart';
import 'package:photopod/dialogs/message_dialog.dart';
import 'package:photopod/models/media_item.dart';
import 'package:photopod/services/media_names.dart' show isRandomStoredName;
import 'package:photopod/services/pod_keys.dart';
import 'package:photopod/services/pod_media_ops.dart';
import 'package:photopod/widgets/tip_icon_button.dart';

/// Share [items] with other Solid users.
///
/// Sharing is Solid's own mechanism rather than anything PhotoPod invents:
/// the dialogue hosts SolidUI's grant permission view, the same one NotePod
/// uses, which writes the access control list for each resource and can send
/// the recipient a notification. Items are addressed by their full resource
/// URL, so a photo shared from PhotoPod can be opened by any Solid client.
///
/// A permission applies to a resource either as a file or as a container, so
/// a selection that mixes the two is reported rather than half shared.

Future<void> showShareDialog(
  BuildContext context,
  List<MediaItem> items,
) async {
  if (items.isEmpty) return;

  final folders = items.where((item) => item.isFolder).length;
  if (folders != 0 && folders != items.length) {
    await showErrorDialog(
      context,
      'Cannot share this selection',
      'Files and folders are shared separately on a Solid Pod. Please select '
          'either files or folders, and share them in two steps.',
    );
    return;
  }

  final webId = await _ownerWebId(context);
  if (webId == null || !context.mounted) return;

  final isFile = folders == 0;
  final noun = isFile ? 'file' : 'folder';

  // A file written before names were kept inside files is given its name
  // now, so that the people it is shared with see that rather than the
  // random name it is stored under.

  if (isFile) {
    await _ensureNamesInside(context, items);
    if (!context.mounted) return;
  }

  await showDialog<void>(
    context: context,
    builder: (context) => _ShareDialog(
      title: items.length == 1
          ? 'Share $noun "${items.first.name}"'
          : 'Share ${items.length} ${noun}s',
      ownerWebId: webId,
      isFile: isFile,
      resourceUrls: [for (final item in items) item.url],
      displayName: items.length == 1 ? items.first.name : null,
    ),
  );
}

/// Share the album called [albumName], holding [itemCount] photos and
/// videos, with other Solid users.
///
/// What the dialogue shares is the album file at [albumFileUrl], so the album
/// file's access list is the one record of who the album is shared with.
/// Once the dialogue closes the caller brings the photos and videos in the
/// album into line with it — see `AlbumSharing` — which is also what keeps
/// anything added to the album later shared, and what takes a photo back
/// from a recipient only when no other shared album still holds it.

Future<void> showAlbumShareDialog(
  BuildContext context, {
  required String albumName,
  required String albumFileUrl,
  required int itemCount,
}) async {
  final webId = await _ownerWebId(context);
  if (webId == null || !context.mounted) return;

  final what = itemCount == 1
      ? 'the one photo or video in it'
      : 'all $itemCount photos and videos in it';

  await showDialog<void>(
    context: context,
    builder: (context) => _ShareDialog(
      title: 'Share album "$albumName"',
      ownerWebId: webId,
      isFile: true,
      resourceUrls: [albumFileUrl],
      displayName: 'the album "$albumName"',
      titles: {albumFileUrl: 'Album: $albumName'},
      note:
          'Sharing "$albumName" also shares ${itemCount == 0 ? 'every photo '
                    'and video you put into it' : what}, including anything '
          'added later. Removing someone here takes the photos away from '
          'them too, except those still in another album shared with them '
          'or shared with them directly.\n\n'
          'The photos themselves are shared, or unshared, once you press '
          'Done. Until then those you add here see the album but cannot '
          'open its photos.',
      doneLabel: 'Done',
    ),
  );
}

/// The logged-in user's WebID, or null, after telling the user why, when
/// there is none to share as.

Future<String?> _ownerWebId(BuildContext context) async {
  final String? webId;
  try {
    webId = await getWebId();
  } on Object catch (e) {
    if (context.mounted) {
      await showErrorDialog(
        context,
        'Cannot share',
        'Your WebID could not be read from the Pod.\n\n$e',
      );
    }
    return null;
  }

  if (webId == null && context.mounted) {
    await showErrorDialog(
      context,
      'Cannot share',
      'You need to be logged in to your Pod before sharing.',
    );
  }
  return webId;
}

class _ShareDialog extends StatelessWidget {
  const _ShareDialog({
    required this.title,
    required this.ownerWebId,
    required this.isFile,
    required this.resourceUrls,
    this.displayName,
    this.titles,
    this.note,
    this.doneLabel,
  });

  final String title;
  final String ownerWebId;
  final bool isFile;
  final List<String> resourceUrls;

  /// The name the recipient's notification uses for what was shared.

  final String? displayName;

  /// Friendly names for [resourceUrls], shown in place of the bare URLs.

  final Map<String, String>? titles;

  /// A line of explanation shown above the permission view.

  final String? note;

  /// The label of a button at the foot of the dialogue that closes it, for
  /// where closing it is what finishes the sharing, as for an album, whose
  /// photos are shared only once the dialogue is closed.

  final String? doneLabel;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final theme = Theme.of(context);

    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 900,
          maxHeight: size.height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title, style: theme.textTheme.titleMedium),
                  ),
                  TipIconButton(
                    icon: const Icon(Icons.close),
                    label: 'Close',
                    tooltip: '''

                    **Close**

                    Close this window.

                    ''',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            if (note != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(note!, style: theme.textTheme.bodySmall),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: GrantPermissionUi(
                showAppBar: false,
                isFile: isFile,
                ownerWebId: ownerWebId,
                resourceNames: resourceUrls,
                resourceDisplayName: displayName,
                titleData: titles,
                inviteConfig: inviteOthersConfig,
              ),
            ),
            if (doneLabel != null) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(doneLabel!),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// Write the name into each of the user's own [items] that lacks one. This
// needs the security key, and any file that cannot be dealt with is shared
// as it is: its recipients then see the random name, which is no reason to
// refuse to share it.

Future<void> _ensureNamesInside(
  BuildContext context,
  List<MediaItem> items,
) async {
  final own = [
    for (final item in items)
      if (!item.isShared &&
          item.isEncrypted &&
          isRandomStoredName(item.rawName))
        item,
  ];
  if (own.isEmpty) return;

  await getKeyFromUserIfRequired(
    context,
    const Text('Please enter your security key to share your files'),
  );
  if (!await KeyManager.hasSecurityKey() || !context.mounted) return;
  await PodKeys.prime();
  if (!context.mounted) return;

  await showWorking(context, 'Preparing to share...', () async {
    for (final item in own) {
      try {
        await PodMediaOps.ensureNameInside(item.path);
      } on Object catch (e) {
        debugPrint('PhotoPod: could not name ${item.path} inside: $e');
      }
    }
  });
}
