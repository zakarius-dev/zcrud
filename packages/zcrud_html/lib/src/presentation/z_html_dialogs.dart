/// Dialogues de l'éditeur HTML : tableau, image, code source.
library;

import 'package:html/dom.dart' as dom;
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '../data/z_html_dom.dart';
import 'z_html_content.dart';
import 'z_html_labels.dart';
import 'z_html_session.dart';
import 'z_html_surface.dart';

/// Côté minimal d'une cible tactile.
const double kZHtmlTapTarget = 48;

const BoxConstraints _tap = BoxConstraints(
  minWidth: kZHtmlTapTarget,
  minHeight: kZHtmlTapTarget,
);

/// Cadre commun : titre, contenu, annuler et valider.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.title,
    required this.onSubmit,
    required this.child,
    this.expand = false,
  });

  final String title;
  final VoidCallback onSubmit;
  final Widget child;
  final bool expand;

  @override
  Widget build(BuildContext context) => Dialog(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 760,
            maxHeight: expand ? 640 : double.infinity,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Semantics(
                  header: true,
                  child: Text(title,
                      style: Theme.of(context).textTheme.titleLarge),
                ),
                const SizedBox(height: 12),
                if (expand) Expanded(child: child) else Flexible(child: child),
                const SizedBox(height: 12),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  overflowAlignment: OverflowBarAlignment.end,
                  spacing: 8,
                  children: <Widget>[
                    ConstrainedBox(
                      constraints: _tap,
                      child: TextButton(
                        key: const ValueKey<String>('z-html-dialog-cancel'),
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(label(context, 'cancel')),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: _tap,
                      child: FilledButton(
                        key: const ValueKey<String>('z-html-dialog-submit'),
                        onPressed: onSubmit,
                        child: Text(label(context, 'z.markdown.commit')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}

// ─────────────────────────────── Code source ───────────────────────────────

/// Édite [html] en texte ; `null` si l'usager renonce.
Future<String?> showZHtmlSourceDialog(BuildContext context, String html) =>
    showDialog<String>(
      context: context,
      builder: (BuildContext context) => _SourceDialog(html),
    );

class _SourceDialog extends StatefulWidget {
  const _SourceDialog(this.html);

  final String html;

  @override
  State<_SourceDialog> createState() => _SourceDialogState();
}

class _SourceDialogState extends State<_SourceDialog> {
  late final TextEditingController _text =
      TextEditingController(text: widget.html);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Frame(
        title: zHtmlLabel(context, 'z.html.source'),
        expand: true,
        onSubmit: () => Navigator.of(context).pop(_text.text),
        child: TextField(
          key: const ValueKey<String>('z-html-source'),
          controller: _text,
          expands: true,
          maxLines: null,
          textAlignVertical: TextAlignVertical.top,
          // Un code source se lit toujours de gauche à droite.
          textDirection: TextDirection.ltr,
          autocorrect: false,
          enableSuggestions: false,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(fontFamily: 'monospace'),
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            semanticCounterText: '',
            hintText: zHtmlLabel(context, 'z.html.source'),
          ),
        ),
      );
}

// ─────────────────────────────────── Image ───────────────────────────────────

/// Demande l'adresse d'une image et rend son HTML ; `null` si l'usager renonce.
Future<String?> showZHtmlImageDialog(BuildContext context) => showDialog<String>(
      context: context,
      builder: (BuildContext context) => const _ImageDialog(),
    );

class _ImageDialog extends StatefulWidget {
  const _ImageDialog();

  @override
  State<_ImageDialog> createState() => _ImageDialogState();
}

class _ImageDialogState extends State<_ImageDialog> {
  final TextEditingController _address = TextEditingController();
  final TextEditingController _description = TextEditingController();
  bool _invalid = false;

  @override
  void dispose() {
    _address.dispose();
    _description.dispose();
    super.dispose();
  }

  void _submit() {
    final String address = _address.text.trim();
    final Uri? uri = Uri.tryParse(address);
    final bool valid = address.startsWith('data:image/') ||
        (uri != null &&
            (uri.isScheme('http') || uri.isScheme('https')) &&
            uri.host.isNotEmpty);
    if (!valid) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.of(context).pop(zOpenTag('img', <String, String>{
      'src': address,
      'alt': _description.text.trim(),
    }));
  }

  @override
  Widget build(BuildContext context) => _Frame(
        title: zHtmlLabel(context, 'z.html.insertImage'),
        onSubmit: _submit,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                key: const ValueKey<String>('z-html-image-address'),
                controller: _address,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: zHtmlLabel(context, 'z.html.imageAddress'),
                  errorText: _invalid
                      ? zHtmlLabel(context, 'z.html.imageInvalid')
                      : null,
                ),
              ),
              TextField(
                key: const ValueKey<String>('z-html-image-description'),
                controller: _description,
                decoration: InputDecoration(
                  labelText: zHtmlLabel(context, 'z.html.imageDescription'),
                ),
              ),
            ],
          ),
        ),
      );
}

