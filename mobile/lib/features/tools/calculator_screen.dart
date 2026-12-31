import 'package:material_ui/material_ui.dart';

import '../../core/ambient.dart';
import '../../core/calculator_engine.dart';
import '../../core/i18n.dart';
import '../../core/local_store.dart';
import '../../core/theme.dart';
export 'gst_calculator_screen.dart';

const calcHistoryKey = 'monova.calcHistory';

/// Full calculator: basic and scientific keypads, memory, history, degree/radian modes.
class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key, this.initialParams});
  final Map<String, dynamic>? initialParams;

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final _engine = CalculatorEngine();
  LocalStore? _store;
  String _expression = '';
  String _result = '0';
  bool _error = false;
  bool _scientific = false;
  bool _justEvaluated = false;
  double _memory = 0;
  final List<({String expr, String result})> _history = [];

  @override
  void didUpdateWidget(covariant CalculatorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialParams != oldWidget.initialParams &&
        widget.initialParams != null) {
      _applyInitialParams(widget.initialParams);
    }
  }

  void _applyInitialParams(Map<String, dynamic>? p) {
    if (p == null) return;
    if (p['scientific'] is bool) _scientific = p['scientific'] as bool;
    if (p['expression'] is String) {
      _expression = p['expression'];
      _error = false;
      _evaluate();
    }
  }

  @override
  void initState() {
    super.initState();
    _applyInitialParams(widget.initialParams);
    LocalStore.open().then((store) {
      if (!mounted) return;
      _store = store;
      final saved = store.readList(calcHistoryKey);
      setState(() {
        for (final e in saved) {
          final item = (expr: '${e['expr']}', result: '${e['result']}');
          if (!_history.contains(item)) _history.add(item);
        }
      });
      if (widget.initialParams?['expression'] != null) _saveHistory();
    });
  }

  Future<void> _saveHistory() async {
    await _store?.writeList(calcHistoryKey, [
      for (final h in _history) {'expr': h.expr, 'result': h.result},
    ]);
  }

  void _press(String key) {
    setState(() {
      _error = false;
      if (key == 'C') {
        _expression = '';
        _result = '0';
        _justEvaluated = false;
        return;
      }
      if (key == '⌫') {
        if (_justEvaluated) {
          _expression = '';
          _result = '0';
          _justEvaluated = false;
        } else if (_expression.isNotEmpty) {
          _expression = _expression.substring(0, _expression.length - 1);
          _livePreview();
        }
        if (_expression.isEmpty) _result = '0';
        return;
      }
      if (key == '=') {
        _evaluate();
        return;
      }
      if (key == 'DEG' || key == 'RAD') {
        _engine.degrees = key == 'DEG';
        return;
      }
      if (_justEvaluated &&
          RegExp(
            r'^[0-9.(πe]|sin|cos|tan|log|ln|√|cbrt|asin|acos|atan|abs|exp$',
          ).hasMatch(key)) {
        _expression = '';
      }
      _justEvaluated = false;
      _expression += _insertText(key);
      _livePreview();
    });
  }

  String _insertText(String key) => switch (key) {
    '×' => '*',
    '÷' => '/',
    '−' => '-',
    'π' => 'pi',
    '√' => 'sqrt(',
    'sin' ||
    'cos' ||
    'tan' ||
    'asin' ||
    'acos' ||
    'atan' ||
    'log' ||
    'ln' ||
    'cbrt' ||
    'abs' ||
    'exp' => '$key(',
    'x²' => '^2',
    'xʸ' => '^',
    'x!' => '!',
    _ => key,
  };

  void _livePreview() {
    // An unfinished operator at the end is ignored, so "21+" previews 21 as a phone calculator does.
    final expr = _expression.replaceFirst(RegExp(r'[+\-−×÷*/^]+$'), '');
    if (expr.isEmpty) return;
    try {
      _result = CalculatorEngine.format(_engine.evaluate(expr));
    } catch (_) {
      // Other incomplete input, such as an open bracket, keeps the last preview.
    }
  }

  void _evaluate() {
    if (_expression.trim().isEmpty) return;
    try {
      final value = _engine.evaluate(_expression);
      final text = CalculatorEngine.format(value);
      _history.insert(0, (expr: _expression, result: text));
      if (_history.length > 15) _history.removeLast();
      _saveHistory();
      _result = text;
      _expression = text;
      _justEvaluated = true;
    } on FormatException catch (e) {
      _error = true;
      // The engine's messages are English, so show a translated line instead.
      _result = e.message.contains('divide by zero')
          ? tr('calc_err_divide_zero')
          : tr('calc_err_check');
    }
  }

  void _memoryOp(String op) {
    setState(() {
      final current = double.tryParse(_result) ?? 0;
      switch (op) {
        case 'MC':
          _memory = 0;
        case 'MR':
          // After "=", recall starts a new calculation instead of joining the result.
          if (_justEvaluated) {
            _expression = '';
            _justEvaluated = false;
          }
          _expression += CalculatorEngine.format(_memory);
          _livePreview();
        case 'M+':
          _memory += current;
        case 'M-':
          _memory -= current;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.monova;
    final basic = [
      ['C', '⌫', ')', '÷'],
      ['7', '8', '9', '×'],
      ['4', '5', '6', '−'],
      ['1', '2', '3', '+'],
      ['(', '0', '.', '='],
    ];
    final scientific = [
      ['sin', 'cos', 'tan', 'π'],
      ['asin', 'acos', 'atan', 'e'],
      ['log', 'ln', '√', 'cbrt'],
      ['x²', 'xʸ', 'x!', 'abs'],
      ['(', ')', '%', 'exp'],
    ];
    return Scaffold(
      appBar: AppBar(
        title: MonovaPageTitle(tr('fin_calc_title')),
        actions: [
          IconButton(
            tooltip: tr('fin_calc_history'),
            icon: const Icon(Icons.history_rounded),
            onPressed: _showHistory,
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(child: AmbientBackground(colors: c)),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final panel = Column(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    if (_memory != 0)
                                      Text(
                                        'M',
                                        style: TextStyle(
                                          color: c.accentStart,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _scientific
                                          ? (_engine.degrees ? 'DEG' : 'RAD')
                                          : '',
                                      style: TextStyle(
                                        color: c.muted,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                Text(
                                  _scientific
                                      ? tr('fin_calc_scientific')
                                      : tr('fin_calc_basic'),
                                  style: TextStyle(color: c.muted),
                                ),
                              ],
                            ),
                            const Spacer(),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                _expression.isEmpty ? ' ' : _expression,
                                style: TextStyle(color: c.muted, fontSize: 20),
                              ),
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                _result,
                                style: TextStyle(
                                  color: _error ? c.expense : c.ink,
                                  fontSize: _error ? 20 : 48,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          for (final m in ['MC', 'MR', 'M+', 'M-'])
                            Expanded(
                              child: TextButton(
                                onPressed: () => _memoryOp(m),
                                child: Text(
                                  m,
                                  style: TextStyle(
                                    color: c.accentStart,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                      child: SegmentedButton<bool>(
                        segments: [
                          ButtonSegment(
                            value: false,
                            label: Text(tr('fin_calc_basic')),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text(tr('fin_calc_scientific')),
                          ),
                        ],
                        selected: {_scientific},
                        showSelectedIcon: false,
                        onSelectionChanged: (s) =>
                            setState(() => _scientific = s.first),
                      ),
                    ),
                    if (_scientific)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                        child: Row(
                          children: [
                            Expanded(
                              child: SegmentedButton<String>(
                                segments: const [
                                  ButtonSegment(
                                    value: 'DEG',
                                    label: Text('DEG'),
                                  ),
                                  ButtonSegment(
                                    value: 'RAD',
                                    label: Text('RAD'),
                                  ),
                                ],
                                selected: {_engine.degrees ? 'DEG' : 'RAD'},
                                showSelectedIcon: false,
                                onSelectionChanged: (s) => setState(
                                  () => _engine.degrees = s.first == 'DEG',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    // Scrolls on short screens, so the bottom rows are never cut off.
                    Flexible(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                          child: Column(
                            children: [
                              if (_scientific)
                                for (final row in scientific)
                                  _keyRow(row, c, science: true),
                              for (final row in basic) _keyRow(row, c),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
                final minHeight = MediaQuery.textScalerOf(context)
                    .scale(_scientific ? 490 : 425);
                if (constraints.maxHeight >= minHeight) return panel;
                return SingleChildScrollView(
                  child: SizedBox(height: minHeight, child: panel),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _keyRow(List<String> keys, MonovaColors c, {bool science = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          for (final k in keys)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _Key(
                  label: k,
                  colors: c,
                  kind: _kindOf(k, science),
                  onTap: () => _press(k),
                ),
              ),
            ),
        ],
      ),
    );
  }

  _KeyKind _kindOf(String k, bool science) {
    if (k == '=') return _KeyKind.primary;
    if (k == 'C' || k == '⌫') return _KeyKind.danger;
    if (k == '÷' || k == '×' || k == '−' || k == '+') return _KeyKind.operator;
    if (science && !RegExp(r'^[0-9.]$').hasMatch(k)) return _KeyKind.function;
    return _KeyKind.number;
  }

  void _showHistory() {
    showModalBottomSheet<void>(
      useRootNavigator: true,
      useSafeArea: true,
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: _history.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(32),
                child: Center(child: Text(tr('fin_calc_none'))),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final h in _history)
                    ListTile(
                      title: Text(h.expr),
                      trailing: Text(
                        '= ${h.result}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      onTap: () {
                        setState(() {
                          _expression = h.result;
                          _result = h.result;
                          _justEvaluated = true;
                        });
                        Navigator.pop(ctx);
                      },
                    ),
                ],
              ),
      ),
    );
  }
}

enum _KeyKind { number, operator, function, primary, danger }

class _Key extends StatelessWidget {
  const _Key({
    required this.label,
    required this.colors,
    required this.kind,
    required this.onTap,
  });

  final String label;
  final MonovaColors colors;
  final _KeyKind kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = switch (kind) {
      _KeyKind.primary => null,
      _KeyKind.operator => colors.border,
      _KeyKind.function => colors.glassFill,
      _KeyKind.danger => colors.glassFill,
      _KeyKind.number => colors.glassFill,
    };
    final fg = switch (kind) {
      _KeyKind.primary => colors.onAccent,
      _KeyKind.danger => colors.expense,
      _KeyKind.operator => colors.accentStart,
      _ => colors.ink,
    };
    return Material(
      color: Colors.transparent,
      child: Ink(
        height: 52,
        decoration: BoxDecoration(
          gradient: kind == _KeyKind.primary ? colors.hero : null,
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: kind == _KeyKind.primary
                ? Colors.transparent
                : colors.border,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Center(
            // The backspace symbol is not in the web font, so draw it as an icon.
            child: label == '⌫'
                ? Icon(Icons.backspace_outlined, color: fg, size: 22)
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: TextStyle(
                        color: fg,
                        fontSize: kind == _KeyKind.function ? 15 : 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
