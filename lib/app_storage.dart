import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract final class AppStorage {
  static const settingsKey = 'crossword_settings';
  static const progressKey = 'crossword_progress';
  static const savedGameKey = 'crossword_saved_game';

  static const defaultLocale = 'zh';
  static const defaultTheme = 'system';
  static const defaultEnglishVariant = 'us';
  static const defaultWordLevel = 'junior';
  static const defaultAccentColor = '#2563EB';
  static const defaultShowChinese = false;

  static Map<String, dynamic> defaultSettings() => {
    'locale': defaultLocale,
    'theme': defaultTheme,
    'englishVariant': defaultEnglishVariant,
    'wordList': 'word_list.json',
    'wordLevel': defaultWordLevel,
    'accentColor': defaultAccentColor,
    'showChinese': defaultShowChinese,
  };

  static Map<String, dynamic> readJsonMap(
    SharedPreferences preferences,
    String key,
  ) {
    final serialized = preferences.getString(key);
    if (serialized == null) return {};
    try {
      final decoded = jsonDecode(serialized);
      if (decoded is Map<String, dynamic>) return decoded;
      debugPrint('Ignoring invalid $key data: expected a JSON object.');
    } on FormatException catch (error) {
      debugPrint('Ignoring invalid $key data: $error');
    }
    return {};
  }

  static Map<int, int> readCorrectCounts(SharedPreferences preferences) {
    final saved = readJsonMap(preferences, progressKey);
    final counts = saved['counts'] is Map<String, dynamic>
        ? saved['counts'] as Map<String, dynamic>
        : saved;
    final result = <int, int>{};
    for (final entry in counts.entries) {
      final index = int.tryParse(entry.key);
      final value = entry.value;
      if (index == null || value is! int || value < 0) continue;
      result[index] = value.clamp(0, 3);
    }
    return result;
  }

  static Set<int> readLearnedWords(SharedPreferences preferences) {
    final learned = readJsonMap(preferences, progressKey)['learned'];
    if (learned is! List<dynamic>) return {};
    return {
      for (final index in learned)
        if (index is int && index >= 0) index,
    };
  }

  static Future<bool> writeLearningProgress(
    SharedPreferences preferences,
    Map<int, int> correctCounts,
    Set<int> learnedWords,
  ) {
    return preferences.setString(
      progressKey,
      jsonEncode({
        'counts': {
          for (final entry in correctCounts.entries)
            entry.key.toString(): entry.value.clamp(0, 3),
        },
        'learned': learnedWords.toList(),
      }),
    );
  }
}
