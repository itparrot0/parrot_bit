import 'package:flutter_test/flutter_test.dart';
import 'package:sleep_log/domain/domain.dart';

void main() {
  const defaults = ['a', 'b', 'c'];

  group('PaletteSlot', () {
    test('손대지 않았으면 기본 항목 그대로', () {
      expect(PaletteSlot.empty.visible(defaults), defaults);
    });

    test('더한 항목은 뒤에 붙는다', () {
      final slot = PaletteSlot.empty.add('x', isDefault: false);

      expect(slot.visible(defaults), ['a', 'b', 'c', 'x']);
      // 같은 항목을 또 더해도 하나다.
      expect(slot.add('x', isDefault: false).visible(defaults), [
        'a',
        'b',
        'c',
        'x',
      ]);
    });

    test('기본 항목을 빼면 숨고, 다시 더하면 되살아난다', () {
      final removed = PaletteSlot.empty.remove('b', isDefault: true);
      expect(removed.visible(defaults), ['a', 'c']);

      expect(removed.add('b', isDefault: true).visible(defaults), defaults);
    });

    test('더한 항목을 빼면 목록에서 사라진다', () {
      final slot = PaletteSlot.empty
          .add('x', isDefault: false)
          .remove('x', isDefault: false);

      expect(slot.visible(defaults), defaults);
      expect(slot.custom, isEmpty);
      expect(slot.hidden, isEmpty);
    });

    test('순서를 정한 적이 없으면 fallbackOrder를 쓴다', () {
      expect(
        PaletteSlot.empty.visible(
          defaults,
          fallbackOrder: (ids) => ids.reversed.toList(),
        ),
        ['c', 'b', 'a'],
      );
    });

    test('직접 정한 순서가 우선이고, 나중에 더한 항목은 뒤에 온다', () {
      final slot = PaletteSlot.empty
          .withOrder(['c', 'a', 'b'])
          .add('x', isDefault: false);

      expect(
        slot.visible(defaults, fallbackOrder: (ids) => ids.reversed.toList()),
        ['c', 'a', 'b', 'x'],
      );
    });

    test('순서에 남아 있는 뺀 항목은 보이지 않는다', () {
      final slot = PaletteSlot(order: const ['c', 'gone', 'a', 'b']);

      expect(slot.visible(defaults), ['c', 'a', 'b']);
    });
  });

  group('EntryPalette', () {
    test('저장 문자열로 왕복한다', () {
      final palette = EntryPalette.empty
          .withSlot(
            'lifestyle',
            PaletteSlot.empty
                .add('custom:lifestyle:반신욕', isDefault: false)
                .remove('caffeine', isDefault: true)
                .withOrder(['nap', 'custom:lifestyle:반신욕']),
          )
          .withSlot(
            EntryPalette.restedKey,
            PaletteSlot.empty.add('custom:악몽', isDefault: false),
          );

      final decoded = EntryPalette.decode(palette.encode());

      final lifestyle = decoded.slot('lifestyle');
      expect(lifestyle.custom, ['custom:lifestyle:반신욕']);
      expect(lifestyle.hidden, {'caffeine'});
      expect(lifestyle.order, ['nap', 'custom:lifestyle:반신욕']);
      expect(decoded.slot(EntryPalette.restedKey).custom, ['custom:악몽']);
      expect(decoded.slot(EntryPalette.restedKey).order, isNull);
      expect(decoded.slot('negative').visible(defaults), defaults);
    });

    test('없거나 읽을 수 없는 값이면 기본 구성', () {
      for (final raw in [null, '', 'not json', '[1, 2]', '{"lifestyle": 3}']) {
        expect(
          EntryPalette.decode(raw).slot('lifestyle').visible(defaults),
          defaults,
          reason: '$raw',
        );
      }
    });
  });

  group('사용자가 더한 항목', () {
    test('태그 — id만으로 묶음과 문구를 되찾는다', () {
      final tag = MoodTag.custom(label: '막막함', group: MoodGroup.negative);

      expect(tag.id, 'custom:negative:막막함');
      expect(tag.isCustom, isTrue);
      expect(DefaultMoodTags.anxious.isCustom, isFalse);

      final found = DefaultMoodTags.byId(tag.id)!;
      expect(found, tag);
      expect(found.label, '막막함');
      expect(found.group, MoodGroup.negative);
    });

    test('태그 — 문구에 콜론이 있어도 읽는다', () {
      final tag = MoodTag.custom(label: '운동: 수영', group: MoodGroup.lifestyle);

      expect(DefaultMoodTags.byId(tag.id)!.label, '운동: 수영');
    });

    test('태그 — 읽을 수 없는 id는 null', () {
      for (final id in [
        'custom:',
        'custom:negative',
        'custom:negative:',
        'custom:nope:문구',
        'custom::문구',
        'unknown',
      ]) {
        expect(DefaultMoodTags.byId(id), isNull, reason: id);
      }
    });

    test('더한 힘든 마음 태그는 부정 기분으로 센다', () {
      final entry = DiaryEntry(
        date: const DiaryDate(2026, 11, 5),
        tags: {MoodTag.custom(label: '막막함', group: MoodGroup.negative)},
      );

      expect(entry.hasNegativeMood, isTrue);
    });

    test('개운함 — 저장 키로 왕복하고 기본 단계와 섞이지 않는다', () {
      final feeling = RestFeeling.custom('악몽을 꿨어요');

      expect(feeling.name, 'custom:악몽을 꿨어요');
      expect(feeling.isCustom, isTrue);
      expect(RestFeeling.tryParse(feeling.name), feeling);
      expect(RestFeeling.tryParse(feeling.name)!.label, '악몽을 꿨어요');
      expect(RestFeeling.values, isNot(contains(feeling)));
      expect(RestFeeling.tryParse('unrested'), RestFeeling.unrested);
      expect(RestFeeling.tryParse('custom:'), isNull);
      expect(RestFeeling.tryParse('nope'), isNull);
      expect(RestFeeling.tryParse(null), isNull);
    });

    test('개운함 리포트 — 더한 항목은 기본 단계 뒤에 온다', () {
      final nightmare = RestFeeling.custom('악몽을 꿨어요');
      DiaryEntry entry(int day, RestFeeling rested) => DiaryEntry(
        date: DiaryDate(2026, 11, day),
        sleep: SleepSession(
          bedTime: ClockTime(23, 0),
          wakeTime: ClockTime(6, 0),
        ),
        rested: rested,
      );

      final stats = RestSleepReport.build([
        entry(1, nightmare),
        entry(2, RestFeeling.unrested),
        entry(3, nightmare),
      ]);

      expect(
        [for (final stat in stats) (stat.feeling, stat.dayCount)],
        [(RestFeeling.unrested, 1), (nightmare, 2)],
      );
    });

    test('최근에 쓴 순 — 더한 태그도 함께 놓인다', () {
      final bath = MoodTag.custom(label: '반신욕', group: MoodGroup.lifestyle);

      final ordered = TagOrder.recentFirst(
        [DefaultMoodTags.caffeine, DefaultMoodTags.nap, bath],
        [
          DiaryEntry(date: const DiaryDate(2026, 11, 1), tags: {bath}),
        ],
      );

      expect(ordered, [bath, DefaultMoodTags.caffeine, DefaultMoodTags.nap]);
    });
  });
}
