import 'package:flutter/foundation.dart';

import '../../../data/repositories/ai_repository.dart';
import '../../../domain/models/ai_usage.dart';

/// The AI usage screen: how much the study tools have used the AI.
class AiUsageViewModel extends ChangeNotifier {
  AiUsageViewModel({required this._aiRepository}) {
    _load();
  }

  final AiRepository _aiRepository;
  bool _isDisposed = false;

  bool _isLoading = true;
  AiUsage _usage = const AiUsage();

  bool get isLoading => _isLoading;

  /// Whether this build can use the AI at all.
  bool get isAvailable => _aiRepository.isAvailable;

  String get model => AiRepository.model;

  AiUsage get usage => _usage;

  /// About what the usage cost; null when the model's price isn't known.
  double? get cost => _usage.costWith(model);

  Future<void> _load() async {
    final usage = await _aiRepository.usage();
    if (_isDisposed) return;
    _usage = usage;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> resetUsage() async {
    await _aiRepository.resetUsage();
    await _load();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
