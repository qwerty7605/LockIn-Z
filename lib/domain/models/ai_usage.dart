import 'dart:math' as math;

/// Tokens are the pieces of words AI services count and charge for: about
/// four letters of English each.
class AiTokens {
  const AiTokens({
    this.input = 0,
    this.output = 0,
    this.reused = 0,
    this.stored = 0,
  });

  /// What the AI read: the instructions and the notes.
  final int input;

  /// What the AI wrote, counting what it thought before answering.
  final int output;

  /// How much of [input] OpenAI had kept from a request a little before,
  /// which costs much less to read again.
  final int reused;

  /// How much of [input] OpenAI kept for the next requests, which can cost
  /// a little more than reading it.
  final int stored;

  int get total => input + output;

  AiTokens operator +(AiTokens other) => AiTokens(
    input: input + other.input,
    output: output + other.output,
    reused: reused + other.reused,
    stored: stored + other.stored,
  );

  /// About what this costs at [model]'s price, in US dollars; null when
  /// the price isn't known.
  double? costWith(String model) {
    final price = AiPrice.of(model);
    if (price == null) return null;
    final plain = math.max(0, input - reused - stored);
    return (plain * price.inputPerMillion +
            reused * price.reusedPerMillion +
            stored * price.storedPerMillion +
            output * price.outputPerMillion) /
        1e6;
  }
}

/// About what it takes to make something of notes of [notes] tokens that the
/// AI hasn't read lately: so many flashcards or quiz questions, or else a
/// summary. As measured on 2026-12-21 with 50 pages, which were 21,000 tokens:
/// 3,100 written for a summary, 1,800 for 50 flashcards and 4,900 for 50
/// questions.
AiTokens aboutTokensFor({
  required int notes,
  int cards = 0,
  int questions = 0,
}) {
  // What to make of them is told in some 600.
  final read = notes + 600;
  final written = cards > 0 || questions > 0
      ? 36 * cards + 98 * questions
      : math.min(3100, 500 + notes ~/ 8);
  return AiTokens(input: read, stored: read, output: written);
}

/// What an OpenAI model costs, in US dollars per million tokens.
class AiPrice {
  const AiPrice({
    required this.inputPerMillion,
    required this.outputPerMillion,
    double? reusedPerMillion,
    double? storedPerMillion,
  }) : reusedPerMillion = reusedPerMillion ?? inputPerMillion,
       storedPerMillion = storedPerMillion ?? inputPerMillion;

  final double inputPerMillion;
  final double outputPerMillion;

  /// Reading again what OpenAI kept from a request a little before.
  final double reusedPerMillion;

  /// Reading what OpenAI keeps for the next requests: newer models charge
  /// a little more for it, and older ones nothing more.
  final double storedPerMillion;

  /// OpenAI's prices for the models people are likely to pick, as listed on
  /// openai.com/api/pricing. Prices change, so this is only an estimate.
  static const _known = {
    'gpt-6-luna': AiPrice(
      inputPerMillion: 0.10,
      outputPerMillion: 0.50,
      reusedPerMillion: 0.01,
      storedPerMillion: 0.125,
    ),
    'gpt-4o-mini': AiPrice(
      inputPerMillion: 0.15,
      outputPerMillion: 0.60,
      reusedPerMillion: 0.075,
    ),
    'gpt-4.1-mini': AiPrice(inputPerMillion: 0.40, outputPerMillion: 1.60),
    'gpt-4.1-nano': AiPrice(inputPerMillion: 0.10, outputPerMillion: 0.40),
    'gpt-4o': AiPrice(inputPerMillion: 2.50, outputPerMillion: 10.00),
  };

  /// [model]'s price, or null when it isn't one the app knows.
  static AiPrice? of(String model) => _known[model.trim().toLowerCase()];
}

/// How much the study tools have used the AI on this phone since [since],
/// to compare with the bill.
class AiUsage {
  const AiUsage({
    this.requests = 0,
    this.tokens = const AiTokens(),
    this.since,
  });

  /// How many times the AI was asked.
  final int requests;
  final AiTokens tokens;

  /// When counting started; null before the first request.
  final DateTime? since;

  /// About what it cost, as if it were all at [model]'s price; null when
  /// the price isn't known.
  double? costWith(String model) => tokens.costWith(model);

  /// This with one more request of [used] tokens, made at [now].
  AiUsage plus(AiTokens used, DateTime now) => AiUsage(
    requests: requests + 1,
    tokens: tokens + used,
    since: since ?? now,
  );

  Map<String, Object?> toJson() => {
    'requests': requests,
    'input': tokens.input,
    'output': tokens.output,
    'reused': tokens.reused,
    'stored': tokens.stored,
    'since': since?.toUtc().toIso8601String(),
  };

  /// Reads [toJson]'s output, keeping what's usable of a damaged value.
  factory AiUsage.fromJson(Object? json) {
    if (json is! Map) return const AiUsage();
    int count(Object? value) => value is int && value > 0 ? value : 0;
    final since = json['since'];
    return AiUsage(
      requests: count(json['requests']),
      tokens: AiTokens(
        input: count(json['input']),
        output: count(json['output']),
        reused: count(json['reused']),
        stored: count(json['stored']),
      ),
      since: since is String ? DateTime.tryParse(since) : null,
    );
  }
}
