import 'dart:math' as math;

/// A small, safe calculator for offline answers: + - × ÷ % ^, brackets,
/// decimals, and "15% of 200". Returns null when the text is not a sum.
double? calculate(String input) {
  var text = input.toLowerCase().trim();
  // "what is", "calculate", "kitna hai", "=" and "?" are not part of the sum.
  text = text
      .replaceAll(
          RegExp(r'^(what is|what\x27s|calculate|solve|compute)\s+'), '')
      .replaceAll(
          RegExp(r'\s*(kitna|kitne|kya)\s*(hai|hota hai|hoga)?\s*$'), '')
      .replaceAll(RegExp(r'[=?]+\s*$'), '')
      .trim();
  final percentOf = RegExp(r'^([\d.]+)\s*%\s*of\s*([\d.]+)$').firstMatch(text);
  if (percentOf != null) {
    final p = double.tryParse(percentOf.group(1)!);
    final n = double.tryParse(percentOf.group(2)!);
    if (p == null || n == null) return null;
    return p / 100 * n;
  }
  text = text
      .replaceAll('×', '*')
      .replaceAll('÷', '/')
      .replaceAll(RegExp(r'(?<=\d)\s*x\s*(?=[\d(])'), '*')
      .replaceAll(' plus ', '+')
      .replaceAll(' minus ', '-')
      .replaceAll(' times ', '*')
      .replaceAll(' into ', '*')
      .replaceAll(' divided by ', '/')
      .replaceAll(',', '');
  if (!RegExp(r'^[\d\s.+\-*/%^()]+$').hasMatch(text)) return null;
  if (!RegExp(r'\d\s*[+\-*/%^]\s*[\d(-]').hasMatch(text)) return null;
  try {
    final parser = _Parser(text.replaceAll(' ', ''));
    final value = parser.parseExpression();
    if (!parser.atEnd || value.isNaN || value.isInfinite) return null;
    return value;
  } on FormatException {
    return null;
  }
}

/// "12", "0.5", "3.3333" (no long tails).
String formatNumber(double value) {
  if (value == value.roundToDouble() && value.abs() < 1e15) {
    return value.toStringAsFixed(0);
  }
  var s = value.toStringAsFixed(6);
  s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return s;
}

class _Parser {
  _Parser(this.s);

  final String s;
  int i = 0;

  bool get atEnd => i >= s.length;
  String? get _peek => atEnd ? null : s[i];

  double parseExpression() {
    var value = _term();
    while (_peek == '+' || _peek == '-') {
      final op = s[i++];
      final right = _term();
      value = op == '+' ? value + right : value - right;
    }
    return value;
  }

  double _term() {
    var value = _power();
    while (_peek == '*' || _peek == '/' || _peek == '%') {
      final op = s[i++];
      final right = _power();
      if (op == '*') {
        value *= right;
      } else if (op == '/') {
        if (right == 0) throw const FormatException('divide by zero');
        value /= right;
      } else {
        if (right == 0) throw const FormatException('divide by zero');
        value %= right;
      }
    }
    return value;
  }

  double _power() {
    final base = _unary();
    if (_peek == '^') {
      i++;
      return math.pow(base, _power()).toDouble();
    }
    return base;
  }

  double _unary() {
    if (_peek == '-') {
      i++;
      return -_unary();
    }
    if (_peek == '+') {
      i++;
      return _unary();
    }
    return _primary();
  }

  double _primary() {
    if (_peek == '(') {
      i++;
      final v = parseExpression();
      if (_peek != ')') throw const FormatException('missing )');
      i++;
      return v;
    }
    final start = i;
    while (!atEnd && RegExp(r'[\d.]').hasMatch(s[i])) {
      i++;
    }
    if (start == i) throw const FormatException('number expected');
    final v = double.tryParse(s.substring(start, i));
    if (v == null) throw const FormatException('bad number');
    return v;
  }
}
