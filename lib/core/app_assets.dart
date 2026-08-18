/// Every bundled asset path in one place so nothing is referenced by a
/// hand-typed string from the widget tree.
class Art {
  Art._();

  static const loadingPortrait = 'assets/ui/loading_portrait.webp';
  static const loadingLandscape = 'assets/ui/loading_landscape.webp';
  static const logo = 'assets/ui/logo.webp';
  static const icon = 'assets/ui/icon.png';

  static const bgFelt = 'assets/art/bg_felt.webp';
  static const bgDeep = 'assets/art/bg_deep.webp';
  static const bgGlow = 'assets/art/bg_glow.webp';

  /// Warm red backdrop used only behind the reels themselves, so the
  /// roulette reads closer to the fruit symbols than the icy bonus screens.
  static const bgDeepRed = 'assets/art/bg_deep_red.webp';

  static const fishermanSide = 'assets/art/fisherman_side.webp';
  static const fishermanFront = 'assets/art/fisherman_front.webp';
  static const fishermanRod = 'assets/art/fisherman_rod.webp';
  static const rod = 'assets/art/rod.webp';

  static const jokerSide = 'assets/art/joker_side.webp';
  static const jokerFront = 'assets/art/joker_front.webp';
  static const zeusSide = 'assets/art/zeus_side.webp';
  static const zeusFront = 'assets/art/zeus_front.webp';

  static const fishGold = 'assets/art/fish_gold_big.webp';
  static const fishIce = 'assets/art/fish_ice.webp';
  static const fishFire = 'assets/art/fish_fire.webp';

  static const wheelDisc = 'assets/art/wheel_disc.webp';
  static const wheelPointer = 'assets/art/wheel_pointer.webp';

  static const badgeGrand = 'assets/symbols/badge_grand.webp';
  static const badgeMajor = 'assets/symbols/badge_major.webp';
  static const badgeMinor = 'assets/symbols/badge_minor.webp';
  static const badgeMini = 'assets/symbols/badge_mini.webp';

  static const gemGold = 'assets/symbols/gem_gold.webp';
  static const gemPurple = 'assets/symbols/gem_purple.webp';
  static const apple = 'assets/symbols/apple.webp';
  static const banana = 'assets/symbols/banana.webp';

  /// Warmed up on the loading screen so the first spin never stutters.
  static const preload = <String>[
    logo,
    bgFelt,
    bgDeep,
    bgDeepRed,
    bgGlow,
    fishermanRod,
    fishermanFront,
    rod,
    zeusFront,
    zeusSide,
    jokerFront,
    jokerSide,
    fishGold,
    fishIce,
    fishFire,
    wheelDisc,
    wheelPointer,
    badgeGrand,
    badgeMajor,
    badgeMinor,
    badgeMini,
  ];
}

class Sfx {
  Sfx._();

  static const click = 'audio/button_click.mp3';
  static const menuOpen = 'audio/menu_open.mp3';
  static const menuClose = 'audio/menu_close.mp3';
  static const victory = 'audio/victory.mp3';
  static const defeat = 'audio/defeat.mp3';
  static const reward = 'audio/reward_collect.mp3';
  static const chest = 'audio/treasure_chest_open.mp3';
  static const cast = 'audio/fishing_cast.mp3';
  static const catchFish = 'audio/fish_catch.mp3';
  static const magic = 'audio/magic_item_use.mp3';

  static const all = <String>[
    click,
    menuOpen,
    menuClose,
    victory,
    defeat,
    reward,
    chest,
    cast,
    catchFish,
    magic,
  ];
}
