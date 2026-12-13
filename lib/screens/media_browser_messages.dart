/// What the media browser shows when it has nothing to list.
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

/// The messages shown in place of an empty section or search, and the
/// place to drop photos into when there are none yet.

extension MediaBrowserMessages on MediaBrowserState {
  // The search hides everything, which says so, and offers to clear it,
  // rather than claim the section is empty.

  Widget _buildNoMatches(BuildContext context) => _buildMessage(
    context,
    icon: Icons.search_off,
    title: 'Nothing matches',
    message:
        'Nothing here matches "${context.read<MediaFilter>().text.trim()}".',
    action: FilledButton.icon(
      onPressed: context.read<MediaFilter>().clear,
      icon: const Icon(Icons.clear),
      label: const Text('Clear the filter'),
    ),
  );

  String _emptyMessage() => switch (widget.section) {
    LibrarySection.library =>
      'Your album holds no photos and no videos yet. Drag some here, or use '
          'Add, to put them in.',
    LibrarySection.albums =>
      'There are no albums yet. Select some photos or videos and use Add to '
          'album to make one.',
    LibrarySection.favourites =>
      'Nothing carries a heart yet. Select a photo or a video anywhere in '
          'your album and tap the heart to bring it here.',
    LibrarySection.people => 'Nobody to show.',
    LibrarySection.tags => 'No tags to show.',
    LibrarySection.maps => 'Nothing to map.',
  };

  // An empty Library, as it is when PhotoPod starts before anyone has logged
  // in, is one large place to drop photos and videos, outlined so that it
  // reads as somewhere to drop them, with the picker beside it for anyone
  // who would rather choose them.

  Widget _buildDropZone(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          border: Border.all(color: scheme.outlineVariant, width: 2),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add_photo_alternate_outlined,
                  size: 72,
                  color: scheme.primary,
                ),
                const Gap(16),
                Text(
                  'Drop photos and videos here',
                  textAlign: TextAlign.center,
                  style: text.headlineSmall,
                ),
                const Gap(8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Text(
                    !_loggedOut
                        ? 'Drag them from your desktop to add them to your '
                              'album, encrypted and kept private in your Pod.'
                        : DeviceFiles.inBrowser
                        ? 'Drag them from your desktop to add them to your '
                              'album. They are kept in this browser, and '
                              'everything works without logging in, but '
                              'clearing the browser\'s site data removes '
                              'them.\n\n'
                              'Log in to your Pod to keep them permanently, '
                              'encrypted and private, where you can share '
                              'them and have AI find the people in them and '
                              'tag them, or install the PhotoPod app to keep '
                              'them on your device.'
                        : DeviceStore.isSupported
                        ? 'Drag them from your desktop to add them to your '
                              'album. They are kept on this device, and '
                              'everything works without logging in.\n\n'
                              'Log in to a Pod to move them into it, '
                              'encrypted and private, where you can share '
                              'them and have AI find the people in them and '
                              'tag them.'
                        : 'Drag them from your desktop to add them to your '
                              'album, kept private in your Pod. You will be '
                              'asked to log in first.',
                    textAlign: TextAlign.center,
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const Gap(24),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _addFiles(context),
                      icon: const Icon(Icons.upload_file),
                      label: const Text('Choose files'),
                    ),
                    if (_loggedOut)
                      OutlinedButton.icon(
                        onPressed: () =>
                            SolidAuthHandler.instance.handleLogin(context),
                        icon: const Icon(Icons.login),
                        label: const Text('Log in to a Pod'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessage(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String message,
    Widget? action,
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
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(message, textAlign: TextAlign.center),
          ),
          if (action != null) ...[const Gap(20), action],
        ],
      ),
    ),
  );
}
