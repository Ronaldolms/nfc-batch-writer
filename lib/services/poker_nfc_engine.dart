import '../models/nfc_batch_item.dart';
import '../models/nfc_content_type.dart';

enum PokerSuit {
  spades('S', '♠', 'Espadas', false),
  hearts('H', '♥', 'Copas', true),
  diamonds('D', '♦', 'Ouros', true),
  clubs('C', '♣', 'Paus', false);

  const PokerSuit(this.code, this.symbol, this.ptName, this.isRed);
  final String code;
  final String symbol;
  final String ptName;
  final bool isRed;

  static PokerSuit? fromCode(String raw) {
    final c = raw.trim().toUpperCase();
    for (final s in values) {
      if (s.code == c || s.symbol == raw.trim()) return s;
    }
    return null;
  }
}

class PokerCard {
  const PokerCard({
    required this.rank,
    required this.suit,
    this.deckId = 'DECK01',
    this.tagUid,
  });

  /// Rank value: 2..10, 11=J, 12=Q, 13=K, 14=A
  final int rank;
  final PokerSuit suit;
  final String deckId;
  final String? tagUid;

  static const List<int> allRanks = [
    14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2,
  ];

  String get rankCode => switch (rank) {
        14 => 'A',
        13 => 'K',
        12 => 'Q',
        11 => 'J',
        10 => 'T',
        _ => rank.toString(),
      };

  String get rankDisplay => switch (rank) {
        14 => 'A',
        13 => 'K',
        12 => 'Q',
        11 => 'J',
        _ => rank.toString(),
      };

  String get shortCode => '$rankCode${suit.code}';
  String get display => '$rankDisplay${suit.symbol}';
  String get fullName => '$rankDisplay de ${suit.ptName}';

  /// Compact ultra-fast NFC payload (~15 bytes, fits on any NFC chip).
  String toCompactPayload() => 'PKR:$deckId:$shortCode';

  @override
  bool operator ==(Object other) =>
      other is PokerCard && other.rank == rank && other.suit == suit;

  @override
  int get hashCode => Object.hash(rank, suit);
}

class PokerChipTag {
  const PokerChipTag({
    required this.clubId,
    required this.value,
    required this.serial,
    this.colorName = 'Preta',
    this.token = '',
    this.tagUid,
  });

  final String clubId;
  final int value;
  final String serial;
  final String colorName;
  final String token;
  final String? tagUid;

  String toCompactPayload() =>
      'CHIP:$clubId:V$value:$serial${token.isNotEmpty ? ':$token' : ''}';
}

class PokerHandEvaluation implements Comparable<PokerHandEvaluation> {
  const PokerHandEvaluation({
    required this.categoryRank,
    required this.handName,
    required this.tiebreakers,
    required this.bestFive,
  });

  /// 0=Carta Alta, 1=Par, 2=Dois Pares, 3=Trinca, 4=Sequência,
  /// 5=Flush, 6=Full House, 7=Quadra, 8=Straight Flush, 9=Royal Flush
  final int categoryRank;
  final String handName;
  final List<int> tiebreakers;
  final List<PokerCard> bestFive;

  @override
  int compareTo(PokerHandEvaluation other) {
    if (categoryRank != other.categoryRank) {
      return categoryRank.compareTo(other.categoryRank);
    }
    final len = tiebreakers.length < other.tiebreakers.length
        ? tiebreakers.length
        : other.tiebreakers.length;
    for (int i = 0; i < len; i++) {
      if (tiebreakers[i] != other.tiebreakers[i]) {
        return tiebreakers[i].compareTo(other.tiebreakers[i]);
      }
    }
    return 0;
  }
}

class PokerNfcEngine {
  static const List<({int value, String color, String label})>
      standardChipDenominations = [
    (value: 5, color: 'Vermelha', label: '5 (Vermelha)'),
    (value: 10, color: 'Azul', label: '10 (Azul)'),
    (value: 25, color: 'Verde', label: '25 (Verde)'),
    (value: 100, color: 'Preta', label: '100 (Preta)'),
    (value: 500, color: 'Roxa', label: '500 (Roxa)'),
    (value: 1000, color: 'Amarela', label: '1.000 (Amarela)'),
    (value: 5000, color: 'Laranja', label: '5.000 (Laranja)'),
    (value: 25000, color: 'Branca', label: '25.000 (Branca)'),
  ];

