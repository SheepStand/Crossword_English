import 'dart:convert';
import 'dart:ui' show AppExitResponse;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_storage.dart';
import 'crossword_game.dart';
import 'settings_page.dart';
import 'words_page.dart';

void main() {
  // Starts the app and mounts the root application widget.
  runApp(const CrosswordApp());
}

class CrosswordApp extends StatefulWidget {
  const CrosswordApp({super.key});

  @override
  State<CrosswordApp> createState() => _CrosswordAppState();
}

class _CrosswordAppState extends State<CrosswordApp> {
  ThemeMode _themeMode = ThemeMode.system;
  Color _accentColor = const Color(0xFF2563EB);

  /// Updates the app-wide theme mode.
  void _setThemeMode(ThemeMode mode) => setState(() => _themeMode = mode);

  /// Updates the app-wide accent color.
  void _setAccentColor(Color color) => setState(() => _accentColor = color);

  @override
  Widget build(BuildContext context) {
    // Builds the app-wide Material themes and crossword home page.
    return MaterialApp(
      title: 'Crossword English',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _accentColor,
          surface: const Color(0xFFF5F7FB),
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _accentColor,
          brightness: Brightness.dark,
          surface: const Color(0xFF171B28),
        ),
        scaffoldBackgroundColor: const Color(0xFF111522),
        useMaterial3: true,
      ),
      home: CrosswordPage(
        onThemeChanged: _setThemeMode,
        onAccentColorChanged: _setAccentColor,
        accentColor: _accentColor,
        themeMode: _themeMode,
      ),
    );
  }
}

class CrosswordPage extends StatefulWidget {
  const CrosswordPage({
    super.key,
    required this.onThemeChanged,
    required this.onAccentColorChanged,
    required this.accentColor,
    required this.themeMode,
  });

  final ValueChanged<ThemeMode> onThemeChanged;
  final ValueChanged<Color> onAccentColorChanged;
  final Color accentColor;
  final ThemeMode themeMode;

  @override
  State<CrosswordPage> createState() => _CrosswordPageState();
}

enum _LeaveChoice { stay, leave, save }

class _CrosswordPageState extends State<CrosswordPage> {
  final Map<int, String> _letters = {};
  final Map<int, TextEditingController> _controllers = {};
  final Map<int, FocusNode> _focusNodes = {};
  final Map<int, int> _correctCounts = {};
  final Set<int> _countedWords = {};
  final Set<int> _learnedWords = {};
  final Set<int> _incorrectCells = {};

  SharedPreferences? _preferences;
  List<VocabularyEntry> _sourceEntries = [];
  List<CrosswordWord> _wordBank = [];
  List<(String, String)> _levels = [];
  CrosswordPuzzle? _puzzle;
  PlacedWord? _activeWord;
  String _level = AppStorage.defaultWordLevel;
  String _status = 'Loading the vocabulary...';
  bool _isLoading = true;
  bool _useUkSpelling = AppStorage.defaultEnglishVariant == 'uk';
  bool _showChinese = AppStorage.defaultShowChinese;
  bool _isChineseUi = AppStorage.defaultLocale == 'zh';
  bool _answersRevealed = false;
  bool _isStatusError = false;
  bool _isGameSaved = false;
  bool _approvedToExit = false;
  late final AppLifecycleListener _lifecycleListener;

  bool get _isPuzzleComplete {
    final puzzle = _puzzle;
    return puzzle != null && puzzle.words.every(_isWordCorrect);
  }

  bool get _shouldWarnBeforeLeaving =>
      !_isLoading && _puzzle != null && !_isPuzzleComplete && !_isGameSaved;

  bool get _isDark {
    final mode = widget.themeMode;
    return mode == ThemeMode.dark ||
        (mode == ThemeMode.system &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);
  }

