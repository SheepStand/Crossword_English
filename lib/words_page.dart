import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart' as audio_players;
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart' as just_audio;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_storage.dart';
import 'crossword_game.dart';

class WordsPage extends StatefulWidget {
  const WordsPage({super.key});

  @override
  State<WordsPage> createState() => _WordsPageState();
}

class _WordsPageState extends State<WordsPage> {
  final TextEditingController _searchController = TextEditingController();

  audio_players.AudioPlayer? _audioPlayer;
  just_audio.AudioPlayer? _androidAudioPlayer;
  StreamSubscription<void>? _completeSubscription;
  StreamSubscription<void>? _androidCompleteSubscription;
  SharedPreferences? _preferences;
  List<VocabularyEntry> _entries = [];
  List<(String, String)> _levels = [];
  Map<int, int> _correctCounts = {};
  Set<int> _learnedWords = {};
  String _locale = AppStorage.defaultLocale;
  String _variant = AppStorage.defaultEnglishVariant;
  String _level = AppStorage.defaultWordLevel;
  String _filter = 'all';
  String _query = '';
  String _status = 'Loading the vocabulary...';
  bool _isLoading = true;
  bool _isError = false;
  int? _playingIndex;

  bool get _isChinese => _locale == 'zh';

  @override
  void initState() {
    // Register search updates and load vocabulary, settings, and progress.
    super.initState();
    _searchController.addListener(_searchChanged);
    _initialize();
  }

