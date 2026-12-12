// 진행도·설정·골드·하트·아이템 저장 (bloom_wave save_store 에서 게임과 상관없는 부분만 옮겨 옴, 2026-12-12).
// 키 하나에 JSON 한 덩어리로 둔다 (shared_preferences, 테스트는 메모리). 키 이름은 앱이 정한다.
// schema 필드는 업데이트 때 마이그레이션을 위해 꼭 유지한다.
//  - schema 1 (2026-12-12): stage(다음 스테이지), noAds, gold, settings, lives, items, orders, extra(앱 전용)
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../economy/items.dart';
import '../economy/lives.dart';

const metaSchema = 1;

/// 지급한 주문 id 를 몇 개까지 기억하나
const maxOrders = 100;

class Settings {
  const Settings({this.sound = true, this.vibration = true, this.lang = 'ko'});
  final bool sound;
  final bool vibration;

  /// 'ko' | 'en'
  final String lang;

  Settings copyWith({bool? sound, bool? vibration, String? lang}) => Settings(
    sound: sound ?? this.sound,
    vibration: vibration ?? this.vibration,
    lang: lang ?? this.lang,
  );

  Map<String, dynamic> toJson() => {
    'sound': sound,
    'vibration': vibration,
    'lang': lang,
  };
}

class MetaData {
  MetaData({
    this.stage = 1,
    this.noAds = false,
    this.gold = 0,
    this.settings = const Settings(),
    Lives? lives,
    Map<String, int>? items,
    List<String>? orders,
    Map<String, dynamic>? extra,
  }) : lives = lives ?? Lives(),
       items = items ?? <String, int>{},
       orders = orders ?? <String>[],
       extra = extra ?? <String, dynamic>{};

  /// 다음에 할 스테이지 번호 (1부터, 끝이 없다)
  int stage;

  /// 광고 제거 구매 여부 (스토어 복원으로도 다시 켜진다)
  bool noAds;

  int gold;
  Settings settings;
  final Lives lives;

  /// 아이템 id → 남은 개수
  final Map<String, int> items;

  /// 골드를 지급한 결제 주문 id (오래된 것부터, 최대 [maxOrders]개)
  final List<String> orders;

  /// 앱 전용 값 (JSON 으로 바꿀 수 있는 것만)
  final Map<String, dynamic> extra;

  int itemCount(String id) => items[id] ?? 0;

  Map<String, dynamic> toJson() => {
    'schema': metaSchema,
    'stage': stage,
    'noAds': noAds,
    'gold': gold,
    'settings': settings.toJson(),
    'lives': lives.toJson(),
    'items': items,
    'orders': orders,
    'extra': extra,
  };
}

/// 어떤 값이 들어와도 유효한 MetaData 로 만든다 (깨진 저장, 옛 스키마 대비).
/// 처음이면 아이템을 [ItemDef.startCount]개씩 준다
MetaData migrateMeta(
  Object? raw, {
  String lang = 'ko',
  List<ItemDef> itemDefs = const [],
}) {
  final d = MetaData(
    settings: Settings(lang: lang),
    items: {for (final i in itemDefs) i.id: i.startCount},
  );
  if (raw is! Map) return d;
  final s = raw['settings'];
  if (s is Map) {
    final l = s['lang'];
    d.settings = Settings(
      sound: s['sound'] is bool ? s['sound'] as bool : true,
      vibration: s['vibration'] is bool ? s['vibration'] as bool : true,
      lang: l == 'ko' || l == 'en' ? l as String : lang,
    );
  }
  final st = raw['stage'];
  if (st is num && st >= 1) d.stage = st.floor();
  d.noAds = raw['noAds'] == true;
  final g = raw['gold'];
  if (g is num && g >= 0) d.gold = g.floor();
  final lv = Lives.fromJson(raw['lives']);
  d.lives
    ..count = lv.count
    ..anchorMs = lv.anchorMs
    ..adDay = lv.adDay;
  final it = raw['items'];
  if (it is Map) {
    it.forEach((k, v) {
      if (v is num && v >= 0) d.items['$k'] = v.floor();
    });
  }
  final orders = raw['orders'];
  if (orders is List) {
    d.orders.addAll(orders.whereType<String>());
    if (d.orders.length > maxOrders) {
      d.orders.removeRange(0, d.orders.length - maxOrders);
    }
  }
  final extra = raw['extra'];
  if (extra is Map) {
    extra.forEach((k, v) => d.extra['$k'] = v);
  }
  return d;
}

