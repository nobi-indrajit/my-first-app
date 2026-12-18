import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const CalcApp());
}

// ---------------------------------------------------------------------------
// Settings (kept in memory for the current session)
// ---------------------------------------------------------------------------

class AppSettings {
  bool dark = true;
  bool degrees = true;
  bool haptics = true;
  int decimals = 6;
}

class CalcApp extends StatefulWidget {
  const CalcApp({super.key});

  @override
  State<CalcApp> createState() => _CalcAppState();
}

class _CalcAppState extends State<CalcApp> {
  final AppSettings _settings = AppSettings();

  void _changed() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF3D7BFF);
    return MaterialApp(
      title: 'Scientific Calculator',
      debugShowCheckedModeBanner: false,
      themeMode: _settings.dark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
      ),
      home: CalculatorPage(settings: _settings, onChanged: _changed),
    );
  }
}

// ---------------------------------------------------------------------------
// Palette
// ---------------------------------------------------------------------------

class _Pal {
  final Color bg1;
  final Color bg2;
  final Color surface;
  final Color border;
  final Color numKey;
  final Color numText;
  final Color fnKey;
  final Color fnText;
  final Color opKey;
  final Color opText;
  final Color accent;
  final Color accentText;
  final Color danger;
  final Color muted;

  const _Pal({
    required this.bg1,
    required this.bg2,
    required this.surface,
    required this.border,
    required this.numKey,
    required this.numText,
    required this.fnKey,
    required this.fnText,
    required this.opKey,
    required this.opText,
    required this.accent,
    required this.accentText,
    required this.danger,
    required this.muted,
  });

  static const dark = _Pal(
    bg1: Color(0xFF0B0F14),
    bg2: Color(0xFF151C26),
    surface: Color(0xFF161D26),
    border: Color(0xFF243040),
    numKey: Color(0xFF1F2731),
    numText: Color(0xFFF2F6FB),
    fnKey: Color(0xFF2A3340),
    fnText: Color(0xFFA8BDD6),
    opKey: Color(0xFF25344A),
    opText: Color(0xFF7FB0FF),
    accent: Color(0xFF3D7BFF),
    accentText: Color(0xFFFFFFFF),
    danger: Color(0xFFFF6B6B),
    muted: Color(0xFF7E8FA6),
  );

  static const light = _Pal(
    bg1: Color(0xFFF7F9FC),
    bg2: Color(0xFFE6EDF7),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFDCE5F0),
    numKey: Color(0xFFFFFFFF),
    numText: Color(0xFF0E141B),
    fnKey: Color(0xFFEAF0F8),
    fnText: Color(0xFF4A5A70),
    opKey: Color(0xFFDDE9FF),
    opText: Color(0xFF2559C4),
    accent: Color(0xFF3D7BFF),
    accentText: Color(0xFFFFFFFF),
    danger: Color(0xFFD93025),
    muted: Color(0xFF7A8798),
  );
}

// ---------------------------------------------------------------------------
// Number formatting
// ---------------------------------------------------------------------------

String formatNum(double v, int decimals) {
  if (v.isNaN) return 'Error';
  if (v.isInfinite) return v.isNegative ? '-inf' : 'inf';
  var x = v;
  if (x.abs() < 1e-12) x = 0;
  final a = x.abs();
  final expDigits = decimals < 0 ? 0 : (decimals > 8 ? 8 : decimals);
  final fixDigits = decimals < 0 ? 0 : (decimals > 12 ? 12 : decimals);
  if (a != 0 && (a >= 1e13 || a < 1e-9)) {
    var s = x.toStringAsExponential(expDigits);
    s = s.replaceAll(RegExp(r'\.?0+e'), 'e');
    return s;
  }
  var s = x.toStringAsFixed(fixDigits);
  if (s.contains('.')) {
    s = s.replaceAll(RegExp(r'0+$'), '');
    if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  }
  if (s == '-0') s = '0';
  return s;
}

// ---------------------------------------------------------------------------
// Expression engine: lexer + recursive descent parser
// ---------------------------------------------------------------------------

class _Tok {
  final String kind; // num | op | lp | rp | fn | const
  final String text;
  final double value;

  const _Tok(this.kind, this.text, [this.value = 0]);
}

