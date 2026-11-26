import 'dart:math' as math;

import 'content.dart';

/// What a parent set.
class Settings {
  const Settings({
    this.level = Level.mid,
    this.minutes = 15,
    this.off = const {},
    this.english = false,
    this.music = true,
    this.sounds = true,
    this.voice = true,
    this.full = true,
  });

  /// The child's age, which sets how hard the puzzles are.
  final Level level;

  /// How long one sitting may be before a rest.
  final int minutes;

  /// Games the parent turned off.
  final Set<GameKind> off;
  final bool english;
  final bool music;
  final bool sounds;
  final bool voice;
  final bool full;

  static const minuteChoices = [5, 10, 15, 20, 30];

  /// The lands of the free version (docs/design.md "以後上架和收費").
  static const freeLands = {Land.city};

  /// A game shows on the map when it is on and suits the age.
  bool shows(GameKind g) => !off.contains(g) && g.from.index <= level.index;

  /// A game the child can play now: on the map and not locked.
  bool playable(GameKind g) => shows(g) && (full || freeLands.contains(g.land));

  /// Whether [g] is the only game left to play (a parent cannot turn it off:
  /// the map would be empty).
  bool lastGame(GameKind g) => playable(g) && GameKind.values.where(playable).length == 1;

  /// These settings with at least one game to play: if the age or the
  /// version leaves none, the first that suits them comes back on.
  Settings withAGame() {
    if (GameKind.values.any(playable)) return this;
    final back = GameKind.values.firstWhere((g) => g.from.index <= level.index && (full || freeLands.contains(g.land)));
    return copyWith(off: {...off}..remove(back));
  }

  Settings copyWith({Level? level, int? minutes, Set<GameKind>? off, bool? english, bool? music, bool? sounds, bool? voice, bool? full}) => Settings(
        level: level ?? this.level,
        minutes: minutes ?? this.minutes,
        off: off ?? this.off,
        english: english ?? this.english,
        music: music ?? this.music,
        sounds: sounds ?? this.sounds,
        voice: voice ?? this.voice,
        full: full ?? this.full,
      );

  Map<String, dynamic> toJson() => {
        'level': level.name,
        'minutes': minutes,
        'off': [for (final g in off) g.name],
        'english': english,
        'music': music,
        'sounds': sounds,
        'voice': voice,
        'full': full,
      };

  factory Settings.fromJson(Map<String, dynamic> j) {
    final m = j['minutes'];
    final off = j['off'];
    return Settings(
      level: Level.values.where((l) => l.name == j['level']).firstOrNull ?? Level.mid,
      minutes: m is int && minuteChoices.contains(m) ? m : 15,
      off: {if (off is List) for (final g in GameKind.values) if (off.contains(g.name)) g},
      english: j['english'] as bool? ?? false,
      music: j['music'] as bool? ?? true,
      sounds: j['sounds'] as bool? ?? true,
      voice: j['voice'] as bool? ?? true,
      full: j['full'] as bool? ?? true,
    ).withAGame();
  }
}

/// How a skill is going: answers tried and answers right first time.
class Tally {
  const Tally({this.tried = 0, this.right = 0});

  final int tried;
  final int right;

  Tally add({required bool right}) => Tally(tried: tried + 1, right: this.right + (right ? 1 : 0));
}

/// The sitting being played, kept so that closing the app and opening it
/// again soon goes on with it (docs/design.md 「每次玩多久」): the play time
/// it has used, and when the app was last seen.
class SavedSitting {
  const SavedSitting(this.played, this.seen);

  final Duration played;
  final DateTime seen;

  /// Away from the app this long counts as a rest: a new sitting.
  static const awayIsRest = Duration(minutes: 10);

  /// Whether the app opened at [now] goes on with this sitting: back within
  /// ten minutes (a phone clock moved back counts as back at once).
  bool goesOn(DateTime now) => now.difference(seen) < awayIsRest;

  Map<String, dynamic> toJson() => {'played': played.inSeconds, 'seen': seen.toIso8601String()};

