import 'package:crossword_english/settings_page.dart';
import 'package:crossword_english/words_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Word list searches entries and records learned words', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'crossword_settings': '{"locale":"en","theme":"system","englishVariant":"us","wordLevel":"primary"}',
    });
    await tester.pumpWidget(const MaterialApp(home: WordsPage()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pump();

    expect(find.text('Word list'), findsOneWidget);
    expect(find.byIcon(CupertinoIcons.play_fill), findsWidgets);
    expect(find.byKey(const ValueKey('word-list-level')), findsOneWidget);
    expect(find.byKey(const ValueKey('english-variant')), findsOneWidget);
    expect(find.text('Settings'), findsNothing);
    expect(find.text('Crossword'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Title && widget.title == 'Word List - Crossword English',
      ),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).first, 'about');
    await tester.pumpAndSettle();
    expect(find.text('about'), findsWidgets);

    await tester.ensureVisible(find.text('Mark learned').first);
    await tester.tap(find.text('Mark learned').first);
    await tester.pumpAndSettle();
    expect(find.text('Marked as learned.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('word-list-level')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('CET6').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('english-variant')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('British').last);
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    final savedSettings = preferences.getString('crossword_settings');
    expect(savedSettings, contains('"wordLevel":"cet6"'));
    expect(savedSettings, contains('"englishVariant":"uk"'));
  });

  testWidgets('Settings page loads saved game preferences', (tester) async {
    SharedPreferences.setMockInitialValues({
      'crossword_settings': '{"locale":"en","theme":"system","englishVariant":"us","wordLevel":"primary"}',
    });
    final accentColors = <Color>[];
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          onThemeChanged: (_) {},
          onAccentColorChanged: accentColors.add,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pump();
    for (
      var attempt = 0;
      attempt < 100 && find.text('Appearance and language').evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('Settings'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Title && widget.title == 'Settings - Crossword English',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Appearance and language'),
      findsOneWidget,
      reason:
          'Visible text: ${tester.widgetList<Text>(find.byType(Text)).map((widget) => widget.data).whereType<String>().toList()}',
    );

    await tester.tap(find.byKey(const ValueKey('accent-color-picker')));
    await tester.pumpAndSettle();
    expect(find.byType(Slider), findsNWidgets(3));
    await tester.drag(
      find.byKey(const ValueKey('accent-hue')),
      const Offset(100, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(
      accentColors.last.toARGB32(),
      isNot(const Color(0xFF2563EB).toARGB32()),
    );
    final preferences = await SharedPreferences.getInstance();
    expect(
      preferences.getString('crossword_settings'),
      isNot(contains('"accentColor":"#2563EB"')),
    );
  });

  testWidgets('Settings page applies the selected light theme', (tester) async {
    SharedPreferences.setMockInitialValues({
      'crossword_settings': '{"locale":"en","theme":"system","englishVariant":"us","wordLevel":"primary"}',
    });
    final themeModes = <ThemeMode>[];
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          onThemeChanged: themeModes.add,
          onAccentColorChanged: (_) {},
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();

    final appearanceSelector = find
        .byType(DropdownButtonFormField<String>)
        .at(1);
    await tester.tap(appearanceSelector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light').last);
    await tester.pumpAndSettle();

    expect(themeModes.last, ThemeMode.light);
  });

  testWidgets('Default settings are Chinese and system appearance', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'crossword_progress': '{"counts":{"0":3},"learned":[0]}',
    });
    final themeModes = <ThemeMode>[];
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsPage(
          onThemeChanged: themeModes.add,
          onAccentColorChanged: (_) {},
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 1)),
    );
    await tester.pumpAndSettle();

    expect(find.text('外观和语言'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is Title && widget.title == '设置 - 填字英语',
      ),
      findsOneWidget,
    );
    expect(themeModes.last, ThemeMode.system);
    expect(find.text('跟随系统'), findsOneWidget);
    expect(find.text('美式英语'), findsOneWidget);
    expect(find.text('初中'), findsOneWidget);
    expect(find.text('#2563EB'), findsWidgets);
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, '在提示中显示中文释义'),
          )
          .value,
      isFalse,
    );
    await tester.ensureVisible(find.text('重置设置和学习进度'));
    await tester.tap(find.text('重置设置和学习进度'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('继续'));
    await tester.pumpAndSettle();

    final preferences = await SharedPreferences.getInstance();
    final savedSettings = preferences.getString('crossword_settings');
    expect(savedSettings, contains('"locale":"zh"'));
    expect(savedSettings, contains('"theme":"system"'));
    expect(savedSettings, contains('"englishVariant":"us"'));
    expect(savedSettings, contains('"wordLevel":"junior"'));
    expect(savedSettings, contains('"accentColor":"#2563EB"'));
    expect(savedSettings, contains('"showChinese":false'));
    expect(preferences.getString('crossword_progress'), isNull);
  });
}