const List<String> _funcNames = <String>[
  'sin',
  'cos',
  'tan',
  'asin',
  'acos',
  'atan',
  'log',
  'ln',
  'sqrt',
  'abs',
];

bool _isDigit(String c) => c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57;

bool _isLetter(String c) {
  final u = c.codeUnitAt(0);
  return (u >= 65 && u <= 90) || (u >= 97 && u <= 122);
}

List<_Tok> _lex(String src) {
  final out = <_Tok>[];
  var i = 0;
  while (i < src.length) {
    final c = src[i];
    if (c == ' ' || c == '\u00A0') {
      i++;
      continue;
    }
    if (_isDigit(c) || c == '.') {
      final start = i;
      while (i < src.length && (_isDigit(src[i]) || src[i] == '.')) {
        i++;
      }
      final txt = src.substring(start, i);
      final v = double.tryParse(txt);
      if (v == null) {
        throw const FormatException('bad number');
      }
      out.add(_Tok('num', txt, v));
      continue;
    }
    if (c == '\u03C0') {
      out.add(const _Tok('const', 'pi', math.pi));
      i++;
      continue;
    }
    if (_isLetter(c)) {
      final start = i;
      while (i < src.length && _isLetter(src[i])) {
        i++;
      }
      final w = src.substring(start, i).toLowerCase();
      if (w == 'e') {
        out.add(const _Tok('const', 'e', math.e));
      } else if (w == 'pi') {
        out.add(const _Tok('const', 'pi', math.pi));
      } else if (_funcNames.contains(w)) {
        out.add(_Tok('fn', w));
      } else {
        throw FormatException('unknown $w');
      }
      continue;
    }
    if (c == '\u221A') {
      out.add(const _Tok('fn', 'sqrt'));
      i++;
      continue;
    }
    if (c == '(') {
      out.add(const _Tok('lp', '('));
      i++;
      continue;
    }
    if (c == ')') {
      out.add(const _Tok('rp', ')'));
      i++;
      continue;
    }
    if (c == '+') {
      out.add(const _Tok('op', '+'));
      i++;
      continue;
    }
    if (c == '-') {
      out.add(const _Tok('op', '-'));
      i++;
      continue;
    }
    if (c == '\u00D7' || c == '*') {
      out.add(const _Tok('op', 'x'));
      i++;
      continue;
    }
    if (c == '\u00F7' || c == '/') {
      out.add(const _Tok('op', 'd'));
      i++;
      continue;
    }
    if (c == '^') {
      out.add(const _Tok('op', '^'));
      i++;
      continue;
    }
    if (c == '!') {
      out.add(const _Tok('op', '!'));
      i++;
      continue;
    }
    if (c == '\u00B2') {
      out.add(const _Tok('op', 'sq'));
      i++;
      continue;
    }
    if (c == '%') {
      out.add(const _Tok('op', 'pc'));
      i++;
      continue;
    }
    throw FormatException('bad char $c');
  }
  return out;
}

class _Parser {
  final List<_Tok> t;
  final bool degrees;
  int p = 0;

  _Parser(this.t, this.degrees);

  _Tok? get _cur => p < t.length ? t[p] : null;

  bool _isOp(String text) {
    final c = _cur;
    return c != null && c.kind == 'op' && c.text == text;
  }

  double parse() {
    if (t.isEmpty) {
      throw const FormatException('empty');
    }
    final v = _expr();
    if (p < t.length) {
      throw const FormatException('trailing input');
    }
    return v;
  }

  double _expr() {
    var v = _term();
    while (_isOp('+') || _isOp('-')) {
      final op = t[p++].text;
      final r = _term();
      v = op == '+' ? v + r : v - r;
    }
    return v;
  }

  double _term() {
    var v = _unary();
    while (true) {
      final c = _cur;
      if (c == null) {
        break;
      }
      if (c.kind == 'op' && c.text == 'x') {
        p++;
        v = v * _unary();
      } else if (c.kind == 'op' && c.text == 'd') {
        p++;
        final r = _unary();
        if (r == 0) {
          throw const FormatException('division by zero');
        }
        v = v / r;
      } else if (c.kind == 'num' ||
          c.kind == 'const' ||
          c.kind == 'fn' ||
          c.kind == 'lp') {
        // implicit multiplication: 2pi, 3(4+1), 2sin(30)
        v = v * _unary();
      } else {
        break;
      }
    }
    return v;
  }

