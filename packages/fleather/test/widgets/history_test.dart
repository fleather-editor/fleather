import 'package:fleather/fleather.dart';
import 'package:fleather/src/widgets/history.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../testing.dart';

Future<void> undo(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.keyZ);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.keyZ);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
  await tester.pumpAndSettle();
}

Future<void> redo(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.keyZ);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.keyZ);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
  await tester.pumpAndSettle();
}

void main() {
  group('History stack', () {
    late HistoryStack stack;

    setUp(() {
      stack = HistoryStack(Delta()..insert('Hello\n'));
    });

    test('pushes new items while index is at start', () {
      final change = Delta()..insert('Hello world\n');
      stack.push(change);
      expect(stack.undo(), isNotNull);
      stack.push(change);
      expect(stack.redo(), isNull);
    });

    test('undoing formatting', () {
      final change = Delta()
        ..insert('Hello', {'b': true})
        ..insert('\n');
      stack.push(change);
      var act = stack.undo();
      expect(act, Delta()..retain(5, {'b': null}));
    });

    group('changes at the end of the document', () {
      const h1 = {'heading': 1};
      const ul = {'block': 'ul'};

      void verify(Delta before, Delta after,
          {required int undoOffset, required int redoOffset}) {
        final controller =
            FleatherController(document: ParchmentDocument.fromDelta(after));
        final stack = HistoryStack(before)..push(after);

        void apply(Delta change, Delta expected, int offset) {
          controller.compose(change,
              selection: HistoryStack.selectionFromDelta(change),
              source: ChangeSource.history);
          expect(controller.document.toDelta(), expected);
          expect(controller.selection, TextSelection.collapsed(offset: offset));
        }

        apply(stack.undo()!, before, undoOffset);
        apply(stack.redo()!, after, redoOffset);
      }

      test('adding a line', () {
        verify(Delta()..insert('one\n'), Delta()..insert('one\ntwo\n'),
            undoOffset: 3, redoOffset: 7);
      });

      test('removing a line', () {
        verify(Delta()..insert('one\ntwo\n'), Delta()..insert('one\n'),
            undoOffset: 7, redoOffset: 3);
      });

      test('adding an empty line', () {
        verify(Delta()..insert('one\n'), Delta()..insert('one\n\n'),
            undoOffset: 3, redoOffset: 4);
      });

      test('adding a line with another style', () {
        verify(
            Delta()
              ..insert('one')
              ..insert('\n', h1),
            Delta()
              ..insert('one')
              ..insert('\n', h1)
              ..insert('two')
              ..insert('\n', ul),
            undoOffset: 3,
            redoOffset: 7);
      });

      test('changing only the style of the last line', () {
        verify(
            Delta()..insert('one\ntwo\n'),
            Delta()
              ..insert('one\ntwo')
              ..insert('\n', h1),
            undoOffset: 7,
            redoOffset: 7);
      });

      test('removing a line with another style', () {
        verify(
            Delta()
              ..insert('one\ntwo')
              ..insert('\n', h1),
            Delta()..insert('one\n'),
            undoOffset: 7,
            redoOffset: 3);
      });
    });
  });

  group('History widget', () {
    testWidgets('undo/redo insertion', (tester) async {
      const initialLength = 'Something in the way mmmmm'.length;
      final documentDelta = Delta()
        ..insert('Something', {'b': true})
        ..insert(' in the way ')
        ..insert('mmmmm', {'i': true})
        ..insert('\n');
      final editor = EditorSandBox(
          tester: tester, document: ParchmentDocument.fromDelta(documentDelta));
      final endState = documentDelta.compose(Delta()
        ..retain(initialLength - 5)
        ..delete(5)
        ..insert('mmmmm,', {'i': true}));
      await editor.pumpAndTap();
      final inputClient = getInputClient();
      inputClient.openConnectionIfNeeded();
      inputClient.updateEditingValueWithDeltas([
        const TextEditingDeltaInsertion(
            oldText: 'Something in the way mmmmm',
            textInserted: ',',
            insertionOffset: initialLength,
            selection: TextSelection.collapsed(offset: 26),
            composing: TextRange.collapsed(26))
      ]);

      // Throttle time of 500ms in history
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(editor.controller.document.toDelta(), endState);

      await undo(tester);
      expect(editor.controller.document.toDelta(), documentDelta);
      expect(editor.controller.selection,
          const TextSelection.collapsed(offset: initialLength));

      await redo(tester);
      expect(editor.controller.document.toDelta(), endState);
      expect(editor.controller.selection,
          const TextSelection.collapsed(offset: initialLength + 1));
    });

    testWidgets('undo/redo formatting', (tester) async {
      const initialLength = 'Something in the way mmmmm'.length;
      final documentDelta = Delta()
        ..insert('Something', {'b': true})
        ..insert(' in the way ')
        ..insert('mmmmm', {'i': true})
        ..insert('\n');
      final editor = EditorSandBox(
          tester: tester, document: ParchmentDocument.fromDelta(documentDelta));
      final endState = documentDelta.compose(Delta()
        ..retain(initialLength - 5)
        ..delete(5)
        ..insert('mmmmm'));
      await editor.pumpAndTap();
      editor.controller
          .formatText(initialLength - 5, 5, ParchmentAttribute.italic.unset);
      // Throttle time of 500ms in history
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(editor.controller.document.toDelta(), endState);

      await undo(tester);
      expect(editor.controller.document.toDelta(), documentDelta);
      expect(
          editor.controller.selection,
          const TextSelection(
              baseOffset: initialLength - 5, extentOffset: initialLength));

      await redo(tester);
      expect(editor.controller.document.toDelta(), endState);
      expect(
          editor.controller.selection,
          const TextSelection(
              baseOffset: initialLength - 5, extentOffset: initialLength));
    });

    testWidgets('update widget', (tester) async {
      Future<void> showKeyboard() async {
        final editor = tester.state<RawEditorState>(find.byType(RawEditor));
        editor.requestKeyboard();
        await tester.pumpAndSettle();
      }

      Future<void> enterText(TextEditingValue text) async {
        await showKeyboard();
        final inputClient = getInputClient();
        inputClient.updateEditingValueWithDeltas([
          TextEditingDeltaInsertion(
            oldText: inputClient.textEditingValue.text,
            textInserted: text.text,
            insertionOffset: 0,
            selection: text.selection,
            composing: text.composing,
          )
        ]);
        tester.binding.testTextInput.updateEditingValue(text);
        await tester.idle();
        await tester.pumpAndSettle();
      }

      final documentDelta = Delta()..insert('Something in the way mmmmm\n');
      await tester.pumpWidget(
        MaterialApp(
          home: TestUpdateWidget(focusNodeAfterChange: FocusNode()),
        ),
      );
      await tester.pumpAndSettle();

      // update widget
      await tester.tap(find.byType(TextButton));
      await tester.pump();

      await enterText(const TextEditingValue(
          text: 'Something in the way mmmmm',
          selection: TextSelection.collapsed(offset: 26)));
      // Throttle time of 500ms in history
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      var editorState = tester.state<RawEditorState>(find.byType(RawEditor));

      expect(editorState.controller.document.toDelta(), documentDelta);
      await undo(tester);
      editorState = tester.state<RawEditorState>(find.byType(RawEditor));
      expect(editorState.controller.document.toDelta(), Delta()..insert('\n'));
    });
  });
}