  /// Generates all 52 standard playing cards (optionally +2 Jokers) as [NfcBatchItem]s.
  static List<NfcBatchItem> generateFullDeckItems({
    required String deckId,
    bool includeJokers = false,
  }) {
    final cleanDeck =
        deckId.trim().isEmpty ? 'DECK01' : deckId.trim().toUpperCase();
    final now = DateTime.now().microsecondsSinceEpoch;
    final items = <NfcBatchItem>[];
    int idx = 0;

    for (final suit in PokerSuit.values) {
      for (final rank in PokerCard.allRanks) {
        final card = PokerCard(rank: rank, suit: suit, deckId: cleanDeck);
        items.add(
          NfcBatchItem(
            id: '${now}_card_${idx++}',
            type: NfcContentType.pokerCard,
            label: 'Carta ${card.display} (${card.fullName})',
            fields: {
              'deckId': cleanDeck,
              'rank': card.rankDisplay,
              'suit': '${suit.symbol} ${suit.ptName} (${suit.code})',
            },
          ),
        );
      }
    }

    if (includeJokers) {
      for (int j = 1; j <= 2; j++) {
        items.add(
          NfcBatchItem(
            id: '${now}_joker_$j',
            type: NfcContentType.text,
            label: 'Coringa #$j (Joker)',
            fields: {'text': 'PKR:$cleanDeck:JK$j', 'lang': 'pt'},
          ),
        );
      }
    }

    return items;
  }

