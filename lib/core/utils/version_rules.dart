import 'dart:convert';

/// État d'une version par rapport aux règles d'une faille.
enum VersionState { vulnerable, vulnerableBeforeSafe, safe, notAffected }

/// Règles de version : comparaison de numéros, plages `A..B` et
/// `safe:A..B`, expressions (`<2.0`, `>=1.0 <1.5`, `*`). Code pur Dart,
/// partagé par le moteur de scan et le générateur de signatures.
class VersionRules {
  VersionRules._();

  /// Règle de version lisible (`["<2.0"]` devient `<2.0`).
  static String readableRule(String? rules) {
    if (rules == null || rules.trim().isEmpty) return 'non précisée';
    try {
      final decoded = jsonDecode(rules);
      if (decoded is List) {
        return decoded
            .where((e) => !'$e'.trim().startsWith('safe:'))
            .map((e) => readableOne('$e'))
            .join(' ou ');
      }
    } catch (_) {}
    return rules.trim() == '*' ? 'toutes les versions' : rules.trim();
  }

  // -------------------------------------------------------------------
  // Plages de versions (vulnérable / non vulnérable)
  // -------------------------------------------------------------------
  //
  // Une règle « A..B » contient toutes les versions de A à B. La borne
  // haute B est inclusive à sa précision : « 4 » contient 4.0.0 … 4.99.99
  // (pas 5.0), « 2.59 » contient 2.59.x. Les plages non vulnérables sont
  // écrites « safe:A..B » ; « safe:A.. » n'a pas de borne haute.

  static List<String> ruleStrings(String? rules) {
    if (rules == null) return const [];
    try {
      final decoded = jsonDecode(rules);
      if (decoded is List) return [for (final r in decoded) '$r'];
    } catch (_) {}
    return [rules];
  }

  static List<String> safeRanges(String? rules) => [
        for (final r in ruleStrings(rules))
          if (r.trim().startsWith('safe:')) r.trim().substring(5).trim(),
      ];

  static bool atMostPrefix(String version, String bound) {
    final k = bound.split(RegExp(r'[.+\-_]')).length;
    final parts = version.split(RegExp(r'[.+\-_]'));
    final truncated = [
      for (var i = 0; i < k; i++) i < parts.length ? parts[i] : '0',
    ].join('.');
    return compare(truncated, bound) <= 0;
  }

  static bool rangeContains(String version, String range) {
    final parts = range.split('..');
    final from = parts.first.trim();
    final to = parts.length > 1 ? parts[1].trim() : '';
    final aboveStart = from.isEmpty || compare(version, from) >= 0;
    final belowEnd = to.isEmpty || atMostPrefix(version, to);
    return aboveStart && belowEnd;
  }

  static VersionState classify(String version, String? rules) {
    if (rules == null || rules.trim().isEmpty) return VersionState.notAffected;
    if (matches(version, rules)) return VersionState.vulnerable;

    final safe = safeRanges(rules);
    if (safe.isEmpty) return VersionState.notAffected;
    if (safe.any((r) => rangeContains(version, r))) return VersionState.safe;

    // Entre la plage vulnérable et la plage non vulnérable : toujours
    // vulnérable (la version n'a pas encore atteint la plage corrigée).
    String? lowest;
    for (final r in ruleStrings(rules)) {
      final t = r.trim();
      if (t.startsWith('safe:') || !t.contains('..')) continue;
      final from = t.split('..').first.trim();
      final start = from.isEmpty ? '0' : from;
      if (lowest == null || compare(start, lowest) < 0) {
        lowest = start;
      }
    }
    if (lowest != null &&
        compare(version, lowest) >= 0 &&
        nearestSafe(version, rules) != null) {
      return VersionState.vulnerableBeforeSafe;
    }

    // Avant la plage vulnérable ou après la plage non vulnérable.
    return VersionState.notAffected;
  }

  /// Version de départ de la plage non vulnérable la plus proche, au-dessus
  /// de [version].
  static String? nearestSafe(String version, String? rules) {
    String? best;
    for (final range in safeRanges(rules)) {
      final from = range.split('..').first.trim();
      if (from.isEmpty || compare(version, from) >= 0) continue;
      if (best == null || compare(from, best) < 0) best = from;
    }
    return best;
  }

