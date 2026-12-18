import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chalo/core/storage/storage_service.dart';

class LanguageNotifier extends StateNotifier<String> {
  bool _hasExplicitUpdate = false;

  LanguageNotifier() : super('en') {
    _loadLanguage();
  }

  Future<void> _loadLanguage() async {
    final lang = await StorageService.getLanguage();
    if (!_hasExplicitUpdate) {
      state = lang;
    }
  }

  Future<void> setLanguage(String langCode) async {
    _hasExplicitUpdate = true;
    state = langCode;
    await StorageService.saveLanguage(langCode);
  }
}

final languageProvider = StateNotifierProvider<LanguageNotifier, String>((ref) {
  return LanguageNotifier();
});
