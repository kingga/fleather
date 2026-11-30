import 'dart:ui' show SemanticsInputType;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:parchment/parchment.dart';

/// What a screen reader can ask of an editor's text field.
abstract class EditorSemanticsDelegate {
  /// Focuses the editor without otherwise changing it.
  void semanticsFocus();

  /// Focuses the editor and asks for the keyboard.
  void semanticsActivate();

  void semanticsSetSelection(TextSelection selection);

  /// Replaces the document's text with [text].
  void semanticsSetText(String text);

  /// Moves the end of the selection by one character, or by one word if
  /// [byWord].
  void semanticsMoveCursor({
    required bool forward,
    required bool byWord,
    required bool extendSelection,
  });

  void semanticsCopy();

  void semanticsCut();

  void semanticsPaste();
}

/// Describes an editor to screen readers as one text field holding the whole
/// text, so that they can read, select and edit it. Its lines stay separate
/// nodes inside it, which is how headings, checklists and links are heard and
/// reached.
class EditorSemantics extends SingleChildRenderObjectWidget {
  const EditorSemantics({
    super.key,
    required this.document,
    required this.selection,
    required this.hasFocus,
    required this.readOnly,
    required this.enableInteractiveSelection,
    required this.textDirection,
    required this.delegate,
    required Widget super.child,
  });

  final ParchmentDocument document;
  final TextSelection selection;
  final bool hasFocus;
  final bool readOnly;
  final bool enableInteractiveSelection;
  final TextDirection textDirection;
  final EditorSemanticsDelegate delegate;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEditorSemantics(this);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderEditorSemantics).field = this;
  }
}

// This is not done by the editor's own render object: lines that moved inside
// it without changing size would keep their old place in the semantics tree.
class _RenderEditorSemantics extends RenderProxyBox {
  _RenderEditorSemantics(this._field);

  EditorSemantics _field;

  set field(EditorSemantics value) {
    _field = value;
    // The document changes in place, so any rebuild may bring new text.
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    final delegate = _field.delegate;
    final readOnly = _field.readOnly;
    final selection = _field.selection;
    // The same text and offsets as the text input connection has.
    final text = _field.document.toPlainText();
    config
      ..isSemanticBoundary = true
      ..explicitChildNodes = true
      ..isTextField = true
      ..isMultiline = true
      ..isReadOnly = readOnly
      ..isFocused = _field.hasFocus
      ..inputType = SemanticsInputType.text
      ..textDirection = _field.textDirection
      ..value = text
      ..onFocus = delegate.semanticsFocus
      ..onTap = delegate.semanticsActivate;

    final canSelect = _field.enableInteractiveSelection && selection.isValid;
    if (canSelect) config.textSelection = selection;
    if (!_field.hasFocus) return;

    if (!readOnly) {
      config
        ..onSetText = delegate.semanticsSetText
        ..onPaste = delegate.semanticsPaste;
    }
    if (!canSelect) return;

    void move(bool forward, bool byWord, bool extendSelection) =>
        delegate.semanticsMoveCursor(
            forward: forward, byWord: byWord, extendSelection: extendSelection);

    config.onSetSelection = delegate.semanticsSetSelection;
    if (selection.extentOffset > 0) {
      config
        ..onMoveCursorBackwardByCharacter =
            ((extend) => move(false, false, extend))
        ..onMoveCursorBackwardByWord = ((extend) => move(false, true, extend));
    }
    // The cursor can't go after the final line break.
    if (selection.extentOffset < text.length - 1) {
      config
        ..onMoveCursorForwardByCharacter =
            ((extend) => move(true, false, extend))
        ..onMoveCursorForwardByWord = ((extend) => move(true, true, extend));
    }
    if (!selection.isCollapsed) {
      config.onCopy = delegate.semanticsCopy;
      if (!readOnly) config.onCut = delegate.semanticsCut;
    }
  }
}
