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

  /// Builds a fresh settings map containing every default preference.
  /// 中文：生成包含全部默认偏好设置的新设置映射。
  static Map<String, dynamic> defaultSettings() => {
    'locale': defaultLocale,
    'theme': defaultTheme,
    'englishVariant': defaultEnglishVariant,
    'wordList': 'word_list.json',
    'wordLevel': defaultWordLevel,
    'accentColor': defaultAccentColor,
    'showChinese': defaultShowChinese,
  };

  /// Reads a JSON object and returns an empty map when it is absent or invalid.
  /// 中文：读取 JSON 对象；数据不存在或无效时返回空映射。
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

  /// Converts saved correct-answer counts into a bounded source-index map.
  /// 中文：将保存的答对次数转换为按来源索引存储且上限为三的映射。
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

  /// Reads manually and automatically learned word source indexes.
  /// 中文：读取手动标记及自动判定为已学会的单词索引。
  static Set<int> readLearnedWords(SharedPreferences preferences) {
    final learned = readJsonMap(preferences, progressKey)['learned'];
    if (learned is! List<dynamic>) return {};
    return {
      for (final index in learned)
        if (index is int && index >= 0) index,
    };
  }

  /// Persists correct-answer counts and learned-word indexes.
  /// 中文：保存答对次数和已学会单词索引。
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
