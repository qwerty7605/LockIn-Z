import 'package:flutter/foundation.dart';

import '../../../data/repositories/ai_repository.dart';
import '../../../domain/models/ai_usage.dart';

/// The AI settings screen: the user's OpenAI key, the model, and how much
/// has been used.
class AiSettingsViewModel extends ChangeNotifier {
  AiSettingsViewModel({required this._aiRepository}) {
    _load();
  }

  final AiRepository _aiRepository;
  bool _isDisposed = false;

  bool _isLoading = true;
  bool _isChecking = false;
  String? _keyEnding;
  String _model = AiRepository.defaultModel;
  AiUsage _usage = const AiUsage();

  bool get isLoading => _isLoading;

  /// Whether a key is being checked with OpenAI.
  bool get isChecking => _isChecking;

  bool get hasKey => _keyEnding != null;

  /// The saved key's last four characters.
  String? get keyEnding => _keyEnding;

  String get model => _model;

  AiUsage get usage => _usage;

  /// About what the usage cost; null when the model's price isn't known.
  double? get cost => _usage.costWith(_model);

  Future<void> _load() async {
    final keyEnding = await _aiRepository.keyEnding();
    final model = await _aiRepository.model();
    final usage = await _aiRepository.usage();
    if (_isDisposed) return;
    _keyEnding = keyEnding;
    _model = model;
    _usage = usage;
    _isLoading = false;
    notifyListeners();
  }

  /// Checks [key] with OpenAI and keeps it. Throws [AiException] if OpenAI
  /// doesn't accept it.
  Future<void> saveKey(String key) async {
    _isChecking = true;
    notifyListeners();
    try {
      await _aiRepository.saveKey(key);
    } finally {
      _isChecking = false;
      if (!_isDisposed) await _load();
    }
  }

  Future<void> removeKey() async {
    await _aiRepository.removeKey();
    await _load();
  }

  Future<void> setModel(String model) async {
    await _aiRepository.setModel(model);
    await _load();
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
