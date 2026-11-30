import 'package:fleather/fleather.dart';
import 'package:fleather/src/widgets/checkbox.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  FleatherController listController() => FleatherController(
        document: ParchmentDocument.fromDelta(Delta()
          ..insert('plain\nfirst')
          ..insert('\n', {'block': 'ul'})
          ..insert('second')
          ..insert('\n', {'block': 'ul', 'indent': 1})
          ..insert('third')
          ..insert('\n', {'block': 'cl'})
          ..insert('fourth')
          ..insert('\n', {'block': 'cl', 'checked': true})),
      );

  Widget editor(FleatherController controller, {bool readOnly = false}) =>
      MaterialApp(
        home: Material(
          child: FleatherEditor(controller: controller, readOnly: readOnly),
        ),
      );

  Widget editorWithMarks(FleatherController controller,
          {bool readOnly = false}) =>
      FleatherMarks(
        width: 50,
        levelWidth: 30,
        maxIndent: 1,
        bullet: (level) => Text('bullet $level'),
        checkbox: ({required checked, required text, required onToggle}) =>
            TextButton(
          onPressed: onToggle,
          child: Text('$text: $checked'),
        ),
        child: editor(controller, readOnly: readOnly),
      );

  double leftOf(WidgetTester tester, String line) =>
      tester.getTopLeft(find.text(line, findRichText: true)).dx;

  testWidgets('Default marks are used without FleatherMarks', (tester) async {
    await tester.pumpWidget(editor(listController()));

    expect(find.byType(FleatherCheckbox), findsNWidgets(2));
  });

  testWidgets('Bullets and checkboxes are built by FleatherMarks',
      (tester) async {
    final controller = listController();
    await tester.pumpWidget(editorWithMarks(controller));

    expect(find.byType(FleatherCheckbox), findsNothing);
    expect(find.text('bullet 0'), findsOneWidget);
    expect(find.text('bullet 1'), findsOneWidget);
    expect(find.text('third: false'), findsOneWidget);
    expect(find.text('fourth: true'), findsOneWidget);

    await tester.tap(find.text('third: false'));
    await tester.pumpAndSettle(throttleDuration);

    expect(find.text('third: true'), findsOneWidget);
    expect(controller.document.toDelta().toList()[5].attributes,
        {'block': 'cl', 'checked': true});
  });

  testWidgets('A checkbox cannot be toggled in a read-only editor',
      (tester) async {
    await tester.pumpWidget(editorWithMarks(listController(), readOnly: true));

    for (final button
        in tester.widgetList<TextButton>(find.byType(TextButton))) {
      expect(button.onPressed, isNull);
    }
    expect(find.byType(TextButton), findsNWidgets(2));
  });

  testWidgets('FleatherMarks sets the room for list marks', (tester) async {
    await tester.pumpWidget(editorWithMarks(listController()));
    final margin = leftOf(tester, 'plain');

    expect(leftOf(tester, 'first') - margin, 50);
    expect(leftOf(tester, 'second') - margin, 80);
    expect(leftOf(tester, 'third') - margin, 50);
  });

  testWidgets('Numbers are built by FleatherMarks when asked', (tester) async {
    final controller = FleatherController(
      document: ParchmentDocument.fromDelta(Delta()
        ..insert('first')
        ..insert('\n', {'block': 'ol'})
        ..insert('second')
        ..insert('\n', {'block': 'ol', 'indent': 1})
        ..insert('third')
        ..insert('\n', {'block': 'ol'})),
    );
    await tester.pumpWidget(FleatherMarks(
      width: 50,
      levelWidth: 30,
      maxIndent: 1,
      bullet: (level) => const SizedBox(),
      number: (number) => Text('number $number'),
      checkbox: ({required checked, required text, required onToggle}) =>
          const SizedBox(),
      child: editor(controller),
    ));

    expect(find.text('number 1'), findsNWidgets(2));
    expect(find.text('number 2'), findsOneWidget);
  });

  testWidgets('Numbers keep their default marks without a builder',
      (tester) async {
    final controller = FleatherController(
      document: ParchmentDocument.fromDelta(Delta()
        ..insert('first')
        ..insert('\n', {'block': 'ol'})),
    );
    await tester.pumpWidget(editorWithMarks(controller));

    expect(find.text('1.'), findsOneWidget);
  });

  testWidgets('Tab does not indent past the maximum indent', (tester) async {
    final controller = listController();
    await tester.pumpWidget(editorWithMarks(controller));
    await tester.tapOnText(find.textRange.ofSubstring('first'));
    await tester.pumpAndSettle();

    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump(throttleDuration);
    }

    expect(controller.getSelectionStyle().get(ParchmentAttribute.indent)?.value,
        1);
  });
}
