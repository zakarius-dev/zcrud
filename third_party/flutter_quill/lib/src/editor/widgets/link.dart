import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../controller/quill_controller.dart';
import '../../document/attribute.dart';
import '../../document/nodes/leaf.dart';
import '../../document/nodes/node.dart';
import '../../l10n/extensions/localizations_ext.dart';

@Deprecated(
  'Moved to LinkValidator.linkPrefixes but no longer available with the public'
  'API. The item `http` has been removed and replaced with `http://` and `https://`.',
)
@internal
const linkPrefixes = [
  'mailto:', // email
  'tel:', // telephone
  'sms:', // SMS
  'callto:',
  'wtai:',
  'market:',
  'geopoint:',
  'ymsgr:',
  'msnim:',
  'gtalk:', // Google Talk
  'skype:',
  'sip:', // Lync
  'whatsapp:',
  'http',
];

/// List of possible actions returned from [LinkActionPickerDelegate].
enum LinkMenuAction {
  /// Launch the link
  launch,

  /// Copy to clipboard
  copy,

  /// Remove link style attribute
  remove,

  /// No-op
  none,
}

/// Used internally by widget layer.
typedef LinkActionPicker = Future<LinkMenuAction> Function(Node linkNode);

typedef LinkActionPickerDelegate =
    Future<LinkMenuAction> Function(
      BuildContext context,
      String link,
      Node node,
    );

Future<LinkMenuAction> defaultLinkActionPickerDelegate(
  BuildContext context,
  String link,
  Node node,
) async {
  switch (defaultTargetPlatform) {
    case TargetPlatform.iOS:
      return _showCupertinoLinkMenu(context, link);
    case TargetPlatform.android:
      return _showMaterialMenu(context, link);
    default:
      assert(
        false,
        'defaultShowLinkActionsMenu not supposed to '
        'be invoked for $defaultTargetPlatform. '
        "it's only supported for iOS and Android.",
      );
      return LinkMenuAction.none;
  }
}

TextRange getLinkRange(Node node) {
  var start = node.documentOffset;
  var length = node.length;
  var prev = node.previous;
  final linkAttr = node.style.attributes[Attribute.link.key]!;
  while (prev != null) {
    if (prev.style.attributes[Attribute.link.key] == linkAttr) {
      start = prev.documentOffset;
      length += prev.length;
      prev = prev.previous;
    } else {
      break;
    }
  }

  var next = node.next;
  while (next != null) {
    if (next.style.attributes[Attribute.link.key] == linkAttr) {
      length += next.length;
      next = next.next;
    } else {
      break;
    }
  }
  return TextRange(start: start, end: start + length);
}

/// Contains information about link and text.
class QuillTextLink {
  QuillTextLink(this.text, this.link);

  factory QuillTextLink.prepare(QuillController controller) {
    final link = _getLinkAttributeValue(controller);
    return QuillTextLink(_plainText(controller, _target(controller)), link);
  }

  final String text;
  final String? link;

  /// Applies [link], and [text] when it was edited.
  ///
  /// Only the characters that differ are replaced, so the formats and embeds
  /// of the untouched part of the label are kept.
  void submit(QuillController controller) {
    final isLinked = _getLinkAttributeValue(controller) != null;
    final target = _target(controller);
    final raw = _plainText(controller, target);
    // The dialogs trim the text they return.
    final trimmed = raw.trim();
    final before = trimmed.isEmpty ? raw : trimmed;
    final after = text.trim() == before ? before : text;
    final start = target.start + raw.indexOf(before);

    var prefix = 0;
    final shortest = math.min(before.length, after.length);
    while (prefix < shortest &&
        before.codeUnitAt(prefix) == after.codeUnitAt(prefix)) {
      prefix++;
    }
    var suffix = 0;
    while (suffix < shortest - prefix &&
        before.codeUnitAt(before.length - 1 - suffix) ==
            after.codeUnitAt(after.length - 1 - suffix)) {
      suffix++;
    }
    // Never cut a surrogate pair in half.
    if (prefix > 0 && _isSurrogate(before, prefix - 1, high: true)) prefix--;
    if (suffix > 0 && _isSurrogate(before, before.length - suffix)) suffix--;
    // Text added at the edge of a link replaces its neighbour too: that is
    // what makes it inherit the formats of the label.
    if (isLinked &&
        prefix + suffix == before.length &&
        after.length > before.length) {
      if (prefix > 0 && _isPlain(before, prefix - 1)) {
        prefix--;
      } else if (prefix == 0 && _isPlain(before, 0)) {
        suffix--;
      }
    }

    final removed = before.length - prefix - suffix;
    final inserted = after.substring(prefix, after.length - suffix);
    if (removed > 0 || inserted.isNotEmpty) {
      controller.replaceText(start + prefix, removed, inserted, null);
    }
    // An existing link changes over its whole range, outer spaces included.
    controller.formatText(
      isLinked ? target.start : start,
      isLinked ? raw.length + after.length - before.length : after.length,
      LinkAttribute(link),
    );
  }

