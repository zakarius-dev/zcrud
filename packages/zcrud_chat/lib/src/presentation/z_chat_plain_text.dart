/// Mise à plat d'un texte Markdown pour un rendu court en texte seul.
library;

final RegExp _fence = RegExp(r'^\s*(```|~~~).*$', multiLine: true);
final RegExp _heading = RegExp(r'^\s{0,3}#{1,6}\s+', multiLine: true);
final RegExp _quote = RegExp(r'^\s{0,3}>\s?', multiLine: true);
final RegExp _image = RegExp(r'!\[([^\]]*)\]\([^)]*\)');
final RegExp _link = RegExp(r'\[([^\]]+)\]\([^)]*\)');
final RegExp _strong = RegExp(r'(\*\*|__)(?=\S)(.+?)(?<=\S)\1');
final RegExp _emphasis = RegExp(
  r'(?<![\w*])\*(?=\S)([^*\n]+?)(?<=\S)\*(?![\w*])',
);
final RegExp _code = RegExp(r'`+([^`\n]+)`+');
final RegExp _blankLines = RegExp(r'\n{2,}');

/// Retire d'un texte les marques Markdown les plus courantes — titres,
/// emphase, code, citations de bloc, liens et images — pour un affichage en
/// texte seul, borné en lignes.
///
/// Les **appels de citation** (`[1]`, `[12]`) sont conservés tels quels : ce
/// sont des crochets sans cible, pas des liens. Les puces de liste restent en
/// place. La fonction n'interprète pas le Markdown : elle ne garantit pas un
/// rendu fidèle d'un document, seulement un texte lisible pour un aperçu.
String zChatFlattenMarkdown(String text) {
  String out = text.replaceAll(_fence, '');
  out = out.replaceAll(_heading, '');
  out = out.replaceAll(_quote, '');
  out = out.replaceAllMapped(_image, (Match m) => m.group(1) ?? '');
  out = out.replaceAllMapped(_link, (Match m) => m.group(1) ?? '');
  out = out.replaceAllMapped(_strong, (Match m) => m.group(2) ?? '');
  out = out.replaceAllMapped(_emphasis, (Match m) => m.group(1) ?? '');
  out = out.replaceAllMapped(_code, (Match m) => m.group(1) ?? '');
  out = out.replaceAll(_blankLines, '\n');
  return out.trim();
}
