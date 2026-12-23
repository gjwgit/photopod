/// The primary application scaffold.
///
// Time-stamp: <Wednesday 2026-12-16 20:53:58 +1100 Graham Williams>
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
import 'package:provider/provider.dart';
import 'package:solidpod/solidpod.dart' show isUserLoggedIn;
import 'package:solidui/solidui.dart';

import 'package:photopod/constants/app.dart';
import 'package:photopod/models/albums.dart';
import 'package:photopod/models/favourites.dart';
import 'package:photopod/models/library_section.dart';
import 'package:photopod/screens/map_view.dart';
import 'package:photopod/screens/media_browser.dart';
import 'package:photopod/services/album_sharing.dart';
import 'package:photopod/services/media_catalog.dart';
import 'package:photopod/services/media_index.dart';
import 'package:photopod/services/people.dart';
import 'package:photopod/services/pod_keys.dart';
import 'package:photopod/services/pod_login_record.dart';
import 'package:photopod/services/tags.dart';
import 'package:photopod/services/thumbnail_cache.dart';

final _scaffoldController = SolidScaffoldController();

/// The scaffold handed to [SolidLogin] as the page to show once the user is
/// connected to their Pod.

const appScaffold = AppScaffold();

/// The application frame: navigation rail, app bar, status bar and the
/// section currently being looked at.
///
/// Each section is given a distinct key because three of the four are a
/// [MediaBrowser] and, without them, moving between Library and Videos would
/// reuse one section's state — and so its folder and its selection — for the
/// other.

class AppScaffold extends StatefulWidget {
  const AppScaffold({super.key});

