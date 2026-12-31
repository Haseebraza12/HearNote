import '../widgets/backdrop.dart';
import '../widgets/brand_mark.dart';
import 'package:flutter/material.dart';
import '../features/captions/application/caption_controller.dart';
import '../features/captions/domain/speech_engine.dart';
import '../features/library/domain/conversation.dart';
import '../widgets/design_components.dart';
import '../theme/palette.dart';

class SavedNotesScreen extends StatefulWidget {
  const SavedNotesScreen({
    super.key,
    required this.controller,
    required this.onOpen,
  });
  final CaptionController controller;
  final Future<bool> Function(Conversation) onOpen;
  @override
  State<SavedNotesScreen> createState() => _SavedNotesScreenState();
}

class _SavedNotesScreenState extends State<SavedNotesScreen> {
  final _search = TextEditingController();
  CaptionLanguage? _language;
  bool _opening = false;
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(Conversation note) async {
    if (_opening) return;
    setState(() => _opening = true);
    final opened = await widget.onOpen(note);
    if (!mounted) return;
    if (opened) {
      Navigator.pop(context);
    } else {
      setState(() => _opening = false);
    }
  }

  Future<void> _delete(Conversation note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this note?'),
        content: const Text('This removes the saved copy from this device.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) await widget.controller.deleteConversation(note.id);
  }

  @override
  Widget build(BuildContext context) => NoteBackdrop(
    soft: true,
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Saved notes')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final c = widget.controller;
              final query = _search.text.trim().toLowerCase();
              final notes = c.conversations
                  .where(
                    (note) =>
                        note.text.toLowerCase().contains(query) &&
                        (_language == null || note.language == _language),
                  )
                  .toList();
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  TextField(
                    key: const ValueKey('notes-search'),
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: c.rememberSearch,
                    decoration: InputDecoration(
                      hintText: 'Search notes',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () => setState(_search.clear),
                              icon: const Icon(Icons.close),
                            ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final language in CaptionLanguage.values.where(
                        (l) =>
                            c.conversations.any((n) => n.language == l) ||
                            l == _language,
                      ))
                        FilterChip(
                          label: Text(language.label),
                          selected: _language == language,
                          onSelected: (selected) => setState(
                            () => _language = selected ? language : null,
                          ),
                        ),
                    ],
                  ),
                  if (query.isEmpty && c.recentSearches.isNotEmpty)
                    ExpansionTile(
                      title: const Text('Recent searches'),
                      children: [
                        for (final term in c.recentSearches)
                          ListTile(
                            title: Text(
                              term,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => setState(() => _search.text = term),
                            trailing: IconButton(
                              tooltip: 'Remove search',
                              icon: const Icon(Icons.close),
                              onPressed: () => c.removeSearch(term),
                            ),
                          ),
                      ],
                    ),
                  if (notes.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 6,
                      ),
                      child: Text(
                        "${notes.length} ${notes.length == 1 ? 'note' : 'notes'}",
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  if (c.error != null && c.error!.contains("saved"))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        c.error!,
                        style: const TextStyle(color: Palette.action),
                      ),
                    ),
                  if (notes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(top: 44),
                      child: Center(child: BrandMark(size: 100)),
                    ),
                  if (notes.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        c.conversations.isEmpty
                            ? 'No saved notes yet.\nOpen the menu on your note and tap Save note.'
                            : 'No notes match your search.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Palette.muted,
                          fontSize: 17,
                          height: 1.6,
                        ),
                      ),
                    )
                  else
                    ...notes.map(
                      (note) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          child: ListTile(
                            onTap: _opening ? null : () => _open(note),
                            contentPadding: const EdgeInsets.all(14),
                            title: Text(
                              note.title,
                              style: const TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textDirection:
                                  note.language == CaptionLanguage.urdu
                                  ? TextDirection.rtl
                                  : TextDirection.ltr,
                            ),
                            subtitle: Text(
                              '${note.language.label} · ${formatDate(note.createdAt)}',
                            ),
                            trailing: IconButton(
                              tooltip: 'Delete note',
                              onPressed: _opening ? null : () => _delete(note),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}
