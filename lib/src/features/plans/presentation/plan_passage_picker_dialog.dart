import 'package:flutter/material.dart';

import '../../scripture/domain/scripture_models.dart';
import '../../scripture/domain/scripture_repository.dart';
import 'plan_editor_dialog.dart';

class PlanPassagePickerDialog extends StatefulWidget {
  const PlanPassagePickerDialog({
    required this.books,
    required this.scripture,
    required this.translationId,
    super.key,
  });

  final List<BibleBook> books;
  final ScriptureRepository scripture;
  final String translationId;

  @override
  State<PlanPassagePickerDialog> createState() =>
      _PlanPassagePickerDialogState();
}

class _PlanPassagePickerDialogState extends State<PlanPassagePickerDialog> {
  late BibleBook _startBook = widget.books.first;
  late BibleBook _endBook = widget.books.first;
  int _startChapter = 1;
  late int _endChapter = _endBook.chapterCount;
  int? _startVerse;
  int? _endVerse;

  @override
  Widget build(BuildContext context) {
    final endBooks = widget.books
        .where((book) => book.ordinal >= _startBook.ordinal)
        .toList(growable: false);
    return AlertDialog(
      title: const Text('添加经文'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _bookField(
              '开始卷',
              _startBook,
              widget.books,
              (book) => setState(() {
                _startBook = book;
                _endBook = book;
                _startChapter = 1;
                _endChapter = book.chapterCount;
                _startVerse = _endVerse = null;
              }),
            ),
            _chapterField(
              '开始章',
              _startBook,
              _startChapter,
              (value) => setState(() {
                _startChapter = value;
                _startVerse = null;
                if (_endBook == _startBook && _endChapter < value) {
                  _endChapter = value;
                  _endVerse = null;
                }
              }),
            ),
            _verseField(true),
            const Divider(),
            _bookField(
              '结束卷',
              _endBook,
              endBooks,
              (book) => setState(() {
                _endBook = book;
                _endChapter = book.chapterCount;
                _endVerse = null;
              }),
            ),
            _chapterField(
              '结束章',
              _endBook,
              _endChapter,
              (value) => setState(() {
                _endChapter = value;
                _endVerse = null;
              }),
            ),
            _verseField(false),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(onPressed: _save, child: const Text('添加')),
      ],
    );
  }

  Widget _bookField(
    String label,
    BibleBook value,
    Iterable<BibleBook> books,
    ValueChanged<BibleBook> onChanged,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$label:${value.osisId}'),
    initialValue: value.osisId,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final book in books)
        DropdownMenuItem(value: book.osisId, child: Text(book.name)),
    ],
    onChanged: (id) => onChanged(books.firstWhere((book) => book.osisId == id)),
  );

  Widget _chapterField(
    String label,
    BibleBook book,
    int value,
    ValueChanged<int> onChanged,
  ) => DropdownButtonFormField<int>(
    key: ValueKey('$label:${book.osisId}:$value'),
    initialValue: value,
    decoration: InputDecoration(labelText: label),
    items: [
      for (var chapter = 1; chapter <= book.chapterCount; chapter++)
        DropdownMenuItem(value: chapter, child: Text('$chapter')),
    ],
    onChanged: (chapter) {
      if (chapter != null) onChanged(chapter);
    },
  );

  Widget _verseField(bool start) {
    final book = start ? _startBook : _endBook;
    final chapter = start ? _startChapter : _endChapter;
    return FutureBuilder<List<VerseUnit>>(
      key: ValueKey('$start:${widget.translationId}:${book.osisId}:$chapter'),
      future: widget.scripture.getChapter(
        widget.translationId,
        book.osisId,
        chapter,
      ),
      builder: (context, snapshot) {
        final verses = snapshot.data ?? const <VerseUnit>[];
        final usable = [
          for (final unit in verses)
            for (var verse = unit.start.verse; verse <= unit.end.verse; verse++)
              verse,
        ];
        if (usable.isNotEmpty) {
          if (start) {
            _startVerse ??= usable.first;
          } else {
            _endVerse ??= usable.last;
          }
        }
        final selected = start ? _startVerse : _endVerse;
        return DropdownButtonFormField<int>(
          key: ValueKey(
            '${start ? "start" : "end"}:${book.osisId}:$chapter:${usable.length}',
          ),
          initialValue: usable.contains(selected) ? selected : null,
          decoration: InputDecoration(labelText: start ? '开始节' : '结束节'),
          items: [
            for (final verse in usable)
              DropdownMenuItem(value: verse, child: Text('$verse')),
          ],
          onChanged: (verse) => setState(() {
            if (start) {
              _startVerse = verse;
            } else {
              _endVerse = verse;
            }
          }),
        );
      },
    );
  }

  Future<void> _save() async {
    if (_startVerse == null || _endVerse == null) return;
    final start = (_startBook.ordinal, _startChapter, _startVerse!);
    final end = (_endBook.ordinal, _endChapter, _endVerse!);
    if (start.$1 > end.$1 ||
        (start.$1 == end.$1 &&
            (start.$2 > end.$2 || (start.$2 == end.$2 && start.$3 > end.$3)))) {
      return;
    }
    final startIndex = widget.books.indexOf(_startBook);
    final endIndex = widget.books.indexOf(_endBook);
    final selections = <PlanPassageSelection>[];
    for (var index = startIndex; index <= endIndex; index++) {
      final book = widget.books[index];
      final startChapter = book == _startBook ? _startChapter : 1;
      final startVerse = book == _startBook ? _startVerse! : 1;
      final endChapter = book == _endBook ? _endChapter : book.chapterCount;
      final chapter = await widget.scripture.getChapter(
        widget.translationId,
        book.osisId,
        endChapter,
      );
      if (chapter.isEmpty) return;
      selections.add(
        PlanPassageSelection(
          bookId: book.osisId,
          startChapter: startChapter,
          startVerse: startVerse,
          endChapter: endChapter,
          endVerse: book == _endBook ? _endVerse! : chapter.last.end.verse,
        ),
      );
    }
    if (mounted) Navigator.pop(context, selections);
  }
}
