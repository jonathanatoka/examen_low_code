class ScanFolder {
  const ScanFolder({
    this.id,
    required this.path,
    required this.name,
    required this.createdAt,
    this.lastScannedAt,
  });

  final int? id;
  final String path;
  final String name;
  final DateTime createdAt;
  final DateTime? lastScannedAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'path': path,
        'name': name,
        'created_at': createdAt.toIso8601String(),
        'last_scanned_at': lastScannedAt?.toIso8601String(),
      };

  factory ScanFolder.fromMap(Map<String, Object?> map) => ScanFolder(
        id: map['id'] as int?,
        path: map['path'] as String,
        name: map['name'] as String,
        createdAt: DateTime.parse(map['created_at'] as String),
        lastScannedAt: map['last_scanned_at'] == null
            ? null
            : DateTime.parse(map['last_scanned_at'] as String),
      );
}
