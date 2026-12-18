import 'package:crossword_flutter/crossword_game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const words = [
    CrosswordWord(
      answer: 'STAR',
      sourceIndex: 0,
      partOfSpeech: 'n.',
      meaningEn: 'a bright point in the night sky',
      meaningZh: '星星',
    ),
    CrosswordWord(
      answer: 'TAR',
      sourceIndex: 1,
      partOfSpeech: 'v.',
      meaningEn: 'a unit of weight',
      meaningZh: '焦油',
    ),
    CrosswordWord(
      answer: 'SAT',
      sourceIndex: 2,
      partOfSpeech: 'n.',
      meaningEn: 'was seated',
      meaningZh: '坐',
    ),
    CrosswordWord(
      answer: 'ART',
      sourceIndex: 3,
      partOfSpeech: 'n.',
      meaningEn: 'creative work',
      meaningZh: '艺术',
    ),
    CrosswordWord(
      answer: 'RAT',
      sourceIndex: 4,
      partOfSpeech: 'n.',
      meaningEn: 'a small rodent',
      meaningZh: '老鼠',
    ),
  ];

  test('generated puzzles cross correctly and can be restored', () {
    final puzzle = CrosswordPuzzle.generate(words)!;
    expect(puzzle.words.first.entry.answer, 'STAR');
    expect(puzzle.words.first.direction, WordDirection.across);

    for (final word in puzzle.words) {
      for (var index = 0; index < word.length; index++) {
        final cell = puzzle.grid[word.rowAt(index)][word.colAt(index)]!;
        expect(cell.letter, word.entry.answer[index]);
      }
    }

    final savedPlacements = [
      for (final word in puzzle.words)
        {
          'sourceIndex': word.entry.sourceIndex,
          'row': word.row,
          'col': word.col,
          'direction': word.direction.name,
        },
    ];
    final restored = CrosswordPuzzle.restore(words, savedPlacements);
    expect(restored, isNotNull);
    expect(restored!.words.length, puzzle.words.length);

    final completed = {for (final word in words) word.sourceIndex: 3};
    expect(CrosswordPuzzle.generate(words, correctCounts: completed), isNull);
  });
}
