import 'package:flutter/widgets.dart';

/// Replaces the bullets, numbers and checkboxes in front of list lines, and
/// sets the room given to list marks.
///
/// Place it above the editor. Without it the default marks and widths are used.
///
/// ```dart
/// FleatherMarks(
///   width: 32,
///   levelWidth: 24,
///   maxIndent: 3,
///   bullet: (level) => Center(child: Text(level.isEven ? '-' : '+')),
///   checkbox: ({required checked, required text, required onToggle}) =>
///       Semantics(
///     checked: checked,
///     onTap: onToggle,
///     child: GestureDetector(
///       excludeFromSemantics: true,
///       onTap: onToggle,
///       child: Center(child: Text(checked ? '[x]' : '[ ]')),
///     ),
///   ),
///   child: FleatherEditor(controller: controller),
/// )
/// ```
class FleatherMarks extends InheritedWidget {
  const FleatherMarks({
    super.key,
    required this.width,
    required this.levelWidth,
    required this.maxIndent,
    required this.bullet,
    required this.checkbox,
    this.number,
    required super.child,
  });

  /// The room for the mark of a top-level line in a bulleted list, numbered
  /// list or checklist.
  final double width;

  /// The room added in those lists for each level of indent.
  final double levelWidth;

  /// The deepest indent the indent keyboard shortcut (Tab) gives to a line, 0
  /// being the top level.
  ///
  /// Other ways of indenting, such as the toolbar buttons, are not limited.
  final int maxIndent;

  /// Builds the mark of a bulleted line at indent [level].
  final Widget Function(int level) bullet;

  /// Builds the mark of a numbered line, `number` being its place in its list
  /// counting from 1. If null, the default numbers are used.
  final Widget Function(int number)? number;

  /// Builds the mark of a checklist line.
  ///
  /// `checked` is whether the line is ticked and `text` is its plain text without
  /// trailing white space. `onToggle` ticks or unticks the line, and is null in
  /// a read-only editor.
  ///
  /// A screen reader hears the mark's semantics together with the line's text, so
  /// a mark needs no label of its own.
  final Widget Function({
    required bool checked,
    required String text,
    required VoidCallback? onToggle,
  }) checkbox;

  /// The closest [FleatherMarks] above [context], or null if there is none.
  ///
  /// [context] is rebuilt when the widget changes.
  static FleatherMarks? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FleatherMarks>();

  @override
  bool updateShouldNotify(FleatherMarks oldWidget) =>
      width != oldWidget.width ||
      levelWidth != oldWidget.levelWidth ||
      maxIndent != oldWidget.maxIndent ||
      bullet != oldWidget.bullet ||
      number != oldWidget.number ||
      checkbox != oldWidget.checkbox;
}
