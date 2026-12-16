/// Tests for showing and setting the date a photo was taken in Get Info.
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

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:photopod/widgets/date_editor.dart';

void main() {
  Future<void> show(
    WidgetTester tester, {
    DateTime? taken,
    DateTime? camera,
    DateTime? modified,
    ValueChanged<DateTime>? onChanged,
    DateTimePick? pick,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: DateEditor(
          taken: taken,
          cameraTaken: camera,
          fileModified: modified,
          onChanged: onChanged ?? (_) {},
          pick: pick ?? (_, _) async => null,
        ),
      ),
    ),
  );

  final camera = DateTime(2019, 7, 4, 10, 30);
  final modified = DateTime(2024, 1, 2, 8, 15);

  testWidgets('says the date is the camera\'s', (tester) async {
    await show(tester, taken: camera, camera: camera);
    expect(find.text('2019-07-04 10:30'), findsOneWidget);
    expect(find.text('As the camera recorded it.'), findsOneWidget);
    expect(find.text("Use the camera's date"), findsNothing);
  });

  testWidgets('says when the date is only the file\'s', (tester) async {
    await show(tester, taken: modified, modified: modified);
    expect(find.textContaining('when its file was last changed'), findsOne);
  });

  testWidgets('says when there is no date at all', (tester) async {
    await show(tester);
    expect(find.text('No date'), findsOneWidget);
    expect(find.textContaining('not in the timeline'), findsOneWidget);
  });

  testWidgets('a date set by hand can go back to the camera\'s', (
    tester,
  ) async {
    DateTime? chosen;
    await show(
      tester,
      taken: DateTime(2019, 7, 5, 9),
      camera: camera,
      onChanged: (when) => chosen = when,
    );
    expect(find.textContaining('As you set it.'), findsOneWidget);
    await tester.tap(find.text("Use the camera's date"));
    expect(chosen, camera);
  });

  testWidgets('the date picked is passed on, starting from the current one', (
    tester,
  ) async {
    DateTime? started;
    DateTime? chosen;
    await show(
      tester,
      taken: modified,
      modified: modified,
      onChanged: (when) => chosen = when,
      pick: (_, initial) async {
        started = initial;
        return DateTime(1999, 12, 31, 23, 59);
      },
    );
    await tester.tap(find.byIcon(Icons.edit_calendar_outlined));
    await tester.pumpAndSettle();
    expect(started, modified);
    expect(chosen, DateTime(1999, 12, 31, 23, 59));
  });

  test('dates are the same to the minute', () {
    expect(sameMinute(camera, camera.add(const Duration(seconds: 20))), isTrue);
    expect(sameMinute(camera, camera.add(const Duration(minutes: 1))), isFalse);
  });
}
