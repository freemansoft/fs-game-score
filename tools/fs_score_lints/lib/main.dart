import 'package:analysis_server_plugin/plugin.dart';
import 'package:analysis_server_plugin/registry.dart';
import 'package:fs_score_lints/src/localize_semantic_labels.dart';

/// Entry point loaded by the Dart Analysis Server.
///
/// Enabled from the app's `analysis_options.yaml` top-level `plugins:` section.
final plugin = FsScoreLintsPlugin();

/// Analyzer plugin holding the fs-game-score project lint rules.
class FsScoreLintsPlugin extends Plugin {
  @override
  String get name => 'fs_score_lints';

  @override
  void register(PluginRegistry registry) {
    registry.registerLintRule(LocalizeSemanticLabels());
  }
}
