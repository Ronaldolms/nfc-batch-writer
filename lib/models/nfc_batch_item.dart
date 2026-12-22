import 'nfc_content_type.dart';

enum BatchItemStatus {
  pending('Pendente'),
  writing('Gravando...'),
  written('Gravada'),
  error('Erro'),
  skipped('Pulada');

  const BatchItemStatus(this.label);
  final String label;
}

/// Additional NDEF record bundled into the same physical NFC tag (Multi-Record).
class NfcSubRecord {
  const NfcSubRecord({
    required this.type,
    required this.fields,
  });

  final NfcContentType type;
  final Map<String, String> fields;

  Map<String, dynamic> toJson() => {
        'type': type.csvKey,
        'fields': fields,
      };

  factory NfcSubRecord.fromJson(Map<String, dynamic> json) {
    final type =
        NfcContentType.fromCsvKey(json['type']?.toString() ?? 'text') ??
            NfcContentType.text;
    final rawFields = (json['fields'] as Map<dynamic, dynamic>?) ?? const {};
    return NfcSubRecord(
      type: type,
      fields: rawFields.map(
        (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
      ),
    );
  }
}

class NfcBatchItem {
  NfcBatchItem({
    required this.id,
    required this.type,
    required this.label,
    required this.fields,
    this.extraRecords = const [],
    this.status = BatchItemStatus.pending,
    this.errorMessage,
    this.tagUid,
    this.writtenAt,
  });

  final String id;
  final NfcContentType type;
  final String label;
  final Map<String, String> fields;
  final List<NfcSubRecord> extraRecords;
  final BatchItemStatus status;
  final String? errorMessage;
  final String? tagUid;
  final DateTime? writtenAt;

  int get totalRecordCount => 1 + extraRecords.length;

  NfcBatchItem copyWith({
    String? id,
    NfcContentType? type,
    String? label,
    Map<String, String>? fields,
    List<NfcSubRecord>? extraRecords,
    BatchItemStatus? status,
    String? errorMessage,
    bool clearError = false,
    String? tagUid,
    bool clearTagUid = false,
    DateTime? writtenAt,
    bool clearWrittenAt = false,
  }) {
    return NfcBatchItem(
      id: id ?? this.id,
      type: type ?? this.type,
      label: label ?? this.label,
      fields: fields ?? Map<String, String>.from(this.fields),
      extraRecords: extraRecords ?? List<NfcSubRecord>.from(this.extraRecords),
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      tagUid: clearTagUid ? null : (tagUid ?? this.tagUid),
      writtenAt: clearWrittenAt ? null : (writtenAt ?? this.writtenAt),
    );
  }

  String get summary {
    if (fields.isEmpty) return label;
    String primary = label;
    for (final spec in type.fields) {
      final val = fields[spec.key]?.trim() ?? '';
      if (val.isNotEmpty) {
        primary = val.length > 80 ? '${val.substring(0, 77)}...' : val;
        break;
      }
    }
    if (extraRecords.isNotEmpty) {
      return '$primary (+${extraRecords.length} reg.)';
    }
    return primary;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.csvKey,
      'label': label,
      'fields': fields,
      if (extraRecords.isNotEmpty)
        'extraRecords': extraRecords.map((e) => e.toJson()).toList(),
      'status': status.name,
      'errorMessage': errorMessage,
      'tagUid': tagUid,
      'writtenAt': writtenAt?.toIso8601String(),
    };
  }

  factory NfcBatchItem.fromJson(Map<String, dynamic> json) {
    final type =
        NfcContentType.fromCsvKey(json['type']?.toString() ?? 'text') ??
            NfcContentType.text;
    final rawFields = (json['fields'] as Map<dynamic, dynamic>?) ?? const {};
    final rawExtras = (json['extraRecords'] as List<dynamic>?) ?? const [];
    final statusName =
        json['status']?.toString() ?? BatchItemStatus.pending.name;
    final status = BatchItemStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => BatchItemStatus.pending,
    );
    return NfcBatchItem(
      id: json['id']?.toString() ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      type: type,
      label: json['label']?.toString() ?? type.name,
      fields: rawFields.map(
        (key, value) => MapEntry(key.toString(), value?.toString() ?? ''),
      ),
      extraRecords: rawExtras
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => NfcSubRecord.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      status:
          status == BatchItemStatus.writing ? BatchItemStatus.pending : status,
      errorMessage: json['errorMessage']?.toString(),
      tagUid: json['tagUid']?.toString(),
      writtenAt: json['writtenAt'] != null
          ? DateTime.tryParse(json['writtenAt'].toString())
          : null,
    );
  }
}
