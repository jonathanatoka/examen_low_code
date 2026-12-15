import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseDataSource {
  SupabaseClient? _client;

  bool get isConfigured => _client != null;
  SupabaseClient? get client => _client;

  Future<void> initializeIfConfigured() async {
    final url = dotenv.env['SUPABASE_URL']?.trim() ?? '';
    final key = dotenv.env['SUPABASE_ANON_KEY']?.trim() ?? '';
    if (url.isEmpty || key.isEmpty) return;
    await Supabase.initialize(url: url, publishableKey: key);
    _client = Supabase.instance.client;
  }
}
