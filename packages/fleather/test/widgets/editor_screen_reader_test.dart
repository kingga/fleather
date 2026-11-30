import 'package:fleather/fleather.dart';
import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _text = 'A title\n'
    'A smaller title\n'
    'Some plain text\n'
    'First item\n'
    'Second item\n';

List<Map<String, dynamic>> _json() => [
      {'insert': 'A title'},
      {
        'insert': '\n',
        'attributes': {'heading': 1}
      },
      {'insert': 'A smaller title'},
      {
        'insert': '\n',
        'attributes': {'heading': 2}
      },
      {'insert': 'Some '},
      {
        'insert': 'plain',
        'attributes': {'b': true}
      },
      {'insert': ' text\nFirst item'},
      {
        'insert': '\n',
        'attributes': {'block': 'cl'}
      },
      {'insert': 'Second item'},
      {
        'insert': '\n',
        'attributes': {'block': 'cl', 'checked': true}
      },
    ];

final _textField =
    find.semantics.byPredicate((node) => node.flagsCollection.isTextField);

void main() {
  late FleatherController controller;
  late FocusNode focusNode;

  setUp(() {
    controller =
        FleatherController(document: ParchmentDocument.fromJson(_json()));
    focusNode = FocusNode();
  });

  Future<void> pumpEditor(WidgetTester tester, {bool readOnly = false}) =>
      tester.pumpWidget(MaterialApp(
        home: Material(
          child: FleatherEditor(
            controller: controller,
            focusNode: focusNode,
            readOnly: readOnly,
          ),
        ),
      ));

  Future<void> pumpFocused(WidgetTester tester) async {
    await pumpEditor(tester);
    focusNode.requestFocus();
    await tester.pumpAndSettle();
  }

  SemanticsNode field() => _textField.evaluate().single;

  List<SemanticsNode> lines() {
    final nodes = <SemanticsNode>[];
    field().visitChildren((node) {
      nodes.add(node);
      return true;
    });
    return nodes;
  }

  SemanticsNode line(String label) =>
      lines().singleWhere((node) => node.label == label);

  bool offers(SemanticsAction action) =>
      field().getSemanticsData().hasAction(action);

  Future<void> perform(
      WidgetTester tester, SemanticsNode node, SemanticsAction action,
      [Object? arguments]) async {
    tester.binding.performSemanticsAction(SemanticsActionEvent(
      type: action,
      viewId: tester.view.viewId,
      nodeId: node.id,
      arguments: arguments,
    ));
    await tester.pumpAndSettle();
  }

  double globalTop(SemanticsNode node) {
    var rect = node.rect;
    for (SemanticsNode? n = node; n != null; n = n.parent) {
      if (n.transform != null) {
        rect = MatrixUtils.transformRect(n.transform!, rect);
      }
    }
    return rect.top;
  }

  void testSemantics(String description, WidgetTesterCallback body) {
    testWidgets(description, (tester) async {
      final handle = tester.ensureSemantics();
      await body(tester);
      handle.dispose();
      // Lets the history's throttle end.
      await tester.pump(const Duration(seconds: 1));
    });
  }

  group('screen readers', () {
    testSemantics('find a multiline text field holding the document',
        (tester) async {
      await pumpEditor(tester);

      final data = field().getSemanticsData();
      expect(data.value, _text);
      expect(data.textSelection, const TextSelection.collapsed(offset: 0));
      expect(data.flagsCollection.isMultiline, isTrue);
      expect(data.flagsCollection.isReadOnly, isFalse);
      expect(data.flagsCollection.isFocused, Tristate.isFalse);
      expect(data.label, isEmpty);
    });

    testSemantics('read the document line by line', (tester) async {
      await pumpEditor(tester);

      expect(lines().map((node) => node.label), [
        'A title',
        'A smaller title',
        'Some plain text',
        'First item',
        'Second item',
      ]);
    });

    testSemantics('hear which lines are headings', (tester) async {
      await pumpEditor(tester);

      expect(lines().map((node) => node.getSemanticsData().headingLevel),
          [1, 2, 0, 0, 0]);
    });

    testSemantics('hear a heading as soon as a line becomes one',
        (tester) async {
      await pumpEditor(tester);

      controller.formatText(
          _text.indexOf('Some'), 0, ParchmentAttribute.heading.level3);
      await tester.pumpAndSettle();

      expect(line('Some plain text').getSemanticsData().headingLevel, 3);
    });

    testSemantics('hear whether a checklist line is ticked and tick it',
        (tester) async {
      await pumpEditor(tester);
      expect(
          line('First item').flagsCollection.isChecked, CheckedState.isFalse);
      expect(
          line('Second item').flagsCollection.isChecked, CheckedState.isTrue);
      expect(
          line('Some plain text').flagsCollection.isChecked, CheckedState.none);

      await perform(tester, line('First item'), SemanticsAction.tap);

      expect(line('First item').flagsCollection.isChecked, CheckedState.isTrue);
      expect(
          controller.document
              .collectStyle(_text.indexOf('First'), 0)
              .containsSame(ParchmentAttribute.checked),
          isTrue);
    });

    testSemantics('hear the text change', (tester) async {
      await pumpEditor(tester);

      controller.replaceText(0, 1, 'The');
      await tester.pumpAndSettle();

      expect(field().value, startsWith('The title\n'));
      expect(lines().first.label, 'The title');
    });

    testSemantics('find each line where it is after lines move',
        (tester) async {
      await pumpEditor(tester);

      final before = globalTop(line('Second item'));

      // A first line that wraps pushes the others down.
      controller.replaceText(0, 0, 'much longer ' * 20);
      await tester.pumpAndSettle();
      expect(globalTop(line('Second item')), greaterThan(before));
    });

    testSemantics('start editing by activating the text field', (tester) async {
      await pumpEditor(tester);

      await perform(tester, field(), SemanticsAction.tap);

      expect(focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(field().flagsCollection.isFocused, Tristate.isTrue);
    });

    testSemantics('can bring a dismissed keyboard back', (tester) async {
      await pumpFocused(tester);
      tester.testTextInput.hide();

      await perform(tester, field(), SemanticsAction.tap);

      expect(tester.testTextInput.isVisible, isTrue);
    });

    testSemantics('cannot select or replace text before editing starts',
        (tester) async {
      await pumpEditor(tester);

      expect(offers(SemanticsAction.setSelection), isFalse);
      expect(offers(SemanticsAction.setText), isFalse);
      expect(offers(SemanticsAction.paste), isFalse);
    });

    testSemantics('select text', (tester) async {
      await pumpFocused(tester);

      await perform(tester, field(), SemanticsAction.setSelection,
          {'base': 2, 'extent': 7});

      const selection = TextSelection(baseOffset: 2, extentOffset: 7);
      expect(controller.selection, selection);
      expect(field().getSemanticsData().textSelection, selection);
      expect(tester.testTextInput.editingState!['selectionBase'], 2);
      expect(tester.testTextInput.editingState!['selectionExtent'], 7);
    });

    testSemantics('cannot put the cursor after the final line break',
        (tester) async {
      await pumpFocused(tester);

      await perform(tester, field(), SemanticsAction.setSelection,
          {'base': 0, 'extent': _text.length});

      expect(controller.selection,
          const TextSelection(baseOffset: 0, extentOffset: _text.length - 1));
    });

    testSemantics('move the cursor by character', (tester) async {
      await pumpFocused(tester);
      expect(offers(SemanticsAction.moveCursorBackwardByCharacter), isFalse);

      await perform(
          tester, field(), SemanticsAction.moveCursorForwardByCharacter, false);
      expect(controller.selection, const TextSelection.collapsed(offset: 1));

      await perform(
          tester, field(), SemanticsAction.moveCursorForwardByCharacter, true);
      expect(controller.selection,
          const TextSelection(baseOffset: 1, extentOffset: 2));

      await perform(tester, field(),
          SemanticsAction.moveCursorBackwardByCharacter, false);
      expect(controller.selection.isCollapsed, isTrue);
      expect(controller.selection.extentOffset, 1);
    });

    testSemantics('move the cursor by word', (tester) async {
      await pumpFocused(tester);
      expect(offers(SemanticsAction.moveCursorBackwardByWord), isFalse);

      await perform(
          tester, field(), SemanticsAction.moveCursorForwardByWord, false);
      expect(controller.selection.isCollapsed, isTrue);
      expect(controller.selection.extentOffset, 2);

      await perform(
          tester, field(), SemanticsAction.moveCursorForwardByWord, true);
      expect(controller.selection.baseOffset, 2);
      expect(controller.selection.extentOffset, 7);

      await perform(
          tester, field(), SemanticsAction.moveCursorBackwardByWord, false);
      expect(controller.selection.isCollapsed, isTrue);
      expect(controller.selection.extentOffset, 2);
    });

    testSemantics('cannot move past the end', (tester) async {
      await pumpFocused(tester);
      controller.updateSelection(
          const TextSelection.collapsed(offset: _text.length - 1));
      await tester.pumpAndSettle();

      expect(offers(SemanticsAction.moveCursorForwardByCharacter), isFalse);
      expect(offers(SemanticsAction.moveCursorForwardByWord), isFalse);
      expect(offers(SemanticsAction.moveCursorBackwardByWord), isTrue);
    });

    testSemantics('replace the text, keeping the formatting around the change',
        (tester) async {
      await pumpFocused(tester);

      await perform(tester, field(), SemanticsAction.setText,
          _text.replaceFirst('smaller', 'lesser'));

      expect(controller.document.toPlainText(),
          _text.replaceFirst('smaller', 'lesser'));
      expect(lines().map((node) => node.getSemanticsData().headingLevel),
          [1, 2, 0, 0, 0]);
      expect(
          line('Second item').flagsCollection.isChecked, CheckedState.isTrue);
    });

    testSemantics('replace the text without its final line break',
        (tester) async {
      await pumpFocused(tester);

      await perform(tester, field(), SemanticsAction.setText, 'New');

      expect(controller.document.toPlainText(), 'New\n');
      expect(controller.selection, const TextSelection.collapsed(offset: 3));
    });

    testSemantics('copy, cut and paste', (tester) async {
      String? clipboard;
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        if (call.method == 'Clipboard.getData') {
          return {'text': clipboard};
        }
        if (call.method == 'Clipboard.hasStrings') {
          return {'value': clipboard != null};
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await pumpFocused(tester);
      expect(offers(SemanticsAction.copy), isFalse);
      expect(offers(SemanticsAction.cut), isFalse);

      controller
          .updateSelection(const TextSelection(baseOffset: 0, extentOffset: 2));
      await tester.pumpAndSettle();
      await perform(tester, field(), SemanticsAction.copy);
      expect(clipboard, 'A ');

      controller
          .updateSelection(const TextSelection(baseOffset: 2, extentOffset: 7));
      await tester.pumpAndSettle();
      await perform(tester, field(), SemanticsAction.cut);
      expect(clipboard, 'title');
      expect(controller.document.toPlainText(), startsWith('A \n'));

      await perform(tester, field(), SemanticsAction.paste);
      expect(controller.document.toPlainText(), _text);
    });

    testSemantics('can only read and select in a read-only editor',
        (tester) async {
      await pumpEditor(tester, readOnly: true);
      focusNode.requestFocus();
      await tester.pumpAndSettle();
      await perform(tester, field(), SemanticsAction.setSelection,
          {'base': 0, 'extent': 7});

      expect(field().flagsCollection.isReadOnly, isTrue);
      expect(offers(SemanticsAction.copy), isTrue);
      expect(offers(SemanticsAction.cut), isFalse);
      expect(offers(SemanticsAction.paste), isFalse);
      expect(offers(SemanticsAction.setText), isFalse);
      expect(
          line('First item').getSemanticsData().hasAction(SemanticsAction.tap),
          isFalse);
    });

    testSemantics('read a custom checkbox together with its line',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Material(
          child: FleatherMarks(
            width: 32,
            levelWidth: 24,
            maxIndent: 2,
            bullet: (level) => const SizedBox(),
            checkbox: ({required checked, required text, required onToggle}) =>
                Semantics(
              checked: checked,
              onTap: onToggle,
              child: const SizedBox.square(dimension: 20),
            ),
            child: FleatherEditor(controller: controller),
          ),
        ),
      ));

      expect(
          line('Second item').flagsCollection.isChecked, CheckedState.isTrue);
      expect(lines(), hasLength(5));
    });
  });
}