  static String rangeLabel(String range) {
    final parts = range.split('..');
    final from = parts.first.trim();
    final to = parts.length > 1 ? parts[1].trim() : '';
    if (to.isEmpty) return 'à partir de $from';
    return 'de $from à $to.x';
  }

  static String updateAdvice(String? rules) {
    final ranges = safeRanges(rules);
    if (ranges.isEmpty) return '';
    final parts = ranges.first.split('..');
    final to = parts.length > 1 ? parts[1].trim() : '';
    return to.isEmpty
        ? 'Conseil : gardez le logiciel à jour avec la version la plus '
            'récente disponible.'
        : 'Conseil : pour rester protégé, utilisez la version la plus '
            'récente de cette plage (jusqu’à $to.x) ou une version plus '
            'avancée validée par l’éditeur.';
  }

  static String readableOne(String rule) {
    if (rule.contains('..') && !rule.startsWith('safe:')) {
      return rangeLabel(rule);
    }
    return rule;
  }


  // -------------------------------------------------------------------
  // Règles de version
  // -------------------------------------------------------------------

  /// Expression simple (`<1.5.0`, `>=1.0 <1.4`, `1.2.0, 1.2.1`, `*`) ou
  /// JSON (liste de versions ou de règles `{min_version, max_version}`).
  static bool matches(String version, String rules) {
    final text = rules.trim();

    if (text.isEmpty) return false;
    if (text == '*') return true;

    dynamic decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      decoded = null;
    }

    if (decoded is List) {
      return decoded.any((rule) {
        if (rule is String) {
          if (rule.trim().startsWith('safe:')) return false;
          return _matchesExpression(version, rule);
        }
        if (rule is Map) return _checkRule(version, rule);
        return false;
      });
    }

    if (decoded is Map) return _checkRule(version, decoded);

    return _matchesExpression(version, text);
  }

  /// Clauses séparées par `,` `;` ou `||` (OU). Dans une clause, les
  /// comparaisons sont combinées par ET : `>=1.0 <1.5`.
  static bool _matchesExpression(String version, String expression) {
    // « * » = toutes les versions (logiciel abandonné, par exemple).
    if (expression.trim() == '*') return true;

    final comparison = RegExp(r'(<=|>=|==|=|<|>)?\s*(\d[0-9A-Za-z.+_\-]*)');

    for (final clause in expression.split(RegExp(r'\|\||[,;]'))) {
      if (clause.contains('..')) {
        if (rangeContains(version, clause.trim())) return true;
        continue;
      }

      final tokens = comparison.allMatches(clause).toList();
      if (tokens.isEmpty) continue;

      final allHold = tokens.every((token) {
        final operator = token.group(1) ?? '=';
        final order = compare(version, token.group(2)!);

        switch (operator) {
          case '<':
            return order < 0;
          case '<=':
            return order <= 0;
          case '>':
            return order > 0;
          case '>=':
            return order >= 0;
          default:
            return order == 0;
        }
      });

      if (allHold) return true;
    }

    return false;
  }

  static bool _checkRule(String version, Map rule) {
    final exact = rule['version'] ?? rule['exact'];
    if (exact != null) return version == exact.toString();

    final affected = rule['affected_versions'];
    if (affected is List && affected.any((v) => v.toString() == version)) {
      return true;
    }

    final minimum = rule['min_version'] ?? rule['introduced'];
    final maximum = rule['max_version'] ?? rule['last_affected'];

    if (minimum != null && compare(version, minimum.toString()) < 0) {
      return false;
    }
    if (maximum != null && compare(version, maximum.toString()) > 0) {
      return false;
    }

    return minimum != null || maximum != null;
  }

  static int compare(String a, String b) {
    final av = a.split(RegExp(r'[.+\-_]'));
    final bv = b.split(RegExp(r'[.+\-_]'));

    int number(String part) =>
        int.tryParse(RegExp(r'^\d+').stringMatch(part) ?? '') ?? 0;

    for (int i = 0; i < av.length || i < bv.length; i++) {
      final x = i < av.length ? number(av[i]) : 0;
      final y = i < bv.length ? number(bv[i]) : 0;

      if (x != y) return x.compareTo(y);
    }

    return 0;
  }
}
