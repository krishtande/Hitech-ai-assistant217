import 'dart:math';
import 'package:intl/intl.dart';
import 'package:hitech/features/tools/models/local_tool_result.dart';

/// Pure-Dart deterministic tools engine that processes calculations,
/// unit conversions, date arithmetic, and timers on-device with 0 AI quota.
class LocalToolsService {
  static final _numberFormat = NumberFormat('#,##0.####');

  /// Evaluates an input string. Returns [LocalToolResult] if an on-device tool matches,
  /// or null if the prompt should be routed to the conversational AI.
  static LocalToolResult? tryEvaluate(String rawInput) {
    final input = rawInput.trim();
    if (input.isEmpty) return null;

    // 1. Explicit tool commands
    final lower = input.toLowerCase();

    // Calculator triggers
    if (lower.startsWith('calc:') ||
        lower.startsWith('calc ') ||
        lower.startsWith('/calc ') ||
        lower.startsWith('calculate ') ||
        lower.startsWith('math:')) {
      final expr = input.replaceFirst(RegExp(r'^(calc:|calc |/calc |calculate |math:)\s*', caseSensitive: false), '');
      return _evaluateMath(expr);
    }

    // Timer triggers
    if (lower.startsWith('timer ') ||
        lower.startsWith('/timer ') ||
        lower.startsWith('set timer ') ||
        lower.startsWith('remind me in ')) {
      return _evaluateTimer(input);
    }

    // World time triggers
    if (lower.startsWith('time in ') || lower.startsWith('/time ')) {
      final city = lower.replaceFirst(RegExp(r'^(time in |/time )\s*'), '');
      return _evaluateWorldTime(city);
    }

    // Date math triggers
    if (lower.contains('days between') ||
        lower.contains('how many days between') ||
        lower.startsWith('date in ') ||
        lower.endsWith('days ago') ||
        lower.endsWith('weeks ago')) {
      final dateResult = _evaluateDateMath(lower);
      if (dateResult != null) return dateResult;
    }

    // Unit conversion triggers (e.g. "100 km to miles", "50 bps to %", "25 c to f")
    if (lower.contains(' to ') || lower.contains(' in ')) {
      final unitResult = _evaluateUnitConversion(lower);
      if (unitResult != null) return unitResult;
    }

    // Percentage of triggers: e.g. "15% of 85000" or "25% of $45,000"
    if (RegExp(r'^\s*(\d+(?:\.\d+)?)\s*%\s+of\s+[\$€£]?\s*(\d+(?:,\d+)*(?:\.\d+)?)\s*$', caseSensitive: false).hasMatch(input)) {
      return _evaluatePercentage(input);
    }

    // Standalone math expression check (e.g. "45 * 1.18", "(120 + 40) / 2", "sqrt(144)")
    if (_isPureMathExpression(input)) {
      return _evaluateMath(input);
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // 1. Math & Calculator Evaluator
  // ---------------------------------------------------------------------------

  static bool _isPureMathExpression(String s) {
    final clean = s.replaceAll(' ', '');
    if (clean.length < 3) return false;
    // Must contain math operators
    if (!RegExp(r'[\+\-\*\/\^]').hasMatch(clean) && !clean.startsWith('sqrt(')) {
      return false;
    }
    // Only numbers, operators, parens, decimal, commas, dollar/euro
    return RegExp(r'^[\$€£0-9\+\-\*\/\^\(\)\.\,\s]+$').hasMatch(s) ||
        RegExp(r'^sqrt\(\s*[\$€£0-9\.\,]+\s*\)$').hasMatch(clean);
  }

  static LocalToolResult? _evaluatePercentage(String input) {
    final match = RegExp(r'^\s*(\d+(?:\.\d+)?)\s*%\s+of\s+[\$€£]?\s*(\d+(?:,\d+)*(?:\.\d+)?)\s*$', caseSensitive: false)
        .firstMatch(input);
    if (match == null) return null;

    final percent = double.tryParse(match.group(1) ?? '');
    final baseStr = (match.group(2) ?? '').replaceAll(',', '');
    final base = double.tryParse(baseStr);

    if (percent == null || base == null) return null;
    final answer = (percent / 100.0) * base;

    return LocalToolResult(
      toolName: 'Executive Calculator',
      icon: '🧮',
      query: input,
      formattedAnswer: _numberFormat.format(answer),
      explanation: '$percent% of ${_numberFormat.format(base)} = ${_numberFormat.format(answer)}',
      metadata: {'percent': percent, 'base': base, 'result': answer},
    );
  }

  static LocalToolResult? _evaluateMath(String rawExpr) {
    try {
      final sanitized = rawExpr
          .replaceAll('\$', '')
          .replaceAll('€', '')
          .replaceAll('£', '')
          .replaceAll(',', '')
          .trim();

      if (sanitized.isEmpty) return null;

      // Handle sqrt(X)
      final sqrtMatch = RegExp(r'^sqrt\(\s*(\d+(?:\.\d+)?)\s*\)$', caseSensitive: false).firstMatch(sanitized);
      if (sqrtMatch != null) {
        final val = double.parse(sqrtMatch.group(1)!);
        final res = sqrt(val);
        return LocalToolResult(
          toolName: 'Executive Calculator',
          icon: '🧮',
          query: rawExpr,
          formattedAnswer: _numberFormat.format(res),
          explanation: 'Square root of ${_numberFormat.format(val)} = ${_numberFormat.format(res)}',
          metadata: {'expression': rawExpr, 'result': res},
        );
      }

      // Safe arithmetic evaluator using token shunting-yard / recursive descent
      final val = _evaluateArithmeticString(sanitized);
      if (val == null || val.isNaN || val.isInfinite) return null;

      return LocalToolResult(
        toolName: 'Executive Calculator',
        icon: '🧮',
        query: rawExpr,
        formattedAnswer: _numberFormat.format(val),
        explanation: 'Evaluated: `$sanitized` = **${_numberFormat.format(val)}**',
        metadata: {'expression': rawExpr, 'result': val},
      );
    } catch (_) {
      return null;
    }
  }

  static double? _evaluateArithmeticString(String expression) {
    try {
      final tokens = _tokenizeExpression(expression);
      if (tokens.isEmpty) return null;

      int index = 0;

      late double Function() parseExpression;
      late double Function() parseTerm;
      late double Function() parseFactor;

      parseExpression = () {
        double val = parseTerm();
        while (index < tokens.length) {
          final op = tokens[index];
          if (op == '+' || op == '-') {
            index++;
            final right = parseTerm();
            val = (op == '+') ? val + right : val - right;
          } else {
            break;
          }
        }
        return val;
      };

      parseTerm = () {
        double val = parseFactor();
        while (index < tokens.length) {
          final op = tokens[index];
          if (op == '*' || op == '/') {
            index++;
            final right = parseFactor();
            if (op == '/') {
              if (right == 0) throw Exception('Division by zero');
              val = val / right;
            } else {
              val = val * right;
            }
          } else {
            break;
          }
        }
        return val;
      };

      parseFactor = () {
        if (index >= tokens.length) throw Exception('Unexpected end');
        final token = tokens[index++];
        if (token == '(') {
          final val = parseExpression();
          if (index < tokens.length && tokens[index] == ')') {
            index++;
          }
          return val;
        } else if (token == '-') {
          return -parseFactor();
        } else {
          return double.parse(token);
        }
      };

      final result = parseExpression();
      return result;
    } catch (_) {
      return null;
    }
  }

  static List<String> _tokenizeExpression(String expr) {
    final tokens = <String>[];
    final buffer = StringBuffer();

    for (int i = 0; i < expr.length; i++) {
      final char = expr[i];
      if (char == ' ') continue;
      if ('+-*/()'.contains(char)) {
        if (buffer.isNotEmpty) {
          tokens.add(buffer.toString());
          buffer.clear();
        }
        tokens.add(char);
      } else if (RegExp(r'[0-9.]').hasMatch(char)) {
        buffer.write(char);
      }
    }
    if (buffer.isNotEmpty) {
      tokens.add(buffer.toString());
    }
    return tokens;
  }

  // ---------------------------------------------------------------------------
  // 2. Unit & Financial Basis Points Converter
  // ---------------------------------------------------------------------------

  static LocalToolResult? _evaluateUnitConversion(String input) {
    // Regex e.g. "100 km to miles", "50 bps to %", "2.5% to bps", "32 c to f"
    final regex = RegExp(r'^\s*(\d+(?:\.\d+)?)\s*([a-zA-Z%°]+)\s+(?:to|in)\s+([a-zA-Z%°]+)\s*$');
    final match = regex.firstMatch(input);
    if (match == null) return null;

    final value = double.tryParse(match.group(1) ?? '');
    final fromUnit = match.group(2)!.toLowerCase();
    final toUnit = match.group(3)!.toLowerCase();

    if (value == null) return null;

    // Financial: Basis points (bps) <-> Percentage
    if ((fromUnit == 'bps' || fromUnit == 'bp') && (toUnit == '%' || toUnit == 'percent')) {
      final percent = value / 100.0;
      return LocalToolResult(
        toolName: 'Financial Bps Converter',
        icon: '💹',
        query: input,
        formattedAnswer: '${_numberFormat.format(percent)}%',
        explanation: '${_numberFormat.format(value)} basis points (bps) = **${_numberFormat.format(percent)}%** interest/spread',
      );
    }
    if ((fromUnit == '%' || fromUnit == 'percent') && (toUnit == 'bps' || toUnit == 'bp')) {
      final bps = value * 100.0;
      return LocalToolResult(
        toolName: 'Financial Bps Converter',
        icon: '💹',
        query: input,
        formattedAnswer: '${_numberFormat.format(bps)} bps',
        explanation: '${_numberFormat.format(value)}% = **${_numberFormat.format(bps)} basis points (bps)**',
      );
    }

    // Length
    if ((fromUnit == 'km' || fromUnit == 'kilometers') && (toUnit == 'miles' || toUnit == 'mi')) {
      final miles = value * 0.621371;
      return LocalToolResult(
        toolName: 'Unit Converter',
        icon: '📐',
        query: input,
        formattedAnswer: '${_numberFormat.format(miles)} miles',
        explanation: '${_numberFormat.format(value)} km = **${_numberFormat.format(miles)} miles**',
      );
    }
    if ((fromUnit == 'miles' || fromUnit == 'mi') && (toUnit == 'km' || toUnit == 'kilometers')) {
      final km = value * 1.60934;
      return LocalToolResult(
        toolName: 'Unit Converter',
        icon: '📐',
        query: input,
        formattedAnswer: '${_numberFormat.format(km)} km',
        explanation: '${_numberFormat.format(value)} miles = **${_numberFormat.format(km)} km**',
      );
    }
    if ((fromUnit == 'm' || fromUnit == 'meters') && (toUnit == 'ft' || toUnit == 'feet')) {
      final feet = value * 3.28084;
      return LocalToolResult(
        toolName: 'Unit Converter',
        icon: '📐',
        query: input,
        formattedAnswer: '${_numberFormat.format(feet)} ft',
        explanation: '${_numberFormat.format(value)} meters = **${_numberFormat.format(feet)} feet**',
      );
    }

    // Weight
    if ((fromUnit == 'kg' || fromUnit == 'kilograms') && (toUnit == 'lbs' || toUnit == 'pounds')) {
      final lbs = value * 2.20462;
      return LocalToolResult(
        toolName: 'Unit Converter',
        icon: '⚖️',
        query: input,
        formattedAnswer: '${_numberFormat.format(lbs)} lbs',
        explanation: '${_numberFormat.format(value)} kg = **${_numberFormat.format(lbs)} lbs**',
      );
    }
    if ((fromUnit == 'lbs' || fromUnit == 'pounds') && (toUnit == 'kg' || toUnit == 'kilograms')) {
      final kg = value / 2.20462;
      return LocalToolResult(
        toolName: 'Unit Converter',
        icon: '⚖️',
        query: input,
        formattedAnswer: '${_numberFormat.format(kg)} kg',
        explanation: '${_numberFormat.format(value)} lbs = **${_numberFormat.format(kg)} kg**',
      );
    }

    // Temperature
    if ((fromUnit == 'c' || fromUnit == 'celsius') && (toUnit == 'f' || toUnit == 'fahrenheit')) {
      final f = (value * 9 / 5) + 32;
      return LocalToolResult(
        toolName: 'Temperature Converter',
        icon: '🌡️',
        query: input,
        formattedAnswer: '${_numberFormat.format(f)}°F',
        explanation: '${_numberFormat.format(value)}°C = **${_numberFormat.format(f)}°F**',
      );
    }
    if ((fromUnit == 'f' || fromUnit == 'fahrenheit') && (toUnit == 'c' || toUnit == 'celsius')) {
      final c = (value - 32) * 5 / 9;
      return LocalToolResult(
        toolName: 'Temperature Converter',
        icon: '🌡️',
        query: input,
        formattedAnswer: '${_numberFormat.format(c)}°C',
        explanation: '${_numberFormat.format(value)}°F = **${_numberFormat.format(c)}°C**',
      );
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // 3. Date & Time Math
  // ---------------------------------------------------------------------------

  static LocalToolResult? _evaluateDateMath(String input) {
    // Days between e.g. "days between 2026-01-01 and 2026-11-15"
    final betweenMatch = RegExp(r'days\s+between\s+(\d{4}-\d{2}-\d{2})\s+and\s+(\d{4}-\d{2}-\d{2})').firstMatch(input);
    if (betweenMatch != null) {
      final d1 = DateTime.tryParse(betweenMatch.group(1)!);
      final d2 = DateTime.tryParse(betweenMatch.group(2)!);
      if (d1 != null && d2 != null) {
        final days = d2.difference(d1).inDays.abs();
        return LocalToolResult(
          toolName: 'Chronos Date Math',
          icon: '📅',
          query: input,
          formattedAnswer: '$days days',
          explanation: 'Interval between ${betweenMatch.group(1)} and ${betweenMatch.group(2)} is **$days calendar days** (${(days / 7).toStringAsFixed(1)} weeks).',
        );
      }
    }

    // Date in X days: e.g. "date in 45 days"
    final inDaysMatch = RegExp(r'date\s+in\s+(\d+)\s+days?').firstMatch(input);
    if (inDaysMatch != null) {
      final days = int.parse(inDaysMatch.group(1)!);
      final target = DateTime.now().add(Duration(days: days));
      final formatted = DateFormat('EEEE, MMMM d, yyyy').format(target);
      return LocalToolResult(
        toolName: 'Chronos Date Math',
        icon: '📅',
        query: input,
        formattedAnswer: formatted,
        explanation: 'In **$days days**, the date will be **$formatted**.',
      );
    }

    return null;
  }

  static LocalToolResult? _evaluateWorldTime(String city) {
    final nowUtc = DateTime.now().toUtc();
    final Map<String, int> offsets = {
      'utc': 0,
      'gmt': 0,
      'london': 1,
      'paris': 2,
      'geneva': 2,
      'zurich': 2,
      'dubai': 4,
      'mumbai': 5, // +5:30 handled
      'delhi': 5,
      'singapore': 8,
      'hong kong': 8,
      'tokyo': 9,
      'sydney': 11,
      'new york': -4, // EDT
      'san francisco': -7, // PDT
      'chicago': -5,
    };

    final cleanCity = city.trim().toLowerCase();
    for (final entry in offsets.entries) {
      if (cleanCity.contains(entry.key)) {
        var targetTime = nowUtc.add(Duration(hours: entry.value));
        if (entry.key == 'mumbai' || entry.key == 'delhi') {
          targetTime = targetTime.add(const Duration(minutes: 30));
        }
        final formattedTime = DateFormat('h:mm a (EEEE, MMM d)').format(targetTime);
        final cityName = entry.key.toUpperCase();
        return LocalToolResult(
          toolName: 'World Clock Sentinel',
          icon: '🕒',
          query: 'time in $city',
          formattedAnswer: formattedTime,
          explanation: 'Current local time in **$cityName** is **$formattedTime**.',
          metadata: {'city': cityName, 'time': targetTime.toIso8601String()},
        );
      }
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // 4. Focus Timer Intent
  // ---------------------------------------------------------------------------

  static LocalToolResult? _evaluateTimer(String input) {
    // Matches "timer 25m", "timer 15 mins", "remind me in 30 minutes to review capital plan"
    final timerMatch = RegExp(
      r'^(?:timer|remind me in)\s+(\d+)\s*(m|min|mins|minutes|s|sec|seconds)?(?:\s+to\s+(.+))?$',
      caseSensitive: false,
    ).firstMatch(input.trim());
    if (timerMatch == null) return null;

    final durationVal = int.parse(timerMatch.group(1)!);
    final unit = (timerMatch.group(2) ?? 'm').toLowerCase();
    final reminderText = timerMatch.group(3)?.trim();

    final isSeconds = unit.startsWith('s');
    final totalSeconds = isSeconds ? durationVal : durationVal * 60;
    final minutes = totalSeconds ~/ 60;
    final seconds = totalSeconds % 60;

    final label = reminderText != null && reminderText.isNotEmpty
        ? 'Reminder: "$reminderText"'
        : 'Focus Session';

    final durationDisplay = minutes > 0
        ? '$minutes min${seconds > 0 ? " $seconds sec" : ""}'
        : '$seconds seconds';

    return LocalToolResult(
      toolName: 'Focus Sentinel Timer',
      icon: '⏱️',
      query: input,
      formattedAnswer: '$durationDisplay ($label)',
      explanation: 'Timer set for **$durationDisplay**. HiTech Sentinel will trigger a local desktop chime and focus alert upon completion.',
      metadata: {
        'totalSeconds': totalSeconds,
        'label': label,
        'isTimer': true,
      },
    );
  }
}