// ────────────────────────────────── Tableau ──────────────────────────────────

/// Demande les dimensions d'un tableau et rend son HTML, prêt à remplir ;
/// `null` si l'usager renonce.
Future<String?> showZHtmlNewTableDialog(BuildContext context) =>
    showDialog<String>(
      context: context,
      builder: (BuildContext context) => const _NewTableDialog(),
    );

class _NewTableDialog extends StatefulWidget {
  const _NewTableDialog();

  @override
  State<_NewTableDialog> createState() => _NewTableDialogState();
}

class _NewTableDialogState extends State<_NewTableDialog> {
  int _rows = 2;
  int _columns = 2;

  void _submit() {
    final String row = '<tr>${'<td><br></td>' * _columns}</tr>';
    Navigator.of(context).pop(
      '<table class="table table-bordered"><tbody>${row * _rows}</tbody>'
      '</table>',
    );
  }

  Widget _count(
    String key,
    int value,
    int most,
    ValueChanged<int> onChanged,
  ) {
    final String name = zHtmlLabel(context, key);
    return DropdownButtonFormField<int>(
      key: ValueKey<String>(key),
      initialValue: value,
      decoration: InputDecoration(labelText: name),
      items: <DropdownMenuItem<int>>[
        for (int i = 1; i <= most; i++)
          DropdownMenuItem<int>(value: i, child: Text('$i')),
      ],
      onChanged: (int? v) => onChanged(v ?? value),
    );
  }

  @override
  Widget build(BuildContext context) => _Frame(
        title: zHtmlLabel(context, 'z.html.insertTable'),
        onSubmit: _submit,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _count('z.html.rows', _rows, 30, (int v) => _rows = v),
              _count('z.html.columns', _columns, 10, (int v) => _columns = v),
            ],
          ),
        ),
      );
}

/// Édite un tableau cellule par cellule ; rend son HTML, ou `null` si l'usager
/// renonce.
///
/// Seules les cellules modifiées sont réécrites : fusions, classes et styles
/// du tableau restent ceux d'origine.
Future<String?> showZHtmlTableDialog(BuildContext context, String html) =>
    showDialog<String>(
      context: context,
      builder: (BuildContext context) => _TableDialog(html),
    );

class _TableDialog extends StatefulWidget {
  const _TableDialog(this.html);

  final String html;

  @override
  State<_TableDialog> createState() => _TableDialogState();
}

class _TableDialogState extends State<_TableDialog> {
  late final List<dom.Node> _nodes = zParseHtml(widget.html);
  late final dom.Element _table =
      _nodes.whereType<dom.Element>().firstWhere(
            (dom.Element e) => zTagOf(e) == 'table',
            orElse: () => dom.Element.tag('table'),
          );

  List<dom.Element> get _rows => zTableRows(_table);

  bool get _merged => _rows.any((dom.Element r) => zRowCells(r).any(
        (dom.Element c) =>
            c.attributes.containsKey('colspan') ||
            c.attributes.containsKey('rowspan'),
      ));

  Future<void> _edit(dom.Element cell) async {
    final String? html = await showDialog<String>(
      context: context,
      builder: (BuildContext context) =>
          _CellDialog(zSerializeHtml(cell.nodes)),
    );
    if (html == null || !mounted) return;
    setState(() {
      cell.nodes.clear();
      cell.append(dom.DocumentFragment()
        ..nodes.addAll(zParseHtml(html.isEmpty ? '<br>' : html)));
    });
  }

  dom.Element _blank(dom.Element model) {
    final dom.Element cell = dom.Element.tag(model.localName)
      ..append(dom.Element.tag('br'));
    cell.attributes.addAll(model.attributes);
    cell.attributes.remove('id');
    return cell;
  }

