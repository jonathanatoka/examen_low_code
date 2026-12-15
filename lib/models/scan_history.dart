class ScanHistory {
  const ScanHistory({
    this.id,
    required this.folderId,
    required this.startedAt,
    this.completedAt,
    required this.status,
    this.filesScanned = 0,
  });

  final int? id;
  final int folderId;
  final DateTime startedAt;
  final DateTime? completedAt;
  final String status;
  final int filesScanned;

  Map<String, Object?> toMap() => {
        'id': id,
        'folder_id': folderId,
        'started_at': startedAt.toIso8601String(),
        'completed_at': completedAt?.toIso8601String(),
        'status': status,
        'files_scanned': filesScanned,
      };
}
