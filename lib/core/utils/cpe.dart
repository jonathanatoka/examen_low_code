/// Identifiant normalisé de produit (CPE 2.3, norme utilisée par la base NVD).
///
/// Forme : `cpe:2.3:a:<éditeur>:<produit>[:version…]`. Seule la partie
/// « éditeur:produit » sert à rapprocher une signature d'une faille ; la
/// version est jugée séparément par les plages de versions.
class Cpe {
  Cpe._();

  static String _slug(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  /// CPE fabriqué automatiquement (éditeur inconnu = `*`).
  static String build({String? vendor, required String product}) {
    final v = _slug(vendor ?? '');
    return 'cpe:2.3:a:${v.isEmpty ? '*' : v}:${_slug(product)}';
  }

  /// « éditeur:produit » en minuscules, ou null si [cpe] est vide ou
  /// invalide.
  static String? productKey(String? cpe) {
    final text = (cpe ?? '').trim().toLowerCase();
    if (!text.startsWith('cpe:2.3:')) return null;

    final parts = text.split(':');
    if (parts.length < 5 || parts[3].isEmpty || parts[4].isEmpty) return null;
    return '${parts[3]}:${parts[4]}';
  }
}