  void _addRow() => setState(() {
        final dom.Element last = _rows.last;
        final dom.Element row = dom.Element.tag('tr');
        row.attributes
          ..addAll(last.attributes)
          ..remove('id');
        for (final dom.Element cell in zRowCells(last)) {
          row.append(_blank(cell));
        }
        final dom.Node parent = last.parentNode!;
        parent.insertBefore(
            row,
            switch (parent.nodes.indexOf(last)) {
              final int i when i + 1 < parent.nodes.length =>
                parent.nodes[i + 1],
              _ => null,
            });
      });

  void _addColumn() => setState(() {
        for (final dom.Element row in _rows) {
          final List<dom.Element> cells = zRowCells(row);
          if (cells.isNotEmpty) row.append(_blank(cells.last));
        }
      });

  void _removeRow() => setState(() => _rows.last.remove());

  void _removeColumn() => setState(() {
        for (final dom.Element row in _rows) {
          final List<dom.Element> cells = zRowCells(row);
          if (cells.isNotEmpty) cells.last.remove();
        }
      });

  Widget _action(String key, IconData icon, VoidCallback? onPressed) =>
      IconButton(
        key: ValueKey<String>(key),
        constraints: _tap,
        tooltip: zHtmlLabel(context, key),
        icon: Icon(icon),
        onPressed: onPressed,
      );

  @override
  Widget build(BuildContext context) {
    final List<dom.Element> rows = _rows;
    // Ajouter ou retirer une ligne décalerait les fusions.
    final bool regular = rows.isNotEmpty && !_merged;
    final bool wide = rows
        .any((dom.Element r) => zRowCells(r).length > 1);
    return _Frame(
      title: zHtmlLabel(context, 'z.html.editTable'),
      expand: true,
      onSubmit: () => Navigator.of(context).pop(zSerializeHtml(_nodes)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            children: <Widget>[
              _action('z.html.addRow', Icons.playlist_add,
                  regular ? _addRow : null),
              _action('z.html.removeRow', Icons.playlist_remove,
                  regular && rows.length > 1 ? _removeRow : null),
              _action('z.html.addColumn', Icons.view_column_outlined,
                  regular ? _addColumn : null),
              _action('z.html.removeColumn', Icons.remove_road_outlined,
                  regular && wide ? _removeColumn : null),
            ],
          ),
          Expanded(
            child: SingleChildScrollView(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final dom.Element row in rows)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          for (final dom.Element cell in zRowCells(row))
                            _CellTile(cell: cell, onTap: () => _edit(cell)),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CellTile extends StatelessWidget {
  const _CellTile({required this.cell, required this.onTap});

  final dom.Element cell;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final int span =
        (int.tryParse(cell.attributes['colspan'] ?? '') ?? 1).clamp(1, 20);
    final String text = cell.text.trim();
    return Semantics(
      button: true,
      label: zHtmlLabel(context, 'z.html.editCell'),
      value: text.isEmpty ? zHtmlLabel(context, 'z.html.emptyCell') : text,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: 140.0 * span,
            constraints: _tap,
            padding: const EdgeInsetsDirectional.all(8),
            decoration: BoxDecoration(
              border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant),
            ),
            child: IgnorePointer(
              child: ZHtmlContent(
                html: zSerializeHtml(cell.nodes),
                style: zTagOf(cell) == 'th'
                    ? Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontWeight: FontWeight.bold)
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CellDialog extends StatefulWidget {
  const _CellDialog(this.html);

  final String html;

  @override
  State<_CellDialog> createState() => _CellDialogState();
}

class _CellDialogState extends State<_CellDialog> {
  late final ZHtmlEditorSession _session =
      ZHtmlEditorSession(html: _content, onChanged: () {});

  /// Une cellule vide s'écrit `<br>` : y taper ne doit pas ajouter de ligne.
  String get _content =>
      widget.html.trim().toLowerCase() == '<br>' ? '' : widget.html;

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  void _submit() {
    String html = _session.html;
    // Le texte neuf d'une cellule n'a pas besoin de paragraphe.
    final RegExpMatch? single =
        RegExp(r'^<p>((?:(?!</?p[ >]).)*)</p>$', dotAll: true)
            .firstMatch(html);
    if (single != null && !_content.contains('<p')) html = single.group(1)!;
    Navigator.of(context).pop(html);
  }

  @override
  Widget build(BuildContext context) => _Frame(
        title: zHtmlLabel(context, 'z.html.editCell'),
        expand: true,
        onSubmit: _submit,
        child: ZHtmlEditorSurface(
          session: _session,
          label: zHtmlLabel(context, 'z.html.editCell'),
        ),
      );
}
