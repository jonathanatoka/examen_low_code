class ScanResult {
  const ScanResult({
    this.id,
    required this.scanId,
    required this.targetPath,
    required this.status,
    required this.summary,
    required this.createdAt,
    this.softwareName,
    this.detectedVersion,
    this.vulnerabilityTitle,
    this.severity,
    this.officialUrl,
  });

  final int? id;
  final int scanId;
  final String targetPath;
  final String status;
  final String summary;
  final DateTime createdAt;
  final String? softwareName;
  final String? detectedVersion;
  final String? vulnerabilityTitle;
  final String? severity;
  final String? officialUrl;

  Map<String, Object?> toMap() => {
        'id': id,
        'scan_id': scanId,
        'target_path': targetPath,
        'status': status,
        'summary': summary,
        'created_at': createdAt.toIso8601String(),
        'software_name': softwareName,
        'detected_version': detectedVersion,
        'vulnerability_title': vulnerabilityTitle,
        'severity': severity,
        'official_url': officialUrl,
      };

  factory ScanResult.fromMap(Map<String, Object?> map) => ScanResult(
        id: map['id'] as int?,
        scanId: map['scan_id'] as int,
        targetPath: map['target_path'] as String,
        status: map['status'] as String,
        summary: map['summary'] as String,
        createdAt: DateTime.parse(map['created_at'] as String),
        softwareName: map['software_name'] as String?,
        detectedVersion: map['detected_version'] as String?,
        vulnerabilityTitle: map['vulnerability_title'] as String?,
        severity: map['severity'] as String?,
        officialUrl: map['official_url'] as String?,
      );
}