  static SavedSitting? fromJson(Object? j) {
    if (j is! Map) return null;
    final p = j['played'], s = j['seen'];
    final seen = s is String ? DateTime.tryParse(s) : null;
    if (p is! int || p < 0 || seen == null) return null;
    return SavedSitting(Duration(seconds: p), seen);
  }
}

/// The parent gate's lock (kept, so closing the app does not open it):
/// wrong answers in a row, how often it has locked since the last right
/// answer (each lock is longer: one minute, then five, then fifteen), and
/// since when it is locked.
class GateLock {
  const GateLock({this.misses = 0, this.locks = 0, this.since});

  final int misses;
  final int locks;
  final DateTime? since;

  static const maxMisses = 3;
  static const steps = [Duration(minutes: 1), Duration(minutes: 5), Duration(minutes: 15)];

  /// How long the lock lasts.
  Duration get length => steps[(locks - 1).clamp(0, steps.length - 1)];

  /// How long it is still locked at [now] (zero: open). A phone clock moved
  /// back to before the lock began counts as locked just now (see [at]).
  Duration left(DateTime now) {
    final s = since;
    if (s == null) return Duration.zero;
    final passed = now.isBefore(s) ? Duration.zero : now.difference(s);
    final l = length - passed;
    return l.isNegative ? Duration.zero : l;
  }

  /// The lock as seen at [now]: a phone clock moved back to before it began
  /// starts it again from [now], so it ends at the latest [length] later
  /// (never a lock that does not end).
  GateLock at(DateTime now) {
    final s = since;
    return s != null && now.isBefore(s) ? GateLock(misses: misses, locks: locks, since: now) : this;
  }

  /// A wrong answer: the third in a row locks the gate.
  GateLock miss(DateTime now) => misses + 1 < maxMisses ? GateLock(misses: misses + 1, locks: locks, since: since) : GateLock(locks: locks + 1, since: now);

  Map<String, dynamic> toJson() => {'misses': misses, 'locks': locks, if (since != null) 'since': since!.toIso8601String()};

  factory GateLock.fromJson(Object? j) {
    if (j is! Map) return const GateLock();
    final m = j['misses'], l = j['locks'], s = j['since'];
    return GateLock(misses: m is int ? m.clamp(0, maxMisses - 1) : 0, locks: l is int ? l.clamp(0, 99) : 0, since: s is String ? DateTime.tryParse(s) : null);
  }
}

/// Everything kept: cases solved, stickers, how each skill is going, the
/// rest, the sitting, the parent gate's lock, the settings. One small file
/// (store.dart).
class Game {
  const Game({
    this.cases = const {},
    this.slips = const {},
    this.skills = const {},
    this.stickers = const {},
    this.restSince,
    this.sitting,
    this.gate = const GateLock(),
    this.settings = const Settings(),
  });

  /// Cases solved in each game.
  final Map<GameKind, int> cases;

  /// Wrong tries in each game's last round (lots of them make the next
  /// round a level easier).
  final Map<GameKind, int> slips;
  final Map<Skill, Tally> skills;

  /// Stickers in the detective book: 'land/id' of the pictures collected.
  final Set<String> stickers;

  /// When the play time ran out (null: playing).
  final DateTime? restSince;

  /// The sitting being played (null: none kept).
  final SavedSitting? sitting;
  final GateLock gate;
  final Settings settings;

  /// A rest lasts until a parent lets play go on, or an hour has passed.
  static const restLength = Duration(hours: 1);

  /// Three wrong tries in a round and the next round is a level easier.
  static const tooHard = 3;

  bool resting(DateTime now) => restSince != null && now.difference(restSince!) < restLength;

  /// Stars on a game on the map: one a case, three at most.
  int starsOf(GameKind g) => math.min(3, cases[g] ?? 0);

  /// The level the next round of [g] is dealt at.
  Level levelFor(GameKind g) {
    final level = settings.level;
    if ((slips[g] ?? 0) < tooHard || level == Level.small) return level;
    final easier = Level.values[level.index - 1];
    return easier.index >= g.from.index ? easier : level;
  }

