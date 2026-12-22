/// An icon button whose tooltip is a Markdown one.
///
// Time-stamp: <Tuesday 2026-12-22 10:00:00 +1100 Graham Williams>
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

import 'package:markdown_tooltip/markdown_tooltip.dart';
import 'package:material_ui/material_ui.dart';

/// An [IconButton] wearing a [MarkdownTooltip] in place of its own plain
/// tooltip, so that every tooltip in the app looks the same.
///
/// The plain [IconButton.tooltip] is left unset so that it does not compete
/// with the Markdown one; the short [label] is carried to screen readers by
/// [Semantics] instead.

class TipIconButton extends StatelessWidget {
  const TipIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onPressed,
    this.iconSize,
  });

  final Widget icon;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;
  final double? iconSize;

  @override
  Widget build(BuildContext context) => MarkdownTooltip(
    message: tooltip,
    child: Semantics(
      label: label,
      button: true,
      child: IconButton(icon: icon, iconSize: iconSize, onPressed: onPressed),
    ),
  );
}
