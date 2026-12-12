import 'dart:convert';

/// 입력 화면 한 줄의 항목 구성 — 사용자가 더하고, 빼고, 순서를 바꾼 것.
///
/// **기록이 아니라 화면 구성이다.** 여기서 항목을 빼도 지난 기록에 남긴 값은
/// 그대로다 — 기록은 항목 id를 따로 갖고 있고, id만으로 항목을 되찾을 수 있다
/// (`MoodTag.tryParseCustom`, `RestFeeling.tryParse`).
final class PaletteSlot {
  PaletteSlot({
    List<String> custom = const [],
    Set<String> hidden = const {},
    List<String>? order,
  }) : custom = List.unmodifiable(custom),
       hidden = Set.unmodifiable(hidden),
       order = order == null ? null : List.unmodifiable(order);

  static final PaletteSlot empty = PaletteSlot();

  /// 사용자가 더한 항목의 id (더한 순서).
  final List<String> custom;

  /// 사용자가 뺀 기본 항목의 id.
  final Set<String> hidden;

  /// 사용자가 직접 정한 순서. 정한 적이 없으면 null — 화면이 기본 순서를 쓴다.
  final List<String>? order;

  /// 지금 보여 줄 항목. [defaults]에서 뺀 것을 빼고 더한 것을 붙인 뒤, 직접 정한
  /// 순서가 있으면 그 순서로 놓는다. 순서에 없는 항목(나중에 더한 것)은 뒤에 온다.
  ///
  /// 순서를 정한 적이 없으면 [fallbackOrder]로 놓는다(예: 최근에 쓴 순).
  List<String> visible(
    List<String> defaults, {
    List<String> Function(List<String> ids)? fallbackOrder,
  }) {
    final ids = [
      for (final id in defaults)
        if (!hidden.contains(id)) id,
      for (final id in custom)
        if (!defaults.contains(id)) id,
    ];
    final order = this.order;
    if (order == null) {
      return fallbackOrder == null ? ids : fallbackOrder(ids);
    }
    final ordered = [
      for (final id in order)
        if (ids.contains(id)) id,
    ];
    return [
      ...ordered,
      for (final id in ids)
        if (!ordered.contains(id)) id,
    ];
  }

  /// [id]를 보이게 한다. 뺐던 기본 항목이면 되살리고, 아니면 새로 더한다.
  PaletteSlot add(String id, {required bool isDefault}) => PaletteSlot(
    custom: isDefault || custom.contains(id) ? custom : [...custom, id],
    hidden: {...hidden}..remove(id),
    order: order == null || order!.contains(id) ? order : [...order!, id],
  );

  /// [id]를 보이지 않게 한다. 기본 항목은 숨기고, 더한 항목은 목록에서 뺀다.
  PaletteSlot remove(String id, {required bool isDefault}) => PaletteSlot(
    custom: [...custom]..remove(id),
    hidden: isDefault ? {...hidden, id} : hidden,
    order: order == null ? null : ([...order!]..remove(id)),
  );

  PaletteSlot withOrder(List<String> ids) =>
      PaletteSlot(custom: custom, hidden: hidden, order: ids);

  Map<String, Object?> toJson() => {
    if (custom.isNotEmpty) 'custom': custom,
    if (hidden.isNotEmpty) 'hidden': hidden.toList(),
    'order': ?order,
  };

  static PaletteSlot fromJson(Object? json) {
    if (json is! Map) {
      return empty;
    }
    final order = json['order'];
    return PaletteSlot(
      custom: _strings(json['custom']),
      hidden: _strings(json['hidden']).toSet(),
      order: order is List ? _strings(order) : null,
    );
  }

  static List<String> _strings(Object? json) =>
      json is List ? json.whereType<String>().toList() : const [];
}

/// 입력 화면의 항목 구성 전체. 줄마다 [PaletteSlot] 하나.
///
/// 줄의 키: 개운함은 [restedKey], 태그는 `MoodGroup.name`.
final class EntryPalette {
  EntryPalette([Map<String, PaletteSlot> slots = const {}])
    : _slots = Map.unmodifiable(slots);

  static final EntryPalette empty = EntryPalette();

  /// "일어났을 때"(개운함) 줄의 키.
  static const String restedKey = 'rested';

  final Map<String, PaletteSlot> _slots;

  PaletteSlot slot(String key) => _slots[key] ?? PaletteSlot.empty;

  EntryPalette withSlot(String key, PaletteSlot slot) =>
      EntryPalette({..._slots, key: slot});

  Map<String, Object?> toJson() => {
    for (final MapEntry(:key, :value) in _slots.entries) key: value.toJson(),
  };

  /// [toJson]의 반대. 줄 하나를 읽을 수 없으면 그 줄만 기본 구성이 된다.
  static EntryPalette fromJson(Object? json) => json is! Map
      ? empty
      : EntryPalette({
          for (final MapEntry(:key, :value) in json.entries)
            if (key is String) key: PaletteSlot.fromJson(value),
        });

  String encode() => jsonEncode(toJson());

  /// 읽을 수 없는 값(손상·이전 버전)이면 기본 구성으로 돌아간다 — 화면 구성이
  /// 깨졌다고 기록 화면을 못 열게 하지 않는다.
  static EntryPalette decode(String? raw) {
    if (raw == null) {
      return empty;
    }
    try {
      return fromJson(jsonDecode(raw));
    } on FormatException {
      return empty;
    }
  }
}
