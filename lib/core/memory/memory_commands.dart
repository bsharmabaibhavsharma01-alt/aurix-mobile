/// What a chat message asks AURIX to do with its memory.
sealed class MemoryCommand {
  const MemoryCommand();
}

/// "Remember that my exam is on 4 January" / "yaad rakho ki …".
class RememberCommand extends MemoryCommand {
  const RememberCommand(this.fact);
  final String fact;
}

/// "Forget my old address" / "… bhool jao".
class ForgetCommand extends MemoryCommand {
  const ForgetCommand(this.what);
  final String what;
}

/// "What do you remember about me?" / "tumhe kya yaad hai?"
class ListMemoriesCommand extends MemoryCommand {
  const ListMemoriesCommand();
}

final _remember = [
  RegExp(
    r'^(?:please\s+|pls\s+)?(?:remember|note down|note)(?:\s+that|\s+this)?\s*[:,-]?\s+(.+)$',
    caseSensitive: false,
    dotAll: true,
  ),
  RegExp(
    r'^(?:ye\s+|yeh\s+)?yaad\s+rakh(?:o|na|iye|ना)?(?:\s+ki|\s+ke)?\s*[:,-]?\s+(.+)$',
    caseSensitive: false,
    dotAll: true,
  ),
  RegExp(r'^याद\s+रख(?:ो|ना|िए|ें)(?:\s+कि)?\s*[:,-]?\s+(.+)$', dotAll: true),
];

final _rememberAtEnd = [
  RegExp(
    r'^(.+?)[\s,.-]*(?:ye\s+|yeh\s+)?yaad\s+rakh(?:o|na|iye|na\s+please)?[\s.!]*$',
    caseSensitive: false,
    dotAll: true,
  ),
  RegExp(r'^(.+?)[\s,।.-]*(?:ये\s+)?याद\s+रख(?:ो|ना|िए|ें)[\s।.!]*$',
      dotAll: true),
];

final _forget = [
  RegExp(
    r'^(?:please\s+)?(?:forget|delete the memory|remove the memory)(?:\s+that|\s+about|\s+the fact that)?\s*[:,-]?\s+(.+)$',
    caseSensitive: false,
    dotAll: true,
  ),
  RegExp(r'^(.+?)[\s,.-]*(?:bhool|bhul)\s+ja(?:o|na|iye)[\s.!]*$',
      caseSensitive: false, dotAll: true),
  RegExp(r'^(.+?)[\s,।.-]*भूल\s+जा(?:ओ|ना|इए|एं)[\s।.!]*$', dotAll: true),
];

final _list = [
  RegExp(
    r'^what\s+do\s+you\s+(?:remember|know)(?:\s+about\s+me)?\s*\??$',
    caseSensitive: false,
  ),
  RegExp(r'^(?:show|list)\s+(?:my\s+)?memor(?:y|ies)\s*\??$',
      caseSensitive: false),
  RegExp(
    r'^(?:tumhe|tumhein|aapko|tujhe)?\s*(?:mere\s+baare\s+mein\s+)?kya\s+(?:kya\s+)?yaad\s+hai\s*\??$',
    caseSensitive: false,
  ),
  RegExp(
      r'^(?:तुम्हें|आपको)?\s*(?:मेरे\s+बारे\s+में\s+)?क्या\s+याद\s+है\s*\??$'),
];

/// Reads a memory command from a chat message, or returns null for an
/// ordinary question.
MemoryCommand? parseMemoryCommand(String message) {
  final text = message.trim();
  if (text.isEmpty) return null;
  for (final r in _list) {
    if (r.hasMatch(text)) return const ListMemoriesCommand();
  }
  for (final r in _forget) {
    final m = r.firstMatch(text);
    if (m != null) {
      final what = _strip(m.group(1)!);
      if (what.isNotEmpty) return ForgetCommand(what);
    }
  }
  for (final r in [..._remember, ..._rememberAtEnd]) {
    final m = r.firstMatch(text);
    if (m != null) {
      final fact = _strip(m.group(1)!);
      if (fact.isNotEmpty) return RememberCommand(fact);
    }
  }
  return null;
}

String _strip(String s) {
  var t = s.trim();
  for (final lead in ['that ', 'ki ', 'कि ']) {
    if (t.toLowerCase().startsWith(lead)) t = t.substring(lead.length);
  }
  return t.trim().replaceAll(RegExp(r'^[,:\-\s]+|[,:\-\s]+$'), '');
}

final _factPatterns = [
  RegExp(r"\bmy name is\s+\S", caseSensitive: false),
  RegExp(
      r"\bi(?:'m| am) (?:a |an )?(?:student|in class|studying|from|preparing)\b",
      caseSensitive: false),
  RegExp(r"\bi (?:study|live|work)\s+(?:in|at)\b", caseSensitive: false),
  RegExp(
      r'\bmy (?:birthday|exam|exams|school|college|class|board|sister|brother|mother|father|mom|dad|best friend|goal|favourite|favorite)\b[^.?!]*\b(?:is|are|on|in)\b',
      caseSensitive: false),
  RegExp(r'\bi (?:prefer|like to|always|never)\b', caseSensitive: false),
  RegExp(r'\bmera naam\s+\S', caseSensitive: false),
  RegExp(r'\b(?:main|mai)\s+[^.?!]*\b(?:class|kaksha)\s+\d',
      caseSensitive: false),
  RegExp(
      r'\b(?:main|mai)\s+[^.?!]*\b(?:mein|me)\s+(?:rehta|rehti|padhta|padhti)\b',
      caseSensitive: false),
  RegExp(
      r'\b(?:mera|meri)\s+(?:birthday|exam|school|college|board)\b[^.?!]*\b(?:hai|hain)\b',
      caseSensitive: false),
  RegExp(r'मेरा नाम\s+\S'),
];

/// Finds one sentence in a message that states a lasting fact about the
/// user ("my exam is on 4 January"), so AURIX can offer to remember it.
/// Returns null when nothing looks worth remembering.
String? suggestMemory(String message) {
  final text = message.trim();
  if (text.length < 8 || text.length > 400) return null;
  if (text.endsWith('?')) return null;
  final sentences = text.split(RegExp(r'(?<=[.!?।])\s+|\n+'));
  for (final s in sentences) {
    final sentence = s.trim();
    if (sentence.endsWith('?')) continue;
    for (final p in _factPatterns) {
      if (p.hasMatch(sentence)) return sentence;
    }
  }
  return null;
}
