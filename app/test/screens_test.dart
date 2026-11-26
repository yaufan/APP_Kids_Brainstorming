import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:think_park/app/strings.dart';
import 'package:think_park/core/content.dart';
import 'package:think_park/core/game.dart';
import 'package:think_park/core/providers.dart';
import 'package:think_park/core/rounds.dart';
import 'package:think_park/features/parent/parent_gate.dart';
import 'package:think_park/features/play/play_screen.dart';
import 'package:think_park/features/play/sort_game.dart';

import 'helpers.dart';

/// The play time, the back key, the voice, parent mode and the boards, as
/// the sibling apps were checked for (docs/design.md 「每次玩多久」).
void main() {
  Duration played(TestApp app) => app.container.read(sittingProvider).played;

  Object round(TestApp app) => (app.tester.state(find.byType(PlayScreen)) as dynamic).debugRound as Object;

  /// Plays on for [d] (the guard counts it on its next check).
  Future<void> play(TestApp app, Duration d) async {
    app.now = app.now.add(d);
    await app.settle(2400);
  }

  Future<void> open(TestApp app, GameKind g) async {
    await app.tapLabel(g.zh, ms: 1600);
    await app.settle(800);
    expect(app.location, '/play/${g.name}');
  }

  Offset at(TestApp app, String label) => app.tester.getCenter(find.bySemanticsLabel(label).last);

  Future<void> drag(TestApp app, Offset from, Offset to, {bool cancel = false}) async {
    final g = await app.tester.startGesture(from);
    await app.tester.pump(const Duration(milliseconds: 30));
    for (var i = 1; i <= 8; i++) {
      await g.moveTo(Offset.lerp(from, to, i / 8)!);
      await app.tester.pump(const Duration(milliseconds: 16));
    }
    if (cancel) {
      await g.cancel();
    } else {
      await g.up();
    }
    await app.settle(500);
  }

  testWidgets('time in parent mode is not the child\'s play time', (tester) async {
    final app = await TestApp.start(tester);
    await play(app, const Duration(minutes: 3));
    await app.tapLabel(Strings.parent, ms: 800);
    await app.answerGate();
    expect(app.location, '/parent');
    await play(app, const Duration(minutes: 13));
    expect(app.location, '/parent');
    await app.back();
    expect(app.location, '/');
    await app.settle(2400);
    expect(app.location, '/', reason: 'only three minutes were played');
    expect(played(app), const Duration(minutes: 3));
    await play(app, const Duration(minutes: 12, seconds: 1));
    expect(app.location, '/rest');
    await app.end();
  });

  testWidgets('the time running out does not close the parent gate, and its time is not play time', (tester) async {
    final app = await TestApp.start(tester);
    await play(app, const Duration(minutes: 14, seconds: 50));
    await app.tapLabel(Strings.parent, ms: 800);
    expect(find.byType(ParentGatePage), findsOneWidget);
    await play(app, const Duration(minutes: 2));
    expect(find.byType(ParentGatePage), findsOneWidget, reason: 'a parent is answering');
    expect(app.game.restSince, isNull);
    await app.tapLabel(Strings.cancel, ms: 1000);
    await app.settle(2400);
    expect(app.location, '/');
    await play(app, const Duration(seconds: 11));
    expect(app.location, '/rest');
    await app.end();
  });

  testWidgets('the background is not play time, a rest never starts there, ten minutes away is a new sitting', (tester) async {
    final app = await TestApp.start(tester);
    await play(app, const Duration(minutes: 12));
    await app.hide();
    await play(app, const Duration(minutes: 5));
    await app.show();
    await app.settle(2400);
    expect(app.location, '/');
    expect(played(app), const Duration(minutes: 12), reason: 'a phone call is not play time');

    await play(app, const Duration(minutes: 2));
    await app.hide();
    await play(app, const Duration(minutes: 30));
    expect(app.game.restSince, isNull);
    expect(app.location, '/');
    await app.show();
    await app.settle(2400);
    expect(app.location, '/');
    expect(played(app), Duration.zero);
    await play(app, const Duration(minutes: 14));
    expect(app.location, '/');
    await play(app, const Duration(minutes: 1, seconds: 1));
    expect(app.location, '/rest');
    await app.end();
  });

  testWidgets('closing the app and opening it again soon goes on with the sitting', (tester) async {
    final t = DateTime(2026, 11, 6, 10);
    var app = await TestApp.start(tester, now: t);
    await play(app, const Duration(minutes: 9));
    await app.hide();
    final saved = Game.fromJson(app.store.saved);
    expect(saved.sitting!.played, const Duration(minutes: 9));
    expect(saved.sitting!.seen, t.add(const Duration(minutes: 9)));
    await app.show();
    await app.end();

    app = await TestApp.start(tester, game: saved, now: t.add(const Duration(minutes: 14)));
    expect(played(app), const Duration(minutes: 9));
    await play(app, const Duration(minutes: 5, seconds: 50));
    expect(app.location, '/');
    await play(app, const Duration(seconds: 12));
    expect(app.location, '/rest');
    await app.end();

    app = await TestApp.start(tester, game: saved, now: t.add(const Duration(minutes: 19)));
    expect(played(app), Duration.zero, reason: 'ten minutes away: a new sitting');
    await app.end();
  });

  testWidgets('a phone clock moved back gives no extra play time and does not end a rest early', (tester) async {
    final app = await TestApp.start(tester);
    await play(app, const Duration(minutes: 14));
    await play(app, const Duration(hours: -1));
    expect(played(app), const Duration(minutes: 14));
    await play(app, const Duration(minutes: 1, seconds: 1));
    expect(app.location, '/rest');
    await play(app, const Duration(hours: -2));
    expect(app.location, '/rest');
    expect(app.game.restSince, app.now);
    await play(app, const Duration(minutes: 59));
    expect(app.location, '/rest');
    await play(app, const Duration(minutes: 2));
    expect(app.location, '/');
    await app.end();
  });

  testWidgets('time up in the middle of a round: that round and its 「為什麼」 first, at most two minutes', (tester) async {
    final app = await TestApp.start(tester);
    await open(app, GameKind.odd);
    await play(app, const Duration(minutes: 15, seconds: 1));
    expect(app.location, '/play/odd', reason: 'the round being played is finished');
    final odd = round(app) as OddRound;
    await app.tapLabel(odd.odd.zh, ms: 800);
    expect(app.voice.said.last, contains(odd.why));
    await app.settle(2400);
    await app.settle(2400);
    expect(app.location, '/rest', reason: 'not the next round');

    // A round nobody plays: the rest two minutes later.
    app.change((g) => g.playOn());
    app.container.read(sittingProvider).restart();
    app.go('/');
    await app.settle(2400);
    expect(app.location, '/');
    await open(app, GameKind.odd);
    await play(app, const Duration(minutes: 15, seconds: 1));
    expect(app.location, '/play/odd');
    await play(app, const Duration(minutes: 1, seconds: 50));
    expect(app.location, '/play/odd');
    await play(app, const Duration(seconds: 10));
    expect(app.location, '/rest');
    await app.end();
  });

  testWidgets('the system back key goes where the screen\'s own button goes; on the map and in the rest it does nothing', (tester) async {
    final closed = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.pop') closed.add(call.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    final app = await TestApp.start(tester);
    await app.back();
    expect(app.location, '/');
    expect(closed, isEmpty, reason: 'the park is home: the app stays open');

    await open(app, GameKind.odd);
    await app.back();
    expect(app.location, '/', reason: 'as 回樂園');
    await app.tapLabel(Strings.book, ms: 800);
    await app.back();
    expect(app.location, '/');

    await app.tapLabel(Strings.parent, ms: 800);
    await app.back();
    await app.settle(1000);
    expect(find.byType(ParentGatePage), findsNothing, reason: 'as 取消');
    await app.tapLabel(Strings.parent, ms: 800);
    await app.answerGate();
    expect(app.location, '/parent');
    await app.back();
    expect(app.location, '/');

    await play(app, const Duration(minutes: 15, seconds: 1));
    expect(app.location, '/rest');
    await app.back();
    expect(app.location, '/rest');
    expect(closed, isEmpty);
    await app.end();
  });

  testWidgets('leaving a game stops 阿布\'s line, never the next screen\'s first one', (tester) async {
    final app = await TestApp.start(tester);
    await open(app, GameKind.odd);
    expect(app.voice.log.last, Strings.ask[GameKind.odd]);
    await tester.tap(find.bySemanticsLabel(Strings.home).first);
    await app.settle(800);
    expect(app.location, '/');
    expect(app.voice.log.last, '(stop)', reason: '阿布 is not heard over the park');

    // The rest comes during a round nobody plays: the game going away does
    // not cut off the rest's line.
    await open(app, GameKind.odd);
    await play(app, const Duration(minutes: 17, seconds: 1));
    expect(app.location, '/rest');
    await app.settle(1200);
    expect(app.voice.log.last, startsWith(Strings.restTitle));
    await app.end();
  });

  testWidgets('是誰的 at 大: nobody glows for the spare thing, and it cannot talk over 阿布', (tester) async {
    final app = await TestApp.start(tester, game: const Game(settings: Settings(level: Level.big)));
    await open(app, GameKind.owner);
    final owner = round(app) as OwnerRound;
    final spare = owner.things.firstWhere((t) => !owner.people.any((o) => o.wants == t));
    final name = ownerThings[spare]!.zh;
    for (var i = 0; i < 2; i++) {
      await drag(app, at(app, name), at(app, owner.people[i].zh));
    }
    expect(app.voice.said.last, Strings.nobodys(name));
    // Picked up again: nobody glows (the first person used to).
    final g = await tester.startGesture(at(app, name));
    await app.settle(300);
    expect(tester.widgetList<GlowRing>(find.byType(GlowRing)).where((r) => r.glow), isEmpty);
    await g.up();
    await app.settle(500);

    for (final o in owner.people) {
      await drag(app, at(app, ownerThings[o.wants]!.zh), at(app, o.zh));
    }
    final done = app.voice.said.last;
    expect(done, contains(owner.people.last.why));
    await drag(app, at(app, name), at(app, owner.people.first.zh));
    expect(app.voice.said.last, done, reason: '阿布 is still explaining');
    await app.end();
  });

  testWidgets('a touch taken away in the middle of a drag drops nothing', (tester) async {
    final app = await TestApp.start(tester);
    await open(app, GameKind.sort);
    final sort = round(app) as SortRound;
    final t = sort.things.first;
    final name = sortThings[t.id]!.zh;
    final home = at(app, name);
    await drag(app, home, at(app, sort.scene.place(t.place).zh), cancel: true);
    await app.settle(400);
    expect(app.voice.said.last, name, reason: 'only its name, said when it was picked up');
    expect(app.sounds.played, isNot(contains('drop')));
    expect(at(app, name), home, reason: 'back where it was');
    await drag(app, home, at(app, sort.scene.place(t.place).zh));
    expect(app.voice.said.last, t.why);
    await tester.tap(find.bySemanticsLabel(Strings.home).first);
    await app.settle(800);

    await open(app, GameKind.pairs);
    final pairs = round(app) as PairsRound;
    final p = pairs.left.first;
    await drag(app, at(app, pairThings[p.a]!.zh), at(app, pairThings[p.b]!.zh), cancel: true);
    expect(app.sounds.played, isNot(contains('snap')));
    await drag(app, at(app, pairThings[p.a]!.zh), at(app, pairThings[p.b]!.zh));
    expect(app.sounds.played, contains('snap'));
    await app.end();
  });

  testWidgets('in 大自然 a monkey dropped on the top of the tree goes on the tree, not in the sky', (tester) async {
    // Every 大自然 round at 大 has the sky and the tree.
    final app = await TestApp.start(tester, game: const Game(settings: Settings(level: Level.big)));
    for (var i = 0; i < 30; i++) {
      await open(app, GameKind.sort);
      final sort = round(app) as SortRound;
      final climber = sort.things.where((t) => t.place == 'tree').firstOrNull;
      if (sort.scene.id != 'nature' || climber == null) {
        await tester.tap(find.bySemanticsLabel(Strings.home).first);
        await app.settle(800);
        continue;
      }
      final tree = tester.getRect(find.bySemanticsLabel('大樹').last);
      // The top of the tree, well inside the old sky's area.
      await drag(app, at(app, sortThings[climber.id]!.zh), Offset(tree.center.dx, tree.top + tree.height * 0.15));
      expect(app.voice.said.last, climber.why);
      await app.end();
      return;
    }
    fail('no 大自然 round with a climber');
  });

  testWidgets('a parent cannot turn off every game', (tester) async {
    final app = await TestApp.start(tester);
    await app.tapLabel(Strings.parent, ms: 800);
    await app.answerGate();
    for (final g in GameKind.values) {
      final key = find.byKey(ValueKey('game-${g.name}'));
      await tester.scrollUntilVisible(key, 200);
      await tester.tap(key);
      await app.settle(200);
    }
    final s = app.game.settings;
    expect(GameKind.values.where(s.playable), [GameKind.next], reason: 'the last one stays on');
    expect(find.text(Strings.lastGame), findsOneWidget);
    // To 小小 with only 小偵探 on: a game for 小小 comes back.
    app.change((g) => g.copyWith(settings: const Settings(off: {GameKind.sort, GameKind.owner, GameKind.pairs, GameKind.odd, GameKind.next})));
    await app.settle();
    await tester.scrollUntilVisible(find.byKey(const ValueKey('level-small')), -200);
    await tester.tap(find.byKey(const ValueKey('level-small')));
    await app.settle();
    expect(GameKind.values.where(app.game.settings.playable), isNotEmpty);
    await app.end();
  });

  testWidgets('parent mode and the gate close when the app goes to the background or after five quiet minutes', (tester) async {
    final app = await TestApp.start(tester);
    await app.tapLabel(Strings.parent, ms: 800);
    await app.hide();
    await app.show();
    await app.settle(1000);
    expect(find.byType(ParentGatePage), findsNothing);

    await app.tapLabel(Strings.parent, ms: 800);
    await app.answerGate();
    expect(app.location, '/parent');
    await app.hide();
    await app.show();
    expect(app.location, '/');
    app.go('/parent');
    await app.settle();
    expect(app.location, '/', reason: 'the pass is used up: the gate again');

    await app.tapLabel(Strings.parent, ms: 800);
    await app.answerGate();
    expect(app.location, '/parent');
    await tester.pump(const Duration(minutes: 4));
    await tester.tap(find.byKey(const ValueKey('level-big')));
    await tester.pump(const Duration(minutes: 4));
    expect(app.location, '/parent', reason: 'a touch keeps it open');
    await tester.pump(const Duration(minutes: 1, seconds: 1));
    await app.settle();
    expect(app.location, '/');

    await app.tapLabel(Strings.parent, ms: 800);
    await tester.pump(const Duration(minutes: 5, seconds: 1));
    await app.settle(1000);
    expect(find.byType(ParentGatePage), findsNothing);
    await app.end();
  });

  testWidgets('the gate locks for one minute, then five, then fifteen; closing the app does not open it', (tester) async {
    final t = DateTime(2026, 11, 6, 10);
    var app = await TestApp.start(tester, now: t);
    Future<void> miss(int times) async {
      for (var i = 0; i < times; i++) {
        await app.answerGate(right: false);
      }
    }

    await app.tapLabel(Strings.parent, ms: 800);
    await miss(3);
    expect(find.text(Strings.gateWait(const Duration(minutes: 1))), findsOneWidget);
    app.now = t.add(const Duration(minutes: 1, seconds: 1));
    await app.settle(1200);
    await miss(3);
    expect(find.text(Strings.gateWait(const Duration(minutes: 5))), findsOneWidget);

    final saved = Game.fromJson(app.store.saved);
    await app.end();
    app = await TestApp.start(tester, game: saved, now: t.add(const Duration(minutes: 3)));
    await app.tapLabel(Strings.parent, ms: 800);
    expect(find.textContaining('加'), findsNothing);
    expect(find.text(Strings.gateWait(const Duration(minutes: 3, seconds: 1))), findsOneWidget);
    app.now = t.add(const Duration(minutes: 7, seconds: 2));
    await app.settle(1200);
    await miss(3);
    expect(find.text(Strings.gateWait(const Duration(minutes: 15))), findsOneWidget);

    app.now = app.now.subtract(const Duration(days: 1));
    await app.settle(1200);
    expect(find.text(Strings.gateWait(const Duration(minutes: 15))), findsOneWidget);
    app.now = app.now.add(const Duration(minutes: 15, seconds: 1));
    await app.settle(1200);
    await app.answerGate();
    expect(app.location, '/parent');
    expect(app.game.gate.locks, 0);
    await app.end();
  });
}
