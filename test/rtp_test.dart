import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:winter_treasure_quest/game/fishing_engine.dart';
import 'package:winter_treasure_quest/game/slot_engine.dart';
import 'package:winter_treasure_quest/game/wheel_engine.dart';

/// Monte-Carlo model of the full game so the payout maths can be tuned without
/// touching the UI. Bonus features are scored by expected value rather than
/// being played out, which converges far faster than simulating a player.
void main() {
  test('RTP breakdown stays inside the target band', () {
    const spins = 400000;
    const bet = 1000;
    final engine = SlotEngine(random: Random(20260818));

    var lineCoins = 0.0;
    var scatterCoins = 0.0;
    var fishingEv = 0.0;
    var wheelEv = 0.0;
    var hits = 0;
    var fishTriggers = 0;
    var wheelTriggers = 0;
    var zeus = 0;
    final scatterHistogram = <int, int>{};

    final wheelCoinEv = _wheelCoinExpectation();

    for (var i = 0; i < spins; i++) {
      final r = engine.spin(totalBet: bet);
      lineCoins += r.lineCoins;
      scatterCoins += r.scatterCoins;
      if (r.hasWin) hits++;
      if (r.zeusStruck) zeus++;

      if (r.fishScatters >= 3) {
        fishTriggers++;
        scatterHistogram[r.fishScatters] =
            (scatterHistogram[r.fishScatters] ?? 0) + 1;
        final stake = bet * FishingEngine.stakeMultiplierFor(r.fishScatters);
        fishingEv += stake *
            FishingEngine.castsPerBonus *
            (1 - FishingEngine.houseEdge);
      }
      if (r.wheelScatters >= 3) {
        wheelTriggers++;
        wheelEv +=
            WheelEngine.spinsFor(r.wheelScatters) * wheelCoinEv * bet;
      }
    }

    final wagered = spins * bet.toDouble();
    final linePct = lineCoins / wagered * 100;
    final scatterPct = scatterCoins / wagered * 100;
    final fishingPct = fishingEv / wagered * 100;
    final wheelPct = wheelEv / wagered * 100;
    final jackpotPct = JackpotInfo.all
            .fold<double>(0, (a, j) => a + j.contribution) *
        100;
    final total = linePct + scatterPct + fishingPct + wheelPct + jackpotPct;

    // ignore: avoid_print
    print('''
--- Winter Treasure Quest maths ---
spins simulated      : $spins
line wins            : ${linePct.toStringAsFixed(2)} %
scatter pays         : ${scatterPct.toStringAsFixed(2)} %
ice fishing bonus    : ${fishingPct.toStringAsFixed(2)} %
treasure wheel coins : ${wheelPct.toStringAsFixed(2)} %
jackpot funding      : ${jackpotPct.toStringAsFixed(2)} %
TOTAL RTP            : ${total.toStringAsFixed(2)} %
hit frequency        : ${(hits / spins * 100).toStringAsFixed(2)} %
zeus strikes         : ${(zeus / spins * 100).toStringAsFixed(2)} %
fishing trigger      : 1 in ${(spins / max(1, fishTriggers)).toStringAsFixed(0)}
wheel trigger        : 1 in ${(spins / max(1, wheelTriggers)).toStringAsFixed(0)}
fish scatter split   : $scatterHistogram
wheel coin EV        : ${wheelCoinEv.toStringAsFixed(3)} x bet per spin
''');

    expect(total, greaterThan(93.0));
    expect(total, lessThan(96.0));
    expect(hits / spins, greaterThan(0.22));
    expect(hits / spins, lessThan(0.32));
    // Bonus entries have to be frequent enough to be the headline feature.
    expect(spins / fishTriggers, lessThan(240));
    expect(spins / wheelTriggers, lessThan(400));
  });
}

double _wheelCoinExpectation() {
  final total = WheelEngine.sectors.fold<double>(0, (a, s) => a + s.weight);
  var ev = 0.0;
  for (final s in WheelEngine.sectors) {
    if (s.coinMultiplier != null) {
      ev += (s.weight / total) * s.coinMultiplier!;
    }
  }
  return ev;
}
