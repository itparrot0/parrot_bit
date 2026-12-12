// 화면 문구 (한국어 / 영어). 이 패키지 화면(홈·상점·하트·설정·스테이지 패널)의 문구는 여기,
// 게임 문구는 앱이 [Strings] 에 더해 넘긴다 (같은 키면 앱 쪽이 이긴다). 키를 바꾸면 두 언어를 함께 바꾼다.
// {app} 은 앱 이름으로 바뀐다.

const Map<String, String> metaKo = {
  'ok': '확인',
  'close': '닫기',
  'home': '홈',
  'shop': '상점',
  'settings': '설정',
  'gold': '골드',
  'stage': '스테이지 {n}',
  'startStage': '스테이지 {n} 시작',
  'pause': '일시정지',
  'resume': '계속하기',
  'next': '다음 스테이지',
  'retry': '다시 하기',
  'cleared': '완성!',
  'goldGot': '+{n} 골드',
  'continueWithItem': '아이템으로 이어 하기',
  'quitTitle': '이 판을 그만둘까요?',
  'quitSub': '하트 1개가 줄어요',
  'quitYes': '그만두기',
  'quitNo': '계속하기',
  'exitTitle': '게임을 종료할까요?',
  'exitYes': '종료',
  'exitNo': '취소',
  // 아이템
  'itemBuyTitle': '{name} {n}개',
  'itemBuy': '{price} 골드로 사기',
  'itemBought': '{name} {n}개를 샀어요!',
  'itemNoGold': '골드가 모자라요',
  'itemsShop': '아이템',
  'itemsShopSub': '골드로 아이템을 살 수 있어요',
  'itemOwned': '{n}개 있음',
  // 골드 상점
  'goldShop': '골드 구매',
  'goldShopSub': '구매한 골드는 바로 들어와요',
  'goldUnit': '골드',
  'goldBonus': '+{n}% 보너스',
  'goldBonusAmount': '기본 {base} + 보너스 {bonus}',
  'buy': '구매',
  'goldBought': '{n} 골드를 받았어요!',
  'purchasePending': '결제가 진행 중이에요.\n끝나면 골드가 들어와요',
  'purchaseCanceled': '결제를 취소했어요',
  'purchaseFailed': '결제를 완료하지 못했어요',
  'purchaseDone': '광고가 제거되었어요',
  'removeAds': '광고 제거',
  'removeAdsOwned': '광고 제거됨',
  'restorePurchases': '구매 복원',
  // 하트
  'lives': '하트',
  'livesFull': '가득',
  'livesNext': '{t} 뒤 +1',
  'livesEmptyTitle': '하트가 없어요',
  'livesInfo':
      '스테이지를 시작하면 하트 1개를 써요.\n완성하면 돌려받고, 20분마다 1개씩 차요. (최대 5개)',
  'livesRefillGold': '{n} 골드로 가득 채우기',
  'livesRefillAd': '광고 보고 하트 1개 받기',
  'livesAdLeft': '광고 충전 하루 1번 (아침 6시 초기화)',
  'livesAdUsed': '오늘 광고 충전을 썼어요 · 아침 6시에 다시',
  'livesAdFailed': '광고를 끝까지 봐야 받을 수 있어요',
  'livesAdGained': '하트 1개를 받았어요!',
  'livesFilled': '하트가 가득 찼어요!',
  'livesNoGold': '골드가 모자라요',
  // 설정
  'sound': '사운드',
  'vibration': '진동',
  'language': '언어',
  'privacy': '개인정보처리방침',
  'version': '버전 {v}',
  'adTest': '광고 (테스트)',
  'adClose': '닫기',
  'privacyText':
      '{app} 개인정보처리방침\n\n게임 진행도·골드·설정은 이 기기 안에만 저장되며,\n앱을 삭제하면 함께 지워집니다.\n게임 화면 아래 배너와 스테이지 완성 후 Google AdMob 광고가 표시되며,\nAdMob은 광고 제공을 위해 광고 ID 등 기기 정보를\n수집할 수 있습니다 (Google 개인정보처리방침 적용).\n광고 제거를 구매하면 광고가 표시되지 않습니다.\n계정·분석 기능은 없습니다.',
};

