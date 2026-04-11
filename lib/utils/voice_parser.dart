/// Parses a free-form voice transcript into structured expense fields.
///
/// Examples of handled phrases:
///   "spent 12.50 on coffee"           → {amountCents: 1250, hint: "coffee"}
///   "ten dollars for lunch"           → {amountCents: 1000, hint: "lunch"}
///   "paid fifty euros at the grocery" → {amountCents: 5000, hint: "grocery", currency: "EUR"}
///   "3 pounds transport"              → {amountCents: 300, hint: "transport", currency: "GBP"}

class VoiceParseResult {
  const VoiceParseResult({
    this.amountCents,
    this.currency,
    this.descriptionHint,
  });

  final int? amountCents;
  final String? currency; // ISO 4217 code when a currency word was detected
  final String? descriptionHint; // raw hint to pre-fill description field

  bool get hasAmount => amountCents != null;

  @override
  String toString() =>
      'VoiceParseResult(cents: $amountCents, currency: $currency, hint: $descriptionHint)';
}

// ── Word-to-number lookup (0–19 + tens) ─────────────────────────────────────

const _wordNumbers = {
  'zero': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4,
  'five': 5, 'six': 6, 'seven': 7, 'eight': 8, 'nine': 9,
  'ten': 10, 'eleven': 11, 'twelve': 12, 'thirteen': 13, 'fourteen': 14,
  'fifteen': 15, 'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19,
  'twenty': 20, 'thirty': 30, 'forty': 40, 'fifty': 50,
  'sixty': 60, 'seventy': 70, 'eighty': 80, 'ninety': 90,
  'hundred': 100,
};

// ── Currency word → ISO 4217 ─────────────────────────────────────────────────

const _currencyWords = {
  'dollar': 'USD', 'dollars': 'USD', 'usd': 'USD',
  'euro': 'EUR', 'euros': 'EUR', 'eur': 'EUR',
  'pound': 'GBP', 'pounds': 'GBP', 'gbp': 'GBP', 'sterling': 'GBP',
  'yen': 'JPY', 'jpy': 'JPY',
  'rupee': 'INR', 'rupees': 'INR', 'inr': 'INR',
  'yuan': 'CNY', 'cny': 'CNY',
  'franc': 'CHF', 'francs': 'CHF', 'chf': 'CHF',
  'krona': 'SEK', 'kronor': 'SEK', 'sek': 'SEK',
  'won': 'KRW', 'krw': 'KRW',
  'real': 'BRL', 'reais': 'BRL', 'brl': 'BRL',
  'aud': 'AUD', 'cad': 'CAD', 'sgd': 'SGD', 'hkd': 'HKD', 'nzd': 'NZD',
};

// ── Noise words stripped before extracting description hint ─────────────────

const _noiseWords = {
  'i', 'spent', 'spend', 'paid', 'pay', 'bought', 'buy', 'for', 'on', 'at',
  'the', 'a', 'an', 'my', 'some', 'new',
};

// ─────────────────────────────────────────────────────────────────────────────
// Public API
// ─────────────────────────────────────────────────────────────────────────────

/// Parses [transcript] into a [VoiceParseResult].
///
/// Returns a result with [VoiceParseResult.hasAmount] == false when no
/// recognisable amount is found — the caller should keep the field empty
/// rather than substituting a default.
VoiceParseResult parseVoiceTranscript(String transcript) {
  final words = transcript.toLowerCase().trim().split(RegExp(r'\s+'));

  int? amountCents;
  String? currency;

  // ── 1. Try numeric digit pattern first (e.g. "12.50", "12,50", "12") ─────

  final numericPattern = RegExp(r'(\d+)[.,](\d{1,2})|\b(\d+)\b');
  final numericMatch = numericPattern.firstMatch(transcript);

  if (numericMatch != null) {
    if (numericMatch.group(1) != null) {
      // Decimal amount
      final whole = int.parse(numericMatch.group(1)!);
      final fracStr = numericMatch.group(2)!.padRight(2, '0').substring(0, 2);
      final frac = int.parse(fracStr);
      amountCents = whole * 100 + frac;
    } else {
      amountCents = int.parse(numericMatch.group(3)!) * 100;
    }
  }

  // ── 2. If no numeric found, try word-based numbers ────────────────────────

  if (amountCents == null) {
    amountCents = _parseWordAmount(words);
  }

  // ── 3. Detect currency word ───────────────────────────────────────────────

  for (final word in words) {
    final cleaned = word.replaceAll(RegExp(r'[^a-z]'), '');
    if (_currencyWords.containsKey(cleaned)) {
      currency = _currencyWords[cleaned];
      break;
    }
  }

  // ── 4. Build description hint from remaining meaningful words ─────────────

  final hintWords = words
      .where((w) {
        final clean = w.replaceAll(RegExp(r'[^a-z]'), '');
        return clean.isNotEmpty &&
            !_noiseWords.contains(clean) &&
            !_currencyWords.containsKey(clean) &&
            !_wordNumbers.containsKey(clean) &&
            !RegExp(r'^\d').hasMatch(w);
      })
      .map((w) => w.replaceAll(RegExp(r'[^a-z\s]'), ''))
      .where((w) => w.isNotEmpty)
      .toList();

  final hint = hintWords.isNotEmpty ? hintWords.join(' ') : null;

  return VoiceParseResult(
    amountCents: amountCents,
    currency: currency,
    descriptionHint: hint,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// Internal helpers
// ─────────────────────────────────────────────────────────────────────────────

/// Converts a sequence of English number words into cents.
/// Handles simple cases like "twelve fifty", "twenty dollars", "one hundred".
int? _parseWordAmount(List<String> words) {
  int total = 0;
  int current = 0;
  bool found = false;

  for (final word in words) {
    final clean = word.replaceAll(RegExp(r'[^a-z]'), '');
    final value = _wordNumbers[clean];
    if (value == null) continue;

    found = true;
    if (value == 100) {
      current = (current == 0 ? 1 : current) * 100;
    } else {
      current += value;
    }
  }

  if (!found) return null;
  total = current;
  return total > 0 ? total * 100 : null;
}