  static bool _isSurrogate(String text, int index, {bool high = false}) =>
      (text.codeUnitAt(index) & 0xFC00) == (high ? 0xD800 : 0xDC00);

  static bool _isPlain(String text, int index) {
    final unit = text.codeUnitAt(index);
    return unit != Embed.kObjectReplacementInt && (unit & 0xF800) != 0xD800;
  }

  /// The whole link under the selection, or the selection itself.
  static TextRange _target(QuillController controller) {
    final selection = controller.selection;
    if (_getLinkAttributeValue(controller) != null) {
      final leaf = controller.document
          .querySegmentLeafNode(selection.start)
          .leaf;
      if (leaf != null && leaf.style.containsKey(Attribute.link.key)) {
        return getLinkRange(leaf);
      }
    }
    return TextRange(start: selection.start, end: selection.end);
  }

  static String _plainText(QuillController controller, TextRange range) =>
      range.isCollapsed
      ? ''
      : controller.document.getPlainText(range.start, range.end - range.start);

  static String? _getLinkAttributeValue(QuillController controller) {
    return controller.getSelectionStyle().attributes[Attribute.link.key]?.value;
  }

  static bool isSelected(QuillController controller) {
    return _getLinkAttributeValue(controller) != null;
  }
}

Future<LinkMenuAction> _showCupertinoLinkMenu(
  BuildContext context,
  String link,
) async {
  final result = await showCupertinoModalPopup<LinkMenuAction>(
    // Set useRootNavigator to false to fix https://github.com/singerdmx/flutter-quill/issues/1170
    useRootNavigator: false,
    context: context,
    builder: (ctx) {
      return CupertinoActionSheet(
        title: Text(link),
        actions: [
          _CupertinoAction(
            title: context.loc.open,
            icon: Icons.language_sharp,
            onPressed: () => Navigator.of(context).pop(LinkMenuAction.launch),
          ),
          _CupertinoAction(
            title: context.loc.copy,
            icon: Icons.copy_sharp,
            onPressed: () => Navigator.of(context).pop(LinkMenuAction.copy),
          ),
          _CupertinoAction(
            title: context.loc.remove,
            icon: Icons.link_off_sharp,
            onPressed: () => Navigator.of(context).pop(LinkMenuAction.remove),
          ),
        ],
      );
    },
  );
  return result ?? LinkMenuAction.none;
}

class _CupertinoAction extends StatelessWidget {
  const _CupertinoAction({
    required this.title,
    required this.icon,
    required this.onPressed,
  });

  final String title;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CupertinoActionSheetAction(
      onPressed: onPressed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.start,
                style: TextStyle(color: theme.colorScheme.onSurface),
              ),
            ),
            Icon(
              icon,
              size: theme.iconTheme.size,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
            ),
          ],
        ),
      ),
    );
  }
}

Future<LinkMenuAction> _showMaterialMenu(
  BuildContext context,
  String link,
) async {
  final result = await showModalBottomSheet<LinkMenuAction>(
    context: context,
    builder: (ctx) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _MaterialAction(
            title: context.loc.open,
            icon: Icons.language_sharp,
            onPressed: () => Navigator.of(context).pop(LinkMenuAction.launch),
          ),
          _MaterialAction(
            title: context.loc.copy,
            icon: Icons.copy_sharp,
            onPressed: () => Navigator.of(context).pop(LinkMenuAction.copy),
          ),
          _MaterialAction(
            title: context.loc.remove,
            icon: Icons.link_off_sharp,
            onPressed: () => Navigator.of(context).pop(LinkMenuAction.remove),
          ),
        ],
      );
    },
  );

  return result ?? LinkMenuAction.none;
}

class _MaterialAction extends StatelessWidget {
  const _MaterialAction({
    required this.title,
    required this.icon,
    required this.onPressed,
  });

  final String title;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(
        icon,
        size: theme.iconTheme.size,
        color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
      ),
      title: Text(title),
      onTap: onPressed,
    );
  }
}
