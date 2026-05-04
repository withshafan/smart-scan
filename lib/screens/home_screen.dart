import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/document.dart';
import '../providers/document_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/document_card.dart';
import 'scanner_screen.dart';
import 'document_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  Future<String> _totalStorage() async {
    final docProvider = Provider.of<DocumentProvider>(context, listen: false);
    final documents = docProvider.documents;
    int totalBytes = 0;
    for (final doc in documents) {
      for (final path in doc.images) {
        final file = File(path);
        if (await file.exists()) {
          totalBytes += await file.length();
        }
      }
    }
    if (totalBytes < 1024) return '$totalBytes B';
    if (totalBytes < 1024 * 1024) {
      return '${(totalBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(totalBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  void _toggleSelectionMode() {
    setState(() {
      _selectionMode = !_selectionMode;
      if (!_selectionMode) _selectedIds.clear();
    });
  }

  void _onDocumentTap(Document doc) {
    if (_selectionMode) {
      setState(() {
        if (_selectedIds.contains(doc.id)) {
          _selectedIds.remove(doc.id);
        } else {
          _selectedIds.add(doc.id);
        }
      });
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => DocumentDetailScreen(document: doc)),
      );
    }
  }

  void _onDocumentLongPress(Document doc) {
    if (!_selectionMode) {
      setState(() {
        _selectionMode = true;
        _selectedIds.add(doc.id);
      });
    }
  }

  void _selectAll() {
    final docProvider = Provider.of<DocumentProvider>(context, listen: false);
    setState(() {
      _selectedIds.addAll(docProvider.documents.map((e) => e.id));
    });
  }

  Future<void> _deleteSelected() async {
    final docProvider = Provider.of<DocumentProvider>(context, listen: false);
    final toDelete = List<String>.from(_selectedIds);

    // Optimistic UI: immediately remove from list and exit selection mode
    setState(() {
      _selectedIds.clear();
      _selectionMode = false;
    });

    // Fire and forget – deletion runs in the background, UI updates instantly
    docProvider.deleteDocuments(toDelete);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${toDelete.length} document(s) moved to trash'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final docProvider = Provider.of<DocumentProvider>(context);
    final documents = docProvider.documents;
    final totalDocs = documents.length;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF6C63FF).withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            _selectionMode ? '${_selectedIds.length} Selected' : 'Smart Scan',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: _selectionMode
            ? [
                if (_selectedIds.length < documents.length)
                  TextButton(
                    onPressed: _selectAll,
                    child: const Text('Select All'),
                  )
                else
                  TextButton(
                    onPressed: () => setState(() => _selectedIds.clear()),
                    child: const Text('Deselect All'),
                  ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _selectedIds.isNotEmpty ? _deleteSelected : null,
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: _toggleSelectionMode,
                ),
              ]
            : [
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () {
                    showSearch(
                      context: context,
                      delegate: DocumentSearchDelegate(
                        documents: documents,
                        onSearch: (query) => docProvider.setSearchQuery(query),
                      ),
                    );
                  },
                ),
              ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FutureBuilder<String>(
            future: _totalStorage(),
            builder: (context, snapshot) {
              final storage = snapshot.data ?? '...';
              return Padding(
                padding: const EdgeInsets.fromLTRB(
                  16,
                  kToolbarHeight + 32,
                  16,
                  8,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Theme.of(
                              context,
                            ).colorScheme.primary.withOpacity(0.15),
                            Theme.of(
                              context,
                            ).colorScheme.secondary.withOpacity(0.15),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 16,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildCompactStat(
                            Icons.description,
                            '$totalDocs',
                            'Documents',
                          ),
                          _buildCompactStat(Icons.storage, storage, 'Storage'),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          if (documents.isNotEmpty && !_selectionMode)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Text(
                'Recent Scans',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
          if (!_selectionMode)
            SizedBox(
              height: documents.isNotEmpty ? 110 : 0,
              child: documents.isEmpty
                  ? const SizedBox.shrink()
                  : ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      itemCount: documents.length > 5 ? 5 : documents.length,
                      itemBuilder: (context, index) {
                        final doc = documents[index];
                        final thumbnailPath = doc.mainImagePath;
                        return GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    DocumentDetailScreen(document: doc),
                              ),
                            );
                          },
                          child: SizedBox(
                            width: 90,
                            child: Card(
                              clipBehavior: Clip.antiAlias,
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                children: [
                                  Expanded(
                                    child: Image.file(
                                      File(thumbnailPath),
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Text(
                                      doc.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          Expanded(
            child: documents.isEmpty
                ? const Center(
                    child: Text(
                      'No documents scanned yet.\nTap Scan to start!',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    itemCount: documents.length,
                    itemBuilder: (context, index) {
                      final doc = documents[index];
                      return DocumentCard(
                        document: doc,
                        isSelected: _selectedIds.contains(doc.id),
                        selectionMode: _selectionMode,
                        onTap: () => _onDocumentTap(doc),
                        onLongPress: () => _onDocumentLongPress(doc),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: _selectionMode
          ? null
          : FloatingActionButton.extended(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ScannerScreen()),
                );
              },
              icon: const Icon(Icons.camera_alt),
              label: const Text('Scan'),
            ),
    );
  }

  Widget _buildCompactStat(IconData icon, String value, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 4),
        Text(
          '$value $label',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
      ],
    );
  }
}

class DocumentSearchDelegate extends SearchDelegate<String> {
  final List<dynamic> documents;
  final Function(String)? onSearch;

  DocumentSearchDelegate({required this.documents, this.onSearch});

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          icon: const Icon(Icons.clear),
          onPressed: () {
            query = '';
            if (onSearch != null) onSearch!('');
          },
        ),
    ];
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: () => close(context, ''),
    );
  }

  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);

  @override
  Widget buildSuggestions(BuildContext context) {
    if (query.isEmpty) {
      return const Center(child: Text('Search documents by title or content'));
    }
    if (onSearch != null) onSearch!(query);
    final results = documents.where((doc) {
      final q = query.toLowerCase();
      return doc.title.toLowerCase().contains(q) ||
          doc.extractedText.toLowerCase().contains(q);
    }).toList();
    if (results.isEmpty) return const Center(child: Text('No results found.'));
    return ListView.builder(
      itemCount: results.length,
      itemBuilder: (context, index) {
        final doc = results[index];
        return ListTile(
          title: Text(doc.title),
          subtitle: Text(
            doc.extractedText,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => close(context, doc.id),
        );
      },
    );
  }
}
