import 'package:fleather/fleather.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget widget(FleatherController controller) {
    return MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            Expanded(child: FleatherEditor(controller: controller)),
          ],
        ),
      ),
    );
  }

  Future<void> testToggle(
      WidgetTester tester, ParchmentAttribute attribute, bool isMacos) async {
    LogicalKeyboardKey key(ParchmentAttribute attribute) {
      switch (attribute.key) {
        case 'b':
          return LogicalKeyboardKey.keyB;
        case 'i':
          return LogicalKeyboardKey.keyI;
        case 'u':
          return LogicalKeyboardKey.keyU;
        default:
          throw ArgumentError('Unsupported attribute');
      }
    }

    final delta = Delta()..insert('test\n');
    final controller =
        FleatherController(document: ParchmentDocument.fromDelta(delta));
    final editor = widget(controller);
    await tester.pumpWidget(editor);
    await tester
        .tapAt(tester.getTopLeft(find.byType(RawEditor)) + const Offset(1, 1));
    controller.updateSelection(TextSelection(baseOffset: 0, extentOffset: 4));
    await tester.pump();
    final controlKey =
        isMacos ? LogicalKeyboardKey.meta : LogicalKeyboardKey.control;
    await tester.sendKeyDownEvent(controlKey);
    await tester.sendKeyEvent(key(attribute));
    await tester.sendKeyUpEvent(controlKey);
    await tester.pump(throttleDuration);
    final exp = Delta()
      ..insert('test', {attribute.key: true})
      ..insert('\n');
    expect(controller.document.toDelta(), exp);
  }

  Future<void> testIndentation(WidgetTester tester,
      {required bool addIndentation}) async {
    final delta = Delta();
    if (addIndentation) {
      delta.insert('test\n');
    } else {
      delta.insert('test');
      delta.insert('\n', {'indent': 1});
    }
    final controller =
        FleatherController(document: ParchmentDocument.fromDelta(delta));
    final editor = widget(controller);
    await tester.pumpWidget(editor);
    await tester
        .tapAt(tester.getTopLeft(find.byType(RawEditor)) + const Offset(1, 1));
    if (!addIndentation) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    if (!addIndentation) {
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    }
    await tester.pump(throttleDuration);
    final exp = Delta();
    if (addIndentation) {
      exp.insert('test');
      exp.insert('\n', {'indent': 1});
    } else {
      exp.insert('test\n');
    }

    expect(controller.document.toDelta(), exp);
  }

  // On the web, the default shortcuts of Flutter leave Ctrl+Z and Ctrl+Shift+Z
  // to the browser. The [Shortcuts] above the editor reproduces this on any platform.
  Future<void> testUndoRedo(WidgetTester tester) async {
    const ignore = DoNothingAndStopPropagationTextIntent();
    final controller = FleatherController(
        document: ParchmentDocument.fromDelta(Delta()..insert('one\n')));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Shortcuts(
          shortcuts: <ShortcutActivator, Intent>{
            for (final shift in [false, true])
              SingleActivator(LogicalKeyboardKey.keyZ,
                  control: true, shift: shift): ignore,
          },
          child: FleatherEditor(controller: controller),
        ),
      ),
    ));
    await tester
        .tapAt(tester.getTopLeft(find.byType(RawEditor)) + const Offset(1, 1));
    await tester.pump();
    controller.replaceText(3, 0, ' two',
        selection: const TextSelection.collapsed(offset: 7));
    await tester.pump(throttleDuration);

    Future<void> sendZ({bool shift = false}) async {
      const controlKey = LogicalKeyboardKey.control;
      await tester.sendKeyDownEvent(controlKey);
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      await tester.sendKeyUpEvent(controlKey);
      await tester.pumpAndSettle();
    }

    await sendZ();
    expect(controller.document.toPlainText(), 'one\n');
    await sendZ(shift: true);
    expect(controller.document.toPlainText(), 'one two\n');
  }

  group('(macos) Shortcuts', () {
    testWidgets('(macos) Toggle bold', (tester) async {
      await testToggle(tester, ParchmentAttribute.bold, true);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('(macos) Toggle italie', (tester) async {
      await testToggle(tester, ParchmentAttribute.underline, true);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('(macos) Toggle underline', (tester) async {
      await testToggle(tester, ParchmentAttribute.underline, true);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('(macos) Add indentation', (tester) async {
      await testIndentation(tester, addIndentation: true);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('(macos) Remove indentation', (tester) async {
      await testIndentation(tester, addIndentation: false);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });

  group('(Windows) Shortcuts', () {
    testWidgets('(Windows) Undo and redo', (tester) async {
      await testUndoRedo(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('(Windows) Toggle bold', (tester) async {
      await testToggle(tester, ParchmentAttribute.bold, true);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('(Windows) Toggle italie', (tester) async {
      await testToggle(tester, ParchmentAttribute.underline, true);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('(Windows) Toggle underline', (tester) async {
      await testToggle(tester, ParchmentAttribute.underline, true);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('(Windows) Add indentation', (tester) async {
      await testIndentation(tester, addIndentation: true);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('(Windows) Remove indentation', (tester) async {
      await testIndentation(tester, addIndentation: false);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  });
}
