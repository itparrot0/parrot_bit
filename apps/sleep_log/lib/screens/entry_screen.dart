import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/format.dart';
import '../data/providers.dart';
import '../domain/domain.dart';
import '../widgets/clock_time_picker.dart';

/// 일별 기록 — 취침·기상 시각과 감정 태그 (docs/screen-flow/sleep_log.md §5).
///
/// - 자정 넘김을 묻지 않는다. "취침은 전날, 기상은 당일"로 해석한다.
/// - 수면시간과 z 단계를 입력 즉시 보여준다.
/// - 수면만, 태그만으로도 저장된다. 둘 다 없으면 저장할 수 없다.
/// - 이미 기록된 날이면 편집 모드로 열리고, 여기서 삭제한다.
/// - 저장하지 않고 나가면 변경 내용을 버릴지 묻는다.
class EntryScreen extends ConsumerStatefulWidget {
  const EntryScreen({required this.date, super.key});

  /// 기록 대상 날짜 (ISO-8601 yyyy-MM-dd). 라우트 경로에서 온다.
  final String date;

  @override
  ConsumerState<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends ConsumerState<EntryScreen> {
  /// 새 기록에서 "수면 시각 넣기"를 누르면 채워지는 값. 지난 기록이 있으면
  /// 가장 최근 기록의 시각을 쓴다 — 보통 매일 비슷한 시각에 잔다.
  static final ClockTime _defaultBedTime = ClockTime(23, 0);
  static final ClockTime _defaultWakeTime = ClockTime(7, 0);

  late final DiaryDate? _date = DiaryDate.tryParseIso(widget.date);

  bool _loading = true;
  DiaryEntry? _saved;

  /// 화면이 열릴 때의 기록들. 태그를 "최근에 쓴 순"으로 놓는 근거다. 한 번만
  /// 읽는다 — 고르는 중에 칩이 움직이면 누르려던 자리에 다른 태그가 온다.
  List<DiaryEntry> _entries = const [];

  /// 항목 구성 (더한·뺀 항목, 순서).
  EntryPalette _palette = EntryPalette.empty;

  /// 켜 둔 편집 방식(빼기·순서 바꾸기)과 그 카테고리. 꺼져 있으면 null.
  ({_Category category, _EditMode mode})? _editing;

  ClockTime? _bedTime;
  ClockTime? _wakeTime;
  Set<MoodTag> _tags = {};
  RestFeeling? _rested;

  /// 새 기록에서 수면을 처음 넣을 때 쓸 시각 (가장 최근 수면 기록).
  SleepSession? _lastSleep;

  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final date = _date;
    if (date == null) {
      setState(() => _loading = false);
      return;
    }
    final repository = ref.read(diaryRepositoryProvider);
    final saved = await repository.find(date);
    final entries = await repository.watchAll().first;
    final palette = await _loadPalette();
    if (!mounted) {
      return;
    }
    setState(() {
      _loading = false;
      _saved = saved;
      _bedTime = saved?.sleep?.bedTime;
      _wakeTime = saved?.sleep?.wakeTime;
      _tags = {...?saved?.tags};
      _rested = saved?.rested;
      _entries = entries;
      _palette = palette;
      _lastSleep = entries.reversed
          .map((entry) => entry.sleep)
          .nonNulls
          .firstOrNull;
    });
  }

  /// 항목 구성을 읽지 못해도 기본 구성으로 기록은 할 수 있어야 한다.
  Future<EntryPalette> _loadPalette() async {
    try {
      return await ref.read(entryPaletteProvider.future);
    } on Object {
      return EntryPalette.empty;
    }
  }

  bool get _hasSleep => _bedTime != null && _wakeTime != null;

  bool get _sleepIsValid =>
      !_hasSleep || SleepSession.isValidRange(_bedTime!, _wakeTime!);

  SleepSession? get _sleep => _hasSleep && _sleepIsValid
      ? SleepSession(bedTime: _bedTime!, wakeTime: _wakeTime!)
      : null;

  DiaryEntry? get _draft {
    final date = _date;
    return date == null
        ? null
        : DiaryEntry(date: date, sleep: _sleep, tags: _tags, rested: _rested);
  }