  double _unary() {
    if (_isOp('-')) {
      p++;
      return -_unary();
    }
    if (_isOp('+')) {
      p++;
      return _unary();
    }
    return _power();
  }

  double _power() {
    final base = _postfix();
    if (_isOp('^')) {
      p++;
      final exp = _unary();
      if (base < 0 && exp != exp.roundToDouble()) {
        throw const FormatException('complex result');
      }
      final r = math.pow(base, exp);
      if (r is num && r.isNaN) {
        throw const FormatException('nan');
      }
      return r.toDouble();
    }
    return base;
  }

  double _postfix() {
    var v = _primary();
    while (true) {
      if (_isOp('!')) {
        p++;
        v = _factorial(v);
      } else if (_isOp('sq')) {
        p++;
        v = v * v;
      } else if (_isOp('pc')) {
        p++;
        v = v / 100;
      } else {
        break;
      }
    }
    return v;
  }

  double _primary() {
    final c = _cur;
    if (c == null) {
      throw const FormatException('incomplete');
    }
    if (c.kind == 'num' || c.kind == 'const') {
      p++;
      return c.value;
    }
    if (c.kind == 'lp') {
      p++;
      final v = _expr();
      if (_cur == null || _cur!.kind != 'rp') {
        throw const FormatException('missing )');
      }
      p++;
      return v;
    }
    if (c.kind == 'fn') {
      p++;
      if (_cur == null || _cur!.kind != 'lp') {
        throw const FormatException('missing (');
      }
      p++;
      final v = _expr();
      if (_cur == null || _cur!.kind != 'rp') {
        throw const FormatException('missing )');
      }
      p++;
      return _apply(c.text, v);
    }
    throw const FormatException('unexpected token');
  }

  double _toRad(double x) => degrees ? x * math.pi / 180.0 : x;

  double _fromRad(double x) => degrees ? x * 180.0 / math.pi : x;

  double _snap(double x) => x.abs() < 1e-12 ? 0.0 : x;

  double _apply(String f, double v) {
    switch (f) {
      case 'sin':
        return _snap(math.sin(_toRad(v)));
      case 'cos':
        return _snap(math.cos(_toRad(v)));
      case 'tan':
        final r = _snap(math.tan(_toRad(v)));
        if (r.abs() > 1e12) {
          return double.infinity;
        }
        return r;
      case 'asin':
        if (v < -1 || v > 1) {
          throw const FormatException('domain');
        }
        return _fromRad(math.asin(v));
      case 'acos':
        if (v < -1 || v > 1) {
          throw const FormatException('domain');
        }
        return _fromRad(math.acos(v));
      case 'atan':
        return _fromRad(math.atan(v));
      case 'log':
        if (v <= 0) {
          throw const FormatException('domain');
        }
        return math.log(v) / math.ln10;
      case 'ln':
        if (v <= 0) {
          throw const FormatException('domain');
        }
        return math.log(v);
      case 'sqrt':
        if (v < 0) {
          throw const FormatException('domain');
        }
        return math.sqrt(v);
      case 'abs':
        return v.abs();
      default:
        throw const FormatException('unknown fn');
    }
  }

  double _factorial(double v) {
    if (v < 0 || v != v.roundToDouble() || v > 170) {
      throw const FormatException('bad factorial');
    }
    var r = 1.0;
    final n = v.toInt();
    for (var i = 2; i <= n; i++) {
      r *= i;
    }
    return r;
  }
}

class CalcEngine {
  static double evaluate(String input, {required bool degrees}) {
    final tokens = _lex(input);
    return _Parser(tokens, degrees).parse();
  }
}

// ---------------------------------------------------------------------------
// Keypad model
// ---------------------------------------------------------------------------

class _Key {
  final String label;
  final String insert;
  final String kind; // ins | ac | del | eq | inv | ans
  final int flex;

  const _Key(this.label, this.insert, this.kind, [this.flex = 1]);
}

