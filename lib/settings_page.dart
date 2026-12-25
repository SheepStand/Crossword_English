import 'dart:convert';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_storage.dart';
import 'crossword_game.dart';

const _androidExportChannel = MethodChannel(
  'io.github.sheepstand.crossword_english/export',
);

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.onThemeChanged,
    required this.onAccentColorChanged,
  });

  final ValueChanged<ThemeMode> onThemeChanged;
  final ValueChanged<Color> onAccentColorChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _accentController = TextEditingController();

  SharedPreferences? _preferences;
  final List<(String, String)> _levels = const [
    ('primary', '小学'),
    ('junior', '初中'),
    ('senior', '高中'),
    ('cet4', '大学英语四级'),
    ('cet6', '大学英语六级'),
  ];
  String _locale = AppStorage.defaultLocale;
  String _theme = AppStorage.defaultTheme;
  String _englishVariant = AppStorage.defaultEnglishVariant;
  String _wordLevel = AppStorage.defaultWordLevel;
  String _accentColor = AppStorage.defaultAccentColor;
  bool _showChinese = AppStorage.defaultShowChinese;
  bool _isLoading = true;
  bool _isError = false;
  String _status = '';

  bool get _isChinese => _locale == 'zh';

  @override
  void initState() {
    // Load persisted settings and apply the initial appearance.
    super.initState();
    _initialize();
  }

  /// Loads settings and initializes every controls' state.
  /// 中文：加载设置并初始化所有控件状态。
  Future<void> _initialize() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final settings = AppStorage.readJsonMap(
        preferences,
        AppStorage.settingsKey,
      );
      final oldTheme = settings['dark'] == true
          ? 'dark'
          : settings.containsKey('dark')
          ? 'light'
          : 'system';
      final selectedTheme = settings['theme'] is String
          ? settings['theme'] as String
          : oldTheme;
      final selectedLevel =
          settings['wordLevel'] ??
          settings['level'] ??
          AppStorage.defaultWordLevel;
      final accent = settings['accentColor'];
      if (!mounted) return;
      setState(() {
        _preferences = preferences;
        _locale = settings['locale'] is String
            ? settings['locale'] == 'zh'
                  ? 'zh'
                  : 'en'
            : settings['chineseUi'] == true || !settings.containsKey('locale')
            ? 'zh'
            : 'en';
        _theme = const {'light', 'dark', 'system'}.contains(selectedTheme)
            ? selectedTheme
            : 'system';
        _englishVariant =
            settings['englishVariant'] == 'uk' || settings['uk'] == true
            ? 'uk'
            : 'us';
        _wordLevel = _levels.any((level) => level.$1 == selectedLevel)
            ? selectedLevel as String
            : AppStorage.defaultWordLevel;
        _accentColor =
            accent is String && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(accent)
            ? accent.toUpperCase()
            : AppStorage.defaultAccentColor;
        _accentController.text = _accentColor;
        _showChinese = settings.containsKey('showChinese')
            ? settings['showChinese'] == true
            : AppStorage.defaultShowChinese;
        _isLoading = false;
      });
      widget.onThemeChanged(_toThemeMode(_theme));
      widget.onAccentColorChanged(_toColor(_accentColor));
    } catch (error, stackTrace) {
      debugPrint('Unable to load settings: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isError = true;
        _status = _t('Could not load settings.', '无法加载设置。');
      });
    }
  }

  String _t(String english, String chinese) => _isChinese ? chinese : english;

  // Keep persisted string values separate from Flutter's ThemeMode enum.
  ThemeMode _toThemeMode(String value) => switch (value) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    'system' => ThemeMode.system,
    _ => ThemeMode.system,
  };

  Color _toColor(String hex) =>
      Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

  String _colorToHex(Color color) =>
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  /// Persists all appearance and vocabulary settings.
  /// 中文：保存全部外观和词汇设置。
  Future<void> _saveSettings() async {
    final preferences = _preferences;
    if (preferences == null) return;
    final saved = await preferences.setString(
      AppStorage.settingsKey,
      jsonEncode({
        'locale': _locale,
        'theme': _theme,
        'englishVariant': _englishVariant,
        'wordList': 'word_list.json',
        'wordLevel': _wordLevel,
        'accentColor': _accentColor,
        'showChinese': _showChinese,
      }),
    );
    if (!mounted) return;
    setState(() {
      _status = saved
          ? _t('Settings saved.', '设置已保存。')
          : _t('Could not save settings.', '无法保存设置。');
      _isError = !saved;
    });
    if (saved) {
      // Apply appearance changes to the root MaterialApp while this page is open.
      widget.onThemeChanged(_toThemeMode(_theme));
      widget.onAccentColorChanged(_toColor(_accentColor));
    }
  }

  /// Validates and persists a typed hexadecimal accent color.
  /// 中文：验证并保存手动输入的十六进制主题色。
  Future<void> _applyAccentColor() async {
    final value = _accentController.text.trim();
    if (!RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(value)) {
      setState(() {
        _status = _t('Enter a color in #RRGGBB format.', '请输入 #RRGGBB 格式的颜色值。');
        _isError = true;
      });
      return;
    }
    setState(() => _accentColor = value.toUpperCase());
    await _saveSettings();
  }

  /// Opens the accent-color picker and applies the selected color.
  /// 中文：打开主题色选择器并应用所选颜色。
  Future<void> _pickAccentColor() async {
    final color = await showDialog<Color>(
      context: context,
      builder: (context) => _AccentColorPicker(
        initialColor: _toColor(_accentColor),
        isChinese: _isChinese,
      ),
    );
    if (color == null) return;
    _accentController.text = _colorToHex(color);
    await _applyAccentColor();
  }

  /// Shows a reusable confirmation dialog and returns the user's choice.
  /// 中文：显示通用确认对话框并返回用户选择。
  Future<bool> _confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(_t('Cancel', '取消')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_t('Continue', '继续')),
            ),
          ],
        ),
      ) ??
      false;

  /// Resets preferences and learning progress while keeping the saved game.
  /// 中文：重置偏好设置和学习进度，但保留已保存的游戏。
  Future<void> _resetSettings() async {
    final confirmed = await _confirm(
      _t('Reset settings and progress?', '重置设置和学习进度？'),
      _t(
        'This resets language, appearance, spelling, and learning progress. Your saved crossword will remain.',
        '此操作会重置界面语言、外观、英语变体和学习进度，但会保留已保存的填字游戏。',
      ),
    );
    if (!confirmed) return;
    final preferences = _preferences;
    if (preferences == null) return;
    await preferences.remove(AppStorage.progressKey);
    final settingsSaved = await preferences.setString(
      AppStorage.settingsKey,
      jsonEncode({...AppStorage.defaultSettings()}),
    );
    if (!mounted) return;
    setState(() {
      _locale = AppStorage.defaultLocale;
      _theme = AppStorage.defaultTheme;
      _englishVariant = AppStorage.defaultEnglishVariant;
      _wordLevel = AppStorage.defaultWordLevel;
      _accentColor = AppStorage.defaultAccentColor;
      _accentController.text = _accentColor;
      _showChinese = AppStorage.defaultShowChinese;
      _status = settingsSaved
          ? 'Settings and learning progress have been reset.'
          : 'Could not reset settings or learning progress.';
      _isError = !settingsSaved;
    });
    if (settingsSaved) {
      widget.onThemeChanged(ThemeMode.system);
      widget.onAccentColorChanged(_toColor(_accentColor));
    }
  }

  /// Compresses learning progress into compact base64-backed bit fields.
  /// 中文：将学习进度压缩为紧凑的 Base64 位字段。
  Map<String, dynamic> _packProgress({
    required int size,
    required Map<int, int> counts,
    required Set<int> learned,
  }) {
    final packedCounts = Uint8List((size + 3) ~/ 4);
    final packedLearned = Uint8List((size + 7) ~/ 8);
    for (var index = 0; index < size; index++) {
      packedCounts[index >> 2] |=
          ((counts[index] ?? 0).clamp(0, 3)) << ((index & 3) * 2);
      if (learned.contains(index)) {
        packedLearned[index >> 3] |= 1 << (index & 7);
      }
    }
    return {
      'version': 1,
      'size': size,
      'counts': base64.encode(packedCounts),
      'learned': base64.encode(packedLearned),
    };
  }

  /// Builds a versioned portable backup containing settings and progress.
  /// 中文：构建包含设置和进度的版本化便携备份。
  Future<Map<String, dynamic>> _makeBackup() async {
    final preferences = _preferences!;
    final rawWordList = await rootBundle.loadString('assets/word_list.json');
    final wordList = jsonDecode(rawWordList) as Map<String, dynamic>;
    final rawWords = wordList['words'] as List<dynamic>;
    final counts = AppStorage.readCorrectCounts(preferences);
    final learned = AppStorage.readLearnedWords(preferences);
    final sharedWords = <String, List<Object>>{};
    for (var index = 0; index < rawWords.length; index++) {
      final raw = rawWords[index];
      if (raw is! Map<String, dynamic>) continue;
      final word = raw['word'];
      if (word is! String) continue;
      final key = word.toUpperCase().replaceAll(RegExp('[^A-Z]'), '');
      if (key.isEmpty) continue;
      final prior = sharedWords[key];
      final count = counts[index] ?? 0;
      final isLearned = learned.contains(index);
      if (prior == null) {
        sharedWords[key] = [count, isLearned];
      } else {
        sharedWords[key] = [
          (prior[0] as int) > count ? prior[0] : count,
          (prior[1] as bool) || isLearned,
        ];
      }
    }

    final packedProgress = _packProgress(
      size: rawWords.length,
      counts: counts,
      learned: learned,
    );
    final rawGame = preferences.getString(AppStorage.savedGameKey);
    final savedGame = rawGame == null
        ? null
        : _normalizeSavedGame(jsonDecode(rawGame) as Map<String, dynamic>);
    final settings = AppStorage.readJsonMap(
      preferences,
      AppStorage.settingsKey,
    );
    return {
      'format': 'crossword-html-backup',
      'version': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'savedGame': savedGame,
      'settings': {
        'locale': settings['locale'] is String
            ? settings['locale'] == 'zh'
                  ? 'zh'
                  : 'en'
            : AppStorage.defaultLocale,
        'theme': const {'light', 'dark', 'system'}.contains(settings['theme'])
            ? settings['theme']
            : AppStorage.defaultTheme,
        'showChinese': settings.containsKey('showChinese')
            ? settings['showChinese'] == true
            : AppStorage.defaultShowChinese,
        'englishVariant': settings['englishVariant'] == 'uk'
            ? 'uk'
            : settings['englishVariant'] == 'us'
            ? 'us'
            : AppStorage.defaultEnglishVariant,
        'accentColor':
            settings['accentColor'] is String &&
                RegExp(r'^#[0-9a-fA-F]{6}$')
                    .hasMatch(settings['accentColor'] as String)
            ? settings['accentColor']
            : AppStorage.defaultAccentColor,
        'wordList': 'word_list.json',
        'wordLevel': settings['wordLevel'] is String
            ? settings['wordLevel']
            : AppStorage.defaultWordLevel,
      },
      'progress': {
        'sharedWords': sharedWords,
        'lists': {'word_list.json': packedProgress},
      },
    };
  }

  /// Converts legacy saved-game placement data to the current format.
  /// 中文：将旧版保存的单词放置数据转换为当前格式。
  Map<String, dynamic> _normalizeSavedGame(Map<String, dynamic> game) {
    if (game['words'] is List<dynamic>) return game;
    final placements = game['placements'];
    if (placements is! List<dynamic>) return game;
    return {
      'version': 1,
      'wordList': 'word_list.json',
      'wordLevel': game['level'],
      'englishVariant': game['uk'] == true ? 'uk' : 'us',
      'revealed': game['revealed'] == true,
      'words': [
        for (final item in placements)
          if (item is Map<String, dynamic>)
            [item['sourceIndex'], item['row'], item['col'], item['direction']],
      ],
      'letters': game['letters'],
      'counted': game['counted'] ?? <int>[],
      'showChinese': game['showChinese'] == true,
      'locale': game['locale'] == 'zh' ? 'zh' : 'en',
    };
  }

  /// Checks whether a saved-game object is structurally valid.
  /// 中文：检查保存的游戏对象结构是否有效。
  bool _isValidSavedGame(Object? value) {
    if (value == null) return true;
    if (value is! Map<String, dynamic> ||
        value['version'] != 1 ||
        value['wordList'] != 'word_list.json' ||
        value['words'] is! List<dynamic> ||
        (value['words'] as List<dynamic>).isEmpty ||
        value['letters'] is! List<dynamic> ||
        value['counted'] is! List<dynamic>) {
      return false;
    }
    for (final placement in value['words'] as List<dynamic>) {
      if (placement is! List<dynamic> ||
          placement.length != 4 ||
          placement[0] is! int ||
          (placement[0] as int) < 0 ||
          placement[1] is! int ||
          (placement[1] as int) < 0 ||
          (placement[1] as int) >= CrosswordPuzzle.boardSize ||
          placement[2] is! int ||
          (placement[2] as int) < 0 ||
          (placement[2] as int) >= CrosswordPuzzle.boardSize ||
          (placement[3] != 'across' && placement[3] != 'down')) {
        return false;
      }
    }
    for (final letter in value['letters'] as List<dynamic>) {
      if (letter is! List<dynamic> ||
          letter.length != 2 ||
          letter[0] is! int ||
          (letter[0] as int) < 0 ||
          (letter[0] as int) >=
              CrosswordPuzzle.boardSize * CrosswordPuzzle.boardSize ||
          letter[1] is! String ||
          !RegExp(r'^[A-Z]$').hasMatch(letter[1] as String)) {
        return false;
      }
    }
    return (value['wordLevel'] == null || value['wordLevel'] is String) &&
        (value['counted'] as List<dynamic>).every(
          (index) => index is int && index >= 0,
        );
  }

  /// Validates the complete portable backup format before import.
  /// 中文：导入前验证完整的便携备份格式。
  bool _isValidBackup(Map<String, dynamic> data) {
    if (data['format'] != 'crossword-html-backup' ||
        data['version'] != 1 ||
        !_isValidSavedGame(data['savedGame']) ||
        data['progress'] is! Map<String, dynamic>) {
      return false;
    }
    final progress = data['progress'] as Map<String, dynamic>;
    if (progress['sharedWords'] is! Map<String, dynamic> ||
        progress['lists'] is! Map<String, dynamic>) {
      return false;
    }
    final shared = progress['sharedWords'] as Map<String, dynamic>;
    for (final entry in shared.entries) {
      final value = entry.value;
      if (!RegExp(r'^[A-Z]+$').hasMatch(entry.key) ||
          value is! List<dynamic> ||
          value.length != 2 ||
          value[0] is! int ||
          (value[0] as int) < 0 ||
          (value[0] as int) > 3 ||
          value[1] is! bool) {
        return false;
      }
    }
    final lists = progress['lists'] as Map<String, dynamic>;
    if (lists.keys.any((key) => key != 'word_list.json')) return false;
    final listProgress = lists['word_list.json'];
    if (listProgress != null) {
      if (listProgress is! Map<String, dynamic> ||
          listProgress['version'] != 1 ||
          listProgress['size'] is! int ||
          (listProgress['size'] as int) < 0 ||
          (listProgress['size'] as int) > 10000 ||
          listProgress['counts'] is! String ||
          listProgress['learned'] is! String) {
        return false;
      }
      try {
        final size = listProgress['size'] as int;
        if (base64.decode(listProgress['counts'] as String).length !=
                (size + 3) ~/ 4 ||
            base64.decode(listProgress['learned'] as String).length !=
                (size + 7) ~/ 8) {
          return false;
        }
      } on FormatException {
        return false;
      }
    }
    final settings = data['settings'];
    if (settings != null &&
        (settings is! Map<String, dynamic> ||
            !const {'en', 'zh'}.contains(settings['locale']) ||
            !const {'light', 'dark', 'system'}.contains(settings['theme']) ||
            settings['showChinese'] is! bool ||
            (settings['englishVariant'] != null &&
                !const {'us', 'uk'}.contains(settings['englishVariant'])) ||
            (settings['accentColor'] != null &&
                (settings['accentColor'] is! String ||
                    !RegExp(r'^#[0-9a-fA-F]{6}$')
                        .hasMatch(settings['accentColor'] as String))) ||
            (settings['wordList'] != null &&
                settings['wordList'] != 'word_list.json') ||
            (settings['wordLevel'] != null &&
                !_levels.any((level) => level.$1 == settings['wordLevel'])))) {
      return false;
    }
    final savedGame = data['savedGame'];
    if (savedGame is Map<String, dynamic> &&
        ((savedGame['wordLevel'] is String &&
                !_levels.any((level) => level.$1 == savedGame['wordLevel'])) ||
            (savedGame['englishVariant'] != null &&
                !const {'us', 'uk'}.contains(savedGame['englishVariant'])) ||
            (savedGame['words'] as List<dynamic>).any(
              (word) => (word[0] as int) >= 10000,
            ))) {
      return false;
    }
    return true;
  }

  /// Decodes packed correct-answer counts from a backup.
  /// 中文：从备份中解码压缩后的答对次数。
  Map<int, int> _unpackCounts(Map<String, dynamic> progress, int size) {
    final decoded = base64.decode(progress['counts'] as String);
    return {
      for (var index = 0; index < size; index++)
        index: (decoded[index >> 2] >> ((index & 3) * 2)) & 3,
    };
  }

  /// Decodes packed manually learned word indexes from a backup.
  /// 中文：从备份中解码压缩后的手动已学会单词索引。
  Set<int> _unpackLearned(Map<String, dynamic> progress, int size) {
    final decoded = base64.decode(progress['learned'] as String);
    return {
      for (var index = 0; index < size; index++)
        if ((decoded[index >> 3] & (1 << (index & 7))) != 0) index,
    };
  }

  /// Exports the complete backup through the platform file picker.
  /// 中文：通过平台文件选择器导出完整备份。
  Future<void> _exportData() async {
    try {
      final data = await _makeBackup();
      final bytes = Uint8List.fromList(utf8.encode(jsonEncode(data)));
      final suggestedName =
          'crossword-backup-${DateTime.now().toIso8601String().substring(0, 10)}.json';
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final exported = await _androidExportChannel.invokeMethod<bool>(
          'exportBackup',
          {'fileName': suggestedName, 'bytes': bytes},
        );
        if (exported != true) return;
      } else {
        final location = await getSaveLocation(
          suggestedName: suggestedName,
          acceptedTypeGroups: const [
            XTypeGroup(label: 'JSON', extensions: ['json']),
          ],
        );
        if (location == null) return;
        final file = XFile.fromData(
          bytes,
          name: suggestedName,
          mimeType: 'application/json',
        );
        await file.saveTo(location.path);
      }
      if (!mounted) return;
      setState(() {
        _status = _t('Data exported.', '数据已导出。');
        _isError = false;
      });
    } catch (error, stackTrace) {
      debugPrint('Unable to export crossword data: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _status = _t('Could not export saved data.', '无法导出已保存的数据。');
        _isError = true;
      });
    }
  }

  /// Selects, validates, and imports a portable backup file.
  /// 中文：选择、验证并导入便携备份文件。
  Future<void> _importData() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(label: 'JSON', extensions: ['json']),
      ],
    );
    if (file == null) return;
    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected a JSON object');
      }
      data = decoded;
    } on FormatException catch (error) {
      debugPrint('Unable to read crossword backup: $error');
      _setImportError(_t('This is not a valid data backup.', '备份文件无效。'));
      return;
    }
    if (!_isValidBackup(data)) {
      _setImportError(_t('This is not a valid data backup.', '备份文件无效。'));
      return;
    }
    if (!await _confirm(
      _t('Import backup?', '导入备份？'),
      _t(
        'This replaces the saved game, learning progress, and settings. Continue?',
        '导入会替换已保存的游戏、学习进度和设置。是否继续？',
      ),
    )) {
      return;
    }

    final preferences = _preferences;
    if (preferences == null) return;
    final progress = data['progress'] as Map<String, dynamic>;
    final rawWordList = jsonDecode(
      await rootBundle.loadString('assets/word_list.json'),
    ) as Map<String, dynamic>;
    final words = rawWordList['words'] as List<dynamic>;
    final shared = progress['sharedWords'] as Map<String, dynamic>;
    final lists = progress['lists'] as Map<String, dynamic>;
    final packed = lists['word_list.json'] as Map<String, dynamic>?;
    final savedGame = data['savedGame'];
    if ((packed != null && packed['size'] != words.length) ||
        (savedGame is Map<String, dynamic> &&
            (savedGame['words'] as List<dynamic>).any(
              (word) => (word[0] as int) >= words.length,
            ))) {
      _setImportError(
        _t(
          'This backup does not match the bundled vocabulary list.',
          '此备份与内置词汇表不匹配。',
        ),
      );
      return;
    }
    var counts = packed == null
        ? <int, int>{}
        : _unpackCounts(packed, packed['size'] as int);
    var learned = packed == null
        ? <int>{}
        : _unpackLearned(packed, packed['size'] as int);
    for (var index = 0; index < words.length; index++) {
      final raw = words[index];
      if (raw is! Map<String, dynamic> || raw['word'] is! String) continue;
      final key = (raw['word'] as String).toUpperCase().replaceAll(
        RegExp('[^A-Z]'),
        '',
      );
      final wordProgress = shared[key];
      if (wordProgress is List<dynamic> && wordProgress.length == 2) {
        final count = wordProgress[0] as int;
        if (count > 0) {
          counts[index] = count;
        } else {
          counts.remove(index);
        }
        if (wordProgress[1] == true) {
          learned.add(index);
        } else {
          learned.remove(index);
        }
      }
    }
    final progressSaved = await AppStorage.writeLearningProgress(
      preferences,
      counts,
      learned,
    );
    final gameSaved = savedGame == null
        ? await preferences.remove(AppStorage.savedGameKey)
        : await preferences.setString(
            AppStorage.savedGameKey,
            jsonEncode(savedGame),
          );
    final importedSettings = data['settings'];
    var settingsSaved = true;
    if (importedSettings is Map<String, dynamic>) {
      final normalized = {
        'locale': importedSettings['locale'] == 'zh' ? 'zh' : 'en',
        'theme': importedSettings['theme'],
        'englishVariant': importedSettings['englishVariant'] == 'uk'
            ? 'uk'
            : 'us',
        'wordList': 'word_list.json',
        'wordLevel': importedSettings['wordLevel'] ?? _wordLevel,
        'accentColor': importedSettings['accentColor'] ?? '#2563EB',
        'showChinese': importedSettings['showChinese'] == true,
      };
      settingsSaved = await preferences.setString(
        AppStorage.settingsKey,
        jsonEncode(normalized),
      );
      if (settingsSaved) {
        setState(() {
          _locale = normalized['locale'] as String;
          _theme = normalized['theme'] as String;
          _englishVariant = normalized['englishVariant'] as String;
          _wordLevel = normalized['wordLevel'] as String;
          _accentColor = normalized['accentColor'] as String;
          _accentController.text = _accentColor;
          _showChinese = normalized['showChinese'] as bool;
        });
        widget.onThemeChanged(_toThemeMode(_theme));
        widget.onAccentColorChanged(_toColor(_accentColor));
      }
    }
    if (!mounted) return;
    setState(() {
      _status = progressSaved && gameSaved && settingsSaved
          ? _t('Saved data imported.', '已导入保存的数据。')
          : _t('Could not import all saved data.', '未能导入全部数据。');
      _isError = !progressSaved || !gameSaved || !settingsSaved;
    });
  }

  /// Displays and records a backup import error.
  /// 中文：显示并记录备份导入错误。
  void _setImportError(String message) {
    if (!mounted) return;
    setState(() {
      _status = message;
      _isError = true;
    });
  }

  @override
  void dispose() {
    // Release the accent-color text editing controller.
    _accentController.dispose();
    super.dispose();
  }

  /// Builds a responsive labeled settings row or stacked field.
  /// 中文：构建响应式的带标签设置行或纵向字段。
  Widget _settingField({required String label, required Widget child}) =>
      LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 520) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label),
                  const SizedBox(height: 5),
                  SizedBox(width: double.infinity, child: child),
                ],
              ),
            );
          }
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                Expanded(child: Text(label)),
                const SizedBox(width: 14),
                SizedBox(
                  width: constraints.maxWidth < 620
                      ? constraints.maxWidth * 0.42
                      : 230,
                  child: child,
                ),
              ],
            ),
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    // Builds the localized settings, backup, reset, and about sections.
    final colors = Theme.of(context).colorScheme;
    return Title(
      title: _t('Settings - Crossword English', '设置 - 填字英语'),
      color: colors.primary,
      child: Scaffold(
        appBar: AppBar(title: Text(_t('Settings', '设置'))),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _t('Appearance and language', '外观和语言'),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 12),
                              _settingField(
                                label: _t('Interface language', '界面语言'),
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: _locale,
                                  items: [
                                    DropdownMenuItem(
                                      value: 'en',
                                      child: const Text('English'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'zh',
                                      child: const Text('中文'),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    if (value == null) return;
                                    setState(() => _locale = value);
                                    _saveSettings();
                                  },
                                ),
                              ),
                              _settingField(
                                label: _t('Appearance', '外观'),
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: _theme,
                                  items: [
                                    DropdownMenuItem(
                                      value: 'light',
                                      child: Text(_t('Light', '浅色')),
                                    ),
                                    DropdownMenuItem(
                                      value: 'dark',
                                      child: Text(_t('Dark', '深色')),
                                    ),
                                    DropdownMenuItem(
                                      value: 'system',
                                      child: Text(_t('System', '跟随系统')),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    if (value == null) return;
                                    setState(() => _theme = value);
                                    _saveSettings();
                                  },
                                ),
                              ),
                              _settingField(
                                label: _t(
                                  'English spelling and audio',
                                  '英语拼写和发音',
                                ),
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: _englishVariant,
                                  items: [
                                    DropdownMenuItem(
                                      value: 'us',
                                      child: Text(
                                        _t('American English', '美式英语'),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'uk',
                                      child: Text(
                                        _t('British English', '英式英语'),
                                      ),
                                    ),
                                  ],
                                  onChanged: (value) {
                                    if (value == null) return;
                                    setState(() => _englishVariant = value);
                                    _saveSettings();
                                  },
                                ),
                              ),
                              _settingField(
                                label: _t('Vocabulary level', '词汇级别'),
                                child: DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: _wordLevel,
                                  items: [
                                    for (final level in _levels)
                                      DropdownMenuItem(
                                        value: level.$1,
                                        child: Text(
                                          _levelName(level.$1, level.$2),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (value) {
                                    if (value == null) return;
                                    setState(() => _wordLevel = value);
                                    _saveSettings();
                                  },
                                ),
                              ),
                              _settingField(
                                label: _t('Page color', '页面主题色'),
                                child: Row(
                                  children: [
                                    IconButton(
                                      key: const ValueKey(
                                        'accent-color-picker',
                                      ),
                                      tooltip: _t('Choose color', '选择颜色'),
                                      onPressed: _pickAccentColor,
                                      icon: Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          color: _toColor(_accentColor),
                                          borderRadius: BorderRadius.circular(
                                            7,
                                          ),
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: TextField(
                                        controller: _accentController,
                                        decoration: const InputDecoration(
                                          hintText: '#2563EB',
                                          isDense: true,
                                        ),
                                        inputFormatters: [
                                          LengthLimitingTextInputFormatter(7),
                                        ],
                                        onSubmitted: (_) => _applyAccentColor(),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: _t('Apply color', '应用颜色'),
                                      onPressed: _applyAccentColor,
                                      icon: const Icon(Icons.check),
                                    ),
                                  ],
                                ),
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  _t(
                                    'Show Chinese meanings in clues',
                                    '在提示中显示中文释义',
                                  ),
                                ),
                                value: _showChinese,
                                onChanged: (value) {
                                  setState(() => _showChinese = value);
                                  _saveSettings();
                                },
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _resetSettings,
                                icon: const Icon(Icons.restart_alt),
                                label: Text(
                                  _t(
                                    'Reset settings and learning progress',
                                    '重置设置和学习进度',
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: colors.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _t('Data backup', '数据备份'),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _t(
                                  'Export or import your saved game, learning progress, and settings.',
                                  '导出或导入已保存的游戏、学习进度和设置。',
                                ),
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                spacing: 10,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _exportData,
                                    icon: const Icon(
                                      Icons.file_upload_outlined,
                                    ),
                                    label: Text(_t('Export data', '导出数据')),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _importData,
                                    icon: const Icon(
                                      Icons.file_download_outlined,
                                    ),
                                    label: Text(_t('Import data', '导入数据')),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _t('About', '关于'),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 12),
                              _settingField(
                                label: _t('Developers', '开发者'),
                                child: Text(
                                  _t(
                                    'code by SheepStand and Github Copilot, audio by Phonon, word list by Doubao',
                                    '代码由SheepStand与Github Copilot编写，单词读音由Phonon模型生成，单词表由Doubao生成',
                                  ),
                                ),
                              ),
                              _settingField(
                                label: _t('License', '许可证'),
                                child: const Text('GNU GPLv3'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_status.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          _status,
                          style: TextStyle(
                            color: _isError ? colors.error : colors.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  /// Formats vocabulary-level names for the selected interface language.
  /// 中文：根据界面语言格式化词汇级别名称。
  String _levelName(String key, String fallback) {
    if (_isChinese) return fallback;
    return switch (key) {
      'primary' => 'Primary',
      'junior' => 'Junior high',
      'senior' => 'Senior high',
      'cet4' => 'College CET 4',
      'cet6' => 'College CET 6',
      _ => key,
    };
  }
}

class _AccentColorPicker extends StatefulWidget {
  const _AccentColorPicker({
    required this.initialColor,
    required this.isChinese,
  });

  final Color initialColor;
  final bool isChinese;

  @override
  State<_AccentColorPicker> createState() => _AccentColorPickerState();
}

class _AccentColorPickerState extends State<_AccentColorPicker> {
  late HSVColor _color;

  @override
  void initState() {
    // Initialize RGB sliders and preview state from the picker color.
    super.initState();
    _color = HSVColor.fromColor(widget.initialColor);
  }

  String get _hexColor =>
      '#${(_color.toColor().toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  /// Builds one hue, saturation, or brightness slider for the accent picker.
  /// 中文：为主题色选择器构建色相、饱和度或亮度滑块。
  Widget _colorSlider({
    required String label,
    required ValueKey<String> key,
    required double value,
    required double max,
    required int divisions,
    required Color activeColor,
    required ValueChanged<double> onChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      Slider(
        key: key,
        value: value,
        min: 0,
        max: max,
        divisions: divisions,
        activeColor: activeColor,
        onChanged: onChanged,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final selectedColor = _color.toColor();
    final isChinese = widget.isChinese;
    return AlertDialog(
      title: Text(isChinese ? '选择页面主题色' : 'Choose page color'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  key: const ValueKey('accent-color-preview'),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: selectedColor,
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  _hexColor,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _colorSlider(
              label: isChinese ? '色相' : 'Hue',
              key: const ValueKey('accent-hue'),
              value: _color.hue,
              max: 360,
              divisions: 360,
              activeColor: HSVColor.fromAHSV(1, _color.hue, 1, 1).toColor(),
              onChanged: (hue) => setState(() => _color = _color.withHue(hue)),
            ),
            _colorSlider(
              label: isChinese ? '饱和度' : 'Saturation',
              key: const ValueKey('accent-saturation'),
              value: _color.saturation,
              max: 1,
              divisions: 100,
              activeColor: selectedColor,
              onChanged: (saturation) =>
                  setState(() => _color = _color.withSaturation(saturation)),
            ),
            _colorSlider(
              label: isChinese ? '亮度' : 'Brightness',
              key: const ValueKey('accent-brightness'),
              value: _color.value,
              max: 1,
              divisions: 100,
              activeColor: selectedColor,
              onChanged: (brightness) =>
                  setState(() => _color = _color.withValue(brightness)),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(isChinese ? '取消' : 'Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, selectedColor),
          child: Text(isChinese ? '应用' : 'Apply'),
        ),
      ],
    );
  }
}
