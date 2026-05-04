import 'dart:convert';
import 'package:uuid/uuid.dart';

class Document {
  final String id;
  final String title;
  final String extractedText;
  final String category;
  final List<String> images;
  final String? cloudImageUrl;
  final String? firestoreId;
  final DateTime createdAt;
  final int pageCount;
  final List<String> tags;
  final bool isSynced;
  final String? userId;
  final bool isDeleted; // <-- NEW
  final DateTime? deletedAt; // <-- NEW

  Document({
    String? id,
    required this.title,
    required this.extractedText,
    required this.category,
    required this.images,
    this.cloudImageUrl,
    this.firestoreId,
    DateTime? createdAt,
    int? pageCount,
    this.tags = const [],
    this.isSynced = false,
    this.userId,
    this.isDeleted = false,
    this.deletedAt,
  }) : id = id ?? const Uuid().v4(),
       pageCount = pageCount ?? images.length,
       createdAt = createdAt ?? DateTime.now();

  String get mainImagePath => images.isNotEmpty ? images.first : '';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'extractedText': extractedText,
      'category': category,
      'imagePath': jsonEncode(images),
      'cloudImageUrl': cloudImageUrl,
      'firestoreId': firestoreId,
      'createdAt': createdAt.toIso8601String(),
      'pageCount': images.length,
      'tags': tags.join(','),
      'isSynced': isSynced ? 1 : 0,
      'userId': userId,
      'isDeleted': isDeleted ? 1 : 0,
      'deletedAt': deletedAt?.toIso8601String(),
    };
  }

  factory Document.fromMap(Map<String, dynamic> map) {
    List<String> imagesList = [];
    final rawPath = map['imagePath'];
    if (rawPath != null && rawPath.toString().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPath.toString());
        if (decoded is List) {
          imagesList = decoded.cast<String>();
        } else {
          imagesList = [rawPath.toString()];
        }
      } catch (_) {
        imagesList = [rawPath.toString()];
      }
    }

    return Document(
      id: map['id'],
      title: map['title'],
      extractedText: map['extractedText'] ?? '',
      category: map['category'] ?? 'Other',
      images: imagesList,
      cloudImageUrl: map['cloudImageUrl'],
      firestoreId: map['firestoreId'],
      createdAt: DateTime.parse(map['createdAt']),
      pageCount: map['pageCount'] ?? imagesList.length,
      tags:
          (map['tags'] as String?)
              ?.split(',')
              .where((t) => t.isNotEmpty)
              .toList() ??
          [],
      isSynced: (map['isSynced'] == 1 || map['isSynced'] == true),
      userId: map['userId']?.toString(),
      isDeleted: (map['isDeleted'] == 1 || map['isDeleted'] == true),
      deletedAt: map['deletedAt'] != null
          ? DateTime.parse(map['deletedAt'])
          : null,
    );
  }

  Document copyWith({
    String? id,
    String? title,
    String? extractedText,
    String? category,
    List<String>? images,
    String? cloudImageUrl,
    String? firestoreId,
    DateTime? createdAt,
    int? pageCount,
    List<String>? tags,
    bool? isSynced,
    String? userId,
    bool? isDeleted,
    DateTime? deletedAt,
  }) {
    return Document(
      id: id ?? this.id,
      title: title ?? this.title,
      extractedText: extractedText ?? this.extractedText,
      category: category ?? this.category,
      images: images ?? this.images,
      cloudImageUrl: cloudImageUrl ?? this.cloudImageUrl,
      firestoreId: firestoreId ?? this.firestoreId,
      createdAt: createdAt ?? this.createdAt,
      pageCount: pageCount ?? this.pageCount,
      tags: tags ?? this.tags,
      isSynced: isSynced ?? this.isSynced,
      userId: userId ?? this.userId,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }
}