const List<List<_Key>> _layout = <List<_Key>>[
  <_Key>[
    _Key('sin', 'sin(', 'ins'),
    _Key('cos', 'cos(', 'ins'),
    _Key('tan', 'tan(', 'ins'),
    _Key('ln', 'ln(', 'ins'),
    _Key('log', 'log(', 'ins'),
  ],
  <_Key>[
    _Key('\u221A', '\u221A(', 'ins'),
    _Key('x\u00B2', '\u00B2', 'ins'),
    _Key('x^y', '^', 'ins'),
    _Key('(', '(', 'ins'),
    _Key(')', ')', 'ins'),
  ],
  <_Key>[
    _Key('\u03C0', '\u03C0', 'ins'),
    _Key('e', 'e', 'ins'),
    _Key('n!', '!', 'ins'),
    _Key('1/x', '', 'inv'),
    _Key('%', '%', 'ins'),
  ],
  <_Key>[
    _Key('AC', '', 'ac'),
    _Key('\u232B', '', 'del'),
    _Key('Ans', '', 'ans'),
    _Key('\u00F7', '\u00F7', 'ins'),
    _Key('\u00D7', '\u00D7', 'ins'),
  ],
  <_Key>[
    _Key('7', '7', 'ins'),
    _Key('8', '8', 'ins'),
    _Key('9', '9', 'ins'),
    _Key('\u2212', '-', 'ins'),
    _Key('+', '+', 'ins'),
  ],
  <_Key>[
    _Key('0', '0', 'ins', 2),
    _Key('.', '.', 'ins'),
    _Key('=', '', 'eq', 2),
  ],
];

class _HistEntry {
  final String expression;
  final String result;

  const _HistEntry(this.expression, this.result);
}

// ---------------------------------------------------------------------------
// Calculator page
// ---------------------------------------------------------------------------

class CalculatorPage extends StatefulWidget {
  final AppSettings settings;
  final VoidCallback onChanged;

