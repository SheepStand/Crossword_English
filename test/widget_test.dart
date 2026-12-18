import 'dart:ui' show AppExitResponse;
import 'dart:convert';

import 'package:crossword_english/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('A crossword loads and reveals its answers', (tester) async {
    SharedPreferences.setMockInitialValues({
      'crossword_settings': jsonEncode({
        'locale': 'en',
        'theme': 'system',
        'englishVariant': 'us',
        'wordLevel': 'primary',
      }),
    });
    await tester.pumpWidget(const CrosswordApp());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 3)),
    );
    await tester.pump();
    for (
      var attempt = 0;
      attempt < 100 && find.text('Across').evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Crossword English'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Title && widget.title == 'Crossword - Crossword English',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Across'),
      findsOneWidget,
      reason:
          'Visible text: ${tester.widgetList<Text>(find.byType(Text)).map((widget) => widget.data).whereType<String>().toList()}',
    );
    expect(find.text('Down'), findsOneWidget);
    expect(find.byType(TextField), findsWidgets);
    expect(find.text('US English'), findsNothing);
    expect(find.text('UK English'), findsNothing);
    expect(find.text('中文'), findsNothing);

    final exitRequest = WidgetsBinding.instance.handleRequestAppExit();
    await tester.pumpAndSettle();
    expect(find.text('Unsaved crossword'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(await exitRequest, AppExitResponse.cancel);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved crossword'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved crossword'), findsNothing);
    expect(find.text('Across'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved crossword'), findsOneWidget);
    await tester.tap(find.text('Leave without saving'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance and language'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('New puzzle'));
    await tester.tap(find.text('New puzzle'));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved crossword'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('New puzzle'));
    await tester.tap(find.text('New puzzle'));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved crossword'), findsOneWidget);
    await tester.tap(find.text('Leave without saving'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'New crossword ready. Fill the numbered squares using the clues.',
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Primary'));
    await tester.tap(find.text('Primary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Junior high'));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved crossword'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(find.text('Primary'), findsOneWidget);

    await tester.ensureVisible(find.text('Primary'));
    await tester.tap(find.text('Primary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Junior high'));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved crossword'), findsOneWidget);
    await tester.tap(find.text('Leave without saving'));
    await tester.pumpAndSettle();
    expect(find.text('Junior high'), findsOneWidget);

    await tester.drag(find.byType(ListView).first, const Offset(0, 1000));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Show answers'));
    await tester.tap(find.text('Show answers'));
    await tester.pumpAndSettle();
    expect(find.text('Show answers?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('The answers are shown.'), findsNothing);

    await tester.ensureVisible(find.text('Show answers'));
    await tester.tap(find.text('Show answers'));
    await tester.pumpAndSettle();
    expect(find.text('Show answers?'), findsOneWidget);
    await tester.tap(find.text('Show answers').last);
    await tester.pumpAndSettle();
    expect(find.text('The answers are shown.'), findsOneWidget);

    await tester.ensureVisible(find.text('Save game'));
    await tester.tap(find.text('Save game'));
    await tester.pump();
    expect(find.text('Game saved on this device.'), findsOneWidget);

    await tester.ensureVisible(find.text('New puzzle'));
    await tester.tap(find.text('New puzzle'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Load saved'));
    await tester.tap(find.text('Load saved'));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved crossword'), findsOneWidget);
    await tester.tap(find.text('Stay'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Load saved'));
    await tester.tap(find.text('Load saved'));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved crossword'), findsOneWidget);
    await tester.tap(find.text('Leave without saving'));
    await tester.pumpAndSettle();
    expect(find.text('Saved game loaded.'), findsOneWidget);

    await tester.ensureVisible(find.text('New puzzle'));
    await tester.tap(find.text('New puzzle'));
    await tester.pump();
    await tester.drag(find.byType(ListView).first, const Offset(0, 1000));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Settings'));
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved crossword'), findsOneWidget);
    await tester.tap(find.text('Save and leave'));
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getString('crossword_saved_game'),
      isNotNull,
    );
    final languageSelector = find.byType(DropdownButtonFormField<String>).first;
    await tester.tap(languageSelector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('中文').last);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    for (
      var attempt = 0;
      attempt < 100 &&
          find
              .byWidgetPredicate(
                (widget) => widget is Title && widget.title == '填字游戏 - 填字英语',
              )
              .evaluate()
              .isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(
      find.byWidgetPredicate(
        (widget) => widget is Title && widget.title == '填字游戏 - 填字英语',
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byKey(const ValueKey('theme-selector')));
    await tester.tap(find.byKey(const ValueKey('theme-selector')));
    await tester.pumpAndSettle();
    expect(find.text('浅色'), findsWidgets);
    expect(find.text('深色'), findsWidgets);
    expect(find.text('跟随系统'), findsWidgets);
    await tester.tap(find.text('深色').last);
    await tester.pumpAndSettle();
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString('crossword_settings'),
      contains('"theme":"dark"'),
    );
  });
}