  bool get _canSave {
    final draft = _draft;
    return draft != null && !draft.isEmpty && _sleepIsValid && !_saving;
  }

  bool get _isDirty {
    final saved = _saved;
    final savedSleep = saved?.sleep;
    return _bedTime != savedSleep?.bedTime ||
        _wakeTime != savedSleep?.wakeTime ||
        _rested != saved?.rested ||
        !_sameTags(_tags, saved?.tags ?? const {});
  }

  static bool _sameTags(Set<MoodTag> a, Set<MoodTag> b) =>
      a.length == b.length && a.containsAll(b);

  @override
  Widget build(BuildContext context) {
    final date = _date;
    final today = ref.watch(todayProvider);

    if (date == null || date.isAfter(today)) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Text(date == null ? '날짜를 읽을 수 없어요.' : '미래 날짜는 기록할 수 없어요.'),
        ),
      );
    }

    return PopScope(
      canPop: _loading || !_isDirty,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          return;
        }
        if (await _confirmDiscard() && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_dateLabel(date)),
          actions: [
            if (_saved != null)
              IconButton(
                onPressed: _saving ? null : _delete,
                icon: const Icon(Icons.delete_outline),
                tooltip: '기록 삭제',
              ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _buildForm(context),
        bottomNavigationBar: _loading
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: FilledButton(
                    onPressed: _canSave ? _save : null,
                    child: const Text('저장'),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    // 끝에 닿아도 화면이 늘어나지 않는다 — 위아래로 움직이기만 한다. 항목을
    // 끌다가 화면이 같이 늘어나면 어디에 놓는지 헷갈린다.
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: ListView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _Dimmable(
            dimmed: _editing != null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SectionTitle('수면'),
                if (_hasSleep)
                  ..._buildSleepInputs(context)
                else
                  _buildAddSleep(),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildCategory(_Category.wake),
          const Divider(height: 32),
          _buildCategory(_Category.mood),
          const Divider(height: 32),
          // 생활은 감정이 아니라 어제 한 일이라 따로 묻는다 (PRD §3-1).
          _buildCategory(_Category.lifestyle),
        ],
      ),
    );
  }

  // ── 카테고리(일어났을 때 · 지금 상태 · 어제 하루)와 항목 편집 ──────────────

  /// 카테고리 하나 — 제목 줄의 +·−·= 버튼과 항목 줄들.
  ///
  /// −(빼기)나 =(순서 바꾸기)를 켜면 다른 카테고리는 흐려지고 눌리지 않는다.
  Widget _buildCategory(_Category category) {
    final editing = _editing;
    final mode = editing?.category == category ? editing!.mode : null;
    return _Dimmable(
      dimmed: editing != null && editing.category != category,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CategoryHeader(
            category: category,
            mode: mode,
            onAdd: () => _addItem(category),
            onToggle: (toggled) => setState(() {
              _editing = mode == toggled
                  ? null
                  : (category: category, mode: toggled);
            }),
          ),
          ..._buildItems(category, mode),
        ],
      ),
    );
  }

  /// [slot] 줄의 기본 항목 id.
  static List<String> _defaultIds(String slot) => slot == EntryPalette.restedKey
      ? [for (final feeling in RestFeeling.values) feeling.name]
      : [
          for (final tag in DefaultMoodTags.everything)
            if (tag.group.name == slot) tag.id,
        ];

  static String? _labelOf(String slot, String id) =>
      slot == EntryPalette.restedKey
      ? RestFeeling.tryParse(id)?.label
      : DefaultMoodTags.byId(id)?.label;

  /// [slot] 줄에 지금 놓인 항목. 태그는 순서를 직접 정한 적이 없으면 최근에 쓴
  /// 순이다 ([TagOrder]).
  List<_Item> _visibleItems(String slot) {
    final ids = _palette
        .slot(slot)
        .visible(
          _defaultIds(slot),
          fallbackOrder: slot == EntryPalette.restedKey
              ? null
              : (ids) => [
                  for (final tag in TagOrder.recentFirst([
                    ...ids.map(DefaultMoodTags.byId).nonNulls,
                  ], _entries))
                    tag.id,
                ],
        );
    return [
      for (final id in ids)
        if (_labelOf(slot, id) case final label?)
          (id: id, label: label, slot: slot),
    ];
  }

  /// 묶음을 나누지 않고 한 줄로 이어 놓는가. 줄이 하나뿐인 카테고리는 늘 그렇고,
  /// "지금 상태"는 사용자가 순서를 직접 정한 뒤부터다 — 순서 바꾸기는 묶음을
  /// 가리지 않고 쭉 늘어놓고 하므로, 그렇게 정한 순서는 묶음별 줄로 보여 줄 수
  /// 없다. 정하기 전에는 묶음(힘든 마음·좋은 마음·몸)마다 한 줄이다.
  bool _isFlat(_Category category) =>
      category.slots.length == 1 ||
      _palette.slot(category.orderKey).order != null;

  /// [category]의 항목 전부를 한 줄로 이은 것. 직접 정한 순서가 있으면 그 순서,
  /// 없으면 줄(묶음) 순서대로 이어 붙인다.
  List<_Item> _flatItems(_Category category) {
    final items = [for (final slot in category.slots) ..._visibleItems(slot)];
    if (category.slots.length == 1) {
      return items; // 줄 하나의 순서가 곧 카테고리의 순서다.
    }
    final order = _palette.slot(category.orderKey).order;
    if (order == null) {
      return items;
    }
    final byId = {for (final item in items) item.id: item};
    final ids = PaletteSlot(order: order).visible(byId.keys.toList());
    return [for (final id in ids) byId[id]!];
  }

  /// 이 기록에는 골라져 있지만 지금 구성에는 없는 항목 — 뺀 항목을 고른 지난
  /// 기록을 열었을 때다. 보이지 않으면 풀 수도 없으므로 줄 끝에 보여 준다.
  List<_Item> _selectedExtras(String slot, List<_Item> visible) {
    final shown = {for (final item in visible) item.id};
    if (slot == EntryPalette.restedKey) {
      final rested = _rested;
      return [
        if (rested != null && !shown.contains(rested.name))
          (id: rested.name, label: rested.label, slot: slot),
      ];
    }
    return [
      for (final tag in _tags)
        if (tag.group.name == slot && !shown.contains(tag.id))
          (id: tag.id, label: tag.label, slot: slot),
    ];
  }

  bool _isSelected(String slot, String id) => slot == EntryPalette.restedKey
      ? _rested?.name == id
      : _tags.any((tag) => tag.id == id);

  void _toggle(String slot, String id, bool selected) {
    setState(() {
      if (slot == EntryPalette.restedKey) {
        // 개운함은 하나만 고르고, 다시 누르면 풀린다.
        _rested = selected ? RestFeeling.tryParse(id) : null;
        return;
      }
      final tag = DefaultMoodTags.byId(id);
      if (tag != null) {
        _tags = selected ? {..._tags, tag} : ({..._tags}..remove(tag));
      }
    });
  }

  /// [category]의 항목 줄들.
  ///
  /// 순서 바꾸기를 켜면 묶음을 가리지 않고 한 줄로 쭉 늘어놓는다 — 어느 항목이든
  /// 어느 항목 사이로든 옮길 수 있다.
  List<Widget> _buildItems(_Category category, _EditMode? mode) {
    if (mode == _EditMode.sort) {
      final key = category.orderKey;
      return [
        _SortableRow(
          items: _flatItems(category),
          onReorder: (ids) =>
              _savePalette(key, _palette.slot(key).withOrder(ids)),
        ),
      ];
    }
    List<_Item> extras(String slot) =>
        mode == null ? _selectedExtras(slot, _visibleItems(slot)) : const [];
    if (_isFlat(category)) {
      return [
        _buildWrap(_flatItems(category), mode, [
          for (final slot in category.slots) ...extras(slot),
        ]),
      ];
    }
    return [
      for (final slot in category.slots)
        _buildWrap(_visibleItems(slot), mode, extras(slot)),
    ];
  }

  Widget _buildWrap(List<_Item> items, _EditMode? mode, List<_Item> extras) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final item in items)
            if (mode == _EditMode.remove)
              _RemovableChip(
                item: item,
                onRemove: () => _removeItem(item.slot, item.id),
              )
            else
              _buildChoice(item),
          for (final item in extras) _buildChoice(item),
        ],
      ),
    );
  }

  Widget _buildChoice(_Item item) {
    final slot = item.slot;
    final selected = _isSelected(slot, item.id);
    void onSelected(bool picked) => _toggle(slot, item.id, picked);
    return slot == EntryPalette.restedKey
        ? ChoiceChip(
            label: Text(item.label),
            selected: selected,
            onSelected: onSelected,
          )
        : FilterChip(
            label: Text(item.label),
            selected: selected,
            onSelected: onSelected,
          );
  }

  Future<void> _addItem(_Category category) async {
    final added = await showDialog<_NewItem>(
      context: context,
      builder: (_) => _AddItemDialog(category: category),
    );
    if (added == null || !mounted) {
      return;
    }
    // 같은 카테고리에 같은 문구가 이미 보이면 더하지 않는다. 뺐던 기본 항목이면
    // 새로 만들지 않고 되살린다 — 지난 기록과 같은 항목으로 이어진다.
    for (final slot in category.slots) {
      if (_visibleItems(slot).any((item) => item.label == added.label)) {
        _showFailure('이미 있는 항목이에요.');
        return;
      }
    }
    for (final slot in category.slots) {
      for (final id in _defaultIds(slot)) {
        if (_labelOf(slot, id) == added.label) {
          _savePalette(slot, _palette.slot(slot).add(id, isDefault: true));
          return;
        }
      }
    }
    final slot = added.slot;
    final id = slot == EntryPalette.restedKey
        ? RestFeeling.custom(added.label).name
        : MoodTag.custom(
            label: added.label,
            group: MoodGroup.values.byName(slot),
          ).id;
    _savePalette(slot, _palette.slot(slot).add(id, isDefault: false));
  }

  /// 항목을 구성에서 뺀다. **기록은 건드리지 않는다** — 지난 기록에 남긴 값도,
  /// 지금 쓰는 기록에 골라 둔 값도 그대로다.
  void _removeItem(String slot, String id) {
    _savePalette(
      slot,
      _palette.slot(slot).remove(id, isDefault: _defaultIds(slot).contains(id)),
    );
  }

  void _savePalette(String slotKey, PaletteSlot slot) {
    final next = _palette.withSlot(slotKey, slot);
    setState(() => _palette = next);
    ref.read(entryPaletteProvider.notifier).set(next).catchError((Object _) {
      _showFailure('항목 구성을 저장하지 못했어요.');
    });
  }

  Widget _buildAddSleep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: OutlinedButton.icon(
        onPressed: () => setState(() {
          _bedTime = _lastSleep?.bedTime ?? _defaultBedTime;
          _wakeTime = _lastSleep?.wakeTime ?? _defaultWakeTime;
        }),
        icon: const Icon(Icons.bedtime_outlined),
        label: const Text('수면 시각 넣기'),
      ),
    );
  }

  List<Widget> _buildSleepInputs(BuildContext context) {
    final theme = Theme.of(context);
    final target = ref.watch(sleepTargetProvider);
    final sleep = _sleep;

    return [
      ListTile(
        leading: const Icon(Icons.bedtime_outlined),
        title: const Text('잠든 시각'),
        trailing: Text(_bedTime.toString(), style: theme.textTheme.titleMedium),
        onTap: () => _pickTime(isBedTime: true),
      ),
      ListTile(
        leading: const Icon(Icons.wb_sunny_outlined),
        title: const Text('일어난 시각'),
        trailing: Text(
          _wakeTime.toString(),
          style: theme.textTheme.titleMedium,
        ),
        onTap: () => _pickTime(isBedTime: false),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
        child: Row(
          children: [
            Expanded(
              child: sleep == null
                  ? Text(
                      '잠든 시각과 일어난 시각이 같아요.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    )
                  : Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: formatDuration(sleep.duration),
                            style: theme.textTheme.titleLarge,
                          ),
                          const TextSpan(text: '  '),
                          TextSpan(
                            text: target.markFor(sleep.duration).label,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      key: const Key('entry.sleepSummary'),
                    ),
            ),
            TextButton(
              onPressed: () => setState(() {
                _bedTime = null;
                _wakeTime = null;
              }),
              child: const Text('수면 지우기'),
            ),
          ],
        ),
      ),
    ];
  }

  Future<void> _pickTime({required bool isBedTime}) async {
    final current = isBedTime ? _bedTime! : _wakeTime!;
    final time = await pickClockTime(
      context,
      initial: current,
      helpText: isBedTime ? '잠든 시각' : '일어난 시각',
    );
    if (time == null || !mounted) {
      return;
    }
    setState(() {
      if (isBedTime) {
        _bedTime = time;
      } else {
        _wakeTime = time;
      }
    });
  }

  Future<void> _save() async {
    final draft = _draft;
    if (draft == null) {
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(diaryRepositoryProvider).save(draft);
    } on Object {
      _showFailure('저장하지 못했어요. 다시 시도해 주세요.');
      return;
    }
    if (!mounted) {
      return;
    }
    // Navigator.pop은 PopScope.canPop을 보지 않으므로 변경 확인 없이 닫힌다.
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text('이 날의 기록을 지울까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(diaryRepositoryProvider).delete(_date!);
    } on Object {
      _showFailure('지우지 못했어요. 다시 시도해 주세요.');
      return;
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop();
  }

  void _showFailure(String message) {
    if (!mounted) {
      return;
    }
    setState(() => _saving = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: const Text('저장하지 않은 내용을 버릴까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('계속 쓰기'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('버리기'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  static const List<String> _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  static String _dateLabel(DiaryDate date) =>
      '${date.month}월 ${date.day}일 (${_weekdays[date.toDateTime().weekday - 1]})';
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Text(text, style: Theme.of(context).textTheme.titleSmall),
    );
  }
}

/// 입력 화면의 카테고리. 사용자가 항목을 더하고, 빼고, 순서를 바꾸는 단위다.
enum _Category {
  wake('wake', '일어났을 때', [EntryPalette.restedKey]),

  /// 기분·몸. 줄(묶음)이 셋이다 — 묶음은 안전 안내 판정이 읽는 기능적 분류라
  /// ([MoodGroup]) 항목마다 그대로 갖는다. 화면에서는 사용자가 순서를 직접
  /// 정하면 묶음을 가리지 않고 그 순서로 이어 놓는다.
  mood('mood', '지금 상태', ['negative', 'positive', 'physical']),
  lifestyle('lifestyle', '어제 하루', ['lifestyle']);

  const _Category(this.id, this.title, this.slots);

  final String id;
  final String title;

  /// 이 카테고리의 줄들 ([EntryPalette]의 키).
  final List<String> slots;

  /// 사용자가 정한 순서를 적어 두는 [EntryPalette]의 키. 줄이 하나면 그 줄의
  /// 순서가 곧 카테고리의 순서이고, 여럿이면 카테고리 몫의 칸을 따로 쓴다.
  String get orderKey => slots.length == 1 ? slots.single : id;
}

enum _EditMode { remove, sort }

/// 화면의 항목 하나. [slot]은 이 항목이 속한 줄(묶음)의 [EntryPalette] 키.
typedef _Item = ({String id, String label, String slot});
typedef _NewItem = ({String slot, String label});

/// 편집 중인 카테고리가 따로 있을 때 흐려지고 눌리지 않는 영역.
class _Dimmable extends StatelessWidget {
  const _Dimmable({required this.dimmed, required this.child});

  final bool dimmed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: dimmed,
      child: AnimatedOpacity(
        opacity: dimmed ? 0.3 : 1,
        duration: const Duration(milliseconds: 150),
        child: child,
      ),
    );
  }
}