  const CalculatorPage({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  String _expr = '';
  String? _resultText;
  bool _justEvaluated = false;
  double _ans = 0;
  final List<_HistEntry> _history = <_HistEntry>[];

  AppSettings get s => widget.settings;

  _Pal get pal => s.dark ? _Pal.dark : _Pal.light;

  // ---- expression helpers -------------------------------------------------

  String _balanced(String raw) {
    var open = 0;
    for (var i = 0; i < raw.length; i++) {
      final ch = raw[i];
      if (ch == '(') {
        open++;
      } else if (ch == ')') {
        open--;
      }
    }
    var out = raw;
    for (var i = 0; i < open; i++) {
      out = '$out)';
    }
    return out;
  }

  String _backspace(String raw) {
    if (raw.isEmpty) {
      return raw;
    }
    const tokens = <String>[
      'asin(',
      'acos(',
      'atan(',
      'sin(',
      'cos(',
      'tan(',
      'log(',
      'ln(',
      '\u221A(',
      'abs(',
    ];
    for (final t in tokens) {
      if (raw.endsWith(t)) {
        return raw.substring(0, raw.length - t.length);
      }
    }
    return raw.substring(0, raw.length - 1);
  }

  String _ansInsert() {
    final txt = formatNum(_ans, 10);
    if (txt.contains('e') ||
        txt.contains('E') ||
        txt.contains('inf') ||
        txt == 'Error') {
      return '';
    }
    return txt;
  }

  void _insert(String chunk) {
    const continuing = <String>[
      '+',
      '-',
      '\u00D7',
      '\u00F7',
      '^',
      '!',
      '\u00B2',
      '%',
      ')',
    ];
    if (_justEvaluated) {
      _justEvaluated = false;
      if (!continuing.contains(chunk)) {
        _expr = '';
      } else {
        _expr = _resultText ?? '';
        if (_expr == 'Error' || _expr.contains('inf')) {
          _expr = '';
        }
      }
      _resultText = null;
    }
    if (_expr.length > 220) {
      return;
    }
    _expr = '$_expr$chunk';
  }

  String? _preview() {
    final t = _expr.trim();
    if (t.isEmpty) {
      return null;
    }
    try {
      final v = CalcEngine.evaluate(_balanced(t), degrees: s.degrees);
      if (v.isNaN || v.isInfinite) {
        return null;
      }
      return formatNum(v, s.decimals);
    } catch (_) {
      return null;
    }
  }

  void _evaluate() {
    final t = _expr.trim();
    if (t.isEmpty) {
      return;
    }
    try {
      final v = CalcEngine.evaluate(_balanced(t), degrees: s.degrees);
      if (v.isNaN) {
        throw const FormatException('nan');
      }
      final txt = formatNum(v, s.decimals);
      _resultText = txt;
      _ans = v;
      _justEvaluated = true;
      _history.insert(0, _HistEntry(t, txt));
      if (_history.length > 80) {
        _history.removeLast();
      }
    } catch (_) {
      _resultText = 'Error';
      _justEvaluated = true;
    }
  }

  void _press(_Key k) {
    if (s.haptics) {
      HapticFeedback.lightImpact();
    }
    setState(() {
      switch (k.kind) {
        case 'ac':
          _expr = '';
          _resultText = null;
          _justEvaluated = false;
          break;
        case 'del':
          if (_justEvaluated) {
            _justEvaluated = false;
            _resultText = null;
            _expr = _backspace(_expr);
          } else {
            _expr = _backspace(_expr);
          }
          break;
        case 'eq':
          _evaluate();
          break;
        case 'inv':
          _justEvaluated = false;
          _resultText = null;
          if (_expr.isEmpty) {
            _expr = '1/(';
          } else {
            _expr = '1/($_expr)';
          }
          break;
        case 'ans':
          _insert(_ansInsert());
          break;
        default:
          _insert(k.insert);
      }
    });
  }

  // ---- menus and sheets ---------------------------------------------------

  void _openHistory() {
    final p = pal;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheet) {
            return Container(
              height: MediaQuery.of(ctx).size.height * 0.6,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        'History',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: p.numText,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: _history.isEmpty
                            ? null
                            : () {
                                setSheet(() {});
                                setState(() {
                                  _history.clear();
                                });
                              },
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: _history.isEmpty
                        ? Center(
                            child: Text(
                              'No calculations yet',
                              style: TextStyle(color: p.muted, fontSize: 15),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _history.length,
                            separatorBuilder: (_, __) => Divider(
                              color: p.border,
                              height: 1,
                            ),
                            itemBuilder: (_, i) {
                              final e = _history[i];
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  e.expression,
                                  style: TextStyle(color: p.muted, fontSize: 14),
                                ),
                                subtitle: Text(
                                  '= ${e.result}',
                                  style: TextStyle(
                                    color: p.numText,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                onTap: () {
                                  Navigator.of(ctx).pop();
                                  setState(() {
                                    _expr = e.expression;
                                    _resultText = null;
                                    _justEvaluated = false;
                                  });
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _openSettings() {
    final p = pal;
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialog) {
            void apply(VoidCallback fn) {
              setDialog(fn);
              widget.onChanged();
            }

            return AlertDialog(
              backgroundColor: p.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
              ),
              title: Text(
                'Settings',
                style: TextStyle(color: p.numText, fontWeight: FontWeight.w700),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: s.dark,
                      onChanged: (v) => apply(() {
                        s.dark = v;
                      }),
                      title: Text('Dark theme', style: TextStyle(color: p.numText)),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: s.degrees,
                      onChanged: (v) => apply(() {
                        s.degrees = v;
                      }),
                      title: Text(
                        'Degrees (DEG)',
                        style: TextStyle(color: p.numText),
                      ),
                      subtitle: Text(
                        s.degrees ? 'Angle unit: DEG' : 'Angle unit: RAD',
                        style: TextStyle(color: p.muted, fontSize: 12),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: s.haptics,
                      onChanged: (v) => apply(() {
                        s.haptics = v;
                      }),
                      title: Text('Vibration', style: TextStyle(color: p.numText)),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Text(
                          'Decimal places',
                          style: TextStyle(color: p.numText),
                        ),
                        const Spacer(),
                        Text(
                          '${s.decimals}',
                          style: TextStyle(
                            color: p.opText,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: s.decimals.toDouble(),
                      min: 0,
                      max: 10,
                      divisions: 10,
                      label: '${s.decimals}',
                      onChanged: (v) => apply(() {
                        s.decimals = v.round();
                      }),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Done'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _openAbout() {
    final p = pal;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          'Scientific Calculator',
          style: TextStyle(color: p.numText, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Version 1.0.0\n\n'
          'A fully offline calculator with trig, logarithms, powers, '
          'factorial, percentages, history and settings.\n\n'
          'Everything runs on your phone. No internet needed, no data '
          'collected.',
          style: TextStyle(color: p.muted, height: 1.5),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // ---- build --------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final p = pal;
    return Scaffold(
      backgroundColor: p.bg1,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[p.bg1, p.bg2],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              _topBar(p),
              Expanded(flex: 32, child: _display(p)),
              Expanded(flex: 68, child: _keypad(p)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(_Pal p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 6, 2),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: () {
              setState(() {
                s.degrees = !s.degrees;
              });
              widget.onChanged();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: p.opKey,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                s.degrees ? 'DEG' : 'RAD',
                style: TextStyle(
                  color: p.opText,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Scientific',
            style: TextStyle(
              color: p.muted,
              fontSize: 13,
              letterSpacing: 0.6,
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: _openHistory,
            icon: Icon(Icons.history_rounded, color: p.muted),
            tooltip: 'History',
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, color: p.muted),
            color: p.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            onSelected: (v) {
              if (v == 'history') {
                _openHistory();
              } else if (v == 'settings') {
                _openSettings();
              } else if (v == 'about') {
                _openAbout();
              }
            },
            itemBuilder: (ctx) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'history',
                child: Text('History', style: TextStyle(color: p.numText)),
              ),
              PopupMenuItem<String>(
                value: 'settings',
                child: Text('Settings', style: TextStyle(color: p.numText)),
              ),
              PopupMenuItem<String>(
                value: 'about',
                child: Text('About', style: TextStyle(color: p.numText)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _display(_Pal p) {
    final preview = _justEvaluated ? _resultText : _preview();
    final big = preview ?? (_justEvaluated ? '0' : '0');
    final showExpr = _expr.isEmpty ? '0' : _expr;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Expanded(
            child: Align(
              alignment: Alignment.bottomRight,
              child: SingleChildScrollView(
                reverse: true,
                child: Text(
                  showExpr,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: p.muted,
                    fontSize: 20,
                    height: 1.3,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 56,
            width: double.infinity,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  big,
                  maxLines: 1,
                  style: TextStyle(
                    color: _justEvaluated ? p.accent : p.numText,
                    fontSize: 44,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _keypad(_Pal p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Column(
        children: <Widget>[
          for (final row in _layout)
            Expanded(
              child: Row(
                children: <Widget>[
                  for (final k in row)
                    Expanded(flex: k.flex, child: _keyButton(k, p)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _keyButton(_Key k, _Pal p) {
    Color bg;
    Color fg;
    double size = 24;
    FontWeight weight = FontWeight.w500;

    if (k.kind == 'eq') {
      bg = p.accent;
      fg = p.accentText;
      size = 30;
      weight = FontWeight.w700;
    } else if (k.kind == 'ac') {
      bg = p.fnKey;
      fg = p.danger;
      size = 20;
      weight = FontWeight.w700;
    } else if (k.kind == 'del') {
      bg = p.fnKey;
      fg = p.danger;
      size = 22;
    } else if (k.insert == '\u00D7' ||
        k.insert == '\u00F7' ||
        k.insert == '+' ||
        k.insert == '-' ||
        k.insert == '^' ||
        k.insert == '%') {
      bg = p.opKey;
      fg = p.opText;
      size = 26;
      weight = FontWeight.w600;
    } else if (k.kind == 'ins' && _isDigitKey(k.insert)) {
      bg = p.numKey;
      fg = p.numText;
      size = 26;
      weight = FontWeight.w600;
    } else if (k.insert == '.') {
      bg = p.numKey;
      fg = p.numText;
      size = 28;
      weight = FontWeight.w700;
    } else {
      bg = p.fnKey;
      fg = p.fnText;
      size = 17;
      weight = FontWeight.w600;
    }

    return Padding(
      padding: const EdgeInsets.all(4),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _press(k),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  k.label,
                  style: TextStyle(
                    color: fg,
                    fontSize: size,
                    fontWeight: weight,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  bool _isDigitKey(String v) {
    if (v.length != 1) {
      return false;
    }
    final u = v.codeUnitAt(0);
    return u >= 48 && u <= 57;
  }
}
