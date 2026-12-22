/// A first, on-device safety check that runs before anything is sent to the
/// AI. If it matches, the app shows the help banner instead of a playful reply.
/// The server runs its own check too; this one just makes sure help appears
/// even when the phone is offline.
class Safety {
  static final List<RegExp> _patterns = [
    r'\bkill(ing)? my ?self\b',
    r'\bsuicid',
    r'\bend (it all|my life)\b',
    r"\b(want|wanna|going) to die\b",
    r"\bdon'?t want to (live|be alive|wake up)\b",
    r'\bno reason to live\b',
    r'\bhurt(ing)? my ?self\b',
    r'\bself[- ]?harm',
    r'\bcut(ting)? my ?self\b',
    r'\boverdos',
    r'\b(he|she|they|partner|boyfriend|husband) (hits|hit|beats|beat|chokes|choked) me\b',
    r'\b(abus(e|ed|ing) me|being abused)\b',
    r'\bnot safe at home\b',
  ].map((p) => RegExp(p, caseSensitive: false)).toList();

  static bool needsCrisisSupport(String text) => _matches(_patterns, text);

  /// Physical signs that need medical care today, such as fainting or soaking
  /// a pad an hour. Keep in step with URGENT in functions/friend.js.
  static final List<RegExp> _urgent = [
    r'\b(faint(ed|ing)|pass(ed|ing) out|black(ed|ing) out|collapsed)\b',
    r"\b(feel(ing)?|going to|gonna|about to|might|almost|nearly) (\w+ )?(faint|pass out|black out)\b",
    r'\b(soak|fill|bleed|bled|go|going|went|chang)\w*\b.{0,30}\b(pad|tampon|cup)s?\b.{0,25}\b(hourly|(every|each|per|an|in an|within an|every single|every half) hour)\b',
    r"\b(can'?t|cannot|won'?t|doesn'?t|not) stop(ping)? (the )?(bleeding|vomiting|throwing up)\b",
    r"\bbleeding (just )?(won'?t|will not|doesn'?t) stop\b",
    r'\bchest pains?\b',
    r'\bworst pain (of|in) my life\b',
  ].map((p) => RegExp(p, caseSensitive: false)).toList();

  static bool needsUrgentCare(String text) => _matches(_urgent, text);

  static const urgentText =
      "I'm putting the jokes away, because this matters. Fainting, soaking a "
      'pad or tampon every hour, bleeding that won\'t stop, or sudden severe '
      'pain needs medical care today.\n\n'
      'If it is happening now, call your local emergency number or go to the '
      "nearest emergency department. Sit or lie down, don't drive yourself, "
      'and ask someone to stay with you if you can.\n\n'
      "If it has passed, please still call a doctor or nurse line today. I'm "
      'right here.';

  // Phones often type a curly apostrophe.
  static bool _matches(List<RegExp> patterns, String text) {
    final t = text.replaceAll('\u2019', "'");
    return patterns.any((p) => p.hasMatch(t));
  }
}
