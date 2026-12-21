/// Tokens are the pieces of words AI services count and charge for: about
/// four letters of English each.
class AiTokens {
  const AiTokens({this.input = 0, this.output = 0});

  /// What the AI read: the instructions and the notes.
  final int input;

  /// What the AI wrote, counting what it thought before answering.
  final int output;

  int get total => input + output;

  AiTokens operator +(AiTokens other) =>
      AiTokens(input: input + other.input, output: output + other.output);

  /// About what this costs at [model]'s price, in US dollars; null when
  /// the price isn't known.
  double? costWith(String model) {
    final price = AiPrice.of(model);
    if (price == null) return null;
    return (input * price.inputPerMillion + output * price.outputPerMillion) /
        1e6;
  }
}

/// What an OpenAI model costs, in US dollars per million tokens.
class AiPrice {
  const AiPrice({
    required this.inputPerMillion,
    required this.outputPerMillion,
  });

  final double inputPerMillion;
  final double outputPerMillion;

  /// OpenAI's prices for the models people are likely to pick, as listed on
  /// openai.com/api/pricing. Prices change, so this is only an estimate.
  static const _known = {
    'gpt-6-luna': AiPrice(inputPerMillion: 0.10, outputPerMillion: 0.50),
    'gpt-4o-mini': AiPrice(inputPerMillion: 0.15, outputPerMillion: 0.60),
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
      ),
      since: since is String ? DateTime.tryParse(since) : null,
    );
  }
}