const Map<String, String> metaEn = {
  'ok': 'OK',
  'close': 'Close',
  'home': 'Home',
  'shop': 'Shop',
  'settings': 'Settings',
  'gold': 'Gold',
  'stage': 'Stage {n}',
  'startStage': 'Start Stage {n}',
  'pause': 'Paused',
  'resume': 'Resume',
  'next': 'Next Stage',
  'retry': 'Try Again',
  'cleared': 'Complete!',
  'goldGot': '+{n} Gold',
  'continueWithItem': 'Continue with an item',
  'quitTitle': 'Leave this stage?',
  'quitSub': 'You will lose 1 heart',
  'quitYes': 'Leave',
  'quitNo': 'Keep playing',
  'exitTitle': 'Quit the game?',
  'exitYes': 'Quit',
  'exitNo': 'Cancel',
  'itemBuyTitle': '{n} × {name}',
  'itemBuy': 'Buy for {price} gold',
  'itemBought': 'You got {n} × {name}!',
  'itemNoGold': 'Not enough gold',
  'itemsShop': 'Items',
  'itemsShopSub': 'Buy items with gold',
  'itemOwned': '{n} owned',
  'goldShop': 'Buy Gold',
  'goldShopSub': 'Gold arrives right away',
  'goldUnit': 'Gold',
  'goldBonus': '+{n}% bonus',
  'goldBonusAmount': '{base} + {bonus} bonus',
  'buy': 'Buy',
  'goldBought': 'You got {n} gold!',
  'purchasePending': 'Your payment is pending.\nGold arrives when it completes',
  'purchaseCanceled': 'Purchase canceled',
  'purchaseFailed': "The purchase didn't go through",
  'purchaseDone': 'Ads have been removed',
  'removeAds': 'Remove Ads',
  'removeAdsOwned': 'Ads removed',
  'restorePurchases': 'Restore purchases',
  'lives': 'Hearts',
  'livesFull': 'Full',
  'livesNext': '+1 in {t}',
  'livesEmptyTitle': 'Out of hearts',
  'livesInfo':
      'Starting a stage uses 1 heart.\nYou get it back when you complete it, and 1 refills every 20 minutes. (Max 5)',
  'livesRefillGold': 'Refill for {n} gold',
  'livesRefillAd': 'Watch an ad for 1 heart',
  'livesAdLeft': 'Once a day (resets at 6 AM)',
  'livesAdUsed': 'Used for today · back at 6 AM',
  'livesAdFailed': 'Watch the whole ad to get it',
  'livesAdGained': 'You got 1 heart!',
  'livesFilled': 'Hearts refilled!',
  'livesNoGold': 'Not enough gold',
  'sound': 'Sound',
  'vibration': 'Vibration',
  'language': 'Language',
  'privacy': 'Privacy Policy',
  'version': 'Version {v}',
  'adTest': 'Ad (test)',
  'adClose': 'Close',
  'privacyText':
      "{app} Privacy Policy\n\nYour progress, gold and settings are stored only on this device\nand are removed when you uninstall the app.\nGoogle AdMob ads are shown as a banner during play\nand after a stage is complete.\nAdMob may collect device data such as the advertising ID\nto serve ads (Google's Privacy Policy applies).\nBuying Remove Ads turns ads off.\nThere are no accounts or analytics.",
};

class Strings {
  const Strings(
    this.lang, {
    this.appName = '',
    this.ko = const {},
    this.en = const {},
  });
  final String lang;
  final String appName;

  /// 앱 문구
  final Map<String, String> ko, en;

  String? _get(String key) => lang == 'ko'
      ? (ko[key] ?? metaKo[key])
      : (en[key] ?? metaEn[key]);

  bool has(String key) => _get(key) != null;

  String t(String key, [Map<String, Object> vars = const {}]) {
    var s = (_get(key) ?? key).replaceAll('{app}', appName);
    vars.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    return s;
  }
}
