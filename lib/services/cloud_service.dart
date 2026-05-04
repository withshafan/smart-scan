import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path_provider/path_provider.dart';
import '../models/document.dart';

class CloudService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Upload document metadata + images to Firebase
  Future<Document> uploadDocument(Document doc) async {
    final userId = doc.userId;
    if (userId == null) return doc;

    List<String> imageUrls = [];
    for (int i = 0; i < doc.images.length; i++) {
      final localFile = File(doc.images[i]);
      if (!await localFile.exists()) continue;

      final ref = _storage.ref('users/$userId/${doc.id}/page_$i.jpg');
      await ref.putFile(localFile);
      final url = await ref.getDownloadURL();
      imageUrls.add(url);
    }

    final docRef = _firestore
        .collection('users')
        .doc(userId)
        .collection('documents')
        .doc(doc.id);
    await docRef.set({
      'id': doc.id,
      'title': doc.title,
      'extractedText': doc.extractedText,
      'category': doc.category,
      'images': imageUrls,
      'createdAt': doc.createdAt.toIso8601String(),
      'pageCount': doc.pageCount,
      'tags': doc.tags,
    });

    return doc.copyWith(
      cloudImageUrl: imageUrls.isNotEmpty ? imageUrls[0] : null,
      firestoreId: docRef.id,
      isSynced: true,
    );
  }

  /// Fetch all documents for the given user from Firestore
  Future<List<Document>> fetchDocuments(String userId) async {
    final snapshot = await _firestore
        .collection('users')
        .doc(userId)
        .collection('documents')
        .orderBy('createdAt', descending: true)
        .get();

    final List<Document> docs = [];

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final List<dynamic> cloudImages = data['images'] ?? [];
      final List<String> localPaths = [];

      final dir = await getApplicationDocumentsDirectory();
      for (int i = 0; i < cloudImages.length; i++) {
        final url = cloudImages[i] as String;
        final localFile = File('${dir.path}/${userId}_${doc.id}_$i.jpg');

        try {
          await localFile.writeAsBytes(
            (await _storage.refFromURL(url).getData())!,
          );
          localPaths.add(localFile.path);
        } catch (_) {}
      }

      docs.add(
        Document(
          id: doc.id,
          title: data['title'] ?? 'Untitled',
          extractedText: data['extractedText'] ?? '',
          category: data['category'] ?? 'Others',
          images: localPaths,
          cloudImageUrl: cloudImages.isNotEmpty
              ? cloudImages[0] as String
              : null,
          firestoreId: doc.id,
          createdAt: DateTime.parse(
            data['createdAt'] ?? DateTime.now().toIso8601String(),
          ),
          pageCount: data['pageCount'] ?? cloudImages.length,
          tags: (data['tags'] as List?)?.cast<String>().toList() ?? [],
          isSynced: true,
          userId: userId,
        ),
      );
    }

    return docs;
  }

  /// Delete document from cloud (Firestore + Storage)
  /// Any missing storage files are silently ignored.
  Future<void> deleteDocument(Document doc) async {
    if (doc.userId == null) return;

    // Delete Firestore document (this is the critical part)
    await _firestore
        .collection('users')
        .doc(doc.userId)
        .collection('documents')
        .doc(doc.id)
        .delete();

    // Delete images from Storage – ignore if they don't exist
    for (int i = 0; i < doc.images.length; i++) {
      try {
        await _storage
            .ref('users/${doc.userId}/${doc.id}/page_$i.jpg')
            .delete();
      } catch (_) {
        // Missing file – this is fine
      }
    }
  }
}