abstract interface class KeyValueStore {
  Future<String?> get(String key);
  Future<void> set(String key, String value);
}

class PrefsStore implements KeyValueStore {
  @override
  Future<String?> get(String key) async =>
      (await SharedPreferences.getInstance()).getString(key);
  @override
  Future<void> set(String key, String value) async =>
      (await SharedPreferences.getInstance()).setString(key, value);
}

class MemoryStore implements KeyValueStore {
  MemoryStore([Map<String, String>? init]) : map = {...?init};
  final Map<String, String> map;
  @override
  Future<String?> get(String key) async => map[key];
  @override
  Future<void> set(String key, String value) async => map[key] = value;
}

class MetaStore {
  MetaStore(this._kv, {required this.key, this.itemDefs = const []});
  final KeyValueStore _kv;

  /// 저장 키 (앱마다 다르게)
  final String key;
  final List<ItemDef> itemDefs;
  MetaData data = MetaData();

  Future<MetaData> load({String lang = 'ko'}) async {
    try {
      final raw = await _kv.get(key);
      data = migrateMeta(
        raw == null ? null : jsonDecode(raw),
        lang: lang,
        itemDefs: itemDefs,
      );
    } catch (_) {
      data = migrateMeta(null, lang: lang, itemDefs: itemDefs);
    }
    return data;
  }

  Future<void> save() async {
    try {
      await _kv.set(key, jsonEncode(data.toJson()));
    } catch (_) {
      // 저장 실패는 다음 저장 때 다시 시도
    }
  }

  /// 스테이지 [stage]를 완성: 다음 스테이지를 열고 골드를 더한다.
  /// 이미 지난 스테이지면 골드는 주지 않는다. 실제로 더한 골드를 돌려준다
  Future<int> recordClear(int stage, {int gold = 0}) async {
    final first = stage >= data.stage;
    final added = first ? gold : 0;
    data.gold += added;
    if (first) data.stage = stage + 1;
    await save();
    return added;
  }

  /// 골드 구매 지급. 이미 지급한 주문이면 0 (같은 결제가 다시 와도 한 번만). 지급한 골드를 돌려준다
  Future<int> grantPurchasedGold(String orderId, int gold) async {
    if (data.orders.contains(orderId)) return 0;
    data.gold += gold;
    data.orders.add(orderId);
    if (data.orders.length > maxOrders) data.orders.removeAt(0);
    await save();
    return gold;
  }

  /// 아이템 1개 사용. 없으면 false
  Future<bool> useItem(String id) async {
    if (data.itemCount(id) <= 0) return false;
    data.items[id] = data.itemCount(id) - 1;
    await save();
    return true;
  }

  /// 골드로 아이템 묶음 사기. 골드가 모자라면 false
  Future<bool> buyItem(ItemDef def) async {
    if (data.gold < def.price) return false;
    data.gold -= def.price;
    data.items[def.id] = data.itemCount(def.id) + def.pack;
    await save();
    return true;
  }

  /// 스테이지 시작: 하트 1개 쓰기 (바로 반영, 저장은 뒤에서). 없으면 false
  bool spendLife(DateTime now) {
    if (!data.lives.spend(now)) return false;
    save();
    return true;
  }

  /// 스테이지 완성: 시작할 때 쓴 하트를 돌려받는다
  Future<void> refundLife(DateTime now) async {
    data.lives.refund(now);
    await save();
  }

  /// 골드로 하트 가득 채우기. 이미 가득이거나 골드가 모자라면 false
  Future<bool> refillLivesWithGold(DateTime now) async {
    data.lives.settle(now);
    if (data.lives.full || data.gold < refillGoldCost) return false;
    data.gold -= refillGoldCost;
    data.lives.fill();
    await save();
    return true;
  }

  /// 광고를 끝까지 본 뒤: 하트 [adLifeGain]개 + 오늘 광고 충전 사용. 오늘 이미 썼거나 가득이면 false
  Future<bool> gainLifeWithAd(DateTime now) async {
    data.lives.settle(now);
    if (!data.lives.adAvailable(now) || data.lives.full) return false;
    data.lives.gain(now, adLifeGain);
    data.lives.adDay = adDayKey(now);
    await save();
    return true;
  }

  Future<void> setNoAds(bool v) async {
    data.noAds = v;
    await save();
  }

  Future<void> updateSettings(Settings s) async {
    data.settings = s;
    await save();
  }
}
