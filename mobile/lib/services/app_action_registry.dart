import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../core/voice/app_screens.dart';

class AppActionResult {
  const AppActionResult({
    required this.success,
    required this.toolName,
    required this.message,
    this.route,
    this.data,
  });
  final bool success;
  final String toolName, message;
  final String? route;
  final Map<String, dynamic>? data;
}

/// Validated voice tools for the current app. No security-module dependencies or direct data writes.
class AppActionRegistry {
  AppActionRegistry._();
  static const supportedTools = {
    'navigate_to_screen',
    'go_back',
    'search_app',
    'calculate_emi',
    'calculate_interest',
    'calculate_gst',
    'calculate_expression',
    'split_bill',
    'calculate_age',
    'calculate_rent',
    'open_vault',
  };
  static List<String> get allRoutes =>
      {...appScreens.map((screen) => screen.$2), '/vault'}.toList();
  static const calculatorRoutes = {
    'calculate_emi': '/tools/emi',
    'calculate_interest': '/tools/interest',
    'calculate_gst': '/tools/gst',
    'calculate_expression': '/tools/calculator',
    'split_bill': '/tools/split',
    'calculate_age': '/tools/age',
    'calculate_rent': '/tools/rent',
  };
  static List<Map<String, dynamic>> get geminiFunctionDeclarations =>
      <Map<String, dynamic>>[
        {
          "name": "navigate_to_screen",
          "description": "Open an available screen. Optional detail ID only for ledger, groups or accounts.",
          "parameters": {
            "type": "OBJECT",
            "properties": {
              "route": {"type": "STRING", "enum": allRoutes},
              "id": {"type": "STRING"},
            },
            "required": ["route"],
          },
        },
        {
          "name": "go_back",
          "description": "Go back one screen.",
          "parameters": {"type": "OBJECT", "properties": {}, "required": []},
        },
        {
          "name": "search_app",
          "description": "Search saved record titles on this device or find a service. No saved records are sent to AI.",
          "parameters": {
            "type": "OBJECT",
            "properties": {
              "query": {"type": "STRING"},
              "scope": {
                "type": "STRING",
                "enum": ["all", "ledger", "entries", "vault", "tools"],
              },
            },
            "required": ["query"],
          },
        },
        {
          "name": "calculate_emi",
          "description": "Open loan calculator with exact spoken values. principal in INR, rate annual percent, processingFee PERCENT. Never invent an amount, rate, tenure or termUnit.",
          "parameters": {
            "type": "OBJECT",
            "properties": {
              "principal": {"type": "NUMBER"},
              "rate": {"type": "NUMBER"},
              "tenure": {"type": "INTEGER"},
              "termUnit": {
                "type": "STRING",
                "enum": ["months", "years"],
              },
              "product": {"type": "STRING"},
              "processingFee": {
                "type": "NUMBER",
                "description": "Processing fee percent, not INR",
              },
              "serviceFees": {"type": "NUMBER"},
              "otherCharges": {"type": "NUMBER"},
              "gstOnFees": {"type": "BOOLEAN"},
            },
            "required": ["principal", "rate", "tenure", "termUnit"],
          },
        },
        {
          "name": "calculate_interest",
          "description": "Calculate interest. Default to simple unless compound is requested, and preserve the requested compounding frequency.",
          "parameters": {
            "type": "OBJECT",
            "properties": {
              "principal": {"type": "NUMBER"},
              "rate": {"type": "NUMBER"},
              "tenure": {"type": "NUMBER"},
              "termUnit": {
                "type": "STRING",
                "enum": ["months", "years"],
              },
              "compounding": {
                "type": "STRING",
                "enum": ["simple", "monthly", "quarterly", "yearly"],
              },
            },
            "required": [
              "principal",
              "rate",
              "tenure",
              "termUnit",
              "compounding",
            ],
          },
        },
        {
          "name": "calculate_gst",
          "description":
              "Calculate GST, preserving whether tax is added or removed.",
          "parameters": {
            "type": "OBJECT",
            "properties": {
              "amount": {"type": "NUMBER"},
              "gstRate": {"type": "NUMBER"},
              "mode": {
                "type": "STRING",
                "enum": ["exclusive", "inclusive"],
              },
            },
            "required": ["amount", "gstRate", "mode"],
          },
        },
        {
          "name": "calculate_expression",
          "description": "Evaluate an arithmetic/scientific expression.",
          "parameters": {
            "type": "OBJECT",
            "properties": {
              "expression": {"type": "STRING"},
              "scientific": {"type": "BOOLEAN"},
            },
            "required": ["expression"],
          },
        },
        {
          "name": "split_bill",
          "description": "Prepare a split bill for review, without saving.",
          "parameters": {
            "type": "OBJECT",
            "properties": {
              "amount": {"type": "NUMBER"},
              "people": {"type": "INTEGER"},
              "tipPercent": {"type": "NUMBER"},
              "title": {"type": "STRING"},
            },
            "required": ["amount", "people"],
          },
        },
        {
          "name": "calculate_age",
          "description": "Calculate age from a strict YYYY-MM-DD birthDate, optional targetDate and HH:mm birthTime.",
          "parameters": {
            "type": "OBJECT",
            "properties": {
              "birthDate": {"type": "STRING"},
              "targetDate": {"type": "STRING"},
              "birthTime": {"type": "STRING"},
            },
            "required": ["birthDate"],
          },
        },
        {
          "name": "calculate_rent",
          "description": "Calculate rent over a duration; increase and deposit default to zero if not stated.",
          "parameters": {
            "type": "OBJECT",
            "properties": {
              "monthlyRent": {"type": "NUMBER"},
              "annualIncreasePercent": {"type": "NUMBER"},
              "tenure": {"type": "INTEGER"},
              "termUnit": {
                "type": "STRING",
                "enum": ["months", "years"],
              },
              "deposit": {"type": "NUMBER"},
              "startDate": {"type": "STRING"},
            },
            "required": ["monthlyRent", "tenure", "termUnit"],
          },
        },
        {
          "name": "open_vault",
          "description": "Open passwords and notes, optionally search by TITLE. Never extract or accept passwords.",
          "parameters": {
            "type": "OBJECT",
            "properties": {
              "query": {"type": "STRING"},
              "filter": {
                "type": "STRING",
                "enum": ["password", "note"],
              },
            },
            "required": [],
          },
        },
      ];

