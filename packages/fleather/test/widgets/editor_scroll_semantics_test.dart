import 'package:fleather/fleather.dart';
import 'package:fleather/src/widgets/checkbox.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('a scrolled editor', () {
    final scrollController = ScrollController();

    Future<void> pumpEditor(WidgetTester tester) async {
      final document = ParchmentDocument.fromJson([
        for (var i = 0; i < 60; i++) ...[
          {'insert': 'Item $i'},
          {
            'insert': '\n',
            'attributes': {'block': 'cl'}
          },
        ],
      ]);
      await tester.pumpWidget(MaterialApp(
        home: Material(
          child: FleatherEditor(
            controller: FleatherController(document: document),
            focusNode: FocusNode(),
            scrollController: scrollController,
          ),
        ),
      ));
    }

    testWidgets('places its lines where they are painted', (tester) async {
      await pumpEditor(tester);
      final checkbox = find.byType(FleatherCheckbox).at(5);
      final before = tester.getRect(checkbox);

      scrollController.jumpTo(100);
      await tester.pump();

      expect(tester.getRect(checkbox), before.shift(const Offset(0, -100)));
    });

    testWidgets('moves the semantics of its lines with the scroll',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpEditor(tester);
      final checkbox = find.byType(FleatherCheckbox).at(5);
      Rect semanticsRect() {
        var node = tester.getSemantics(checkbox);
        var rect = node.rect;
        for (SemanticsNode? n = node; n != null; n = n.parent) {
          if (n.transform != null) {
            rect = MatrixUtils.transformRect(n.transform!, rect);
          }
        }
        return rect;
      }

      final before = semanticsRect();
      scrollController.jumpTo(100);
      await tester.pumpAndSettle();

      expect(
          semanticsRect().top, before.top - 100 * tester.view.devicePixelRatio);
      handle.dispose();
    });

    testWidgets('scrolls to a line that a screen reader asks to see',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pumpEditor(tester);
      final viewport = tester.getRect(find.byType(FleatherEditor));
      // The first line below the bottom edge.
      final checkbox = find.byType(FleatherCheckbox, skipOffstage: false);
      var index = 0;
      while (tester.getRect(checkbox.at(index)).bottom <= viewport.bottom) {
        index++;
      }

      tester.renderObject(checkbox.at(index)).showOnScreen();
      await tester.pumpAndSettle();

      expect(scrollController.offset, greaterThan(0));
      expect(tester.getRect(checkbox.at(index)).bottom,
          lessThanOrEqualTo(viewport.bottom));
      handle.dispose();
    });

    testWidgets('offers scrolling to screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpEditor(tester);

      expect(find.semantics.byAction(SemanticsAction.scrollUp), findsOne);
      handle.dispose();
    });
  });
}
