/// Host widgets from packages still built on package:flutter/material.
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

import 'package:material_ui/material_ui.dart';

/// Wrap [child] so widgets from packages not yet migrated to material_ui
/// (media_kit_video's player controls) find the app's theme and the legacy
/// MaterialLocalizations. Without it they read package:flutter/material's
/// own Theme, find none, and fall back to the default light theme rather
/// than the app's.

Widget legacyMaterial(Widget child) {
  // 20261208 gjw The bridge is deprecated as a temporary migration aid.
  // Remove this helper once media_kit_video imports material_ui.

  // ignore: deprecated_member_use
  return MaterialUiCompatibilityBridge(child: child);
}
