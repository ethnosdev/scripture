// ARCHITECTURE BOUNDARY: General word widget and render object.
// Must remain USFM-agnostic. Never add USFM flags (like isAdded or isWordsOfJesus)
// or import src/usfm/ here. Sub-word rich styling belongs in [spans].

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

typedef WordWidgetCallback = void Function(String text, String id);

class WordWidget extends LeafRenderObjectWidget {
  final String text;
  final int id;
  final TextStyle style;
  /// Optional styled sub-runs for mixed formatting within a single word.
  ///
  /// When provided, [RenderWord] paints these spans instead of a single uniform
  /// [text] span, while [text] remains the plain un-styled string for selection
  /// and inspection.
  final List<TextSpan>? spans;
  final VoidCallback? onTap;

  const WordWidget({
    super.key,
    required this.text,
    required this.id,
    this.style = const TextStyle(color: Color(0xFF000000), fontSize: 14),
    this.spans,
    this.onTap,
  });

  @override
  RenderObject createRenderObject(BuildContext context) {
    return RenderWord(
      text: text,
      id: id,
      style: style,
      spans: spans,
      textDirection: Directionality.of(context),
      onTap: onTap,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderWord renderObject,
  ) {
    renderObject
      ..text = text
      ..id = id
      ..style = style
      ..spans = spans
      ..textDirection = Directionality.of(context)
      ..onTap = onTap;
  }
}

class RenderWord extends RenderBox {
  RenderWord({
    required String text,
    required int id,
    required TextStyle style,
    List<TextSpan>? spans,
    required TextDirection textDirection,
    VoidCallback? onTap,
  }) : _text = text,
       _id = id,
       _style = style,
       _spans = spans,
       _textDirection = textDirection,
       _onTap = onTap {
    _textPainter = TextPainter(
      text: _buildTextSpan(),
      textDirection: _textDirection,
    );
    _tapRecognizer = TapGestureRecognizer()
      ..onTap = () {
        _onTap?.call();
      };
  }

  late final TextPainter _textPainter;
  late final TapGestureRecognizer _tapRecognizer;

  InlineSpan _buildTextSpan() {
    final spans = _spans;
    if (spans != null) {
      return TextSpan(style: _style, children: spans);
    }
    return TextSpan(text: _text, style: _style);
  }

  VoidCallback? _onTap;
  VoidCallback? get onTap => _onTap;
  set onTap(VoidCallback? value) {
    if (_onTap == value) return;
    _onTap = value;
  }

  String _text;
  String get text => _text;
  set text(String value) {
    if (_text == value) return;
    _text = value;
    _textPainter.text = _buildTextSpan();
    markNeedsLayout();
  }

  int _id;
  int get id => _id;
  set id(int value) {
    if (_id == value) return;
    _id = value;
    markNeedsPaint();
  }

  TextStyle _style;
  TextStyle get style => _style;
  set style(TextStyle value) {
    if (_style == value) return;
    _style = value;
    _textPainter.text = _buildTextSpan();
    markNeedsLayout();
  }

  List<TextSpan>? _spans;
  List<TextSpan>? get spans => _spans;
  set spans(List<TextSpan>? value) {
    if (listEquals(_spans, value)) return;
    _spans = value;
    _textPainter.text = _buildTextSpan();
    markNeedsLayout();
  }

  TextDirection _textDirection;
  TextDirection get textDirection => _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    _textPainter.textDirection = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    _textPainter.layout(minWidth: 0, maxWidth: constraints.maxWidth);
    size = _textPainter.size;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    _textPainter.paint(context.canvas, offset);
  }

  @override
  bool hitTestSelf(Offset position) {
    return true;
  }

  @override
  void handleEvent(PointerEvent event, covariant BoxHitTestEntry entry) {
    if (event is PointerDownEvent && _onTap != null) {
      _tapRecognizer.addPointer(event);
    }
  }

  @override
  void dispose() {
    _tapRecognizer.dispose();
    super.dispose();
  }
}