  /// Parses an NFC tag text payload back into a [PokerCard] if it matches our format.
  static PokerCard? parseCardPayload(String raw, {String? uid}) {
    final trimmed = raw.trim();
    // Format: PKR:<DECK>:<RANK><SUIT>  e.g. PKR:DECK01:AS or PKR:MESA1:10H or PKR:DECK01:TD
    final match = RegExp(
      r'^PKR:([^:]+):([2-9]|10|[TJQKA])([SHDC♠♥♦♣])$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (match == null) return null;
    final deck = match.group(1)!;
    final rankStr = match.group(2)!.toUpperCase();
    final suit = PokerSuit.fromCode(match.group(3)!);
    if (suit == null) return null;

    final rank = switch (rankStr) {
      'A' => 14,
      'K' => 13,
      'Q' => 12,
      'J' => 11,
      'T' || '10' => 10,
      _ => int.tryParse(rankStr) ?? 0,
    };
    if (rank < 2 || rank > 14) return null;
    return PokerCard(rank: rank, suit: suit, deckId: deck, tagUid: uid);
  }

  /// Parses an NFC tag text payload back into a [PokerChipTag] if it matches `CHIP:...`.
  static PokerChipTag? parseChipPayload(String raw, {String? uid}) {
    final trimmed = raw.trim();
    // Format: CHIP:<CLUB>:V<VALUE>:<SERIAL>[:<TOKEN>]
    final match = RegExp(
      r'^CHIP:([^:]+):V(\d+):([^:]+)(?::([^:]+))?$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (match == null) return null;
    final val = int.tryParse(match.group(2) ?? '');
    if (val == null || val <= 0) return null;
    return PokerChipTag(
      clubId: match.group(1)!,
      value: val,
      serial: match.group(3)!,
      token: match.group(4) ?? '',
      tagUid: uid,
    );
  }

  /// Evaluates the strongest Texas Hold'em 5-card hand out of 5, 6, or 7 cards.
  static PokerHandEvaluation? evaluateBestHand(List<PokerCard> cards) {
    final unique = <PokerCard>[];
    for (final c in cards) {
      if (!unique.contains(c)) unique.add(c);
    }
    if (unique.length < 5) return null;

    PokerHandEvaluation? best;
    final n = unique.length;
    for (int a = 0; a < n - 4; a++) {
      for (int b = a + 1; b < n - 3; b++) {
        for (int c = b + 1; c < n - 2; c++) {
          for (int d = c + 1; d < n - 1; d++) {
            for (int e = d + 1; e < n; e++) {
              final five = [unique[a], unique[b], unique[c], unique[d], unique[e]];
              final eval = _evaluateFive(five);
              if (best == null || eval.compareTo(best) > 0) {
                best = eval;
              }
            }
          }
        }
      }
    }
    return best;
  }

  static PokerHandEvaluation _evaluateFive(List<PokerCard> five) {
    final sorted = List<PokerCard>.from(five)
      ..sort((a, b) => b.rank.compareTo(a.rank));
    final ranks = sorted.map((c) => c.rank).toList();
    final isFlush = sorted.every((c) => c.suit == sorted.first.suit);

    // Check straight (including A-2-3-4-5 wheel)
    bool isStraight = false;
    int straightHigh = 0;
    final distinctRanks = ranks.toSet().toList()..sort((a, b) => b.compareTo(a));
    if (distinctRanks.length == 5) {
      if (distinctRanks.first - distinctRanks.last == 4) {
        isStraight = true;
        straightHigh = distinctRanks.first;
      } else if (distinctRanks[0] == 14 &&
          distinctRanks[1] == 5 &&
          distinctRanks[2] == 4 &&
          distinctRanks[3] == 3 &&
          distinctRanks[4] == 2) {
        isStraight = true;
        straightHigh = 5;
      }
    }

    if (isFlush && isStraight) {
      if (straightHigh == 14) {
        return PokerHandEvaluation(
          categoryRank: 9,
          handName: 'Royal Flush 👑',
          tiebreakers: const [14],
          bestFive: sorted,
        );
      }
      return PokerHandEvaluation(
        categoryRank: 8,
        handName: 'Straight Flush',
        tiebreakers: [straightHigh],
        bestFive: sorted,
      );
    }

    final counts = <int, int>{};
    for (final r in ranks) {
      counts[r] = (counts[r] ?? 0) + 1;
    }
    final groups = counts.entries.toList()
      ..sort((a, b) {
        final cmp = b.value.compareTo(a.value);
        return cmp != 0 ? cmp : b.key.compareTo(a.key);
      });

    if (groups[0].value == 4) {
      return PokerHandEvaluation(
        categoryRank: 7,
        handName: 'Quadra (Four of a Kind)',
        tiebreakers: [groups[0].key, groups[1].key],
        bestFive: sorted,
      );
    }
    if (groups[0].value == 3 && groups[1].value == 2) {
      return PokerHandEvaluation(
        categoryRank: 6,
        handName: 'Full House',
        tiebreakers: [groups[0].key, groups[1].key],
        bestFive: sorted,
      );
    }
    if (isFlush) {
      return PokerHandEvaluation(
        categoryRank: 5,
        handName: 'Flush',
        tiebreakers: ranks,
        bestFive: sorted,
      );
    }
    if (isStraight) {
      return PokerHandEvaluation(
        categoryRank: 4,
        handName: 'Sequência (Straight)',
        tiebreakers: [straightHigh],
        bestFive: sorted,
      );
    }
    if (groups[0].value == 3) {
      return PokerHandEvaluation(
        categoryRank: 3,
        handName: 'Trinca (Three of a Kind)',
        tiebreakers: [groups[0].key, groups[1].key, groups[2].key],
        bestFive: sorted,
      );
    }
    if (groups[0].value == 2 && groups[1].value == 2) {
      return PokerHandEvaluation(
        categoryRank: 2,
        handName: 'Dois Pares',
        tiebreakers: [groups[0].key, groups[1].key, groups[2].key],
        bestFive: sorted,
      );
    }
    if (groups[0].value == 2) {
      return PokerHandEvaluation(
        categoryRank: 1,
        handName: 'Um Par',
        tiebreakers: [
          groups[0].key,
          groups[1].key,
          groups[2].key,
          groups[3].key,
        ],
        bestFive: sorted,
      );
    }
    return PokerHandEvaluation(
      categoryRank: 0,
      handName: 'Carta Alta',
      tiebreakers: ranks,
      bestFive: sorted,
    );
  }
}
