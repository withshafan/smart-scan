import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/document.dart';
import '../providers/document_provider.dart';

class TrashScreen extends StatefulWidget {
  const TrashScreen({super.key});

  @override
  State<TrashScreen> createState() => _TrashScreenState();
}

class _TrashScreenState extends State<TrashScreen> {
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};

  void _onTap(Document doc) {
    if (_selectionMode) {
      setState(() {
        if (_selectedIds.contains(doc.id)) {
          _selectedIds.remove(doc.id);
        } else {
          _selectedIds.add(doc.id);
        }
      });
    } else {
      _showOptions(doc);
    }
  }

  void _onLongPress(Document doc) {
    if (!_selectionMode) {
      setState(() {
        _selectionMode = true;
        _selectedIds.add(doc.id);
      });
    }
  }

  void _selectAll() {
    final prov = Provider.of<DocumentProvider>(context, listen: false);
    setState(() {
      _selectedIds.addAll(prov.trashedDocuments.map((e) => e.id));
    });
  }

  Future<void> _restoreSelected() async {
    final prov = Provider.of<DocumentProvider>(context, listen: false);
    final toRestore = List<String>.from(_selectedIds);
    setState(() {
      _selectedIds.clear();
      _selectionMode = false;
    });
    for (final id in toRestore) {
      await prov.restoreDocument(id);
    }
  }

  Future<void> _deletePermanently() async {
    final prov = Provider.of<DocumentProvider>(context, listen: false);
    final toDelete = List<String>.from(_selectedIds);

    // Optimistic UI – immediately remove all selected items
    setState(() {
      _selectedIds.clear();
      _selectionMode = false;
    });

    // Fire and forget – all permanent deletions run in the background
    prov.deleteDocumentsPermanently(toDelete);
  }

  void _showOptions(Document doc) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.restore),
              title: const Text('Restore'),
              onTap: () async {
                Navigator.pop(ctx);
                await Provider.of<DocumentProvider>(
                  context,
                  listen: false,
                ).restoreDocument(doc.id);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever),
              title: const Text('Delete permanently'),
              onTap: () async {
                Navigator.pop(ctx);
                await Provider.of<DocumentProvider>(
                  context,
                  listen: false,
                ).deleteDocumentPermanently(doc.id);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prov = Provider.of<DocumentProvider>(context);
    final docs = prov.trashedDocuments;

    return Scaffold(
      appBar: AppBar(
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF6C63FF).withOpacity(0.15),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            _selectionMode ? '${_selectedIds.length} Selected' : 'Trash',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: _selectionMode
            ? [
                if (_selectedIds.length < docs.length)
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
                  icon: const Icon(Icons.restore),
                  onPressed: _selectedIds.isNotEmpty ? _restoreSelected : null,
                  tooltip: 'Restore',
                ),
                IconButton(
                  icon: const Icon(Icons.delete_forever),
                  onPressed: _selectedIds.isNotEmpty
                      ? _deletePermanently
                      : null,
                  tooltip: 'Delete forever',
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _selectionMode = false;
                    _selectedIds.clear();
                  }),
                ),
              ]
            : [],
      ),
      body: docs.isEmpty
          ? const Center(child: Text('Trash is empty'))
          : ListView.builder(
              itemCount: docs.length,
              itemBuilder: (context, index) {
                final doc = docs[index];
                final remainingDays = doc.deletedAt != null
                    ? 30 - DateTime.now().difference(doc.deletedAt!).inDays
                    : 0;
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: ListTile(
                    leading:
                        doc.images.isNotEmpty &&
                            File(doc.images.first).existsSync()
                        ? SizedBox(
                            width: 48,
                            height: 48,
                            child: Image.file(
                              File(doc.images.first),
                              fit: BoxFit.cover,
                            ),
                          )
                        : const Icon(Icons.delete_outline),
                    title: Text(doc.title),
                    subtitle: Text('Deleted ${remainingDays} days ago'),
                    trailing: _selectionMode
                        ? Checkbox(
                            value: _selectedIds.contains(doc.id),
                            onChanged: (_) => _onTap(doc),
                          )
                        : null,
                    onTap: () => _onTap(doc),
                    onLongPress: () => _onLongPress(doc),
                  ),
                );
              },
            ),
    );
  }
}
