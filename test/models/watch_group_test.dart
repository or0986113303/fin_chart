import 'package:fin_chart/models/watch_group.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ListId', () {
    test('storage forms', () {
      expect(ListId.all.storageForm, 'all');
      expect(const ListId.group('g1').storageForm, 'g1');
      expect(ListId.all.isAll, isTrue);
      expect(const ListId.group('g1').isAll, isFalse);
    });

    test('parse reads both storage forms', () {
      expect(ListId.parse('all'), ListId.all);
      expect(ListId.parse('g1'), const ListId.group('g1'));
      expect(ListId.parse(''), isNull);
    });

    test('equality compares the group id', () {
      expect(const ListId.group('g1'), const ListId.group('g1'));
      expect(const ListId.group('g1'), isNot(const ListId.group('g2')));
      expect(const ListId.group('g1'), isNot(ListId.all));
      expect(
        const ListId.group('g1').hashCode,
        const ListId.group('g1').hashCode,
      );
    });
  });

  group('WatchGroup', () {
    const majors = WatchGroup(
      id: 'g1',
      name: 'Majors',
      symbols: ['BTCUSDT', 'ETHUSDT'],
    );

    test('equality covers every field', () {
      expect(
        majors,
        const WatchGroup(
          id: 'g1',
          name: 'Majors',
          symbols: ['BTCUSDT', 'ETHUSDT'],
        ),
      );
      expect(majors.hashCode, majors.copyWith().hashCode);
      expect(majors, isNot(majors.copyWith(name: 'Large caps')));
      expect(majors, isNot(majors.copyWith(symbols: ['ETHUSDT', 'BTCUSDT'])));
    });

    test('copyWith keeps the id', () {
      final renamed = majors.copyWith(name: 'Large caps', symbols: []);
      expect((renamed.id, renamed.name), ('g1', 'Large caps'));
      expect(renamed.symbols, isEmpty);
    });
  });

  group('validateGroupName', () {
    const taken = ['Majors', 'All'];

    test('accepted names', () {
      expect(validateGroupName('Altcoins', taken), isNull);
      expect(validateGroupName('  Majors 2 ', taken), isNull);
    });

    test('an empty name after trimming', () {
      for (final name in ['', '   ', '\t']) {
        expect(validateGroupName(name, taken), GroupNameError.empty);
      }
    });

    test('40 characters are accepted and 41 are too long, after trimming', () {
      final forty = 'a' * WatchGroup.maxNameLength;
      expect(validateGroupName('  $forty  ', taken), isNull);
      expect(validateGroupName('${forty}b', taken), GroupNameError.tooLong);
    });

    test('a duplicate ignoring case', () {
      expect(validateGroupName(' majors ', taken), GroupNameError.duplicate);
      expect(validateGroupName('ALL', taken), GroupNameError.duplicate);
    });

    test('errors are checked in the order empty, too long, duplicate', () {
      final long = 'M' * 41;
      expect(validateGroupName('  ', ['']), GroupNameError.empty);
      expect(validateGroupName(long, [long]), GroupNameError.tooLong);
    });
  });

  group('nextGroupId', () {
    test('g1 for no groups', () {
      expect(nextGroupId(const []), 'g1');
    });

    test('one above the highest id; gaps are not reused', () {
      const groups = [
        WatchGroup(id: 'g3', name: 'A'),
        WatchGroup(id: 'g1', name: 'B'),
      ];
      expect(nextGroupId(groups), 'g4');
    });
  });
}
