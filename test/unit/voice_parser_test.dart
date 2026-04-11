import 'package:flutter_test/flutter_test.dart';

import 'package:expense_tracker/utils/voice_parser.dart';

void main() {
  group('parseVoiceTranscript — numeric amounts', () {
    test('parses plain integer', () {
      final r = parseVoiceTranscript('spent 10');
      expect(r.amountCents, equals(1000));
    });

    test('parses decimal with dot', () {
      final r = parseVoiceTranscript('spent 12.50 on coffee');
      expect(r.amountCents, equals(1250));
    });

    test('parses decimal with comma', () {
      final r = parseVoiceTranscript('12,99 groceries');
      expect(r.amountCents, equals(1299));
    });

    test('pads single decimal digit', () {
      final r = parseVoiceTranscript('5.5 coffee');
      expect(r.amountCents, equals(550));
    });

    test('returns null amount for no number', () {
      final r = parseVoiceTranscript('paid nothing');
      expect(r.amountCents, isNull);
    });
  });

  group('parseVoiceTranscript — word numbers', () {
    test('parses single word number', () {
      final r = parseVoiceTranscript('ten dollars for lunch');
      expect(r.amountCents, equals(1000));
    });

    test('parses compound word number', () {
      final r = parseVoiceTranscript('fifty dollars groceries');
      expect(r.amountCents, equals(5000));
    });

    test('parses hundred', () {
      final r = parseVoiceTranscript('one hundred transport');
      expect(r.amountCents, equals(10000));
    });
  });

  group('parseVoiceTranscript — currency detection', () {
    test('detects dollar', () {
      final r = parseVoiceTranscript('10 dollars coffee');
      expect(r.currency, equals('USD'));
    });

    test('detects euro', () {
      final r = parseVoiceTranscript('20 euros lunch');
      expect(r.currency, equals('EUR'));
    });

    test('detects pound / sterling', () {
      final r = parseVoiceTranscript('5 pounds transport');
      expect(r.currency, equals('GBP'));
    });

    test('detects rupee', () {
      final r = parseVoiceTranscript('200 rupees groceries');
      expect(r.currency, equals('INR'));
    });

    test('returns null currency when no currency word', () {
      final r = parseVoiceTranscript('spent 10 on coffee');
      expect(r.currency, isNull);
    });
  });

  group('parseVoiceTranscript — description hint', () {
    test('extracts content words after noise words', () {
      final r = parseVoiceTranscript('spent 5 on coffee');
      expect(r.descriptionHint, equals('coffee'));
    });

    test('extracts multiple content words', () {
      final r = parseVoiceTranscript('paid 20 dollars for grocery shopping');
      expect(r.descriptionHint, contains('grocery'));
      expect(r.descriptionHint, contains('shopping'));
    });

    test('returns null hint when no content words remain', () {
      final r = parseVoiceTranscript('spent 10 dollars');
      expect(r.descriptionHint, isNull);
    });
  });

  group('VoiceParseResult.hasAmount', () {
    test('true when amountCents is set', () {
      const r = VoiceParseResult(amountCents: 100);
      expect(r.hasAmount, isTrue);
    });

    test('false when amountCents is null', () {
      const r = VoiceParseResult();
      expect(r.hasAmount, isFalse);
    });
  });
}
