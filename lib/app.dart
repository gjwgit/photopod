/// Orchestrate the primary login widget.
///
// Time-stamp: <Tuesday 2026-12-08 09:09:12 +1100 Graham Williams>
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

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:solidui/solidui.dart';

import 'package:photopod/app_scaffold.dart';
import 'package:photopod/constants/app.dart';
import 'package:photopod/models/albums.dart';
import 'package:photopod/models/analyser_choice.dart';
import 'package:photopod/models/favourites.dart';
import 'package:photopod/models/media_filter.dart';
import 'package:photopod/models/view_prefs.dart';
import 'package:photopod/services/album_sharing.dart';
import 'package:photopod/services/media_index.dart';
import 'package:photopod/services/people.dart';
import 'package:photopod/services/shared_with_me.dart';
import 'package:photopod/services/tags.dart';

/// The root of the application.
///
/// [SolidLogin] skips its login screen and goes straight to the app
/// scaffold, which opens on an empty Library, ready for photos to be dropped
/// on it, until the user logs in to
/// their Pod on their chosen Solid server through the standard Solid-OIDC
/// flow. The stores are provided above the login screen so
/// that whichever section the user lands on finds them already in place: the
/// display preferences and the analyser chosen, which are device-local; the
/// favourites, which are
/// read from the Pod once the scaffold appears; and the album index, which
/// the flat sections and the map all share rather than walking the folders
/// three times over.

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ViewPrefs>(
          create: (context) => ViewPrefs()..load(),
        ),
        ChangeNotifierProvider<AnalyserChoice>(
          create: (context) => AnalyserChoice()..load(),
        ),
        ChangeNotifierProvider<Favourites>(create: (context) => Favourites()),
        ChangeNotifierProvider<Albums>(create: (context) => Albums()),
        ChangeNotifierProvider<SharedWithMe>(
          create: (context) => SharedWithMe(),
        ),
        ChangeNotifierProvider<AlbumSharing>(
          create: (context) => AlbumSharing(),
        ),
        ChangeNotifierProvider<MediaIndex>(
          create: (context) => MediaIndex(context.read<SharedWithMe>()),
        ),
        ChangeNotifierProvider<MediaFilter>(create: (context) => MediaFilter()),
        ChangeNotifierProvider<People>(create: (context) => People()),
        ChangeNotifierProvider<PhotoTags>(create: (context) => PhotoTags()),
      ],
      child: SolidThemeApp(
        title: appTitle,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6750A4)),
          useMaterial3: true,
        ),
        home: SolidLogin(
          // A visitor goes straight into the app, without logging in, and
          // lands on an empty Library ready to take photos dropped on it.
          // Dropping some, or logging in from the profile menu or the
          // banner above each section, opens the photos in their own Pod.
          //
          // 20261223 gjw Once a Pod has been used, a session that cannot be
          // restored stops at the login page instead, whose close button
          // still goes into the app without a Pod.
          //
          // 20261224 gjw solidui 2.3 now keeps the login record and decides
          // this, with skipLogin left unset.
          //
          // 20261224 gjw appDirectory names PhotoPod's folder on the Pod and
          // the record solidui keeps of a Pod login on this device. The app
          // name already lowercases to it, so the Pod folder is unchanged.

          appDirectory: 'photopod',
          title: appTitle.replaceAll(' - ', '\n'),
          image: const AssetImage('assets/images/app_image.jpg'),
          logo: const AssetImage('assets/images/app_icon.png'),
          link: appPage,

          // The client identifier has to be the URL the profile document is
          // actually served from, which is where PhotoPod's own
          // client-profile.jsonld is published.
          clientId: 'https://gjwgit.github.io/photopod/client-profile.jsonld',
          redirectUris: kIsWeb
              ? ['${Uri.base.origin}/redirect.html']
              : const [
                  'com.togaware.photopod://redirect',
                  'http://localhost:4400/redirect.html',
                ],
          child: appScaffold,
        ),
      ),
    );
  }
}