  @override
  State<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends State<AppScaffold> {
  @override
  void initState() {
    super.initState();

    // The hearts and the albums live in the Pod, so they can only be read
    // once the login flow has finished — which is exactly when this scaffold
    // first appears.

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<Favourites>().load();
      context.read<Albums>().load();
      context.read<AlbumSharing>().load();

      // 20261223 gjw This scaffold appears afresh after every login, so it is
      // where a login is noticed and recorded. From then on, start-up shows
      // the login page whenever the saved session cannot be restored.

      _recordLogin();
    });
  }

  /// Record a Pod login, should there be one. A login state that cannot be
  /// found out records nothing.

  Future<void> _recordLogin() async {
    try {
      if (await isUserLoggedIn()) await PodLoginRecord.note();
    } on Object catch (e) {
      debugPrint('[AppScaffold] login state unknown: $e');
    }
  }

  /// Read the album, the hearts and the albums from the Pod again, for the
  /// profile menu's Refresh from Pod, returning whether anything changed:
  /// another device, or another app, may have changed the Pod since.

  Future<bool> _refreshFromPod() async {
    final index = context.read<MediaIndex>();
    final favourites = context.read<Favourites>();
    final albums = context.read<Albums>();
    final sharing = context.read<AlbumSharing>();

    String signature() => [
      ...index.items.map((item) => item.id).toList()..sort(),
      '|',
      ...favourites.paths.toList()..sort(),
      '|',
      for (final name in albums.names) ...[
        name,
        ...albums.pathsOf(name).toList()..sort(),
      ],
    ].join('\n');

    final before = signature();
    MediaCatalog.invalidate();
    await Future.wait([favourites.load(), albums.load(), sharing.load()]);
    await index.refresh(force: true);
    final error = index.error ?? favourites.error ?? albums.error;
    if (error != null) throw StateError(error);
    return signature() != before;
  }

  @override
  Widget build(BuildContext context) {
    return SolidScaffold(
      controller: _scaffoldController,
      hideNavRail: false,
      onLogout: (context) {
        // Nothing held for the Pod that has just been left should be waiting
        // for whoever logs in next.

        PodKeys.reset();
        ThumbnailCache.instance.clear();
        context.read<People>().reset();
        context.read<PhotoTags>().reset();
        SolidAuthHandler.instance.handleLogout(context);
      },
      menu: const [
        SolidMenuItem(
          icon: Icons.photo_library_outlined,
          title: 'Library',
          tooltip: '''

            **Library**

            Tap here for everything in your Pod. Photos and videos are mixed
            together as tiles, alongside the folders they are organised into.

            ''',
          child: MediaBrowser(
            key: ValueKey(LibrarySection.library),
            section: LibrarySection.library,
          ),
        ),
        SolidMenuItem(
          icon: Icons.favorite_outline,
          title: 'Favourites',
          tooltip: '''

            **Favourites**

            Tap here for everything you have put a heart on, gathered from
            every folder in your album.

            ''',
          child: MediaBrowser(
            key: ValueKey(LibrarySection.favourites),
            section: LibrarySection.favourites,
          ),
        ),
        SolidMenuItem(
          icon: Icons.photo_album_outlined,
          title: 'Albums',
          tooltip: '''

            **Albums**

            Tap here for your albums, A to Z, then those shared with you.
            Open an album to scroll through its photos and videos, and rename
            or delete it from its title bar.

            ''',
          child: MediaBrowser(
            key: ValueKey(LibrarySection.albums),
            section: LibrarySection.albums,
          ),
        ),
        SolidMenuItem(
          icon: Icons.face_outlined,
          title: 'People',
          tooltip: '''

            **People**

            Tap here for your photos by who is in them: everyone named,
            alphabetically, then photos with someone unknown, then those
            not yet looked at. To find who is in some photos, select them
            and tap **Identify People**: the analyser you choose, TeePod
            or Solid Community, looks at those photos only, and what it
            finds comes back, encrypted, to your Pod.

            ''',
          child: MediaBrowser(
            key: ValueKey(LibrarySection.people),
            section: LibrarySection.people,
          ),
        ),
        SolidMenuItem(
          icon: Icons.sell_outlined,
          title: 'Tags',
          tooltip: '''

            **Tags**

            Tap here for your photos grouped by what they show, such as
            beaches, mountains or dogs, then those not yet tagged. To tag
            some photos, select them and tap **Tag Photos**: the analyser
            you choose, TeePod or Solid Community, looks at those photos
            only, and what it finds comes back, encrypted, to your Pod.

            ''',
          child: MediaBrowser(
            key: ValueKey(LibrarySection.tags),
            section: LibrarySection.tags,
          ),
        ),
        SolidMenuItem(
          icon: Icons.map_outlined,
          title: 'Maps',
          tooltip: '''

            **Maps**

            Tap here to see your photos on a map, placed by the GPS
            coordinates their cameras recorded in them.

            ''',
          child: MapView(key: ValueKey(LibrarySection.maps)),
        ),
      ],
      appBar: SolidAppBarConfig(
        title: appName,
        onRefreshFromPod: _refreshFromPod,
        versionConfig: const SolidVersionConfig(
          changelogUrl: '$appRepo/blob/dev/CHANGELOG.md',
          showUpdateButton: false,
          downloadUrl: 'https://solidcommunity.au/installers/',
        ),
      ),
      statusBar: const SolidStatusBarConfig(
        serverInfo: SolidServerInfo(serverUri: SolidConfig.defaultServerUrl),
        loginStatus: SolidLoginStatus(),
        securityKeyStatus: SolidSecurityKeyStatus(),
      ),
      aboutConfig: SolidAboutConfig(
        applicationName: appName,
        applicationIcon: Image.asset(
          'assets/images/app_icon.png',
          width: 64,
          height: 64,
        ),
        applicationLegalese: '''

        © 2026 Togaware Pty Ltd

        ''',
        text:
            '''

        PhotoPod keeps your photos and videos in your own personal online data
        store (Pod) on a Solid server, where they stay yours.

        Key features:

        🖼️ Browse the album as a wall of tiles, photos and videos together;

        ❤️ Put a heart on anything and find it again under Favourites;

        📚 Gather photos and videos into albums of your own;

        🙂 Find the people in your photos, with their faces kept in your Pod;

        🏷️ Find your photos by what they show, with their tags kept in your Pod;

        🗺️ See where your photos were taken, on a map;

        ℹ️ Get Info for the size, the camera, the settings and the place;

        🎬 Play videos without leaving the app;

        ➕ Add, delete, duplicate and rename photos and videos;

        🔐 Share photos and videos with other Solid users by WebID;

        ↕️ Sort by name, date or location, and page through large albums;

        🎨 Theme switching (light/dark/system);

        🧭 Responsive navigation (rail ↔ drawer).

        For more information, visit the
        [PhotoPod]($appPage) web page and our
        [Australian Solid Community](https://solidcommunity.au) web site.

        ''',
      ),
      themeToggle: const SolidThemeToggleConfig(
        enabled: true,
        showInAppBarActions: true,
      ),
      inviteConfig: inviteOthersConfig,
      child: const MediaBrowser(
        key: ValueKey(LibrarySection.library),
        section: LibrarySection.library,
      ),
    );
  }
}