/// 카테고리 제목과 +(더하기) · −(빼기) · =(순서 바꾸기) 버튼.
class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({
    required this.category,
    required this.mode,
    required this.onAdd,
    required this.onToggle,
  });

  final _Category category;
  final _EditMode? mode;
  final VoidCallback onAdd;
  final ValueChanged<_EditMode> onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              category.title,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          IconButton(
            key: Key('entry.${category.id}.add'),
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            tooltip: '항목 더하기',
            visualDensity: VisualDensity.compact,
          ),
          _toggle(
            key: Key('entry.${category.id}.remove'),
            toggles: _EditMode.remove,
            icon: Icons.remove,
            tooltip: '항목 빼기',
          ),
          _toggle(
            key: Key('entry.${category.id}.sort'),
            toggles: _EditMode.sort,
            icon: Icons.drag_handle,
            tooltip: '순서 바꾸기',
          ),
        ],
      ),
    );
  }

  Widget _toggle({
    required Key key,
    required _EditMode toggles,
    required IconData icon,
    required String tooltip,
  }) {
    void onPressed() => onToggle(toggles);
    return mode == toggles
        ? IconButton.filledTonal(
            key: key,
            onPressed: onPressed,
            icon: Icon(icon),
            tooltip: '$tooltip 끄기',
            visualDensity: VisualDensity.compact,
          )
        : IconButton(
            key: key,
            onPressed: onPressed,
            icon: Icon(icon),
            tooltip: tooltip,
            visualDensity: VisualDensity.compact,
          );
  }
}

