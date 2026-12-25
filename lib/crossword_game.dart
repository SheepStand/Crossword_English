import 'dart:math';

enum WordDirection { across, down }

class VocabularyEntry {
  const VocabularyEntry({
    required this.sourceIndex,
    required this.level,
    required this.word,
    required this.usSpelling,
    required this.ukSpelling,
    required this.phoneticUs,
    required this.phoneticUk,
    required this.levelName,
    required this.partOfSpeech,
    required this.meaningEn,
    required this.meaningZh,
  });

  final int sourceIndex;
  final String level;
  final String word;
  final String usSpelling;
  final String ukSpelling;
  final String phoneticUs;
  final String phoneticUk;
  final String levelName;
  final String partOfSpeech;
  final String meaningEn;
  final String meaningZh;

  factory VocabularyEntry.fromJson(Map<String, dynamic> json, int sourceIndex) {
    // Normalizes alternate JSON field names into one vocabulary-entry shape.
    String value(String key) => json[key] is String ? json[key] as String : '';
    return VocabularyEntry(
      sourceIndex: sourceIndex,
      level: value('level'),
      word: value('word'),
      usSpelling: value('spelling_us').isNotEmpty
          ? value('spelling_us')
          : value('word_us').isNotEmpty
          ? value('word_us')
          : value('word'),
      ukSpelling: value('spelling_uk').isNotEmpty
          ? value('spelling_uk')
          : value('word_uk').isNotEmpty
          ? value('word_uk')
          : value('word'),
      phoneticUs: value('phonetic_us'),
      phoneticUk: value('phonetic_uk'),
      levelName: value('level_name'),
      partOfSpeech: value('pos'),
      meaningEn: value('meaning_en').isNotEmpty
          ? value('meaning_en')
          : value('definition_en'),
      meaningZh: value('meaning_zh').isNotEmpty
          ? value('meaning_zh')
          : value('definition_zh'),
    );
  }
}

class CrosswordWord {
  const CrosswordWord({
    required this.answer,
    required this.sourceIndex,
    required this.partOfSpeech,
    required this.meaningEn,
    required this.meaningZh,
  });

  final String answer;
  final int sourceIndex;
  final String partOfSpeech;
  final String meaningEn;
  final String meaningZh;
}

class PlacedWord {
  PlacedWord({
    required this.entry,
    required this.row,
    required this.col,
    required this.direction,
  });

  final CrosswordWord entry;
  final int row;
  final int col;
  final WordDirection direction;
  int number = 0;

  int get length => entry.answer.length;

  /// Returns the board row occupied by a letter in this placed word.
  /// 中文：返回此放置单词中指定字母所在的棋盘行。
  int rowAt(int index) => row + (direction == WordDirection.down ? index : 0);

  /// Returns the board column occupied by a letter in this placed word.
  /// 中文：返回此放置单词中指定字母所在的棋盘列。
  int colAt(int index) => col + (direction == WordDirection.across ? index : 0);

  /// Reports whether this placement includes the requested board cell.
  /// 中文：判断此放置单词是否包含指定棋盘格。
  bool contains(int targetRow, int targetCol) {
    for (var index = 0; index < length; index++) {
      if (rowAt(index) == targetRow && colAt(index) == targetCol) return true;
    }
    return false;
  }
}

class CrosswordCell {
  CrosswordCell(this.letter);

  final String letter;
  PlacedWord? across;
  PlacedWord? down;
  int? number;
}

class GridBounds {
  const GridBounds({
    required this.minRow,
    required this.maxRow,
    required this.minCol,
    required this.maxCol,
  });

  final int minRow;
  final int maxRow;
  final int minCol;
  final int maxCol;

  int get rowCount => maxRow - minRow + 1;
  int get colCount => maxCol - minCol + 1;
}

class CrosswordPuzzle {
  CrosswordPuzzle._(this.grid, this.words);

  static const int boardSize = 31;
  static const int targetWords = 12;
  static const int maxWordLength = 30;

  final List<List<CrosswordCell?>> grid;
  final List<PlacedWord> words;

  int get playableCellCount => grid.fold(
    0,
    (total, row) => total + row.whereType<CrosswordCell>().length,
  );

  GridBounds get bounds {
    var minRow = boardSize;
    var minCol = boardSize;
    var maxRow = -1;
    var maxCol = -1;
    for (var row = 0; row < boardSize; row++) {
      for (var col = 0; col < boardSize; col++) {
        if (grid[row][col] == null) continue;
        minRow = min(minRow, row).toInt();
        minCol = min(minCol, col).toInt();
        maxRow = max(maxRow, row).toInt();
        maxCol = max(maxCol, col).toInt();
      }
    }
    return GridBounds(
      minRow: minRow,
      maxRow: maxRow,
      minCol: minCol,
      maxCol: maxCol,
    );
  }

  List<PlacedWord> wordsIn(WordDirection direction) =>
      words.where((word) => word.direction == direction).toList()
        ..sort((first, second) => first.number.compareTo(second.number));

