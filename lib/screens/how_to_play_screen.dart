import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/app_text.dart';
import '../core/palette.dart';
import '../game/fishing_engine.dart';
import '../game/paylines.dart';
import '../game/symbols.dart';
import '../widgets/frost_panel.dart';
import '../widgets/game_button.dart';
import '../widgets/snowfall.dart';

/// Swipeable onboarding shown on the first run and from the main menu.
class HowToPlayScreen extends StatefulWidget {
  const HowToPlayScreen({super.key, this.firstRun = false});

  final bool firstRun;

  @override
  State<HowToPlayScreen> createState() => _HowToPlayScreenState();
}

class _HowToPlayScreenState extends State<HowToPlayScreen> {
  final PageController _pages = PageController();
  int _index = 0;

  late final List<_Slide> _slides = [
    _Slide(
      title: 'SPIN THE FROZEN REELS',
      body: 'Match 3 or more identical symbols from the leftmost reel along any '
          'of the ${Paylines.count} paylines. Bigger bets mean bigger line wins '
          'and faster level progress.',
      art: Symbols.gemBlue.asset,
      artHeight: 130,
    ),
    _Slide(
      title: 'JOKER WILD & ZEUS STRIKE',
      body: 'The Joker lands on the middle three reels and substitutes for any '
          'paying symbol. When a spin misses, Zeus may hurl lightning and turn '
          'random symbols wild for a second chance.',
      art: Art.jokerFront,
      secondaryArt: Art.zeusFront,
      artHeight: 170,
    ),
    _Slide(
      title: 'ICE FISHING BONUS',
      body: '3 or more Golden Fish start ${FishingEngine.castsPerBonus} casts. '
          'A fish takes the bait and your multiplier climbs as it rises. Cash '
          'out before the line snaps - or reel it all the way onto the ice for '
          'the guaranteed maximum.',
      art: Art.fishermanRod,
      artHeight: 180,
    ),
    _Slide(
      title: 'TREASURE WHEEL & JACKPOTS',
      body: '3 or more Wheel symbols send you to the Treasure Wheel for coin '
          'prizes and a shot at the MINI, MINOR, MAJOR and GRAND jackpots, '
          'which grow with every single spin.',
      art: Art.wheelDisc,
      artHeight: 160,
    ),
    _Slide(
      title: 'PLAY ANYWHERE',
      body: 'Winter Treasure Quest works fully offline - no connection needed. '
          'Collect a free chest every 4 hours, level up your angler rank and '
          'claim prizes as you go.\n\nCoins are for fun only and have no real '
          'world value.',
      art: Art.logo,
      artHeight: 150,
    ),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  bool get _last => _index == _slides.length - 1;

  void _next() {
    if (_last) {
      Navigator.of(context).maybePop();
    } else {
      _pages.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.abyss,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(decoration: BoxDecoration(gradient: Palette.skyGradient)),
          const Snowfall(count: 34, opacity: 0.55),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'HOW TO PLAY',
                          style: AppText.title(19, color: Palette.goldLight)
                              .copyWith(letterSpacing: 1.8),
                        ),
                      ),
                      if (!widget.firstRun)
                        RoundIconButton(
                          icon: Icons.close_rounded,
                          size: 38,
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _pages,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemCount: _slides.length,
                    itemBuilder: (context, i) => _SlideView(slide: _slides[i]),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _slides.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _index ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: i == _index
                              ? Palette.gold
                              : Palette.frame.withValues(alpha: 0.9),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
                  child: GameButton(
                    label: _last ? "LET'S PLAY" : 'NEXT',
                    icon: _last ? Icons.play_arrow_rounded : Icons.arrow_forward_rounded,
                    width: double.infinity,
                    height: 54,
                    fontSize: 19,
                    onPressed: _next,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Slide {
  const _Slide({
    required this.title,
    required this.body,
    required this.art,
    required this.artHeight,
    this.secondaryArt,
  });

  final String title;
  final String body;
  final String art;
  final double artHeight;

  /// Optional second character shown side by side with [art], e.g. pairing
  /// the Joker with Zeus on the wilds/lightning slide.
  final String? secondaryArt;
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Center(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  IgnorePointer(
                    child: Container(
                      width: slide.artHeight * 1.9,
                      height: slide.artHeight * 1.9,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            Palette.cyan.withValues(alpha: 0.22),
                            Palette.cyan.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (slide.secondaryArt == null)
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: slide.artHeight * 1.7),
                      child: Image.asset(
                        slide.art,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.medium,
                      ),
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: slide.artHeight * 1.55),
                          child: Image.asset(
                            slide.art,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                        const SizedBox(width: 4),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: slide.artHeight * 1.7),
                          child: Image.asset(
                            slide.secondaryArt!,
                            fit: BoxFit.contain,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            slide.title,
            textAlign: TextAlign.center,
            style: AppText.title(21, color: Palette.frost).copyWith(
              shadows: AppText.glow(Palette.cyan, blur: 14, opacity: 0.45),
            ),
          ),
          const SizedBox(height: 12),
          FrostPanel(
            child: Text(
              slide.body,
              textAlign: TextAlign.center,
              style: AppText.copy(13, color: Palette.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
