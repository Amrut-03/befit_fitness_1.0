/// Turns model output into plain chat text.
///
/// The coach is told to answer without markdown, but models still slip into
/// it (`**bold**`, `* item`, `## Heading`), and the chat bubble shows text
/// as-is. Runs on the whole answer so far on every streamed chunk, so a
/// marker split across chunks is cleaned once its other half arrives.
abstract final class CoachText {
  static final _bullet = RegExp(r'^([ \t]*)[*+-][ \t]+', multiLine: true);
  static final _heading = RegExp(r'^[ \t]*#{1,6}[ \t]+', multiLine: true);
  static final _strong = RegExp(r'(\*\*|__)(?=\S)(.+?)(?<=\S)\1');
  static final _em = RegExp(r'(?<![\w*])\*(?=\S)([^*\n]+?)(?<=\S)\*(?![\w*])');
  static final _code = RegExp(r'`+');
  static final _blankRuns = RegExp(r'\n{3,}');

  static String plain(String text) => text
      .replaceAllMapped(_strong, (m) => m[2]!)
      .replaceAllMapped(_em, (m) => m[1]!)
      // A `**` with no partner yet (still streaming, or malformed).
      .replaceAll('**', '')
      .replaceAll(_heading, '')
      .replaceAllMapped(_bullet, (m) => '${m[1]}• ')
      .replaceAll(_code, '')
      .replaceAll(_blankRuns, '\n\n');
}
