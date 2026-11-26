import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:think_park/core/content.dart';
import 'package:think_park/core/game.dart';
import 'package:think_park/core/providers.dart';
import 'package:think_park/core/rounds.dart';
import 'package:think_park/core/store.dart';

/// The puzzles, how they are dealt at each level, and the saved game.
void main() {
  test('every thing asked about has a name', () {
    for (final MapEntry(key: land, value: ids) in pictures.entries) {
      for (final id in ids) {
        if (id.startsWith('scene_') || id.startsWith('suspect_')) continue;
        final placeIds = {for (final s in sortScenes) for (final p in s.places) p.id};
        if (placeIds.contains(id)) continue;
        expect(nameOf(land, id), isNotNull, reason: '${land.name}/$id');
      }
    }
    for (final s in sortScenes) {
      for (final t in s.things) {
        expect(s.places.map((p) => p.id), contains(t.place), reason: '${s.id} ${t.id}');
      }
    }
  });

  test('every picture and sound the app asks for exists', () {
    final missing = <String>[];
    void svg(String path) {
      final f = File(path);
      if (!f.existsSync() || !f.readAsStringSync().trimRight().endsWith('</svg>')) missing.add(path);
    }

    for (final MapEntry(key: land, value: ids) in pictures.entries) {
      for (final id in ids) {
        svg(art(land, id));
      }
    }
    for (final land in Land.values) {
      for (final pose in ['wave', 'think', 'cheer']) {
        svg('assets/art/park/abu_${land.name}_$pose.svg');
      }
    }
    svg('assets/art/park/map.svg');
    svg('assets/art/park/map_night.svg');
    const sounds = [
      'music_park', 'music_city', 'music_forest', 'music_blocks', 'music_rest', //
      'tap', 'pick', 'drop', 'right', 'try', 'bounce', 'sparkle', 'sticker', 'solved', 'poof', 'crayon', 'snap', 'train', 'clue',
      'blub', 'garbage_truck', 'rest', 'abu_hmm', 'abu_yay', 'thanks_a', 'thanks_b', 'thanks_c', 'say_dog', 'say_cat', 'say_rabbit', 'say_baby',
    ];
    for (final s in sounds) {
      if (!File('assets/sounds/$s.wav').existsSync()) missing.add('sound $s');
    }
    expect(missing, isEmpty);
  });

  test('放哪裡: places and things grow with the level, every thing has its place', () {
    final r = math.Random(1);
    for (final level in Level.values) {
      String? last;
      for (var i = 0; i < 60; i++) {
        final round = SortRound.deal(level, r, last: last);
        last = round.scene.id;
        expect(round.scene.from.index, lessThanOrEqualTo(level.index));
        expect(round.places.length, inInclusiveRange(2, level.pick(2, 3, 5)));
        expect(round.things.length, inInclusiveRange(round.places.length, SortRound.most));
        final ids = {for (final p in round.places) p.id};
        for (final t in round.things) {
          expect(ids, contains(t.place));
        }
        for (final p in round.places) {
          expect(round.things.any((t) => t.place == p.id), isTrue, reason: 'every place gets something');
          expect(p.from.index, lessThanOrEqualTo(level.index));
        }
      }
    }
  });

  test('是誰的: one thing for each owner, and a spare one at 大', () {
    final r = math.Random(2);
    for (final level in Level.values) {
      for (var i = 0; i < 40; i++) {
        final round = OwnerRound.deal(level, r);
        expect(round.people.length, level.pick(2, 3, 4));
        expect(round.things.length, round.people.length + (level == Level.big ? 1 : 0));
        for (final o in round.people) {
          expect(round.things, contains(o.wants));
        }
        expect(round.things.toSet().length, round.things.length);
      }
    }
  });

  test('連連看: never straight across', () {
    final r = math.Random(3);
    for (final level in Level.values) {
      for (var i = 0; i < 40; i++) {
        final round = PairsRound.deal(level, r);
        expect(round.left.length, level.pick(2, 3, 4));
        expect(round.right.toSet(), round.left.toSet());
        expect([for (var k = 0; k < round.left.length; k++) round.left[k] == round.right[k]].every((x) => x), isFalse);
      }
    }
  });

  test('小偵探: the clues always lead to exactly one, each clue rules someone out', () {
    final r = math.Random(4);
    for (final level in [Level.mid, Level.big]) {
      for (var i = 0; i < 200; i++) {
        final round = DetectiveRound.deal(level, r);
        final clues = level == Level.mid ? 1 : 2;
        expect(round.suspects.length, clues + 2);
        expect(round.suspects.toSet().length, round.suspects.length);
        expect(round.clues.length, clues);
        var before = round.suspects.length;
        for (var used = 1; used <= clues; used++) {
          final left = round.left(used);
          expect(left.length, lessThan(before), reason: 'clue $used rules someone out');
          before = left.length;
        }
        expect(round.left(clues), [round.culprit]);
        if (clues == 2) expect(round.left(1).length, 2, reason: 'the first clue alone is not enough');
      }
    }
    final round = DetectiveRound(mysteries.first, const [Suspect(Species.rabbit, Wear.none)], const [LookClue(Species.rabbit), WearClue(Wear.scarf, has: false)],
        const Suspect(Species.rabbit, Wear.none));
    expect(round.why, '因為牠有長耳朵，又沒有圍巾，所以就是這隻小兔子！');
  });

  test('放哪裡: no two places of a scene take the same spot, and all are inside the scene', () {
    const size = sortSceneSize;
    final scene = Rect.fromLTWH(0, 0, size.width, size.height);
    for (final s in sortScenes) {
      final areas = {for (final p in s.places) p.id: p.area(size.width, size.height)};
      for (final MapEntry(key: id, value: a) in areas.entries) {
        expect(scene.intersect(a), a, reason: '${s.id} $id is inside the scene (not over the tray)');
        for (final MapEntry(key: other, value: b) in areas.entries) {
          // (Touching is fine: the bins stand side by side.)
          if (id != other) expect(a.deflate(0.01).overlaps(b), isFalse, reason: '${s.id}: $id and $other overlap');
        }
      }
    }
    // 大自然: the whole tree is the tree, its top too (the sky used to take it).
    final nature = sortScenes.firstWhere((s) => s.id == 'nature');
    final tree = nature.place('tree').area(size.width, size.height);
    for (final f in [0.02, 0.2, 0.5, 0.98]) {
      final spot = Offset(tree.center.dx, tree.top + f * tree.height);
      expect([for (final p in nature.places) if (p.area(size.width, size.height).contains(spot)) p.id], ['tree']);
    }
  });

  test('哪個不一樣: one card breaks the rule the others share', () {
    final r = math.Random(5);
    for (final level in Level.values) {
      for (var i = 0; i < 80; i++) {
        final round = OddRound.deal(level, r);
        expect(round.cards.length, level.pick(3, 4, 4));
        expect(round.cards.toSet().length, round.cards.length);
        final rest = [for (final c in round.cards) if (c != round.odd) c];
        expect(rest.every(round.rule.fits), isTrue);
        expect(round.rule.fits(round.odd), isFalse);
        expect(round.rule.odd(round.odd), isTrue);
        expect(round.why, contains(round.odd.zh));
      }
    }
    for (final rule in oddRules) {
      expect(blockThings.where(rule.fits).length, greaterThanOrEqualTo(3), reason: '${rule.tags}');
      expect(blockThings.where(rule.odd), isNotEmpty, reason: '${rule.tags}');
    }
  });

  test('哪個不一樣 has one sensible answer: no airplane among flying animals, no tomato among red foods', () {
    final flies = oddRules.firstWhere((r) => r.tags.contains('flies'));
    expect(blockThings.where(flies.fits).every((b) => b.tags.contains('animal')), isTrue);
    final red = oddRules.firstWhere((r) => r.tags.containsAll({'food', 'red'}));
    expect(blockThings.where(red.fits).every((b) => b.tags.contains('fruit')), isTrue);
    // 番茄 (a fruit to many in Taiwan, a vegetable to others) is only ever
    // asked about as a round thing.
    final tomato = blockThing('tomato');
    expect([for (final r in oddRules) if (r.fits(tomato) || r.odd(tomato)) r.tags], [
      {'round'},
    ]);
  });

  test('a parent cannot leave the map empty', () {
    const all = {GameKind.sort, GameKind.owner, GameKind.pairs, GameKind.detective, GameKind.odd, GameKind.next};
    for (final level in Level.values) {
      for (final full in [true, false]) {
        final s = Settings(level: level, off: all, full: full).withAGame();
        expect(GameKind.values.where(s.playable), isNotEmpty, reason: '$level $full');
      }
    }
    // 小小 with only 小偵探 (which starts at 中) on.
    final small = Settings(level: Level.small, off: all.difference({GameKind.detective})).withAGame();
    expect(GameKind.values.where(small.playable), isNotEmpty);
    const one = Settings(off: {GameKind.sort, GameKind.owner, GameKind.pairs, GameKind.detective, GameKind.odd});
    expect(one.lastGame(GameKind.next), isTrue);
    expect(one.lastGame(GameKind.odd), isFalse);
    expect(const Settings().lastGame(GameKind.next), isFalse);
    expect(GameKind.values.where(Settings.fromJson({'off': [for (final g in all) g.name]}).playable), isNotEmpty);
  });

  test('the sitting is kept: back within ten minutes goes on with it', () {
    final t = DateTime(2026, 11, 6, 10);
    final s = SavedSitting(const Duration(minutes: 4), t);
    expect(s.goesOn(t.add(const Duration(minutes: 9, seconds: 59))), isTrue);
    expect(s.goesOn(t.add(const Duration(minutes: 10))), isFalse);
    expect(s.goesOn(t.subtract(const Duration(days: 1))), isTrue, reason: 'a clock moved back is no rest');
    final g = Game(sitting: s).rest(t);
    expect(g.sitting, isNull, reason: 'the rest ends the sitting');
    final back = Game.fromJson(Game(sitting: s).toJson());
    expect(back.sitting!.played, s.played);
    expect(back.sitting!.seen, t);
    expect(Game.fromJson({'sitting': {'played': -3, 'seen': 'x'}}).sitting, isNull);
  });

  test('the parent gate locks one minute, then five, then fifteen; a clock moved back never locks it for ever', () {
    final t = DateTime(2026, 11, 6, 10);
    var lock = const GateLock();
    lock = lock.miss(t).miss(t);
    expect(lock.left(t), Duration.zero);
    lock = lock.miss(t);
    expect(lock.left(t), const Duration(minutes: 1));
    expect(lock.left(t.add(const Duration(seconds: 61))), Duration.zero);
    for (final (n, length) in [(2, 5), (3, 15), (4, 15)]) {
      final at = t.add(Duration(hours: n));
      lock = lock.miss(at).miss(at).miss(at);
      expect(lock.locks, n);
      expect(lock.left(at), Duration(minutes: length));
    }
    // Kept in the game.
    final back = Game.fromJson(Game(gate: lock).toJson()).gate;
    expect(back.locks, 4);
    expect(back.since, lock.since);
    // A clock moved back a year: locked fifteen minutes from then, not a year.
    final early = lock.since!.subtract(const Duration(days: 365));
    final seen = lock.at(early);
    expect(seen.since, early);
    expect(seen.left(early.add(const Duration(minutes: 15))), Duration.zero);
  });

  test('a screen going away cannot let go of the next screen\'s card or question', () {
    final busy = Busy();
    final flip = Object(), find = Object();
    busy.start(flip);
    final first = busy.turn;
    busy.start(flip);
    expect(busy.turn, first, reason: 'the same card goes on');
    busy.start(find);
    busy.end(flip);
    expect(busy.busy, isTrue);
    expect(busy.turn, first + 1);
    busy.end(find);
    expect(busy.busy, isFalse);
  });


  test('接下來是什麼: the answer continues the pattern and is among the choices', () {
    final r = math.Random(6);
    for (final level in Level.values) {
      for (var i = 0; i < 80; i++) {
        final round = NextRound.deal(level, r);
        switch (round) {
          case PatternRound():
            expect(round.choices, contains(round.answer));
            expect(round.choices.length, level.pick(2, 3, 4));
            expect(round.choices.toSet().length, round.choices.length);
            expect(round.shown.length, inInclusiveRange(4, 5));
            final unit = round.kind == 'bigger' ? 3 : round.kind.length;
            final train = [...round.shown, round.answer];
            for (var k = unit; k < train.length; k++) {
              expect(train[k], train[k - unit], reason: '${round.kind} repeats');
            }
            if (level == Level.small) expect(round.kind, 'AB');
          case SequenceRound():
            expect(level, isNot(Level.small));
            expect(round.choices, contains(round.answer));
            expect(round.choices.toSet().length, round.choices.length);
            expect(round.shown, isNot(contains(round.answer)));
        }
      }
    }
  });

  test('a hard round makes the next one a level easier, never below the game', () {
    var g = const Game(settings: Settings(level: Level.big));
    expect(g.levelFor(GameKind.sort), Level.big);
    g = g.round(GameKind.sort, wrong: 3);
    expect(g.levelFor(GameKind.sort), Level.mid);
    g = g.round(GameKind.sort, wrong: 0);
    expect(g.levelFor(GameKind.sort), Level.big);
    g = g.copyWith(settings: const Settings(level: Level.mid)).round(GameKind.detective, wrong: 5);
    expect(g.levelFor(GameKind.detective), Level.mid, reason: '小偵探 starts at 中');
    expect(const Settings(level: Level.small).shows(GameKind.detective), isFalse);
  });

  test('cases, stars, stickers, skills and the rest survive saving', () async {
    final r = math.Random(7);
    var g = const Game();
    for (var i = 0; i < 4; i++) {
      g = g.round(GameKind.odd, wrong: i % 2).solved(GameKind.odd, sticker: stickerFor(GameKind.odd, g.stickers, r));
    }
    expect(g.starsOf(GameKind.odd), 3);
    expect(g.stickers.length, 4, reason: 'a new sticker each time');
    expect(g.skills[Skill.classify]!.tried, 4);
    expect(g.skills[Skill.classify]!.right, 2);
    g = g.rest(DateTime(2026, 11, 6, 10)).copyWith(settings: const Settings(level: Level.big, minutes: 20, off: {GameKind.pairs}, english: true));
    final store = MemoryStore()..write(g.toJson());
    final back = Game.fromJson(await store.read());
    expect(back.toJson(), g.toJson());
    expect(Game.fromJson({'cases': 3, 'skills': {'classify': [1, 5]}, 'stickers': 'x', 'restSince': 4, 'settings': {'minutes': 7}}).toJson(), const Game().toJson());
  });
}