/// 빼기를 켰을 때의 항목 — 오른쪽 위의 작은 −를 누르면 구성에서 빠진다.
class _RemovableChip extends StatelessWidget {
  const _RemovableChip({required this.item, required this.onRemove});

  final _Item item;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Stack(
      children: [
        // 배지가 칩 밖으로 나가면 눌리지 않는다 — 자리를 안쪽에 만든다.
        Padding(
          padding: const EdgeInsets.only(top: 8, right: 8),
          child: Chip(label: Text(item.label)),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: Semantics(
            button: true,
            label: '${item.label} 빼기',
            child: GestureDetector(
              key: Key('entry.remove.${item.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: onRemove,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: colors.error,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.remove, size: 14, color: colors.onError),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 순서 바꾸기를 켰을 때의 한 줄. 항목을 끌어 **줄 안 어디에 놓든** — 다른 항목
/// 위든, 항목 사이의 틈이든, 줄 끝의 빈 곳이든 — 놓은 자리의 앞뒤 항목을 따져
/// 그 사이로 옮긴다. 끄는 동안 들어갈 자리를 세로 막대로 보여 준다.
///
/// **막대가 보이면 놓았을 때 반드시 그 자리로 간다.** 자리 계산과 옮기기를 같은
/// 값([_spot])으로 한다 — 끄는 동안 손가락 위치로 자리를 정해 두고, 손을 떼면 그
/// 자리로 옮긴다. 놓는 순간을 따로 판정하지 않는다.
///
/// 줄 밖(다른 줄, 다른 카테고리)으로 끌고 나가면 막대가 사라지고, 거기서 놓으면
/// 아무 일도 없다.
class _SortableRow extends StatefulWidget {
  const _SortableRow({required this.items, required this.onReorder});

  final List<_Item> items;

  /// 새 순서(항목 id)를 받는다. 순서가 그대로면 부르지 않는다.
  final ValueChanged<List<String>> onReorder;

  @override
  State<_SortableRow> createState() => _SortableRowState();
}

/// 놓으면 들어갈 자리. [index]는 끌고 있는 항목을 뺀 목록에서의 위치, [bar]는
/// 그 자리를 보여 줄 막대(화면 좌표).
typedef _DropSpot = ({int index, Rect bar});

class _SortableRowState extends State<_SortableRow> {
  static const _spacing = 8.0;

  final _keys = <String, GlobalKey>{};
  final _bandKey = GlobalKey();
  final _stackKey = GlobalKey();

  /// 지금 손을 떼면 들어갈 자리. 끌고 있지 않거나 줄 밖이면 null.
  _DropSpot? _spot;

  GlobalKey _keyOf(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  static Rect? _rectOfKey(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject();
    return box is RenderBox && box.attached
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
  }

  /// [moved]를 끌고 있는 손가락([pointer], 화면 좌표)이 가리키는 자리. 줄 밖이면
  /// null. 가장 가까운 행을 고르고, 그 행에서 손가락보다 오른쪽에 가운데가 있는
  /// 첫 항목의 앞 — 없으면 행의 맨 뒤다.
  _DropSpot? _locate(String moved, Offset pointer) {
    final band = _rectOfKey(_bandKey);
    if (band == null || !band.contains(pointer)) {
      return null;
    }
    final others = [
      for (final item in widget.items)
        if (item.id != moved) ?_rectOfKey(_keys[item.id]),
    ];
    if (others.isEmpty) {
      return null;
    }

    double verticalGap(Rect rect) => pointer.dy < rect.top
        ? rect.top - pointer.dy
        : (pointer.dy > rect.bottom ? pointer.dy - rect.bottom : 0);
    final nearest = others.reduce(
      (a, b) => verticalGap(b) < verticalGap(a) ? b : a,
    );
    bool sameLine(Rect rect) => (rect.center.dy - nearest.center.dy).abs() < 1;

    Rect bar(double x) =>
        Rect.fromLTWH(x - 1.5, nearest.top, 3, nearest.height);
    Rect? last;
    for (var i = 0; i < others.length; i++) {
      final rect = others[i];
      if (!sameLine(rect)) {
        continue;
      }
      if (pointer.dx < rect.center.dx) {
        return (index: i, bar: bar(rect.left - _spacing / 2));
      }
      last = rect;
    }
    return (
      index: others.lastIndexOf(last!) + 1,
      bar: bar(last.right + _spacing / 2),
    );
  }

  void _dragMoved(String moved, Offset pointer) {
    final spot = _locate(moved, pointer);
    if (spot != _spot) {
      setState(() => _spot = spot);
    }
  }

  /// 손을 뗐다. 막대가 서 있던 자리로 옮긴다.
  void _dragEnded(String moved) {
    final spot = _spot;
    if (spot == null) {
      return;
    }
    setState(() => _spot = null);
    final current = [for (final item in widget.items) item.id];
    if (!current.contains(moved)) {
      return;
    }
    final next = [...current]..remove(moved);
    next.insert(spot.index.clamp(0, next.length), moved);
    for (var i = 0; i < current.length; i++) {
      if (current[i] != next[i]) {
        widget.onReorder(next);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      // 줄의 가로 전체와 위아래 여백까지 놓을 수 있는 자리다.
      key: _bandKey,
      width: double.infinity,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Stack(
          key: _stackKey,
          clipBehavior: Clip.none,
          children: [
            Wrap(
              spacing: _spacing,
              runSpacing: 4,
              children: [
                for (final item in widget.items)
                  KeyedSubtree(
                    key: _keyOf(item.id),
                    child: _SortableChip(
                      item: item,
                      onDragMoved: (pointer) => _dragMoved(item.id, pointer),
                      onDragEnded: () => _dragEnded(item.id),
                    ),
                  ),
              ],
            ),
            if (_spot case final spot?) _buildBar(context, spot.bar),
          ],
        ),
      ),
    );
  }

  /// 들어갈 자리 막대. 배치를 건드리지 않게 줄 위에 겹쳐 그린다 — 항목 사이에
  /// 끼워 넣으면 항목이 밀리면서 자리 계산이 흔들린다.
  Widget _buildBar(BuildContext context, Rect bar) {
    final stack = _stackKey.currentContext?.findRenderObject();
    if (stack is! RenderBox) {
      return const SizedBox.shrink();
    }
    final topLeft = stack.globalToLocal(bar.topLeft);
    return Positioned(
      left: topLeft.dx,
      // 항목은 위아래 8씩 여백을 두고 그려진다 ([_SortPill]).
      top: topLeft.dy + 8,
      width: bar.width,
      height: bar.height - 16,
      child: IgnorePointer(
        child: DecoratedBox(
          key: const Key('entry.sort.bar'),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

/// 순서 바꾸기를 켰을 때의 항목 — 항목 어디를 잡든 바로 끌린다.
///
/// 길게 누르기를 기다리지 않는다. 기다리게 하면 그 사이의 움직임을 화면
/// 스크롤이 가져가서, 항목 대신 화면이 움직인다.
class _SortableChip extends StatelessWidget {
  const _SortableChip({
    required this.item,
    required this.onDragMoved,
    required this.onDragEnded,
  });

  final _Item item;

  /// 끄는 동안 손가락 위치(화면 좌표)를 알린다.
  final ValueChanged<Offset> onDragMoved;

  /// 손을 뗐다(어디서 뗐든, 끌기가 취소됐든).
  final VoidCallback onDragEnded;

  @override
  Widget build(BuildContext context) {
    final pill = _SortPill(
      key: Key('entry.sort.${item.id}'),
      label: item.label,
    );
    return Draggable<String>(
      data: item.id,
      // 방향을 가리지 않고 끌기가 먼저다 — 위아래로 끌어도 스크롤이 아니라
      // 항목이 움직인다. 화면은 항목 밖을 끌어 움직인다.
      affinity: null,
      onDragUpdate: (details) => onDragMoved(details.globalPosition),
      onDragEnd: (_) => onDragEnded(),
      feedback: Material(
        color: Colors.transparent,
        child: _SortPill(label: item.label, lifted: true),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: pill),
      child: pill,
    );
  }
}

/// 순서 바꾸기 때의 항목 모양. 칩 대신 통짜 상자로 그린다 — 손잡이 아이콘이든
/// 글자든 빈 곳이든, 상자 안 어디를 눌러도 잡힌다.
class _SortPill extends StatelessWidget {
  const _SortPill({required this.label, this.lifted = false, super.key});

  final String label;

  /// 손에 들려 끌려가는 중이다.
  final bool lifted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      // 다른 칩과 같은 높이(48)를 차지한다.
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Container(
        height: 32,
        padding: const EdgeInsets.only(left: 6, right: 12),
        decoration: ShapeDecoration(
          color: colors.surface,
          shape: StadiumBorder(side: BorderSide(color: colors.outline)),
          shadows: lifted ? kElevationToShadow[4] : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.drag_indicator,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 4),
            Text(label, style: theme.textTheme.labelLarge),
          ],
        ),
      ),
    );
  }
}

/// 항목을 더하는 입력 창. "지금 상태"는 어느 줄(묶음)에 둘지도 묻는다 — 묶음에
/// 따라 안전 안내 판정에 들어가는지가 달라진다.
class _AddItemDialog extends StatefulWidget {
  const _AddItemDialog({required this.category});

  final _Category category;

  @override
  State<_AddItemDialog> createState() => _AddItemDialogState();
}

class _AddItemDialogState extends State<_AddItemDialog> {
  static const _maxLength = 12;
  static const _slotLabels = {
    'negative': '힘든 마음',
    'positive': '좋은 마음',
    'physical': '몸 상태',
  };

  final _text = TextEditingController();

  /// 줄이 하나뿐인 카테고리는 물을 것이 없다.
  late String? _slot = widget.category.slots.length == 1
      ? widget.category.slots.single
      : null;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  _NewItem? get _value {
    final label = _text.text.trim();
    final slot = _slot;
    return label.isEmpty || slot == null ? null : (slot: slot, label: label);
  }

  void _submit() {
    final value = _value;
    if (value != null) {
      Navigator.of(context).pop(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final askSlot = widget.category.slots.length > 1;
    return AlertDialog(
      title: Text('${widget.category.title} 항목 더하기'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('entry.addItem.text'),
              controller: _text,
              autofocus: true,
              maxLength: _maxLength,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: '항목 이름',
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _submit(),
            ),
            if (askSlot) ...[
              const SizedBox(height: 8),
              const Text('어느 쪽에 둘까요?'),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                children: [
                  for (final slot in widget.category.slots)
                    ChoiceChip(
                      key: Key('entry.addItem.slot.$slot'),
                      label: Text(_slotLabels[slot] ?? slot),
                      selected: _slot == slot,
                      onSelected: (_) => setState(() => _slot = slot),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        TextButton(
          onPressed: _value == null ? null : _submit,
          child: const Text('더하기'),
        ),
      ],
    );
  }
}