  Game copyWith({
    Map<GameKind, int>? cases,
    Map<GameKind, int>? slips,
    Map<Skill, Tally>? skills,
    Set<String>? stickers,
    DateTime? restSince,
    bool clearRest = false,
    SavedSitting? sitting,
    bool clearSitting = false,
    GateLock? gate,
    Settings? settings,
  }) =>
      Game(
        cases: cases ?? this.cases,
        slips: slips ?? this.slips,
        skills: skills ?? this.skills,
        stickers: stickers ?? this.stickers,
        restSince: clearRest ? null : (restSince ?? this.restSince),
        sitting: clearSitting ? null : (sitting ?? this.sitting),
        gate: gate ?? this.gate,
        settings: settings ?? this.settings,
      );

  /// A round of [g] done, with [wrong] wrong tries on the way.
  Game round(GameKind g, {required int wrong}) => copyWith(
        slips: {...slips, g: wrong},
        skills: {...skills, g.skill: (skills[g.skill] ?? const Tally()).add(right: wrong == 0)},
      );

  /// A case of [g] solved: a star and [sticker] for the book.
  Game solved(GameKind g, {String? sticker}) => copyWith(
        cases: {...cases, g: (cases[g] ?? 0) + 1},
        stickers: sticker == null ? stickers : {...stickers, sticker},
      );

  /// The play time ran out: the rest begins, the sitting is over.
  Game rest(DateTime now) => copyWith(restSince: now, clearSitting: true);

  Game playOn() => copyWith(clearRest: true);

  Map<String, dynamic> toJson() => {
        'version': 1,
        'cases': {for (final e in cases.entries) e.key.name: e.value},
        'slips': {for (final e in slips.entries) e.key.name: e.value},
        'skills': {for (final e in skills.entries) e.key.name: [e.value.tried, e.value.right]},
        'stickers': stickers.toList()..sort(),
        if (restSince != null) 'restSince': restSince!.toIso8601String(),
        if (sitting != null) 'sitting': sitting!.toJson(),
        'gate': gate.toJson(),
        'settings': settings.toJson(),
      };

  factory Game.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const Game();
    Map<GameKind, int> perGame(Object? o) => {
          if (o is Map)
            for (final g in GameKind.values)
              if (o[g.name] is int && (o[g.name] as int) >= 0) g: o[g.name] as int,
        };
    final skills = j['skills'];
    final stickers = j['stickers'];
    final rest = j['restSince'];
    return Game(
      cases: perGame(j['cases']),
      slips: perGame(j['slips']),
      skills: {
        if (skills is Map)
          for (final s in Skill.values)
            if (skills[s.name] case [final int tried, final int right] when tried >= right && right >= 0) s: Tally(tried: tried, right: right),
      },
      stickers: {if (stickers is List) for (final s in stickers) if (s is String) s},
      restSince: rest is String ? DateTime.tryParse(rest) : null,
      sitting: SavedSitting.fromJson(j['sitting']),
      gate: GateLock.fromJson(j['gate']),
      settings: Settings.fromJson(j['settings'] is Map ? (j['settings'] as Map).cast<String, dynamic>() : const {}),
    );
  }
}

/// The pictures a case in [g] can give as a sticker (the things, not the
/// scenes or the places).
List<String> stickersFor(GameKind g) => switch (g) {
      GameKind.sort => [for (final s in sortScenes) for (final t in s.things) 'city/${t.id}'],
      GameKind.owner => [for (final o in owners) 'city/${o.id}'],
      GameKind.pairs => [for (final p in pairs) ...['forest/${p.a}', 'forest/${p.b}']],
      GameKind.detective => [for (final m in mysteries) 'forest/${m.thing}'],
      GameKind.odd => [for (final b in blockThings) 'blocks/${b.id}'],
      GameKind.next => [for (final s in sequences) 'blocks/${s.steps.last}'],
    }.toSet().toList();

/// A sticker for solving a case in [g]: one the child does not have yet if
/// there is one.
String stickerFor(GameKind g, Set<String> have, math.Random r) {
  final all = stickersFor(g);
  final fresh = [for (final s in all) if (!have.contains(s)) s];
  final pool = fresh.isEmpty ? all : fresh;
  return pool[r.nextInt(pool.length)];
}
