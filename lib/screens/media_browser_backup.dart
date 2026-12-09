/// Export the whole album to a folder on this device, and import one back.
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
/// Authors: Graham Williams

part of 'media_browser.dart';

/// Export and Import, from the Library's More menu. See media_backup.dart for
/// why an export is a folder rather than a single file.

extension MediaBrowserBackup on MediaBrowserState {
  /// Write every photo and video in the user's own album, at full size, into
  /// a new folder on this device, with a manifest of what PhotoPod knows
  /// about each. What others have shared with the user is theirs to keep,
  /// and is left out.

  Future<void> _export(BuildContext context) async {
    if (!backupSupported) return _backupUnsupported(context);
    if (await _needsSomewhere(context, 'export your album')) return;
    if (!context.mounted) return;

    final index = context.read<MediaIndex>();
    final favourites = context.read<Favourites>();
    final albums = context.read<Albums>();
    await index.refresh();
    if (!context.mounted) return;

    final items = [
      for (final item in index.items)
        if (!item.isFolder && !item.isShared) item,
    ];
    if (items.isEmpty) {
      await showErrorDialog(
        context,
        'Nothing to export',
        'Your album holds no photos or videos yet.',
      );
      return;
    }

    final parent = await _pickFolder(context, 'Choose where to put the export');
    if (parent == null || !context.mounted) return;
    final choice = await _askExportName(context, parent);
    if (choice == null || !context.mounted) return;
    final folder = BackupFolder.join(parent, choice.name);
    final people = context.read<People>();

    if (!await unlockToRead(
      context,
      items,
      'Please enter your security key to export your album',
    )) {
      return;
    }
    if (!context.mounted) return;

    final progress = ValueNotifier('Exporting...');
    var cancelled = false;
    final files = <String, CatalogEntry>{};
    final written = <String, String>{};
    final failed = <String, String>{};
    String? facesProblem;

    try {
      await showWorking(
        context,
        'Exporting...',
        title: 'Export',
        progress: progress,
        onCancel: () => cancelled = true,
        () async {
          await MediaCatalog.ensureLoaded();
          final taken = await BackupFolder.prepare(folder);
          taken
            ..add(backupManifestName)
            ..add(backupFacesName);

          for (var i = 0; i < items.length && !cancelled; i++) {
            final item = items[i];
            progress.value =
                'Exporting ${i + 1} of ${items.length}\n${item.name}';
            try {
              final media = await PodMediaService.readMedia(item);
              final fileName = uniqueFileName(knownNameOf(item, media), taken);
              await BackupFolder.write(
                folder,
                fileName,
                media.bytes,
                modified: item.date,
              );
              final entry =
                  MediaCatalog.entryOf(item.path) ??
                  CatalogEntry(item.path, name: item.name);
              files[fileName] = entry.copyWith(
                path: fileName,
                hash: entry.hash ?? await hashContent(media.bytes),
              );
              written[item.path] = fileName;
            } on Object catch (e) {
              failed[item.name] = '$e';
            }
          }

          // The manifest is written even after a Cancel, for the photos that
          // made it, so that what is in the folder can be imported as it is.

          progress.value = 'Saving what is known about each photo...';
          List<String> namesOf(Iterable<String> paths) => [
            for (final path in paths)
              if (written[path] != null) written[path]!,
          ];
          await BackupFolder.writeText(
            folder,
            backupManifestName,
            BackupManifest(
              files: files,
              albums: {
                for (final album in albums.names)
                  album: namesOf(albums.pathsOf(album)),
              },
              favourites: namesOf(favourites.paths),
              exported: DateTime.now(),
            ).encode(),
          );

          // The faces are a convenience on top of the photos, so a failure
          // to save them is reported rather than failing the export.

          if (choice.faces) {
            progress.value = 'Saving the faces found in the photos...';
            try {
              final json = await people.exportFaces(written);
              if (json != null) {
                await BackupFolder.writeText(folder, backupFacesName, json);
              }
            } on Object catch (e) {
              facesProblem = '$e';
            }
          }
        },
      );
    } on Object catch (e) {
      if (context.mounted) {
        await showErrorDialog(context, 'Could not export your album', '$e');
      }
      return;
    }
    if (!context.mounted) return;

    final count = _countOf(files.length);
    final stopped = cancelled && files.length + failed.length < items.length;
    await _showBackupReport(
      context,
      title: stopped ? 'Export stopped' : 'Export finished',
      message:
          '$count ${stopped
              ? 'of ${items.length} were'
              : files.length == 1
              ? 'was'
              : 'were'} '
          'exported, with their titles, places, tags, people, albums and '
          'hearts${choice.faces ? ', and the faces found in them' : ''}, '
          'to\n\n$folder\n\n'
          '${facesProblem == null ? '' : 'The faces could not be saved: '
                    '$facesProblem\n\n'}'
          'The folder is not encrypted${choice.faces ? ', and the faces in it '
                    'can be used to recognise the people in them' : ''}. '
          'Keep it somewhere safe.',
      failed: failed,
    );
  }

  /// Add every photo and video in a folder on this device, and the folders
  /// within it, to the album. When the folder is an export, with its
  /// manifest, what PhotoPod knew about each photo comes back with it: its
  /// title, place, tags and people, and the albums and hearts it was in.
  ///
  /// The files go up exactly as those dropped on the Library do, so one
  /// already in the Pod is offered as a duplicate rather than added twice.
  /// What the manifest says is then joined to whatever the Pod already
  /// knows, never put in its place.

  Future<void> _import(BuildContext context) async {
    if (!backupSupported) return _backupUnsupported(context);
    if (await _needsSomewhere(context, 'import photos and videos')) return;
    if (!context.mounted) return;

    final folder = await _pickFolder(context, 'Choose a folder to import');
    if (folder == null || !context.mounted) return;

    final List<BackupFile> found;
    final BackupManifest? manifest;
    String? faces;
    try {
      (found, manifest, faces) = await showWorking(
        context,
        'Looking in the folder...',
        () async {
          final text = await BackupFolder.readText(folder, backupManifestName);
          final manifest = text == null ? null : BackupManifest.decode(text);
          return (
            await BackupFolder.mediaIn(folder),
            manifest,
            manifest == null
                ? null
                : await BackupFolder.readText(folder, backupFacesName),
          );
        },
      );
    } on Object catch (e) {
      if (context.mounted) {
        await showErrorDialog(context, 'Could not read the folder', '$e');
      }
      return;
    }
    if (!context.mounted) return;

    // The faces found in the photos belong with the analysers, which work
    // only on what is in a Pod, so without one they are left behind.

    if (_loggedOut) faces = null;

    if (found.isEmpty) {
      await showErrorDialog(
        context,
        'Nothing to import',
        'There are no photos or videos PhotoPod can hold in\n\n$folder',
      );
      return;
    }

    final go = await showConfirmDialog(
      context,
      title: 'Import ${_countOf(found.length)}?',
      message:
          'Every photo and video in\n\n$folder\n\nand the folders within it '
          'will be added to your album, '
          '${_loggedOut ? 'kept on this device' : 'encrypted in your Pod'}. '
          '${manifest == null ? '' : 'It is a PhotoPod export, so their '
                    'titles, places, tags, people, albums and hearts'
                    '${faces == null ? '' : ', and the faces found in them,'} '
                    'will come back too. '}'
          'Any already in your album are offered to you as duplicates.',
      confirmLabel: 'Import',
      destructive: false,
    );
    if (!go || !context.mounted) return;

    await _upload(context, found);
    if (manifest == null || !context.mounted) return;

    try {
      final (photos, withFaces) = await showWorking(
        context,
        'Restoring titles, places, tags, people, albums and hearts...',
        () => _restore(context, manifest!, faces),
      );
      if (!context.mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'Restored what was known about ${_countOf(photos).toLowerCase()}'
            '${faces == null ? '' : ', and the faces in '
                      '${withFaces == 1 ? 'one' : withFaces} '
                      '${withFaces == 1 ? 'photo' : 'photos'}'}.',
          ),
        ),
      );
    } on Object catch (e) {
      if (context.mounted) {
        await showErrorDialog(
          context,
          'Could not restore everything known about the photos',
          '$e',
        );
      }
    }
  }

  // Join what [manifest] says to what the Pod now knows about each photo it
  // describes, found by its digest, put each back in its albums and under
  // its heart, and take in the [faces] found in them, when the export kept
  // them. Returns for how many photos, and for how many the faces.

  Future<(int, int)> _restore(
    BuildContext context,
    BackupManifest manifest,
    String? faces,
  ) async {
    final albums = context.read<Albums>();
    final favourites = context.read<Favourites>();
    final index = context.read<MediaIndex>();
    final people = context.read<People>();

    await MediaCatalog.ensureLoaded();
    final places = manifest.placesIn(MediaCatalog.entries);
    if (places.isEmpty) return (0, 0);

    await MediaCatalog.mergeAll({
      for (final MapEntry(key: name, value: path) in places.entries)
        path: manifest.files[name]!.copyWith(path: path),
    });

    List<String> pathsOf(Iterable<String> names) => [
      for (final name in names)
        if (places[name] != null) places[name]!,
    ];
    for (final MapEntry(key: album, value: names) in manifest.albums.entries) {
      final paths = pathsOf(names);
      if (paths.isEmpty) continue;
      if (!albums.exists(album) && !await albums.create(album)) continue;
      await albums.addPaths(album, paths);
    }
    await favourites.addPaths(pathsOf(manifest.favourites));

    final withFaces = faces == null
        ? 0
        : await people.importFaces(faces, places);

    index.invalidate();
    await reload();
    return (places.length, withFaces);
  }

  // Ask for a folder on this device, as a path the files in it can be read
  // and written by. Android's picker answers with a content:// address,
  // which is not a path, and the user is told so rather than left with an
  // export that fails on every file.

  Future<String?> _pickFolder(BuildContext context, String title) async {
    try {
      final uri = await FilePicker.pickDirectory(dialogTitle: title);
      if (uri == null) return null;
      if (uri.scheme == 'file') return uri.toFilePath();
      if (uri.scheme.isEmpty) return uri.path;
      if (context.mounted) {
        await showErrorDialog(
          context,
          'Folder not reachable',
          'PhotoPod cannot yet read and write that kind of folder on this '
              'device ($uri). Export and import work on the desktop app.',
        );
      }
      return null;
    } on Object catch (e) {
      if (context.mounted) {
        await showErrorDialog(
          context,
          'Could not open the folder picker',
          '$e',
        );
      }
      return null;
    }
  }

  // Ask what to call the folder the export goes into, inside [parent],
  // starting from a name for the date and time, and whether the faces found
  // in the photos go with them.

  Future<({String name, bool faces})?> _askExportName(
    BuildContext context,
    String parent,
  ) {
    final controller = TextEditingController(
      text: backupFolderName(DateTime.now()),
    );
    var faces = true;
    String? valid(String text) {
      final name = text.trim();
      if (name.isEmpty) return null;
      return safeFileName(name) == name ? name : null;
    }

    return showDialog<({String name, bool faces})>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final name = valid(controller.text);
          void done() => Navigator.of(context).pop((name: name!, faces: faces));
          return AlertDialog(
            constraints: messageDialogConstraints,
            title: const Text('Export your album'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Every photo and video in your album is saved at full '
                  'size into a new folder in\n\n$parent',
                ),
                const Gap(16),
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Folder name',
                    errorText: name == null && controller.text.isNotEmpty
                        ? r'A folder name cannot hold / \ : * ? " < > |'
                        : null,
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (name != null) done();
                  },
                ),
                const Gap(8),
                MarkdownTooltip(
                  message: '''

                  **Include face data**

                  Save the faces found in your photos, and who each is, so
                  that People comes back as it is without looking at the
                  photos again. The faces are saved unencrypted, as the photos
                  are, and can be used to recognise the people in them. Leave
                  this off for an export you will share.

                  ''',
                  child: CheckboxListTile(
                    value: faces,
                    onChanged: (value) => setState(() => faces = value!),
                    title: const Text('Include face data'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: name == null ? null : done,
                child: const Text('Export'),
              ),
            ],
          );
        },
      ),
    ).whenComplete(controller.dispose);
  }

  Future<void> _showBackupReport(
    BuildContext context, {
    required String title,
    required String message,
    required Map<String, String> failed,
  }) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      constraints: messageDialogConstraints,
      title: Text(title),
      content: SingleChildScrollView(
        child: SelectableText(
          failed.isEmpty
              ? message
              : '$message\n\nThese could not be exported:\n\n'
                    '${failed.entries.map((e) => '${e.key}: ${e.value}').join('\n\n')}',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  Future<void> _backupUnsupported(BuildContext context) => showErrorDialog(
    context,
    'Not available in a browser',
    'A browser cannot write into, or read, a folder on this device. Use the '
        'PhotoPod app on your desktop or phone to export or import your '
        'album.',
  );

  static String _countOf(int n) =>
      n == 1 ? 'One photo or video' : '$n photos and videos';
}