  /// Finds the placed across or down word for a board position.
  /// 中文：查找指定棋盘位置上的横向或纵向单词。
  PlacedWord? wordAt(int row, int col, WordDirection direction) {
    final cell = grid[row][col];
    return direction == WordDirection.across ? cell?.across : cell?.down;
  }

  /// Returns the answer letter if the placed word occupies this board cell.
  /// 中文：如果放置单词占据此棋盘格，则返回对应答案字母。
  String? letterAt(int row, int col, PlacedWord word, int index) {
    if (word.rowAt(index) != row || word.colAt(index) != col) return null;
    return word.entry.answer[index];
  }

  /// Generates a new puzzle while excluding learned and duplicate words.
  /// 中文：生成新填字游戏，同时排除已学会和重复的单词。
  static CrosswordPuzzle? generate(
    List<CrosswordWord> wordBank, {
    Map<int, int> correctCounts = const {},
    Set<int> learnedWords = const {},
    Random? random,
  }) {
    final rng = random ?? Random();
    final buckets = <int, List<CrosswordWord>>{};
    final seen = <String>{};

    for (final word in wordBank) {
      if (!seen.add(word.answer) ||
          (correctCounts[word.sourceIndex] ?? 0) >= 3 ||
          learnedWords.contains(word.sourceIndex)) {
        continue;
      }
      buckets.putIfAbsent(word.answer.length, () => []).add(word);
    }
    for (final bucket in buckets.values) {
      bucket.shuffle(rng);
    }

    final lengths = buckets.keys.toList()..sort();
    final candidates = <CrosswordWord>[];
    while (candidates.length < 180) {
      var added = false;
      for (final length in lengths) {
        final bucket = buckets[length]!;
        if (bucket.isEmpty) continue;
        candidates.add(bucket.removeLast());
        added = true;
        if (candidates.length == 180) break;
      }
      if (!added) break;
    }
    candidates.shuffle(rng);
    if (candidates.isEmpty) return null;

    final longWords = candidates
        .where((word) => word.answer.length >= 4)
        .toList();
    final rootPool = longWords.isNotEmpty ? longWords : candidates;
    rootPool.shuffle(rng);
    final grid = _emptyGrid();
    final root = rootPool.first;
    final rootPlacement = PlacedWord(
      entry: root,
      row: (boardSize - 1) ~/ 2,
      col: (boardSize - root.answer.length) ~/ 2,
      direction: WordDirection.across,
    );
    final placed = <PlacedWord>[_writePlacement(grid, rootPlacement)];
    final used = {root.answer};

    for (final word in candidates) {
      if (placed.length >= targetWords) break;
      if (used.contains(word.answer)) continue;
      final options = _findPlacements(grid, placed, word);
      if (options.isEmpty) continue;
      final maxCrossings = options
          .map((option) => option.crossings)
          .reduce((first, second) => first > second ? first : second);
      final bestOptions =
          options.where((option) => option.crossings == maxCrossings).toList()
            ..shuffle(rng);
      final best = bestOptions.first;
      final placement = PlacedWord(
        entry: word,
        row: best.row,
        col: best.col,
        direction: best.direction,
      );
      placed.add(_writePlacement(grid, placement));
      used.add(word.answer);
    }
    _assignNumbers(grid);
    return CrosswordPuzzle._(grid, placed);
  }

  /// Rebuilds a puzzle from validated saved word placements.
  /// 中文：根据已验证的保存数据重新构建填字游戏。
  static CrosswordPuzzle? restore(
    List<CrosswordWord> wordBank,
    List<Map<String, dynamic>> savedPlacements,
  ) {
    if (savedPlacements.isEmpty || savedPlacements.length > targetWords) {
      return null;
    }
    final entries = <int, CrosswordWord>{
      for (final word in wordBank) word.sourceIndex: word,
    };
    final grid = _emptyGrid();
    final placed = <PlacedWord>[];

    for (final saved in savedPlacements) {
      final index = saved['sourceIndex'];
      final row = saved['row'];
      final col = saved['col'];
      final directionName = saved['direction'];
      if (index is! int ||
          row is! int ||
          col is! int ||
          (directionName != 'across' && directionName != 'down')) {
        return null;
      }
      final entry = entries[index];
      if (entry == null) return null;
      final placement = PlacedWord(
        entry: entry,
        row: row,
        col: col,
        direction: directionName == 'across'
            ? WordDirection.across
            : WordDirection.down,
      );
      final crossings = _placementIsValid(grid, placement);
      if (crossings == null || (placed.isNotEmpty && crossings == 0)) {
        return null;
      }
      placed.add(_writePlacement(grid, placement));
    }
    _assignNumbers(grid);
    return CrosswordPuzzle._(grid, placed);
  }

  /// Creates an empty 31x31 board grid.
  /// 中文：创建一个空的 31×31 棋盘网格。
  static List<List<CrosswordCell?>> _emptyGrid() =>
      List.generate(boardSize, (_) => List.filled(boardSize, null));

