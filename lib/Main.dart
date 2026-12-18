import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const SciCalcApp());
}

class SciCalcApp extends StatelessWidget {
  const SciCalcApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SciCalc',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF0E131B),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4C8DF6),
          brightness: Brightness.dark,
        ),
      ),
      home: const CalculatorPage(),
    );
  }
}

class HistoryEntry {
  final String expression;
  final String result;

  HistoryEntry(this.expression, this.result);
}

class CalculatorPage extends StatefulWidget {
  const CalculatorPage({super.key});

  @override
  State<CalculatorPage> createState() => _CalculatorPageState();
}

class _CalculatorPageState extends State<CalculatorPage> {
  String _expression = '';
  String _livePreview = '';
  String _lastResult = '0';
  String _errorMessage = '';
  bool _isDeg = true;
  bool _isSecond = false;
  bool _justEvaluated = false;

  final List<HistoryEntry> _history = [];
  final ScrollController _exprScroll = ScrollController();

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_exprScroll.hasClients) {
        _exprScroll.animateTo(
          _exprScroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _updatePreview() {
    _errorMessage = '';
    if (_expression.trim().isEmpty) {
      _livePreview = '';
      return;
    }
    try {
      final parser = _MathParser(
        isDeg: _isDeg,
        ans: double.tryParse(_lastResult) ?? 0.0,
      );
      final value = parser.evaluate(_expression);
      _livePreview = _formatNumber(value);
    } catch (_) {
      _livePreview = '';
    }
  }

  void _onTap(String value) {
    HapticFeedback.lightImpact();

    setState(() {
      if (value == 'AC') {
        _expression = '';
        _livePreview = '';
        _errorMessage = '';
        _justEvaluated = false;
        return;
      }

      if (value == '⌫') {
        _justEvaluated = false;
        if (_expression.isNotEmpty) {
          const funcs = [
            'asin(',
            'acos(',
            'atan(',
            'sin(',
            'cos(',
            'tan(',
            'log(',
            'ln(',
            'cbrt(',
            'sqrt(',
            'Ans',
          ];
          bool removed = false;
          for (final f in funcs) {
            if (_expression.endsWith(f)) {
              _expression = _expression.substring(0, _expression.length - f.length);
              removed = true;
              break;
            }
          }
          if (!removed) {
            _expression = _expression.substring(0, _expression.length - 1);
          }
        }
        _updatePreview();
        return;
      }

      if (value == '=') {
        if (_expression.trim().isEmpty) return;
        try {
          final parser = _MathParser(
            isDeg: _isDeg,
            ans: double.tryParse(_lastResult) ?? 0.0,
          );
          final result = parser.evaluate(_expression);
          final formatted = _formatNumber(result);
          _history.insert(0, HistoryEntry(_expression, formatted));
          if (_history.length > 50) _history.removeLast();
          _lastResult = formatted;
          _expression = formatted;
          _livePreview = '';
          _errorMessage = '';
          _justEvaluated = true;
        } on _CalcException catch (e) {
          _errorMessage = e.message;
          _livePreview = '';
        } catch (_) {
          _errorMessage = 'Syntax Error';
          _livePreview = '';
        }
        return;
      }

      const operators = ['+', '-', '×', '÷', '^', '!', '%', '^2', '^3'];
      if (_justEvaluated) {
        if (!operators.contains(value)) {
          _expression = '';
        }
        _justEvaluated = false;
      }

      if (value == '.') {
        final match = RegExp(r'[\d.]+$').firstMatch(_expression);
        if (match != null && match.group(0)!.contains('.')) {
          return;
        }
        if (match == null) {
          _expression += '0.';
          _updatePreview();
          _scrollToEnd();
          return;
        }
      }

      const binaryOps = ['+', '-', '×', '÷', '^'];
      if (binaryOps.contains(value) && _expression.isNotEmpty) {
        final lastChar = _expression[_expression.length - 1];
        if (binaryOps.contains(lastChar) && value != '-') {
          _expression = _expression.substring(0, _expression.length - 1) + value;
          _updatePreview();
          _scrollToEnd();
          return;
        }
      }

      _expression += value;
      _updatePreview();
      _scrollToEnd();
    });
  }

  String _formatNumber(double val) {
    if (val.isNaN || val.isInfinite) {
      throw _CalcException('Math Error');
    }
    if (val.abs() < 1e-12) val = 0.0;

    if (val != 0 && (val.abs() >= 1e12 || val.abs() < 1e-7)) {
      final exp = val.toStringAsExponential(8);
      final parts = exp.split('e');
      var mantissa = parts[0];
      if (mantissa.contains('.')) {
        mantissa = mantissa.replaceFirst(RegExp(r'\.?0+$'), '');
      }
      return '${mantissa}e${parts[1]}';
    }

    var str = val.toStringAsFixed(10);
    if (str.contains('.')) {
      str = str.replaceFirst(RegExp(r'\.?0+$'), '');
    }
    return str == '-0' ? '0' : str;
  }

  void _copyDisplay() {
    final text = _livePreview.isNotEmpty ? _livePreview : _expression;
    if (text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied: $text'),
        duration: const Duration(milliseconds: 1200),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _openHistory() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF171E29),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'History',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                    ),
                    if (_history.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          setState(() => _history.clear());
                          Navigator.pop(ctx);
                        },
                        child: const Text('Clear'),
                      ),
                  ],
                ),
                const Divider(height: 16, color: Colors.white12),
                if (_history.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: Text(
                      'এখনো কোনো হিসাব নেই',
                      style: TextStyle(color: Colors.white54),
                    ),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _history.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, color: Colors.white10),
                      itemBuilder: (_, i) {
                        final item = _history[i];
                        return ListTile(
                          title: Text(
                            item.expression,
                            style: const TextStyle(color: Colors.white70),
                          ),
                          subtitle: Text(
                            '= ${item.result}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF7CB2FF),
                            ),
                          ),
                          onTap: () {
                            setState(() {
                              _expression = item.result;
                              _livePreview = '';
                              _errorMessage = '';
                              _justEvaluated = false;
                            });
                            Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildKey(
    String label, {
    String? value,
    Color bg = const Color(0xFF1A2230),
    Color fg = Colors.white,
    double fontSize = 20,
    FontWeight fontWeight = FontWeight.w500,
    int flex = 1,
    double height = 56,
  }) {
    final insert = value ?? label;
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _onTap(insert),
            child: SizedBox(
              height: height,
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontSize: fontSize,
                    fontWeight: fontWeight,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const sciBg = Color(0xFF141B26);
    const sciFg = Color(0xFF9AC0F9);
    const opBg = Color(0xFF21314A);
    const opFg = Color(0xFF7CB2FF);
    const dangerBg = Color(0xFF332024);
    const dangerFg = Color(0xFFFF8A8A);
    const numBg = Color(0xFF1E2635);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Top bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  const Text(
                    'SciCalc',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const Spacer(),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('DEG')),
                      ButtonSegment(value: false, label: Text('RAD')),
                    ],
                    selected: {_isDeg},
                    showSelectedIcon: false,
                    style: ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      backgroundColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.selected)) {
                          return const Color(0xFF2A4369);
                        }
                        return const Color(0xFF161D29);
                      }),
                    ),
                    onSelectionChanged: (sel) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _isDeg = sel.first;
                        _updatePreview();
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.history_rounded),
                    tooltip: 'History',
                    onPressed: _openHistory,
                  ),
                ],
              ),
            ),

            // Display area
            Expanded(
              child: GestureDetector(
                onLongPress: _copyDisplay,
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF141A24),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      SingleChildScrollView(
                        controller: _exprScroll,
                        scrollDirection: Axis.horizontal,
                        reverse: false,
                        child: Text(
                          _expression.isEmpty ? '0' : _expression,
                          style: TextStyle(
                            fontSize: _expression.length > 14 ? 32 : 42,
                            fontWeight: FontWeight.w500,
                            color: _expression.isEmpty ? Colors.white38 : Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 32,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _errorMessage.isNotEmpty
                              ? Text(
                                  _errorMessage,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    color: Color(0xFFFF8A8A),
                                    fontWeight: FontWeight.w500,
                                  ),
                                )
                              : Text(
                                  _livePreview.isNotEmpty ? '= $_livePreview' : '',
                                  style: const TextStyle(
                                    fontSize: 22,
                                    color: Colors.white54,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Keypad
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Material(
                            color: _isSecond
                                ? const Color(0xFF2B4D7E)
                                : const Color(0xFF141B26),
                            borderRadius: BorderRadius.circular(18),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _isSecond = !_isSecond);
                              },
                              child: const SizedBox(
                                height: 44,
                                child: Center(
                                  child: Text(
                                    '2nd',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      _buildKey(
                        _isSecond ? 'sin⁻¹' : 'sin',
                        value: _isSecond ? 'asin(' : 'sin(',
                        bg: sciBg,
                        fg: sciFg,
                        fontSize: 15,
                        height: 44,
                      ),
                      _buildKey(
                        _isSecond ? 'cos⁻¹' : 'cos',
                        value: _isSecond ? 'acos(' : 'cos(',
                        bg: sciBg,
                        fg: sciFg,
                        fontSize: 15,
                        height: 44,
                      ),
                      _buildKey(
                        _isSecond ? 'tan⁻¹' : 'tan',
                        value: _isSecond ? 'atan(' : 'tan(',
                        bg: sciBg,
                        fg: sciFg,
                        fontSize: 15,
                        height: 44,
                      ),
                      _buildKey(
                        'π',
                        bg: sciBg,
                        fg: sciFg,
                        fontSize: 16,
                        height: 44,
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      _buildKey(
                        _isSecond ? 'eˣ' : 'ln',
                        value: _isSecond ? 'e^(' : 'ln(',
                        bg: sciBg,
                        fg: sciFg,
                        fontSize: 15,
                        height: 44,
                      ),
                      _buildKey(
                        _isSecond ? '10ˣ' : 'log',
                        value: _isSecond ? '10^(' : 'log(',
                        bg: sciBg,
                        fg: sciFg,
                        fontSize: 15,
                        height: 44,
                      ),
                      _buildKey(
                        _isSecond ? '∛' : '√',
                        value: _isSecond ? 'cbrt(' : 'sqrt(',
                        bg: sciBg,
                        fg: sciFg,
                        fontSize: 17,
                        height: 44,
                      ),
                      _buildKey(
                        _isSecond ? 'x³' : 'x²',
                        value: _isSecond ? '^3' : '^2',
                        bg: sciBg,
                        fg: sciFg,
                        fontSize: 15,
                        height: 44,
                      ),
                      _buildKey(
                        'e',
                        bg: sciBg,
                        fg: sciFg,
                        fontSize: 16,
                        height: 44,
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      _buildKey('(', bg: sciBg, fg: sciFg, fontSize: 17, height: 44),
                      _buildKey(')', bg: sciBg, fg: sciFg, fontSize: 17, height: 44),
                      _buildKey('xʸ', value: '^', bg: sciBg, fg: sciFg, fontSize: 15, height: 44),
                      _buildKey('n!', value: '!', bg: sciBg, fg: sciFg, fontSize: 15, height: 44),
                      _buildKey('Ans', bg: sciBg, fg: sciFg, fontSize: 14, height: 44),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      _buildKey('AC', bg: dangerBg, fg: dangerFg, fontSize: 18, fontWeight: FontWeight.w600),
                      _buildKey('⌫', bg: opBg, fg: opFg, fontSize: 20),
                      _buildKey('%', bg: opBg, fg: opFg, fontSize: 20),
                      _buildKey('÷', bg: opBg, fg: opFg, fontSize: 26),
                    ],
                  ),
                  Row(
                    children: [
                      _buildKey('7', bg: numBg, fontSize: 22),
                      _buildKey('8', bg: numBg, fontSize: 22),
                      _buildKey('9', bg: numBg, fontSize: 22),
                      _buildKey('×', bg: opBg, fg: opFg, fontSize: 26),
                    ],
                  ),
                  Row(
                    children: [
                      _buildKey('4', bg: numBg, fontSize: 22),
                      _buildKey('5', bg: numBg, fontSize: 22),
                      _buildKey('6', bg: numBg, fontSize: 22),
                      _buildKey('−', value: '-', bg: opBg, fg: opFg, fontSize: 26),
                    ],
                  ),
                  Row(
                    children: [
                      _buildKey('1', bg: numBg, fontSize: 22),
                      _buildKey('2', bg: numBg, fontSize: 22),
                      _buildKey('3', bg: numBg, fontSize: 22),
                      _buildKey('+', bg: opBg, fg: opFg, fontSize: 26),
                    ],
                  ),
                  Row(
                    children: [
                      _buildKey('00', bg: numBg, fontSize: 20),
                      _buildKey('0', bg: numBg, fontSize: 22),
                      _buildKey('.', bg: numBg, fontSize: 24),
                      _buildKey(
                        '=',
                        bg: const Color(0xFF4C8DF6),
                        fg: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w600,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalcException implements Exception {
  final String message;
  _CalcException(this.message);
}

enum _TokType { number, op, lparen, rparen, func, constant, postfix }

class _Token {
  final _TokType type;
  final String text;
  final double? value;

  _Token(this.type, this.text, [this.value]);
}

class _MathParser {
  final bool isDeg;
  final double ans;

  List<_Token> _tokens = [];
  int _pos = 0;

  _MathParser({required this.isDeg, required this.ans});

  double evaluate(String raw) {
    final normalized = raw
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll(' ', '');

    if (normalized.isEmpty) return 0;

    final rawTokens = _tokenize(normalized);
    _tokens = _insertImplicitMultiply(rawTokens);
    _pos = 0;

    final result = _parseExpression();
    if (_pos < _tokens.length) {
      throw _CalcException('Syntax Error');
    }
    if (result.isNaN || result.isInfinite) {
      throw _CalcException('Math Error');
    }
    return result;
  }

  List<_Token> _tokenize(String s) {
    final tokens = <_Token>[];
    int i = 0;

    while (i < s.length) {
      final ch = s[i];

      if (RegExp(r'[\d.]').hasMatch(ch)) {
        int start = i;
        bool hasDot = false;
        while (i < s.length && (RegExp(r'\d').hasMatch(s[i]) || (!hasDot && s[i] == '.'))) {
          if (s[i] == '.') hasDot = true;
          i++;
        }
        if (i < s.length && (s[i] == 'e' || s[i] == 'E')) {
          if (i + 1 < s.length &&
              (RegExp(r'\d').hasMatch(s[i + 1]) ||
                  ((s[i + 1] == '+' || s[i + 1] == '-') &&
                      i + 2 < s.length &&
                      RegExp(r'\d').hasMatch(s[i + 2])))) {
            i++;
            if (s[i] == '+' || s[i] == '-') i++;
            while (i < s.length && RegExp(r'\d').hasMatch(s[i])) {
              i++;
            }
          }
        }
        final numStr = s.substring(start, i);
        final parsed = double.tryParse(numStr);
        if (parsed == null) throw _CalcException('Syntax Error');
        tokens.add(_Token(_TokType.number, numStr, parsed));
        continue;
      }

      if (ch == 'π') {
        tokens.add(_Token(_TokType.constant, 'π', math.pi));
        i++;
        continue;
      }
      if (s.startsWith('Ans', i)) {
        tokens.add(_Token(_TokType.constant, 'Ans', ans));
        i += 3;
        continue;
      }

      if (RegExp(r'[a-zA-Z]').hasMatch(ch)) {
        int start = i;
        while (i < s.length && RegExp(r'[a-zA-Z]').hasMatch(s[i])) {
          i++;
        }
        final word = s.substring(start, i);
        if (word == 'e') {
          tokens.add(_Token(_TokType.constant, 'e', math.e));
        } else {
          tokens.add(_Token(_TokType.func, word));
        }
        continue;
      }

      if (ch == '(') {
        tokens.add(_Token(_TokType.lparen, '('));
        i++;
        continue;
      }
      if (ch == ')') {
        tokens.add(_Token(_TokType.rparen, ')'));
        i++;
        continue;
      }

      if (ch == '!' || ch == '%') {
        tokens.add(_Token(_TokType.postfix, ch));
        i++;
        continue;
      }

      if ('+-*/^'.contains(ch)) {
        tokens.add(_Token(_TokType.op, ch));
        i++;
        continue;
      }

      throw _CalcException('Syntax Error');
    }

    return tokens;
  }

  List<_Token> _insertImplicitMultiply(List<_Token> input) {
    if (input.isEmpty) return input;
    final out = <_Token>[input.first];

    for (int i = 1; i < input.length; i++) {
      final prev = out.last;
      final curr = input[i];

      final prevEndsValue = prev.type == _TokType.number ||
          prev.type == _TokType.constant ||
          prev.type == _TokType.rparen ||
          prev.type == _TokType.postfix;

      final currStartsValue = curr.type == _TokType.number ||
          curr.type == _TokType.constant ||
          curr.type == _TokType.lparen ||
          curr.type == _TokType.func;

      if (prevEndsValue && currStartsValue) {
        out.add(_Token(_TokType.op, '*'));
      }
      out.add(curr);
    }

    return out;
  }

  _Token? get _peek => _pos < _tokens.length ? _tokens[_pos] : null;

  _Token _consume() => _tokens[_pos++];

  double _parseExpression() {
    var left = _parseTerm();
    while (_peek != null && _peek!.type == _TokType.op && (_peek!.text == '+' || _peek!.text == '-')) {
      final op = _consume().text;
      final right = _parseTerm();
      left = op == '+' ? left + right : left - right;
    }
    return left;
  }

  double _parseTerm() {
    var left = _parseUnary();
    while (_peek != null && _peek!.type == _TokType.op && (_peek!.text == '*' || _peek!.text == '/')) {
      final op = _consume().text;
      final right = _parseUnary();
      if (op == '*') {
        left *= right;
      } else {
        if (right == 0) throw _CalcException('Math Error');
        left /= right;
      }
    }
    return left;
  }

  double _parseUnary() {
    if (_peek != null && _peek!.type == _TokType.op && (_peek!.text == '+' || _peek!.text == '-')) {
      final op = _consume().text;
      final val = _parseUnary();
      return op == '-' ? -val : val;
    }
    return _parsePower();
  }

  double _parsePower() {
    var base = _parsePostfix();
    if (_peek != null && _peek!.type == _TokType.op && _peek!.text == '^') {
      _consume();
      final exponent = _parseUnary();
      base = math.pow(base, exponent).toDouble();
    }
    return base;
  }

  double _parsePostfix() {
    var val = _parsePrimary();
    while (_peek != null && _peek!.type == _TokType.postfix) {
      final op = _consume().text;
      if (op == '%') {
        val /= 100.0;
      } else if (op == '!') {
        val = _factorial(val);
      }
    }
    return val;
  }

  double _parsePrimary() {
    final tok = _peek;
    if (tok == null) throw _CalcException('Syntax Error');

    if (tok.type == _TokType.number || tok.type == _TokType.constant) {
      _consume();
      return tok.value!;
    }

    if (tok.type == _TokType.lparen) {
      _consume();
      final val = _parseExpression();
      if (_peek == null || _peek!.type != _TokType.rparen) {
        throw _CalcException('Syntax Error');
      }
      _consume();
      return val;
    }

    if (tok.type == _TokType.func) {
      final name = _consume().text;
      if (_peek == null || _peek!.type != _TokType.lparen) {
        throw _CalcException('Syntax Error');
      }
      _consume();
      final arg = _parseExpression();
      if (_peek == null || _peek!.type != _TokType.rparen) {
        throw _CalcException('Syntax Error');
      }
      _consume();
      return _applyFunc(name, arg);
    }

    throw _CalcException('Syntax Error');
  }

  double _toRad(double x) => isDeg ? x * math.pi / 180.0 : x;
  double _fromRad(double x) => isDeg ? x * 180.0 / math.pi : x;

  double _applyFunc(String name, double x) {
    switch (name) {
      case 'sin':
        return math.sin(_toRad(x));
      case 'cos':
        return math.cos(_toRad(x));
      case 'tan':
        final rad = _toRad(x);
        if (math.cos(rad).abs() < 1e-12) throw _CalcException('Math Error');
        return math.tan(rad);
      case 'asin':
        if (x < -1 || x > 1) throw _CalcException('Math Error');
        return _fromRad(math.asin(x));
      case 'acos':
        if (x < -1 || x > 1) throw _CalcException('Math Error');
        return _fromRad(math.acos(x));
      case 'atan':
        return _fromRad(math.atan(x));
      case 'ln':
        if (x <= 0) throw _CalcException('Math Error');
        return math.log(x);
      case 'log':
        if (x <= 0) throw _CalcException('Math Error');
        return math.log(x) / math.ln10;
      case 'sqrt':
        if (x < 0) throw _CalcException('Math Error');
        return math.sqrt(x);
      case 'cbrt':
        return x < 0 ? -math.pow(-x, 1 / 3).toDouble() : math.pow(x, 1 / 3).toDouble();
      default:
        throw _CalcException('Syntax Error');
    }
  }

  double _factorial(double n) {
    if (n < 0 || n != n.roundToDouble() || n > 170) {
      throw _CalcException('Math Error');
    }
    double res = 1.0;
    for (int i = 2; i <= n.toInt(); i++) {
      res *= i;
    }
    return res;
  }
}