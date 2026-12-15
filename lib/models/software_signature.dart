class SoftwareSignature {
  const SoftwareSignature({
    required this.id,
    required this.softwareName,
    required this.version,
    this.vendor,
    this.platform = 'windows',
    this.packageId,
    this.enabled = true,
    this.cpe,
  });

  final String id;
  final String softwareName;
  final String version;
  final String? vendor;
  final String platform;
  final String? packageId;
  final bool enabled;

  /// Identifiant normalisé du produit (CPE 2.3), facultatif.
  final String? cpe;

  factory SoftwareSignature.fromMap(Map<String, Object?> map) =>
      SoftwareSignature(
        id: map['id'] as String,
        softwareName: map['software_name'] as String,
        version: map['version'] as String,
        vendor: map['vendor'] as String?,
        platform: (map['platform'] as String?) ?? 'windows',
        packageId: map['package_id'] as String?,
        enabled: (map['enabled'] as int? ?? 1) == 1,
        cpe: map['cpe'] as String?,
      );
}
