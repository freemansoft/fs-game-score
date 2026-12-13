// test_reflective_loader only runs methods named `test_...`.
// ignore_for_file: non_constant_identifier_names

import 'package:analyzer_testing/analysis_rule/analysis_rule.dart';
import 'package:fs_score_lints/src/localize_semantic_labels.dart';
import 'package:test_reflective_loader/test_reflective_loader.dart';

void main() {
  defineReflectiveSuite(() {
    defineReflectiveTests(LocalizeSemanticLabelsTest);
  });
}

/// Minimal stand-ins for the Flutter widgets the rule looks at. The rule
/// matches on argument and constructor names, so no Flutter import is needed.
const _widgets = '''
class Semantics {
  const Semantics({String? label, Object? child});
}

class Icon {
  const Icon({String? semanticLabel});
}

class Text {
  const Text(String data, {String? semanticsLabel});
}

class Tooltip {
  const Tooltip({String? label});
}

String closeLabel() => 'Close';
''';

@reflectiveTest
class LocalizeSemanticLabelsTest extends AnalysisRuleTest {
  @override
  void setUp() {
    rule = LocalizeSemanticLabels();
    super.setUp();
  }

  Future<void> _assertLintAt(String body, String literal) async {
    final code = '$_widgets$body';
    await assertDiagnostics(code, [
      lint(code.lastIndexOf(literal), literal.length),
    ]);
  }

  Future<void> test_semanticLabel_literal() async {
    await _assertLintAt("final w = Icon(semanticLabel: 'Close');\n", "'Close'");
  }

  Future<void> test_semanticsLabel_interpolatedLiteral() async {
    await _assertLintAt(
      "final n = 3;\nfinal w = Text('3', semanticsLabel: 'Score \$n');\n",
      r"'Score $n'",
    );
  }

  Future<void> test_semanticsLabel_label_literal() async {
    await _assertLintAt(
      "final w = Semantics(label: 'Player name');\n",
      "'Player name'",
    );
  }

  Future<void> test_semanticLabel_localizedCall() async {
    await assertNoDiagnostics(
      '${_widgets}final w = Icon(semanticLabel: closeLabel());\n',
    );
  }

  Future<void> test_semantics_label_variable() async {
    await assertNoDiagnostics(
      '${_widgets}final l = closeLabel();\nfinal w = Semantics(label: l);\n',
    );
  }

  Future<void> test_label_onOtherWidget() async {
    await assertNoDiagnostics(
      "${_widgets}final w = Tooltip(label: 'Not a screen-reader label');\n",
    );
  }
}
