import 'package:analyzer/analysis_rule/analysis_rule.dart';
import 'package:analyzer/analysis_rule/rule_context.dart';
import 'package:analyzer/analysis_rule/rule_visitor_registry.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/error/error.dart';

/// Flags accessibility labels that are hardcoded string literals.
///
/// `semanticLabel:` / `semanticsLabel:` (any widget) and `label:` on a
/// `Semantics(...)` are read aloud by screen readers, so they are user-facing
/// text and must be localized via `AppLocalizations`, not baked in as a
/// `'...'` literal. Violations surface in the IDE and in
/// `fvm flutter analyze`.
///
/// Canonical rule: .claude/skills/fs-game-score-flutter-patterns/SKILL.md.
class LocalizeSemanticLabels extends AnalysisRule {
  /// Creates the `localize_semantic_labels` rule.
  new()
    : super(
        name: 'localize_semantic_labels',
        description:
            'Screen-reader labels must be localized, not hardcoded string '
            'literals.',
      );

  /// The diagnostic reported for a hardcoded accessibility label.
  static const LintCode code = LintCode(
    'localize_semantic_labels',
    'Accessibility labels are read by screen readers and must be '
        'localized via AppLocalizations, not hardcoded string literals.',
    correctionMessage:
        'Use a *Label-suffixed l10n key: '
        'AppLocalizations.of(context)!.yourLabel(...).',
  );

  @override
  LintCode get diagnosticCode => code;

  @override
  void registerNodeProcessors(
    RuleVisitorRegistry registry,
    RuleContext context,
  ) {
    final visitor = _Visitor(this);
    registry
      ..addNamedArgument(this, visitor)
      ..addInstanceCreationExpression(this, visitor);
  }
}

class _Visitor extends SimpleAstVisitor<void> {
  new(this.rule);

  final AnalysisRule rule;

  /// Named arguments that are always screen-reader labels, on any widget.
  static const _labelArgNames = {'semanticLabel', 'semanticsLabel'};

  /// `semanticLabel:` / `semanticsLabel:` anywhere.
  @override
  void visitNamedArgument(NamedArgument node) {
    if (_labelArgNames.contains(node.name.lexeme) &&
        _isHardcoded(node.argumentExpression)) {
      rule.reportAtNode(node.argumentExpression);
    }
  }

  /// `label:` only when the enclosing constructor is `Semantics(...)`.
  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name.lexeme != 'Semantics') return;
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedArgument &&
          arg.name.lexeme == 'label' &&
          _isHardcoded(arg.argumentExpression)) {
        rule.reportAtNode(arg.argumentExpression);
      }
    }
  }

  /// A string literal — plain or interpolated — is hardcoded. A call such as
  /// `l10n.fooLabel(...)` is a [MethodInvocation], not a [StringLiteral], so
  /// it passes.
  bool _isHardcoded(Expression expr) => expr is StringLiteral;
}