  @override
  void initState() {
    // Registers app-lifecycle exit handling and starts data initialization.
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onExitRequested: _handleExitRequest,
    );
    _initialize();
  }

  /// Handles desktop app-close requests and asks before abandoning unsaved play.
  Future<AppExitResponse> _handleExitRequest() async {
    if (_approvedToExit) return AppExitResponse.exit;
    if (!await _confirmLeavingGame()) return AppExitResponse.cancel;
    _approvedToExit = true;
    return AppExitResponse.exit;
  }

  /// Shows stay, leave, or save choices for an unfinished unsaved puzzle.
  Future<bool> _confirmLeavingGame() async {
    if (!_shouldWarnBeforeLeaving) return true;
    final choice = await showDialog<_LeaveChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('Unsaved crossword', '填字游戏尚未保存')),
        content: Text(
          _t(
            'This crossword is incomplete and has not been saved. What would you like to do?',
            '当前填字游戏尚未完成且未保存。请选择接下来的操作。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _LeaveChoice.stay),
            child: Text(_t('Stay', '留下')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _LeaveChoice.leave),
            child: Text(_t('Leave without saving', '不保存并离开')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _LeaveChoice.save),
            child: Text(_t('Save and leave', '保存并离开')),
          ),
        ],
      ),
    );
    if (!mounted || choice == null || choice == _LeaveChoice.stay) {
      return false;
    }
    if (choice == _LeaveChoice.leave) return true;
    return _saveGame();
  }

  /// Confirms that the player intentionally wants to reveal every answer.
  Future<bool> _confirmShowAnswers() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('Show answers?', '显示答案？')),
        content: Text(
          _t(
            'Are you sure you want to reveal all answers for this crossword?',
            '确定要显示这道填字游戏的所有答案吗？',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_t('Cancel', '取消')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_t('Show answers', '显示答案')),
          ),
        ],
      ),
    );
    return mounted && confirmed == true;
  }

  /// Starts a new puzzle after confirming that current progress may be discarded.
  Future<void> _startNewPuzzleWithConfirmation() async {
    if (!await _confirmLeavingGame() || !mounted) return;
    setState(_startNewPuzzle);
  }

  /// Loads assets, preferences, learning progress, and an initial puzzle.
  Future<void> _initialize() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final rawWordList = await rootBundle.loadString('assets/word_list.json');
      final data = jsonDecode(rawWordList) as Map<String, dynamic>;
      final words = data['words'] as List<dynamic>;
      final metadata = data['meta'] as Map<String, dynamic>?;
      final levels = (metadata?['levels'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(
            (level) => (
              level['key'] is String ? level['key'] as String : '',
              level['name'] is String ? level['name'] as String : '',
            ),
          )
          .where((level) => level.$1.isNotEmpty)
          .toList();
      final entries = <VocabularyEntry>[];
      for (var index = 0; index < words.length; index++) {
        final item = words[index];
        if (item is Map<String, dynamic>) {
          entries.add(VocabularyEntry.fromJson(item, index));
        }
      }

      final settings = AppStorage.readJsonMap(
        preferences,
        AppStorage.settingsKey,
      );
      final counts = AppStorage.readCorrectCounts(preferences);
      final learned = AppStorage.readLearnedWords(preferences);
      final theme = settings['theme'] is String
          ? switch (settings['theme']) {
              'dark' => ThemeMode.dark,
              'system' => ThemeMode.system,
              'light' => ThemeMode.light,
              _ => ThemeMode.system,
            }
          : settings['dark'] == true
          ? ThemeMode.dark
          : settings.containsKey('dark')
          ? ThemeMode.light
          : ThemeMode.system;
      final colorValue = settings['accentColor'];
      final accent =
          colorValue is String &&
              RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(colorValue)
          ? _colorFromHex(colorValue)
          : const Color(0xFF2563EB);
      widget.onThemeChanged(theme);
      widget.onAccentColorChanged(accent);
      if (!mounted) return;
      setState(() {
        _preferences = preferences;
        _sourceEntries = entries;
        _levels = levels;
        final savedLevel = settings['wordLevel'] ?? settings['level'];
        _level = levels.any((level) => level.$1 == savedLevel)
            ? savedLevel as String
            : levels.any((level) => level.$1 == AppStorage.defaultWordLevel)
            ? AppStorage.defaultWordLevel
            : levels.firstOrNull?.$1 ?? AppStorage.defaultWordLevel;
        _useUkSpelling =
            settings['englishVariant'] == 'uk' || settings['uk'] == true;
        _showChinese = settings.containsKey('showChinese')
            ? settings['showChinese'] == true
            : AppStorage.defaultShowChinese;
        _isChineseUi = settings['locale'] is String
            ? settings['locale'] == 'zh'
            : settings['chineseUi'] == true || !settings.containsKey('locale');
        _correctCounts.addAll(counts);
        _learnedWords.addAll(learned);
        _isLoading = false;
        _wordBank = _makeWordBank();
        _startNewPuzzle();
      });
    } catch (error, stackTrace) {
      debugPrint('Unable to initialize the crossword: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isStatusError = true;
        _status = _t(
          'Could not load the word list or saved settings.',
          '无法加载词汇表或已保存的设置。',
        );
      });
    }
  }

  /// Decodes a persisted JSON object and ignores non-object values.
  Map<String, dynamic> _decodeMap(String? value) {
    if (value == null) return {};
    final decoded = jsonDecode(value);
    return decoded is Map<String, dynamic> ? decoded : {};
  }

  /// Converts a hexadecimal settings string into a Flutter color.
  Color _colorFromHex(String value) =>
      Color(0xFF000000 | int.parse(value.substring(1), radix: 16));

  /// Converts a Flutter color into a six-digit hexadecimal settings string.
  String _colorToHex(Color color) =>
      '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';

  /// Builds the current puzzle word bank from level and English variant.
  List<CrosswordWord> _makeWordBank() =>
      _wordBankFor(level: _level, useUkSpelling: _useUkSpelling);

  /// Disposes and clears all text controllers and focus nodes for cells.
  void _clearCellInputs() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    _controllers.clear();
    _focusNodes.clear();
    _letters.clear();
    _incorrectCells.clear();
  }

  /// Recreates controllers and focus nodes for every playable puzzle cell.
  void _createCellInputs() {
    _clearCellInputs();
    final puzzle = _puzzle;
    if (puzzle == null) return;
    for (var row = 0; row < CrosswordPuzzle.boardSize; row++) {
      for (var col = 0; col < CrosswordPuzzle.boardSize; col++) {
        if (puzzle.grid[row][col] == null) continue;
        final index = _cellIndex(row, col);
        _controllers[index] = TextEditingController();
        _focusNodes[index] = FocusNode();
      }
    }
  }

  /// Converts board coordinates into a flat saved-letter index.
  int _cellIndex(int row, int col) => row * CrosswordPuzzle.boardSize + col;

  /// Generates a fresh puzzle and resets current-answer state.
  void _startNewPuzzle() {
    _puzzle = CrosswordPuzzle.generate(
      _wordBank,
      correctCounts: _correctCounts,
      learnedWords: _learnedWords,
    );
    _activeWord = null;
    _countedWords.clear();
    _answersRevealed = false;
    _isGameSaved = false;
    _isStatusError = false;
    _status = _puzzle == null
        ? _t('No eligible words remain at this level.', '此级别没有可用的单词了。')
        : _t(
            'New crossword ready. Fill the numbered squares using the clues.',
            '新谜题已准备好，请根据提示填写带编号的方格。',
          );
    _createCellInputs();
  }

  /// Persists interface, theme, vocabulary, and clue preferences.
  Future<void> _saveSettings({ThemeMode? themeMode, bool? dark}) async {
    final preferences = _preferences;
    if (preferences == null) return;
    final selectedTheme =
        themeMode?.name ??
        (dark == null
            ? widget.themeMode.name
            : dark
            ? 'dark'
            : 'light');
    final saved = await preferences.setString(
      AppStorage.settingsKey,
      jsonEncode({
        'locale': _isChineseUi ? 'zh' : 'en',
        'theme': selectedTheme,
        'englishVariant': _useUkSpelling ? 'uk' : 'us',
        'wordList': 'word_list.json',
        'wordLevel': _level,
        'accentColor': _colorToHex(widget.accentColor),
        'showChinese': _showChinese,
      }),
    );
    if (!saved && mounted) {
      setState(() {
        _status = _t('Could not save settings.', '无法保存设置。');
        _isStatusError = true;
      });
    }
  }

  /// Persists correct-answer and learned-word progress.
  Future<void> _saveProgress() async {
    final preferences = _preferences;
    if (preferences == null) return;
    final saved = await AppStorage.writeLearningProgress(
      preferences,
      _correctCounts,
      _learnedWords,
    );
    if (!saved && mounted) {
      setState(() {
        _status = _t('Could not save learning progress.', '无法保存学习进度。');
        _isStatusError = true;
      });
    }
  }

  /// Selects English or Chinese UI text.
  String _t(String english, String chinese) => _isChineseUi ? chinese : english;

  /// Changes vocabulary level after confirming unsaved-progress handling.
  Future<void> _changeLevel(String? level) async {
    if (level == null || level == _level) return;
    if (!await _confirmLeavingGame() || !mounted) return;
    setState(() {
      _level = level;
      _wordBank = _makeWordBank();
      _startNewPuzzle();
    });
    await _saveSettings();
  }

  /// Toggles Chinese meanings in crossword clues.
  Future<void> _toggleChineseClues(bool value) async {
    setState(() => _showChinese = value);
    await _saveSettings();
  }

  /// Applies and persists a selected Light, Dark, or System theme.
  Future<void> _changeTheme(ThemeMode mode) async {
    widget.onThemeChanged(mode);
    await _saveSettings(themeMode: mode);
    if (mounted) setState(() {});
  }

  /// Opens Settings after unsaved-game confirmation and refreshes preferences afterward.
  Future<void> _openSettings() async {
    if (!await _confirmLeavingGame() || !mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          onThemeChanged: widget.onThemeChanged,
          onAccentColorChanged: widget.onAccentColorChanged,
        ),
      ),
    );
    await _refreshFromStorage();
  }

  /// Opens the Word List after unsaved-game confirmation and refreshes progress afterward.
  Future<void> _openWordList() async {
    if (!await _confirmLeavingGame() || !mounted) return;
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const WordsPage()));
    await _refreshFromStorage();
  }

  /// Reloads settings and learning progress after a secondary page is closed.
  Future<void> _refreshFromStorage() async {
    final preferences = _preferences;
    if (preferences == null) return;
    final settings = AppStorage.readJsonMap(
      preferences,
      AppStorage.settingsKey,
    );
    final counts = AppStorage.readCorrectCounts(preferences);
    final learned = AppStorage.readLearnedWords(preferences);
    final selectedLevel = settings['wordLevel'] ?? settings['level'];
    final nextLevel = _levels.any((level) => level.$1 == selectedLevel)
        ? selectedLevel as String
        : _levels.any((level) => level.$1 == AppStorage.defaultWordLevel)
        ? AppStorage.defaultWordLevel
        : _level;
    final nextVariant =
        settings['englishVariant'] == 'uk' || settings['uk'] == true;
    final nextChinese = settings['locale'] is String
        ? settings['locale'] == 'zh'
        : settings['chineseUi'] == true || !settings.containsKey('locale');
    final nextShowChinese = settings.containsKey('showChinese')
        ? settings['showChinese'] == true
        : AppStorage.defaultShowChinese;
    final theme = switch (settings['theme']) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      'light' => ThemeMode.light,
      _ =>
        settings['dark'] == true
            ? ThemeMode.dark
            : settings.containsKey('dark')
            ? ThemeMode.light
            : ThemeMode.system,
    };
    final colorValue = settings['accentColor'];
    final accent =
        colorValue is String &&
            RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(colorValue)
        ? _colorFromHex(colorValue)
        : const Color(0xFF2563EB);
    widget.onThemeChanged(theme);
    widget.onAccentColorChanged(accent);
    if (!mounted) return;
    setState(() {
      final configurationChanged =
          nextLevel != _level || nextVariant != _useUkSpelling;
      _level = nextLevel;
      _useUkSpelling = nextVariant;
      _isChineseUi = nextChinese;
      _showChinese = nextShowChinese;
      _correctCounts
        ..clear()
        ..addAll(counts);
      _learnedWords
        ..clear()
        ..addAll(learned);
      if (configurationChanged) {
        _wordBank = _makeWordBank();
        _startNewPuzzle();
      }
    });
    await SystemChrome.setApplicationSwitcherDescription(
      ApplicationSwitcherDescription(
        label: nextChinese ? '填字游戏 - 填字英语' : 'Crossword - Crossword English',
        primaryColor: accent.toARGB32(),
      ),
    );
  }

  /// Selects across/down word direction when a cell belongs to both words.
  void _selectCell(int row, int col) {
    final puzzle = _puzzle;
    if (puzzle == null) return;
    final cell = puzzle.grid[row][col]!;
    final across = cell.across;
    final down = cell.down;
    final current = _activeWord;
    if (across != null && down != null && current?.contains(row, col) == true) {
      _activeWord = current == across ? down : across;
    } else if (current?.contains(row, col) != true) {
      _activeWord = across ?? down;
    }
    setState(() {});
  }

  /// Activates a clue word and focuses its first or requested letter.
  void _focusWord(PlacedWord word, {int index = 0}) {
    _activeWord = word;
    final focusNode =
        _focusNodes[_cellIndex(word.rowAt(index), word.colAt(index))];
    focusNode?.requestFocus();
    setState(() {});
  }

  /// Normalizes typed letters, advances focus, and marks the game unsaved.
  void _handleLetterChanged(PlacedWord word, int row, int col, String value) {
    final index = _cellIndex(row, col);
    final letter = value.toUpperCase().replaceAll(RegExp('[^A-Z]'), '');
    _letters.remove(index);
    if (letter.isNotEmpty) _letters[index] = letter[0];
    if (value != letter && _controllers[index]!.text != letter) {
      _controllers[index]!.value = TextEditingValue(
        text: letter,
        selection: TextSelection.collapsed(offset: letter.length),
      );
    }
    _incorrectCells.clear();
    _isGameSaved = false;

    if (letter.isNotEmpty) {
      final active = _activeWord?.contains(row, col) == true
          ? _activeWord!
          : word;
      _activeWord = active;
      for (var i = 0; i < active.length; i++) {
        if (active.rowAt(i) != row || active.colAt(i) != col) continue;
        if (i + 1 < active.length) {
          _focusNodes[_cellIndex(active.rowAt(i + 1), active.colAt(i + 1))]
              ?.requestFocus();
        }
        break;
      }
    }
    setState(() {});
  }

  /// Handles backspace, previous-letter, and arrow-key navigation in a cell.
  KeyEventResult _handleCellKey(
    KeyEvent event,
    int row,
    int col,
    PlacedWord word,
  ) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final keyboard = event.logicalKey;
    if (keyboard == LogicalKeyboardKey.backspace &&
        (_letters[_cellIndex(row, col)] ?? '').isEmpty) {
      final active = _activeWord?.contains(row, col) == true
          ? _activeWord!
          : word;
      for (var i = 1; i < active.length; i++) {
        if (active.rowAt(i) != row || active.colAt(i) != col) continue;
        _focusNodes[_cellIndex(active.rowAt(i - 1), active.colAt(i - 1))]
            ?.requestFocus();
        return KeyEventResult.handled;
      }
    }
    final move = switch (keyboard) {
      LogicalKeyboardKey.arrowRight => (0, 1),
      LogicalKeyboardKey.arrowLeft => (0, -1),
      LogicalKeyboardKey.arrowDown => (1, 0),
      LogicalKeyboardKey.arrowUp => (-1, 0),
      _ => null,
    };
    if (move != null) {
      final targetRow = row + move.$1;
      final targetCol = col + move.$2;
      final target = _cellIndex(targetRow, targetCol);
      if (_focusNodes.containsKey(target)) {
        _focusNodes[target]!.requestFocus();
        _selectCell(targetRow, targetCol);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  /// Reports whether every letter in a placed word matches its answer.
  bool _isWordCorrect(PlacedWord word) {
    for (var index = 0; index < word.length; index++) {
      if (_letters[_cellIndex(word.rowAt(index), word.colAt(index))] !=
          word.entry.answer[index]) {
        return false;
      }
    }
    return true;
  }

  int get _filledCount => _letters.length;

  /// Checks all placed words, highlights mistakes, and records learning progress.
  void _checkAnswers() {
    final puzzle = _puzzle;
    if (puzzle == null) return;
    var correct = 0;
    final learnedNow = <int>[];
    _incorrectCells.clear();
    for (final word in puzzle.words) {
      if (_isWordCorrect(word)) {
        correct++;
        if (!_answersRevealed && _countedWords.add(word.entry.sourceIndex)) {
          final count = _correctCounts[word.entry.sourceIndex] ?? 0;
          if (count < 3) {
            _correctCounts[word.entry.sourceIndex] = count + 1;
            learnedNow.add(word.entry.sourceIndex);
          }
        }
      } else {
        for (var index = 0; index < word.length; index++) {
          final row = word.rowAt(index);
          final col = word.colAt(index);
          final letter = _letters[_cellIndex(row, col)];
          if (letter != null && letter != word.entry.answer[index]) {
            _incorrectCells.add(_cellIndex(row, col));
          }
        }
      }
    }
    setState(() {
      final complete = correct == puzzle.words.length;
      _status = complete
          ? _t('Excellent! You completed the crossword.', '太棒了！你完成了填字游戏。')
          : _t(
              '$correct of ${puzzle.words.length} words are correct.',
              '$correct / ${puzzle.words.length} 个单词正确。',
            );
      if (learnedNow.isNotEmpty && !complete) {
        _status = _t(
          'Recorded ${learnedNow.length} correct answers. $_status',
          '已记录 ${learnedNow.length} 个正确答案。$_status',
        );
      }
      _isStatusError = false;
    });
    if (learnedNow.isNotEmpty) _saveProgress();
  }

  /// Confirms and reveals every answer in the current puzzle.
  Future<void> _showAnswers() async {
    final puzzle = _puzzle;
    if (puzzle == null) return;
    if (!await _confirmShowAnswers()) return;
    setState(() {
      for (final word in puzzle.words) {
        for (var index = 0; index < word.length; index++) {
          final row = word.rowAt(index);
          final col = word.colAt(index);
          _letters[_cellIndex(row, col)] = word.entry.answer[index];
          _controllers[_cellIndex(row, col)]!.text = word.entry.answer[index];
        }
      }
      _answersRevealed = true;
      _incorrectCells.clear();
      _status = _t('The answers are shown.', '答案已显示。');
      _isStatusError = false;
    });
  }

  /// Serializes placements and entered letters to device preferences.
  Future<bool> _saveGame() async {
    final puzzle = _puzzle;
    final preferences = _preferences;
    if (puzzle == null || preferences == null) return false;
    final saved = await preferences.setString(
      AppStorage.savedGameKey,
      jsonEncode({
        'version': 1,
        'wordList': 'word_list.json',
        'wordLevel': _level,
        'englishVariant': _useUkSpelling ? 'uk' : 'us',
        'showChinese': _showChinese,
        'locale': _isChineseUi ? 'zh' : 'en',
        'revealed': _answersRevealed,
        'words': [
          for (final word in puzzle.words)
            [word.entry.sourceIndex, word.row, word.col, word.direction.name],
        ],
        'letters': [
          for (final entry in _letters.entries) [entry.key, entry.value],
        ],
        'counted': _countedWords.toList(),
      }),
    );
    if (!mounted) return false;
    setState(() {
      _isGameSaved = saved;
      _status = saved
          ? _t('Game saved on this device.', '游戏已保存到此设备。')
          : _t('Could not save the game.', '无法保存游戏。');
      _isStatusError = !saved;
    });
    return saved;
  }

  /// Restores and validates a saved puzzle, letters, and answer state.
  Future<void> _loadGame() async {
    if (!await _confirmLeavingGame() || !mounted) return;
    final raw = _preferences?.getString(AppStorage.savedGameKey);
    if (raw == null) {
      setState(() {
        _status = _t('There is no saved game on this device.', '此设备上没有已保存的游戏。');
        _isStatusError = false;
      });
      return;
    }
    final saved = _decodeMap(raw);
    final legacy = saved['placements'] is List<dynamic>;
    final rawPlacements = legacy ? saved['placements'] : saved['words'];
    if (saved['version'] != 1 ||
        rawPlacements is! List<dynamic> ||
        (!legacy && saved['wordList'] != 'word_list.json')) {
      _showInvalidSave();
      return;
    }
    final savedLevel = (legacy ? saved['level'] : saved['wordLevel']) is String
        ? (legacy ? saved['level'] : saved['wordLevel']) as String
        : _level;
    final savedVariant = legacy
        ? saved['uk'] == true
              ? 'uk'
              : 'us'
        : saved['englishVariant'] == 'uk'
        ? 'uk'
        : saved['englishVariant'] == 'us'
        ? 'us'
        : _useUkSpelling
        ? 'uk'
        : 'us';
    if (!_levels.any((level) => level.$1 == savedLevel)) {
      _showInvalidSave();
      return;
    }
    final nextBank = _wordBankFor(
      level: savedLevel,
      useUkSpelling: savedVariant == 'uk',
    );
    final parsedPlacements = <Map<String, dynamic>>[];
    for (final placement in rawPlacements) {
      if (legacy) {
        if (placement is! Map<String, dynamic>) {
          _showInvalidSave();
          return;
        }
        parsedPlacements.add(placement);
      } else {
        if (placement is! List<dynamic> ||
            placement.length != 4 ||
            placement[0] is! int ||
            placement[1] is! int ||
            placement[2] is! int ||
            (placement[3] != 'across' && placement[3] != 'down')) {
          _showInvalidSave();
          return;
        }
        parsedPlacements.add({
          'sourceIndex': placement[0],
          'row': placement[1],
          'col': placement[2],
          'direction': placement[3],
        });
      }
    }
    final puzzle = CrosswordPuzzle.restore(nextBank, parsedPlacements);
    final savedLetters = saved['letters'];
    if (puzzle == null || savedLetters is! List<dynamic>) {
      _showInvalidSave();
      return;
    }
    final letters = <int, String>{};
    for (final item in savedLetters) {
      if (item is! List<dynamic> ||
          item.length != 2 ||
          item[0] is! int ||
          item[1] is! String ||
          !RegExp(r'^[A-Z]$').hasMatch(item[1] as String)) {
        _showInvalidSave();
        return;
      }
      final index = item[0] as int;
      final row = index ~/ CrosswordPuzzle.boardSize;
      final col = index % CrosswordPuzzle.boardSize;
      if (index < 0 ||
          index >= CrosswordPuzzle.boardSize * CrosswordPuzzle.boardSize ||
          puzzle.grid[row][col] == null) {
        _showInvalidSave();
        return;
      }
      letters[index] = item[1] as String;
    }
    final counted = saved['counted'];
    if (counted is! List<dynamic> || counted.any((value) => value is! int)) {
      _showInvalidSave();
      return;
    }

    setState(() {
      _level = savedLevel;
      _useUkSpelling = savedVariant == 'uk';
      if (saved['showChinese'] is bool) {
        _showChinese = saved['showChinese'] as bool;
      }
      if (saved['locale'] == 'zh' || saved['locale'] == 'en') {
        _isChineseUi = saved['locale'] == 'zh';
      }
      _wordBank = nextBank;
      _puzzle = puzzle;
      _activeWord = null;
      _countedWords
        ..clear()
        ..addAll(counted.whereType<int>());
      _answersRevealed = saved['revealed'] == true;
      _isGameSaved = true;
      _isStatusError = false;
      _status = _t('Saved game loaded.', '已加载保存的游戏。');
      _createCellInputs();
      _letters.addAll(letters);
      for (final entry in letters.entries) {
        _controllers[entry.key]!.text = entry.value;
      }
    });
    await _saveSettings();
  }

  /// Creates puzzle words from vocabulary entries for a level and spelling variant.
  List<CrosswordWord> _wordBankFor({
    required String level,
    required bool useUkSpelling,
  }) {
    final seen = <String>{};
    final result = <CrosswordWord>[];
    for (final entry in _sourceEntries) {
      if (entry.level != level) continue;
      final spelling = useUkSpelling ? entry.ukSpelling : entry.usSpelling;
      final answer = spelling.toUpperCase().replaceAll(RegExp('[^A-Z]'), '');
      if (answer.isEmpty ||
          answer.length > CrosswordPuzzle.maxWordLength ||
          !seen.add(answer)) {
        continue;
      }
      result.add(
        CrosswordWord(
          answer: answer,
          sourceIndex: entry.sourceIndex,
          partOfSpeech: entry.partOfSpeech,
          meaningEn: entry.meaningEn,
          meaningZh: entry.meaningZh,
        ),
      );
    }
    return result;
  }

  /// Shows a localized error after detecting invalid saved-game data.
  void _showInvalidSave() {
    setState(() {
      _status = _t('The saved game is invalid.', '保存的游戏数据无效。');
      _isStatusError = true;
    });
  }

  /// Chooses a board-cell background for incorrect, selected, or normal state.
  Color _cellFillColor(BuildContext context, int index, bool selected) {
    final colors = Theme.of(context).colorScheme;
    if (_incorrectCells.contains(index)) {
      return _isDark ? const Color(0xFF472725) : const Color(0xFFFFF0EF);
    }
    if (selected) {
      return colors.primary.withValues(alpha: _isDark ? 0.3 : 0.1);
    }
    return _isDark ? const Color(0xFF242A3B) : Colors.white;
  }

  /// Builds one playable or blank crossword grid cell.
  Widget _buildCell(BuildContext context, int row, int col, double cellSize) {
    final cell = _puzzle!.grid[row][col];
    final colors = Theme.of(context).colorScheme;
    if (cell == null) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: _isDark ? const Color(0xFF111522) : const Color(0xFFE5EAF2),
          border: Border.all(
            color: _isDark ? const Color(0xFF111522) : const Color(0xFFE5EAF2),
            width: 0.6,
          ),
        ),
      );
    }
    final index = _cellIndex(row, col);
    final active = _activeWord?.contains(row, col) == true;
    final solved = _puzzle!.words.any(
      (word) => word.contains(row, col) && _isWordCorrect(word),
    );
    final background = _cellFillColor(context, index, active);
    return Focus(
      onKeyEvent: (node, event) =>
          _handleCellKey(event, row, col, cell.across ?? cell.down!),
      child: GestureDetector(
        onTap: () => _selectCell(row, col),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            border: Border.all(
              color: active ? colors.primary : const Color(0xFF8D96AA),
              width: active ? 1.5 : 0.65,
            ),
          ),
          child: Stack(
            children: [
              if (cell.number != null)
                Positioned(
                  top: 1,
                  left: 2,
                  child: Text(
                    '${cell.number}',
                    style: TextStyle(
                      color: _isDark
                          ? const Color(0xFFAAB3C7)
                          : const Color(0xFF586174),
                      fontSize: cellSize * 0.22,
                      height: 1,
                    ),
                  ),
                ),
              TextField(
                controller: _controllers[index],
                focusNode: _focusNodes[index],
                maxLength: 1,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                style: TextStyle(
                  color: _incorrectCells.contains(index)
                      ? colors.error
                      : solved
                      ? const Color(0xFF14804A)
                      : _isDark
                      ? const Color(0xFFF1F3FA)
                      : const Color(0xFF1C2340),
                  fontSize: cellSize * 0.44,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp('[a-zA-Z]')),
                  LengthLimitingTextInputFormatter(1),
                ],
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  counterText: '',
                  contentPadding: EdgeInsets.only(top: 5),
                  isDense: true,
                ),
                onTap: () => _selectCell(row, col),
                onChanged: (value) => _handleLetterChanged(
                  cell.across ?? cell.down!,
                  row,
                  col,
                  value,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Builds the responsive, scrollable crossword board.
  Widget _buildBoard(BuildContext context, CrosswordPuzzle puzzle) {
    final bounds = puzzle.bounds;
    return LayoutBuilder(
      builder: (context, constraints) {
        final cellSize = ((constraints.maxWidth - 24) / bounds.colCount).clamp(
          20.0,
          36.0,
        );
        final boardWidth = bounds.colCount * cellSize;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: boardWidth,
            height: bounds.rowCount * cellSize,
            child: GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: bounds.rowCount * bounds.colCount,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: bounds.colCount,
              ),
              itemBuilder: (context, index) {
                final row = bounds.minRow + index ~/ bounds.colCount;
                final col = bounds.minCol + index % bounds.colCount;
                return _buildCell(context, row, col, cellSize);
              },
            ),
          ),
        );
      },
    );
  }

  /// Builds one numbered Across or Down clue list.
  Widget _buildClueList(
    BuildContext context,
    WordDirection direction,
    String title,
  ) {
    final words = _puzzle!.wordsIn(direction);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        for (final word in words)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _focusWord(word),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 6,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 25,
                        child: Text(
                          '${word.number}.',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${word.entry.partOfSpeech.isEmpty ? '' : '${word.entry.partOfSpeech} '}${(_showChinese ? word.entry.meaningZh : word.entry.meaningEn).isEmpty
                              ? _t('Meaning unavailable', '暂无释义')
                              : _showChinese
                              ? word.entry.meaningZh
                              : word.entry.meaningEn} (${word.length})',
                          style: TextStyle(
                            height: 1.4,
                            color: _isWordCorrect(word)
                                ? const Color(0xFF14804A)
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Builds puzzle actions, level, Chinese-clue, and theme controls.
  Widget _buildToolbar(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 9,
      runSpacing: 9,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _ActionButton(
          icon: Icons.check_circle_outline,
          label: _t('Check answers', '检查答案'),
          onPressed: _puzzle == null ? null : _checkAnswers,
        ),
        _ActionButton(
          icon: Icons.visibility_outlined,
          label: _t('Show answers', '显示答案'),
          onPressed: _puzzle == null ? null : () => _showAnswers(),
        ),
        _ActionButton(
          icon: Icons.save_outlined,
          label: _t('Save game', '保存游戏'),
          onPressed: _saveGame,
        ),
        _ActionButton(
          icon: Icons.folder_open_outlined,
          label: _t('Load saved', '加载存档'),
          onPressed: _loadGame,
        ),
        FilledButton.icon(
          onPressed: _puzzle == null ? null : _startNewPuzzleWithConfirmation,
          icon: const Icon(Icons.refresh),
          label: Text(_t('New puzzle', '新谜题')),
        ),
        Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(10),
            color: colors.surface,
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _levels.any((level) => level.$1 == _level) ? _level : null,
              hint: Text(_t('Level', '级别')),
              items: [
                for (final level in _levels)
                  DropdownMenuItem(
                    value: level.$1,
                    child: Text(_levelName(level.$1, level.$2)),
                  ),
              ],
              onChanged: _changeLevel,
            ),
          ),
        ),
        FilterChip(
          selected: _showChinese,
          onSelected: _toggleChineseClues,
          label: Text(_t('Chinese clues', '中文释义')),
          avatar: const Icon(Icons.translate, size: 18),
        ),
        PopupMenuButton<ThemeMode>(
          key: const ValueKey('theme-selector'),
          tooltip: _t('Theme', '主题'),
          onSelected: _changeTheme,
          itemBuilder: (context) => [
            PopupMenuItem(
              value: ThemeMode.light,
              child: Row(
                children: [
                  const Icon(Icons.light_mode_outlined, size: 19),
                  const SizedBox(width: 8),
                  Text(_t('Light', '浅色')),
                ],
              ),
            ),
            PopupMenuItem(
              value: ThemeMode.dark,
              child: Row(
                children: [
                  const Icon(Icons.dark_mode_outlined, size: 19),
                  const SizedBox(width: 8),
                  Text(_t('Dark', '深色')),
                ],
              ),
            ),
            PopupMenuItem(
              value: ThemeMode.system,
              child: Row(
                children: [
                  const Icon(Icons.brightness_auto_outlined, size: 19),
                  const SizedBox(width: 8),
                  Text(_t('System', '跟随系统')),
                ],
              ),
            ),
          ],
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              border: Border.all(color: colors.outlineVariant),
              borderRadius: BorderRadius.circular(10),
              color: colors.surface,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(switch (widget.themeMode) {
                  ThemeMode.light => Icons.light_mode_outlined,
                  ThemeMode.dark => Icons.dark_mode_outlined,
                  ThemeMode.system => Icons.brightness_auto_outlined,
                }, size: 19),
                const SizedBox(width: 6),
                Text(switch (widget.themeMode) {
                  ThemeMode.light => _t('Light', '浅色'),
                  ThemeMode.dark => _t('Dark', '深色'),
                  ThemeMode.system => _t('System', '跟随系统'),
                }),
                const SizedBox(width: 2),
                const Icon(Icons.arrow_drop_down, size: 19),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Formats a vocabulary-level label for the selected interface language.
  String _levelName(String key, String fallback) {
    if (!_isChineseUi) {
      return switch (key) {
        'primary' => 'Primary',
        'junior' => 'Junior high',
        'senior' => 'Senior high',
        'cet4' => 'College CET 4',
        'cet6' => 'College CET 6',
        _ => fallback,
      };
    }
    return switch (key) {
      'primary' => '小学',
      'junior' => '初中',
      'senior' => '高中',
      'cet4' => '大学英语四级',
      'cet6' => '大学英语六级',
      _ => fallback,
    };
  }

  /// Builds the responsive board and clue layout for the crossword.
  Widget _buildGameLayout(BuildContext context, CrosswordPuzzle puzzle) {
    final boardCard = _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _t('Puzzle', '填字盘'),
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                _t(
                  '$_filledCount of ${puzzle.playableCellCount} letters',
                  '已填写 $_filledCount / ${puzzle.playableCellCount} 个字母',
                ),
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ],
          ),
          const SizedBox(height: 15),
          _buildBoard(context, puzzle),
        ],
      ),
    );
    final clueCard = _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _t('Clues', '提示'),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          _buildClueList(context, WordDirection.across, _t('Across', '横向')),
          const SizedBox(height: 12),
          _buildClueList(context, WordDirection.down, _t('Down', '纵向')),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 1000) {
          return Column(
            children: [boardCard, const SizedBox(height: 16), clueCard],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 7, child: boardCard),
            const SizedBox(width: 18),
            Expanded(flex: 5, child: clueCard),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    // Releases controllers, focus nodes, and app-lifecycle listeners.
    _lifecycleListener.dispose();
    _clearCellInputs();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Builds the main crossword page, header, status, board, and clues.
    final puzzle = _puzzle;
    final colors = Theme.of(context).colorScheme;
    return Title(
      title: _t('Crossword - Crossword English', '填字游戏 - 填字英语'),
      color: colors.primary,
      child: PopScope(
        canPop: !_shouldWarnBeforeLeaving,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop || !_shouldWarnBeforeLeaving) return;
          final navigator = Navigator.of(context);
          _confirmLeavingGame().then((shouldLeave) {
            if (!shouldLeave || !mounted) return;
            _approvedToExit = true;
            if (navigator.canPop()) {
              navigator.pop();
            } else {
              SystemNavigator.pop();
            }
          });
        },
        child: Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1320),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 30, 22, 28),
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _t('A LITTLE WORD PRACTICE', '每日英语词汇练习'),
                                style: TextStyle(
                                  color: colors.primary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.4,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _t('Crossword English', '英语填字游戏'),
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _t(
                                  'Use the meanings to fill in the words.',
                                  '根据释义填写单词。',
                                ),
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 9,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: _openWordList,
                                    icon: const Icon(Icons.menu_book_outlined),
                                    label: Text(_t('Word list', '词汇表')),
                                  ),
                                  OutlinedButton.icon(
                                    onPressed: _openSettings,
                                    icon: const Icon(Icons.settings_outlined),
                                    label: Text(_t('Settings', '设置')),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    _Panel(child: _buildToolbar(context)),
                    const SizedBox(height: 14),
                    if (_status.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: _isStatusError
                              ? colors.errorContainer
                              : colors.primaryContainer.withValues(
                                  alpha: _isDark ? 0.45 : 0.55,
                                ),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              _isStatusError
                                  ? Icons.error_outline
                                  : Icons.info_outline,
                              size: 19,
                              color: _isStatusError
                                  ? colors.error
                                  : colors.primary,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                _status,
                                style: TextStyle(
                                  color: _isStatusError
                                      ? colors.error
                                      : colors.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 14),
                    if (_isLoading)
                      const Padding(
                        padding: EdgeInsets.all(48),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (puzzle != null)
                      _buildGameLayout(context, puzzle)
                    else
                      _Panel(
                        child: Text(
                          _t(
                            'There are no eligible words in this level.',
                            '此级别没有可用的单词。',
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    Text(
                      _t(
                        'Words are selected from the included vocabulary list.',
                        '单词选自内置词汇表。',
                      ),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Builds a consistently styled card-like panel.
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    // Builds one icon-and-label action button with optional loading state.
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