  /// Validate model output at the trust boundary; JSON schemas alone are not enforcement.
  static String? validateAction(String name, Map<String, dynamic> args) {
    final tools = geminiFunctionDeclarations.where((d) => d['name'] == name);
    if (tools.isEmpty) return 'That voice action is not supported.';
    final schema = tools.single['parameters'] as Map;
    final properties = schema['properties'] as Map;
    final requiredFields = <String>{
      ...List<String>.from(schema['required'] as List? ?? const []),
      ...switch (name) {
        'calculate_emi' ||
        'calculate_interest' => ['principal', 'rate', 'tenure', 'termUnit'],
        'calculate_gst' => ['amount', 'gstRate', 'mode'],
        'calculate_expression' => ['expression'],
        'split_bill' => ['amount', 'people'],
        'calculate_age' => ['birthDate'],
        'calculate_rent' => ['monthlyRent', 'tenure', 'termUnit'],
        'quick_add_entry' => ['kind', 'amount'],
        _ => <String>[],
      },
    };
    for (final key in requiredFields) {
      if (!args.containsKey(key) || args[key] == null || args[key] == '') {
        return 'Please provide $key before continuing.';
      }
    }
    for (final entry in args.entries) {
      final field = properties[entry.key];
      if (field is! Map) return 'Unrecognized voice parameter: ${entry.key}.';
      final value = entry.value;
      final type = field['type'];
      if ((type == 'STRING' && (value is! String || value.length > 500)) ||
          (type == 'BOOLEAN' && value is! bool) ||
          ((type == 'NUMBER' || type == 'INTEGER') &&
              (value is! num ||
                  !value.isFinite ||
                  value < 0 ||
                  value > 1000000000)) ||
          (type == 'INTEGER' &&
              value is num &&
              value != value.roundToDouble())) {
        return 'Please check ${entry.key}.';
      }
      if (field['enum'] is List && !(field['enum'] as List).contains(value)) {
        return 'Please choose a supported ${entry.key}.';
      }
      if (const [
            'principal',
            'amount',
            'tenure',
            'people',
            'monthlyRent',
          ].contains(entry.key) &&
          value is num &&
          value <= 0) {
        return '${entry.key} must be greater than zero.';
      }
      if (entry.key.toLowerCase().endsWith('date') && value is String) {
        final date = DateTime.tryParse(value);
        if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value) ||
            date == null ||
            date.toIso8601String().substring(0, 10) != value) {
          return 'Please use a valid date (YYYY-MM-DD).';
        }
      }
    }
    if (args['id'] != null &&
        !RegExp(r'^[a-zA-Z0-9_-]+$').hasMatch(args['id'] as String)) {
      return 'Please select a valid item.';
    }
    if (name == 'quick_add_entry' &&
        !['income', 'expense'].contains(args['kind'])) {
      return 'Use the appropriate transfer or credit form for that entry.';
    }
    if (name == 'split_bill' && (args['people'] as num) < 2) {
      return 'Choose at least two people.';
    }
    if (name == 'search_app' && (args['query'] as String).trim().isEmpty) {
      return 'What should I search for?';
    }
    if (name == 'calculate_gst') {
      final rate = args['gstRate'];
      if (rate is! num || rate != (rate * 100).round() / 100) {
        return 'Use up to two decimal places for GST.';
      }
    }
    if (args['people'] is num && (args['people'] as num) > 100) {
      return 'Use 100 people or fewer.';
    }
    if (args['tenure'] is num && (args['tenure'] as num) > 1200) {
      return 'Please check the duration.';
    }
    for (final key in [
      'rate',
      'gstRate',
      'tipPercent',
      'annualIncreasePercent',
      'processingFee',
    ]) {
      if (args[key] is num && (args[key] as num) > 100) {
        return 'Please check $key.';
      }
    }
    if (args['birthTime'] is String &&
        !RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(args['birthTime'])) {
      return 'Please use a valid time (HH:mm).';
    }
    return null;
  }

  static ({String route, Map<String, dynamic> args})? destination(
    String name,
    Map<String, dynamic> args,
  ) {
    final error = validateAction(name, args);
    if (error != null) throw ArgumentError(error);
    if (name == 'go_back') return null;
    if (name == 'search_app') {
      return (
        route: Uri(
          path: '/voice-search',
          queryParameters: {
            'q': args['query'] as String,
            'scope': (args['scope'] as String?) ?? 'all',
          },
        ).toString(),
        args: args,
      );
    }
    if (name == 'open_vault') {
      return (
        route:
            '/voice-search?q=${Uri.encodeQueryComponent(args['query'] as String? ?? '')}&scope=vault${args['filter'] == null ? '' : '&filter=${Uri.encodeQueryComponent(args['filter'] as String)}'}',
        args: args,
      );
    }
    if (name == 'navigate_to_screen') {
      final route = args['route'] as String;
      final id = args['id'] as String?;
      if (id != null &&
          id.isNotEmpty &&
          !['/ledger', '/groups', '/accounts'].contains(route)) {
        throw ArgumentError('This screen does not accept an item ID.');
      }
      return (
        route: id == null || id.isEmpty
            ? route
            : '$route/${Uri.encodeComponent(id)}',
        args: args,
      );
    }
    return (route: calculatorRoutes[name]!, args: args);
  }

  static AppActionResult executeRouter(
    GoRouter router,
    String name,
    Map<String, dynamic> args,
  ) {
    final error = validateAction(name, args);
    if (error != null) {
      return AppActionResult(success: false, toolName: name, message: error);
    }
    if (name == 'go_back') {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go('/home');
      }
      return AppActionResult(
        success: true,
        toolName: name,
        message: 'Going back',
      );
    }
    final target = destination(name, args)!;
    router.push(target.route, extra: Map<String, dynamic>.from(target.args));
    return AppActionResult(
      success: true,
      toolName: name,
      route: target.route,
      data: args,
      message: 'Opening the requested screen',
    );
  }

  static Future<AppActionResult> executeAction(
    BuildContext context,
    String name,
    Map<String, dynamic> args,
  ) async {
    if (!context.mounted) {
      return AppActionResult(
        success: false,
        toolName: name,
        message: 'Screen is no longer active.',
      );
    }
    return executeRouter(GoRouter.of(context), name, args);
  }
}