  /// Validates a placement and returns its crossing count when valid.
  /// 中文：验证单词放置，并在有效时返回交叉次数。
  static int? _placementIsValid(
    List<List<CrosswordCell?>> grid,
    PlacedWord word,
  ) {
    final down = word.direction == WordDirection.down;
    final endRow = word.row + (down ? word.length - 1 : 0);
    final endCol = word.col + (down ? 0 : word.length - 1);
    if (word.row < 0 ||
        word.col < 0 ||
        endRow >= boardSize ||
        endCol >= boardSize) {
      return null;
    }

    final beforeRow = word.row - (down ? 1 : 0);
    final beforeCol = word.col - (down ? 0 : 1);
    final afterRow = endRow + (down ? 1 : 0);
    final afterCol = endCol + (down ? 0 : 1);
    if (_cellAt(grid, beforeRow, beforeCol) != null ||
        _cellAt(grid, afterRow, afterCol) != null) {
      return null;
    }

    var crossings = 0;
    for (var index = 0; index < word.length; index++) {
      final row = word.rowAt(index);
      final col = word.colAt(index);
      final existing = grid[row][col];
      if (existing != null && existing.letter != word.entry.answer[index]) {
        return null;
      }
      if (existing != null) {
        crossings++;
      } else {
        final sideCells = down
            ? [(row, col - 1), (row, col + 1)]
            : [(row - 1, col), (row + 1, col)];
        if (sideCells.any(
          (coordinate) => _cellAt(grid, coordinate.$1, coordinate.$2) != null,
        )) {
          return null;
        }
      }
    }
    return crossings;
  }

  /// Returns an existing board cell or null when the coordinate is outside the grid.
  /// 中文：返回指定坐标的棋盘格；坐标越界时返回 null。
  static CrosswordCell? _cellAt(
    List<List<CrosswordCell?>> grid,
    int row,
    int col,
  ) {
    if (row < 0 || col < 0 || row >= boardSize || col >= boardSize) {
      return null;
    }
    return grid[row][col];
  }

  /// Finds valid crossing placements for an unused vocabulary word.
  /// 中文：为未使用的词汇单词查找有效的交叉放置位置。
  static List<_PlacementOption> _findPlacements(
    List<List<CrosswordCell?>> grid,
    List<PlacedWord> placedWords,
    CrosswordWord word,
  ) {
    final options = <_PlacementOption>[];
    for (final placed in placedWords) {
      final direction = placed.direction == WordDirection.across
          ? WordDirection.down
          : WordDirection.across;
      for (var placedIndex = 0; placedIndex < placed.length; placedIndex++) {
        final row = placed.rowAt(placedIndex);
        final col = placed.colAt(placedIndex);
        final letter = placed.entry.answer[placedIndex];
        for (var wordIndex = 0; wordIndex < word.answer.length; wordIndex++) {
          if (word.answer[wordIndex] != letter) continue;
          final startRow =
              row - (direction == WordDirection.down ? wordIndex : 0);
          final startCol =
              col - (direction == WordDirection.across ? wordIndex : 0);
          final candidate = PlacedWord(
            entry: word,
            row: startRow,
            col: startCol,
            direction: direction,
          );
          final crossings = _placementIsValid(grid, candidate);
          if (crossings != null && crossings > 0) {
            options.add(
              _PlacementOption(startRow, startCol, direction, crossings),
            );
          }
        }
      }
    }
    return options;
  }

  /// Writes a placed word into the grid and links it to occupied cells.
  /// 中文：将单词写入棋盘，并关联所有占用的棋盘格。
  static PlacedWord _writePlacement(
    List<List<CrosswordCell?>> grid,
    PlacedWord word,
  ) {
    for (var index = 0; index < word.length; index++) {
      final row = word.rowAt(index);
      final col = word.colAt(index);
      final cell = grid[row][col] ??= CrosswordCell(word.entry.answer[index]);
      if (word.direction == WordDirection.across) {
        cell.across = word;
      } else {
        cell.down = word;
      }
    }
    return word;
  }

  /// Assigns crossword clue numbers to each across/down starting cell.
  /// 中文：为每个横向或纵向单词的起始格分配填字提示编号。
  static void _assignNumbers(List<List<CrosswordCell?>> grid) {
    var number = 0;
    for (var row = 0; row < boardSize; row++) {
      for (var col = 0; col < boardSize; col++) {
        final cell = grid[row][col];
        if (cell == null) continue;
        final startsAcross =
            _cellAt(grid, row, col - 1) == null && cell.across != null;
        final startsDown =
            _cellAt(grid, row - 1, col) == null && cell.down != null;
        if (!startsAcross && !startsDown) continue;
        number++;
        cell.number = number;
        if (startsAcross) cell.across!.number = number;
        if (startsDown) cell.down!.number = number;
      }
    }
  }
}

class _PlacementOption {
  const _PlacementOption(this.row, this.col, this.direction, this.crossings);

  final int row;
  final int col;
  final WordDirection direction;
  final int crossings;
}
