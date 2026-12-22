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

class NfcBatchItem {
  NfcBatchItem({
    required this.id,
    required this.type,
    required this.label,
    required this.fields,
    this.status = BatchItemStatus.pending,
    this.errorMessage,
    this.tagUid,
    this.writtenAt,
  });

  final String id;
  final NfcContentType type;
  final String label;
  final Map<String, String> fields;
  final BatchItemStatus status;
  final String? errorMessage;
  final String? tagUid;
  final DateTime? writtenAt;

  NfcBatchItem copyWith({
    String? id,
    NfcContentType? type,
    String? label,
    Map<String, String>? fields,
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
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      tagUid: clearTagUid ? null : (tagUid ?? this.tagUid),
      writtenAt: clearWrittenAt ? null : (writtenAt ?? this.writtenAt),
    );
  }

  String get summary {
    if (fields.isEmpty) return label;
    for (final spec in type.fields) {
      final val = fields[spec.key]?.trim() ?? '';
      if (val.isNotEmpty) {
        return val.length > 80 ? '${val.substring(0, 77)}...' : val;
      }
    }
    return label;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.csvKey,
      'label': label,
      'fields': fields,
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
    final statusName = json['status']?.toString() ?? BatchItemStatus.pending.name;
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
      status: status == BatchItemStatus.writing ? BatchItemStatus.pending : status,
      errorMessage: json['errorMessage']?.toString(),
      tagUid: json['tagUid']?.toString(),
      writtenAt: json['writtenAt'] != null
          ? DateTime.tryParse(json['writtenAt'].toString())
          : null,
    );
  }
}
