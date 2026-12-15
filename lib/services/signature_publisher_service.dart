import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/datasources/supabase_datasource.dart';
import 'signature_generator_service.dart';

/// Résultat de l'envoi d'une signature vers Supabase.
class PublishResult {
  const PublishResult({required this.success, required this.message, this.alreadyExists = false});

  final bool success;
  final bool alreadyExists;
  final String message;
}

/// Envoie une signature directement dans le catalogue Supabase, via la
/// fonction SQL `add_signature` (voir supabase/add_signature_function.sql).
/// L'application ne modifie jamais les tables directement.
class SignaturePublisherService {
  SignaturePublisherService(this._remote);

  final SupabaseDataSource _remote;

  bool get isAvailable => _remote.client != null;

  Future<PublishResult> publish(
    SignatureDraft draft,
    GeneratedSignature signature,
  ) async {
    final client = _remote.client;
    if (client == null) {
      return const PublishResult(
        success: false,
        message: 'Supabase n’est pas configuré.',
      );
    }

    if (client.auth.currentUser == null) {
      return const PublishResult(
        success: false,
        message: 'Connectez-vous pour envoyer la signature vers Supabase.',
      );
    }

    final vendor = (draft.vendor ?? '').trim();

    final payload = <String, Object?>{
      'software_name': draft.name.trim(),
      'vendor': vendor.isEmpty ? null : vendor,
      'version': draft.version.trim(),
      'package_id': draft.resolvedPackageId,
      'cpe': draft.resolvedCpe,
      'platform': draft.platform,
      'items': [
        for (final item in signature.items)
          {
            'path': item.path,
            'type': item.isDirectory ? 'directory' : 'file',
            'sha256': item.sha256,
          },
      ],
      if (draft.hasVulnerability)
        'vulnerability': {
          'cve_id': draft.cve!.trim(),
          'title': draft.vulnTitle!.trim(),
          'severity': draft.severity,
          'affected_versions': draft.affectedRules,
          'fixed_version': draft.fixedVersion,
          'official_url': (draft.url ?? '').trim(),
        },
    };

    try {
      final response = await client.rpc(
        'add_signature',
        params: {'payload': payload},
      );

      if (response == 'exists') {
        return const PublishResult(
          success: true,
          alreadyExists: true,
          message: 'Cette signature existe déjà dans le catalogue.',
        );
      }

      return const PublishResult(
        success: true,
        message: 'Signature ajoutée dans la base Supabase.',
      );
    } on PostgrestException catch (error) {
      final text = '${error.message} ${error.code}';
      if (text.contains('add_signature') || error.code == 'PGRST202') {
        return const PublishResult(
          success: false,
          message: 'La fonction add_signature n’existe pas encore dans '
              'Supabase. Exécutez supabase/add_signature_function.sql '
              'une fois dans le SQL Editor.',
        );
      }
      return PublishResult(
        success: false,
        message: 'Supabase a refusé la signature : ${error.message}',
      );
    } catch (error) {
      return PublishResult(
        success: false,
        message: 'Impossible de joindre Supabase : $error',
      );
    }
  }
}