  /// Loads vocabulary entries and restores the page's saved configuration.
  /// 中文：加载词汇条目，并恢复此页面保存的配置。
  Future<void> _initialize() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final data = jsonDecode(
        await rootBundle.loadString('assets/word_list.json'),
      ) as Map<String, dynamic>;
      final rawWords = data['words'] as List<dynamic>;
      final entries = <VocabularyEntry>[];
      for (var index = 0; index < rawWords.length; index++) {
        final item = rawWords[index];
        if (item is Map<String, dynamic>) {
          entries.add(VocabularyEntry.fromJson(item, index));
        }
      }
      final settings = AppStorage.readJsonMap(
        preferences,
        AppStorage.settingsKey,
      );
      final rawLevels =
          (data['meta'] as Map<String, dynamic>?)?['levels'] as List<dynamic>?;
      final levels =
          rawLevels
              ?.whereType<Map<String, dynamic>>()
              .map(
                (level) => (
                  level['key'] is String ? level['key'] as String : '',
                  level['name'] is String ? level['name'] as String : '',
                ),
              )
              .where((level) => level.$1.isNotEmpty)
              .toList() ??
          <(String, String)>[];
      final levelKeys = levels.map((level) => level.$1).toSet();
      final firstLevel = levels.firstOrNull?.$1;
      final storedLevel = settings['wordLevel'] ?? settings['level'];
      if (!mounted) return;
      setState(() {
        _preferences = preferences;
        _entries = entries;
        _levels = levels;
        _correctCounts = AppStorage.readCorrectCounts(preferences);
        _learnedWords = AppStorage.readLearnedWords(preferences);
        _locale = settings['locale'] is String
            ? settings['locale'] == 'zh'
                  ? 'zh'
                  : 'en'
            : settings['chineseUi'] == true || !settings.containsKey('locale')
            ? 'zh'
            : 'en';
        _variant = settings['englishVariant'] == 'uk' || settings['uk'] == true
            ? 'uk'
            : 'us';
        _level = storedLevel is String && levelKeys.contains(storedLevel)
            ? storedLevel
            : levelKeys.contains(AppStorage.defaultWordLevel)
            ? AppStorage.defaultWordLevel
            : firstLevel ?? 'all';
        _isLoading = false;
        _status = '';
      });
    } catch (error, stackTrace) {
      debugPrint('Unable to load word list: $error\n$stackTrace');
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isError = true;
        _status = _t('Could not load the word list.', '无法加载词汇表。');
      });
    }
  }

  /// Rebuilds visible words whenever the search text changes.
  /// 中文：搜索文本变化时重新筛选并显示可见单词。
  void _searchChanged() => setState(() => _query = _searchController.text);

  /// Selects the appropriate English or Chinese text label.
  /// 中文：根据界面语言选择英文或中文文本。
  String _t(String english, String chinese) => _isChinese ? chinese : english;

  /// Formats a vocabulary-level label for the selected interface language.
  /// 中文：根据界面语言格式化词汇级别名称。
  String _levelLabel((String, String) level) {
    if (_isChinese) return level.$2.isNotEmpty ? level.$2 : level.$1;
    return switch (level.$1) {
      'primary' => 'Primary',
      'junior' => 'Junior high',
      'senior' => 'Senior high',
      'cet4' => 'CET4',
      'cet6' => 'CET6',
      _ => level.$2.isNotEmpty ? level.$2 : level.$1,
    };
  }

  /// Saves level or English-variant selection changes.
  /// 中文：保存词汇级别或英语变体的选择。
  Future<void> _saveSelection({String? level, String? variant}) async {
    final preferences = _preferences;
    if (preferences == null) return;
    final settings = AppStorage.readJsonMap(
      preferences,
      AppStorage.settingsKey,
    );
    if (level != null) settings['wordLevel'] = level;
    if (variant != null) settings['englishVariant'] = variant;
    final saved = await preferences.setString(
      AppStorage.settingsKey,
      jsonEncode(settings),
    );
    if (!saved && mounted) {
      setState(() {
        _status = _t('Could not save settings.', '无法保存设置。');
        _isError = true;
      });
    }
  }

  /// Selects a vocabulary level and persists it.
  /// 中文：选择词汇级别并将其持久化保存。
  Future<void> _selectLevel(String level) async {
    setState(() => _level = level);
    await _saveSelection(level: level);
  }

  /// Selects American or British English and persists it.
  /// 中文：选择美式或英式英语，并将其持久化保存。
  Future<void> _selectVariant(String variant) async {
    setState(() => _variant = variant);
    await _saveSelection(variant: variant);
  }

  /// Reports whether a word is manually learned or mastered.
  /// 中文：判断单词是已手动标记学会还是已掌握。
  bool _isLearned(VocabularyEntry entry) =>
      (_correctCounts[entry.sourceIndex] ?? 0) >= 3 ||
      _learnedWords.contains(entry.sourceIndex);

  /// Reports whether a word has progress but is not yet learned.
  /// 中文：判断单词已有答题进度，但尚未学会。
  bool _isLearning(VocabularyEntry entry) =>
      !_isLearned(entry) && (_correctCounts[entry.sourceIndex] ?? 0) > 0;

  List<VocabularyEntry> get _levelEntries => _entries
      .where((entry) => _level == 'all' || entry.level == _level)
      .toList();

  List<VocabularyEntry> get _visibleEntries {
    final query = _query.trim().toLowerCase();
    return _levelEntries.where((entry) {
      final learned = _isLearned(entry);
      final learning = _isLearning(entry);
      if (_filter == 'learned' && !learned) return false;
      if (_filter == 'learning' && !learning) return false;
      if (_filter == 'not-learned' && (learned || learning)) return false;
      if (query.isEmpty) return true;
      final text = [
        entry.word,
        entry.usSpelling,
        entry.ukSpelling,
        entry.phoneticUs,
        entry.phoneticUk,
        entry.levelName,
        entry.level,
        entry.partOfSpeech,
        entry.meaningEn,
        entry.meaningZh,
      ].join(' ').toLowerCase();
      return text.contains(query);
    }).toList();
  }

  int get _learnedCount => _levelEntries.where(_isLearned).length;

  audio_players.AudioPlayer _getAudioPlayer() {
    final existing = _audioPlayer;
    if (existing != null) return existing;
    final player = audio_players.AudioPlayer();
    _audioPlayer = player;
    _completeSubscription = player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingIndex = null);
    });
    return player;
  }

  just_audio.AudioPlayer _getAndroidAudioPlayer() {
    final existing = _androidAudioPlayer;
    if (existing != null) return existing;
    final player = just_audio.AudioPlayer();
    _androidAudioPlayer = player;
    _androidCompleteSubscription = player.processingStateStream
        .where((state) => state == just_audio.ProcessingState.completed)
        .listen((_) {
          if (mounted) setState(() => _playingIndex = null);
        });
    return player;
  }

  /// Toggles a word's manual learned state.
  /// 中文：切换单词的手动“已学会”状态。
  Future<void> _toggleLearned(VocabularyEntry entry) async {
    final index = entry.sourceIndex;
    if ((_correctCounts[index] ?? 0) >= 3) return;
    final wasLearned = _learnedWords.contains(index);
    setState(() {
      if (wasLearned) {
        _learnedWords.remove(index);
      } else {
        _learnedWords.add(index);
      }
    });
    final preferences = _preferences;
    final saved =
        preferences != null &&
        await AppStorage.writeLearningProgress(
          preferences,
          _correctCounts,
          _learnedWords,
        );
    if (!mounted) return;
    if (!saved) {
      setState(() {
        if (wasLearned) {
          _learnedWords.add(index);
        } else {
          _learnedWords.remove(index);
        }
        _status = _t('Could not save word-learning progress.', '无法保存单词学习进度。');
        _isError = true;
      });
      return;
    }
    setState(() {
      _status = _t(
        wasLearned ? 'Learned mark removed.' : 'Marked as learned.',
        wasLearned ? '已取消学会标记。' : '已标记为学会。',
      );
      _isError = false;
    });
  }

  /// Plays the selected US or UK pronunciation asset.
  /// 中文：播放所选美式或英式英语发音文件。
  Future<void> _playAudio(VocabularyEntry entry) async {
    final variant = _variant == 'uk' ? 'uk' : 'us';
    final filename = '${entry.word}.$variant.wav';
    try {
      if (!mounted) return;
      setState(() {
        _playingIndex = entry.sourceIndex;
        _status = '';
        _isError = false;
      });
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final androidPlayer = _getAndroidAudioPlayer();
        await androidPlayer.stop();
        await androidPlayer.setAsset('assets/audio/$filename');
        await androidPlayer.play();
      } else {
        final player = _getAudioPlayer();
        await player.stop();
        await player.play(audio_players.AssetSource('audio/$filename'));
      }
    } catch (error, stackTrace) {
      debugPrint(
        'Unable to play pronunciation for ${entry.word}: $error\n$stackTrace',
      );
      if (!mounted) return;
      setState(() {
        _playingIndex = null;
        _status = _t('Audio playback failed: $error', '音频播放失败：$error');
        _isError = true;
      });
    }
  }

  /// Formats an entry's level label for the selected interface language.
  /// 中文：根据界面语言格式化词条的级别名称。
  String _levelName(VocabularyEntry entry) {
    if (_isChinese) {
      return entry.levelName.isNotEmpty ? entry.levelName : entry.level;
    }
    return switch (entry.level) {
      'primary' => 'Primary',
      'junior' => 'Junior high',
      'senior' => 'Senior high',
      'cet4' => 'College CET 4',
      'cet6' => 'College CET 6',
      _ => entry.levelName.isNotEmpty ? entry.levelName : entry.level,
    };
  }

  /// Returns the entry spelling for the selected English variant.
  /// 中文：根据所选英语变体返回对应拼写。
  String _wordForDisplay(VocabularyEntry entry) =>
      _variant == 'uk' ? entry.ukSpelling : entry.usSpelling;

  /// Returns the entry phonetic text for the selected English variant.
  /// 中文：根据所选英语变体返回对应音标。
  String _phoneticForDisplay(VocabularyEntry entry) =>
      _variant == 'uk' ? entry.phoneticUk : entry.phoneticUs;

  /// Builds one vocabulary card with meanings, progress, and actions.
  /// 中文：构建包含释义、学习进度和操作按钮的单词卡片。
  Widget _buildEntryCard(BuildContext context, VocabularyEntry entry) {
    final colors = Theme.of(context).colorScheme;
    final count = _correctCounts[entry.sourceIndex] ?? 0;
    final mastered = count >= 3;
    final learned = _isLearned(entry);
    final isPlaying = _playingIndex == entry.sourceIndex;
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 11, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _wordForDisplay(entry),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: learned ? const Color(0xFF14804A) : null,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: _t('Play audio', '播放发音'),
                  onPressed: isPlaying ? null : () => _playAudio(entry),
                  icon: const Icon(CupertinoIcons.play_fill),
                ),
                Text(
                  _phoneticForDisplay(entry).isEmpty
                      ? '—'
                      : _phoneticForDisplay(entry),
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 7,
              runSpacing: 4,
              children: [
                _MetaChip(label: _levelName(entry)),
                if (entry.partOfSpeech.isNotEmpty)
                  _MetaChip(label: entry.partOfSpeech),
              ],
            ),
            if (entry.meaningEn.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(entry.meaningEn, style: TextStyle(color: colors.onSurface)),
            ],
            if (entry.meaningZh.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                entry.meaningZh,
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: Text(
                    mastered
                        ? _t('Mastered', '已掌握')
                        : learned
                        ? _t('Learned', '已学会')
                        : _t('$count / 3 correct', '答对 $count / 3 次'),
                    style: TextStyle(
                      color: learned ? const Color(0xFF14804A) : colors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                OutlinedButton(
                  onPressed: mastered ? null : () => _toggleLearned(entry),
                  child: Text(
                    learned
                        ? _t('Untick', '取消标记')
                        : _t('Mark learned', '标记已学会'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    // Release search, audio subscriptions, and audio players.
    _searchController
      ..removeListener(_searchChanged)
      ..dispose();
    _completeSubscription?.cancel();
    _androidCompleteSubscription?.cancel();
    _audioPlayer?.dispose();
    _androidAudioPlayer?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final visibleEntries = _visibleEntries;
    final total = _levelEntries.length;
    return Title(
      title: _t('Word List - Crossword English', '词汇表 - 填字英语'),
      color: colors.primary,
      child: Scaffold(
        appBar: AppBar(title: Text(_t('Word list', '词汇表'))),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Column(
                      children: [
                        TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            hintText: _t('Search words or meanings', '搜索单词或释义'),
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                key: const ValueKey('word-list-level'),
                                isExpanded: true,
                                initialValue: _level,
                                decoration: InputDecoration(
                                  labelText: _t('Vocabulary level', '词汇级别'),
                                  border: const OutlineInputBorder(),
                                  isDense: true,
                                ),
                                items: [
                                  for (final level in _levels)
                                    DropdownMenuItem(
                                      value: level.$1,
                                      child: Text(
                                        _levelLabel(level),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                ],
                                onChanged: (value) {
                                  if (value != null) _selectLevel(value);
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                key: const ValueKey('english-variant'),
                                isExpanded: true,
                                initialValue: _variant,
                                decoration: InputDecoration(
                                  labelText: _t('English variant', '英语变体'),
                                  border: const OutlineInputBorder(),
                                  isDense: true,
                                ),
                                items: [
                                  DropdownMenuItem(
                                    value: 'us',
                                    child: Text(
                                      _t('American', '美式英语'),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: 'uk',
                                    child: Text(
                                      _t('British', '英式英语'),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value != null) _selectVariant(value);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: _filter,
                                decoration: InputDecoration(
                                  labelText: _t('Learning status', '学习状态'),
                                  border: const OutlineInputBorder(),
                                  isDense: true,
                                ),
                                items: [
                                  DropdownMenuItem(
                                    value: 'all',
                                    child: Text(_t('All words', '全部单词')),
                                  ),
                                  DropdownMenuItem(
                                    value: 'learning',
                                    child: Text(_t('Learning', '学习中')),
                                  ),
                                  DropdownMenuItem(
                                    value: 'learned',
                                    child: Text(_t('Learned', '已学会')),
                                  ),
                                  DropdownMenuItem(
                                    value: 'not-learned',
                                    child: Text(_t('Not learned', '未学习')),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() => _filter = value);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _t(
                                  '$_learnedCount of $total learned · ${visibleEntries.length} shown',
                                  '已学会 $_learnedCount / $total · 显示 ${visibleEntries.length} 个',
                                ),
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_status.isNotEmpty) ...[
                          const SizedBox(height: 7),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _status,
                              style: TextStyle(
                                color: _isError ? colors.error : colors.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: visibleEntries.isEmpty
                        ? Center(
                            child: Text(_t('No matching words.', '没有匹配的单词。')),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                            itemCount: visibleEntries.length,
                            itemBuilder: (context, index) =>
                                _buildEntryCard(context, visibleEntries[index]),
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSecondaryContainer,
        fontSize: 11,
      ),
    ),
  );
}
