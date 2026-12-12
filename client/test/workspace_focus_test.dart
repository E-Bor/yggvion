import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:yggvion/ui/app.dart';
import 'package:yggvion/ui/notes.dart';
import 'package:yggvion/ui/task_editor.dart';
import 'interaction_test.dart'
    show workspace, settle, settleSearch, command, testInteraction;

void main() {
  setUpAll(() async {
    tz.initializeTimeZones();
    await initializeDateFormatting('ru');
  });

  testInteraction(
    'planner blur keeps shortcuts and search opens notes by content',
    (tester) async {
      await workspace(
        tester,
        prepare: (repo) async {
          final note = await repo.createNote();
          await repo.saveNote(
            note.id,
            'Прежнее название',
            '# План поездки\n\nСписок вещей',
          );
        },
      );
      await command(tester, LogicalKeyboardKey.digit2);
      await tester.enterText(find.byType(TextField), 'Фильтр задач');
      await tester.tapAt(
        tester.getTopLeft(find.byKey(const ValueKey('workspace-header'))) +
            const Offset(16, 4),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      await command(tester, LogicalKeyboardKey.keyK);
      expect(find.byType(SearchDialog), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(SearchDialog),
          matching: find.byType(TextField),
        ),
        'поездки',
      );
      await tester.pump(const Duration(milliseconds: 200));
      await settleSearch(tester);
      expect(find.text('Прежнее название'), findsOneWidget);
      await tester.tap(find.text('Прежнее название'));
      await settle(tester);
      expect(find.byType(NotesPage), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) => w is TextField && w.maxLines == null),
        findsNothing,
      );
      // Disposing a focused note while switching sections also retains shortcuts.
      await tester.tap(find.text('Список вещей', findRichText: true));
      await settle(tester);
      await command(tester, LogicalKeyboardKey.digit1);
      await command(tester, LogicalKeyboardKey.digit4);
      expect(find.byType(NotesPage), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.f1);
      await settle(tester);
      expect(find.text('Горячие клавиши'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      await command(tester, LogicalKeyboardKey.keyF);
      expect(find.byType(SearchDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testInteraction(
    'Today scratchpad accepts clicks in the empty body and padding',
    (tester) async {
      const source = 'Первая строка\n\nПоследняя строка';
      final repo = await workspace(
        tester,
        prepare: (repo) => repo.saveNoteContent('scratchpad', source),
      );
      final scratchpad = find.byWidgetPredicate(
        (w) => w is NotePanel && w.noteId == 'scratchpad',
      );
      final reference = find.byWidgetPredicate(
        (w) => w is NotePanel && w.noteId == 'reference',
      );
      final field = find.descendant(
        of: scratchpad,
        matching: find.byType(TextField),
      );
      final rect = tester.getRect(scratchpad);
      await tester.tapAt(
        Offset(rect.center.dx, rect.bottom - 26),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      final input = tester.widget<TextField>(field);
      expect(input.focusNode!.hasFocus, isTrue);
      expect(
        input.controller!.selection,
        TextSelection.collapsed(offset: source.length),
      );
      expect(repo.snapshot.note('scratchpad')!.content, source);

      input.controller!.selection = const TextSelection.collapsed(offset: 0);
      await tester.tapAt(
        Offset(rect.left + 8, rect.center.dy),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect(input.focusNode!.hasFocus, isTrue);
      expect(input.controller!.selection.baseOffset, source.length);
      await tester.enterText(field, '$source!');
      await settle(tester);
      expect(repo.snapshot.note('scratchpad')!.content, '$source!');

      await tester.tapAt(
        tester.getRect(reference).bottomCenter - const Offset(0, 26),
        kind: PointerDeviceKind.mouse,
      );
      await settle(tester);
      expect(field, findsNothing);
      expect(
        find.descendant(of: reference, matching: find.byType(TextField)),
        findsNothing,
      );
      await tester.tap(find.text('Первая строка', findRichText: true));
      await settle(tester);
      expect(
        tester.widget<TextField>(field).controller!.selection.baseOffset,
        'Первая строка'.length,
      );
    },
  );

  for (final selectAll in [false, true]) {
    testInteraction(
      'desktop shortcuts survive clicking outside a note (select all: $selectAll)',
      (tester) async {
        final repo = await workspace(
          tester,
          prepare: (repo) => repo.saveNote(
            'scratchpad',
            'Быстрая заметка',
            'Текст для редактирования',
          ),
        );
        await command(tester, LogicalKeyboardKey.digit4);
        await tester.tap(
          find.text('Текст для редактирования', findRichText: true),
        );
        await settle(tester);
        if (selectAll) await command(tester, LogicalKeyboardKey.keyA);
        await tester.enterText(
          find.byType(TextField),
          'Сохранённая правка\n\n',
        );
        await settle(tester);
        // A real mouse click invokes TextField's default onTapOutside.
        await tester.tapAt(
          tester.getTopLeft(find.byKey(const ValueKey('workspace-header'))) +
              const Offset(16, 4),
          kind: PointerDeviceKind.mouse,
        );
        await settle(tester);
        expect(tester.testTextInput.isVisible, isFalse);
        expect(
          find.text('Черновики, конфиги, файлы — просто начните писать…'),
          findsNothing,
        );
        await command(tester, LogicalKeyboardKey.keyF);
        expect(find.byType(SearchDialog), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        await command(tester, LogicalKeyboardKey.keyN);
        expect(find.byType(TaskEditor), findsOneWidget);
        // Workspace shortcuts must not navigate behind an open task dialog.
        await command(tester, LogicalKeyboardKey.digit2);
        expect(find.byType(NotesPage), findsOneWidget);
        await tester.tap(find.byTooltip('Закрыть'));
        await settle(tester);
        for (final digit in [
          LogicalKeyboardKey.digit2,
          LogicalKeyboardKey.digit3,
          LogicalKeyboardKey.digit1,
          LogicalKeyboardKey.digit4,
        ]) {
          await command(tester, digit);
        }
        expect(find.byType(NotesPage), findsOneWidget);
        expect(
          repo.snapshot.notes.singleWhere((n) => n.id == 'scratchpad').content,
          'Сохранённая правка\n',
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
