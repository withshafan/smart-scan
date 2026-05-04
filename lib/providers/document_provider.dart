import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/document.dart';
import '../services/database_service.dart';
import '../services/cloud_service.dart';

class DocumentProvider extends ChangeNotifier {
  final DatabaseService _dbService = DatabaseService();
  final CloudService _cloudService = CloudService();
  StreamSubscription<User?>? _authSub;

  List<Document> _documents = [];
  List<Document> _filteredDocuments = [];
  List<Document> _trashedDocuments = [];
  String _searchQuery = '';
  String _selectedCategory = '';
  bool _isLoading = false;
  String? _currentUserId;

  List<Document> get documents => _filteredDocuments;
  List<Document> get trashedDocuments => _trashedDocuments;
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;
  String get selectedCategory => _selectedCategory;

  DocumentProvider() {
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) async {
      if (user != null) {
        _currentUserId = user.uid;
        await syncPendingDocuments();
        final cloudDocs = await _cloudService.fetchDocuments(user.uid);
        for (final doc in cloudDocs) {
          final existing = await _dbService.getDocumentById(doc.id);
          if (existing == null || existing.isDeleted) {
            await _dbService.saveDocument(doc);
          }
        }
      } else {
        if (_currentUserId != null) {
          await syncPendingDocuments();
        }
        _currentUserId = null;
      }
      await loadDocuments();
      await loadTrashedDocuments();
    });

    loadDocuments();
    loadTrashedDocuments();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  Future<void> syncPendingDocuments() async {
    if (_currentUserId == null) return;
    final pending = await _dbService.getUnsyncedDocuments(_currentUserId!);
    for (final doc in pending) {
      try {
        final syncedDoc = await _cloudService.uploadDocument(doc);
        await _dbService.updateDocument(syncedDoc);
      } catch (_) {}
    }
  }

  Future<void> loadDocuments() async {
    _isLoading = true;
    notifyListeners();

    _documents = await _dbService.getDocuments(
      userId: _currentUserId,
      includeDeleted: false,
    );
    _applyFilters();

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadTrashedDocuments() async {
    if (_currentUserId == null) {
      _trashedDocuments = [];
      return;
    }
    await _dbService.deleteExpiredTrash();
    _trashedDocuments = await _dbService.getDeletedDocuments(_currentUserId!);
    notifyListeners();
  }

  Future<void> saveDocument(Document doc) async {
    final docWithUser = doc.copyWith(userId: _currentUserId);
    await _dbService.saveDocument(docWithUser);
    await loadDocuments();

    if (_currentUserId != null) {
      try {
        final syncedDoc = await _cloudService.uploadDocument(docWithUser);
        await _dbService.updateDocument(syncedDoc);
        await loadDocuments();
      } catch (_) {}
    }
  }

  Future<void> updateDocument(Document doc) async {
    final docWithUser = doc.copyWith(userId: _currentUserId);
    await _dbService.updateDocument(docWithUser);
    await loadDocuments();
  }

  // ─────────────── INSTANT BULK SOFT DELETE ───────────────
  Future<void> deleteDocument(String id) async {
    await deleteDocuments([id]);
  }

  Future<void> deleteDocuments(List<String> ids) async {
    if (ids.isEmpty) return;

    // 1. Immediately run local soft‑deletes in parallel – super fast
    final localFutures = ids.map(
      (id) => _dbService.softDeleteDocument(id).catchError((_) {}),
    );
    await Future.wait(localFutures);

    // 2. Reload the home list (trashed docs are now hidden)
    await loadDocuments();
    await loadTrashedDocuments();

    // 3. Fire‑and‑forget cloud deletion (no await, done in background)
    _deleteFromCloudInBackground(ids);
  }

  // ─────────────── INSTANT BULK PERMANENT DELETE ───────────────
  Future<void> deleteDocumentPermanently(String id) async {
    await deleteDocumentsPermanently([id]);
  }

  Future<void> deleteDocumentsPermanently(List<String> ids) async {
    if (ids.isEmpty) return;

    // 1. Immediately delete from local database – instant
    final localFutures = ids.map(
      (id) => _dbService.deleteDocumentPermanently(id).catchError((_) {}),
    );
    await Future.wait(localFutures);

    // 2. Reload both lists
    await loadTrashedDocuments();
    await loadDocuments();

    // 3. Fire‑and‑forget cloud cleanup (no await)
    _deleteFromCloudInBackground(ids);
  }

  /// Fire‑and‑forget cloud deletion – runs completely in the background
  void _deleteFromCloudInBackground(List<String> ids) {
    Future.microtask(() async {
      for (final id in ids) {
        try {
          final doc = await _dbService.getDocumentById(id);
          if (doc?.userId != null) {
            await _cloudService.deleteDocument(doc!).catchError((_) {});
          }
        } catch (_) {}
      }
    });
  }

  /// Restore from trash
  Future<void> restoreDocument(String id) async {
    await _dbService.restoreDocument(id);
    await loadDocuments();
    await loadTrashedDocuments();
  }

  Document? getDocumentById(String id) {
    try {
      return _documents.firstWhere((d) => d.id == id);
    } catch (_) {
      return null;
    }
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    _applyFilters();
    notifyListeners();
  }

  void setSelectedCategory(String category) {
    _selectedCategory = category;
    _applyFilters();
    notifyListeners();
  }

  void _applyFilters() {
    _filteredDocuments = _documents.where((doc) {
      if (_selectedCategory.isNotEmpty && doc.category != _selectedCategory)
        return false;
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        return doc.title.toLowerCase().contains(q) ||
            doc.extractedText.toLowerCase().contains(q);
      }
      return true;
    }).toList();
  }
}