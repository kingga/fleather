import 'package:fleather/fleather.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('A tap opens a link only while the editor is unfocused',
      (tester) async {
    const url = 'https://example.com';
    final launched = <String?>[];
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    final controller = FleatherController(
      document: ParchmentDocument.fromJson([
        {
          'insert': 'a link',
          'attributes': {'a': url}
        },
        {'insert': ' and some text\n'},
      ]),
    );
    await tester.pumpWidget(MaterialApp(
      home: Material(
        child: FleatherField(
          controller: controller,
          focusNode: focusNode,
          onLaunchUrl: launched.add,
        ),
      ),
    ));
    final link = find.textRange.ofSubstring('a link');

    await tester.tapOnText(link);
    await tester.pumpAndSettle();
    expect(launched, [url]);
    expect(focusNode.hasFocus, isFalse);

    focusNode.requestFocus();
    await tester.pumpAndSettle();
    await tester.tapOnText(link);
    await tester.pumpAndSettle();
    expect(launched, [url]);

    focusNode.unfocus();
    await tester.pumpAndSettle();
    await tester.tapOnText(link);
    await tester.pumpAndSettle();
    expect(launched, [url, url]);
  }, variant: TargetPlatformVariant.mobile());
}
