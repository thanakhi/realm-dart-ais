// Trial-only probe. Not part of the fix; never merged.
//
// Each case replays the body of
// `LocalConfiguration.maxNumberOfActiveVersions - freeze to exceed the version and then throw`
// and records whether the final write throws.

import 'dart:io' as io;

import 'package:realm_dart/realm.dart';

import 'test.dart';

const _message = "Number of active versions (3) in the Realm exceeded the limit of 2";

Object? _sink;

/// Allocates short-lived objects until a weakly held sentinel is cleared, i.e.
/// until at least one new-space collection has run. Returns allocations made.
int forceGc() {
  final sentinel = WeakReference(Object());
  var n = 0;
  while (sentinel.target != null) {
    _sink = List<int>.filled(64, n++);
    if (n > 50000000) throw StateError('no GC after $n allocations');
  }
  _sink = null;
  return n;
}

/// Returns true when the final write threw the expected exception, false when
/// it returned normally. Anything else propagates.
bool finalWriteThrows(Realm realm) {
  try {
    realm.write(() {});
    return false;
  } on RealmException catch (e) {
    if (!e.message.contains(_message)) rethrow;
    return true;
  }
}

Configuration newConfig() =>
    Configuration.local([Dog.schema, Person.schema], maxNumberOfActiveVersions: 2, path: generateRandomRealmPath());

void report(String name, Map<String, int> counts) {
  // stderr is not captured by the reporter, so the line is easy to grep.
  io.stderr.writeln('PROBE $name $counts');
  print('PROBE $name $counts');
}

void main() {
  setupTests();

  const iterations = 30;

  test('probe A: original body, no GC forced', () {
    final counts = <String, int>{'throws': 0, 'returns': 0};
    for (var i = 0; i < iterations; i++) {
      final realm = getRealm(newConfig());
      realm.freeze();
      realm.write(() => realm.add(Dog("Foxi1")));
      realm.freeze();
      realm.write(() => realm.add(Dog("Foxi2")));
      final key = finalWriteThrows(realm) ? 'throws' : 'returns';
      counts[key] = counts[key]! + 1;
      realm.close();
    }
    report('A', counts);
  });

  test('probe B: original body, GC forced after the first freeze', () {
    final counts = <String, int>{'throws': 0, 'returns': 0};
    for (var i = 0; i < iterations; i++) {
      final realm = getRealm(newConfig());
      realm.freeze();
      forceGc();
      realm.write(() => realm.add(Dog("Foxi1")));
      realm.freeze();
      realm.write(() => realm.add(Dog("Foxi2")));
      final key = finalWriteThrows(realm) ? 'throws' : 'returns';
      counts[key] = counts[key]! + 1;
      realm.close();
    }
    report('B', counts);
  });

  test('probe C: original body, GC forced after the second freeze', () {
    final counts = <String, int>{'throws': 0, 'returns': 0};
    for (var i = 0; i < iterations; i++) {
      final realm = getRealm(newConfig());
      realm.freeze();
      realm.write(() => realm.add(Dog("Foxi1")));
      realm.freeze();
      forceGc();
      realm.write(() => realm.add(Dog("Foxi2")));
      final key = finalWriteThrows(realm) ? 'throws' : 'returns';
      counts[key] = counts[key]! + 1;
      realm.close();
    }
    report('C', counts);
  });

  test('probe D: original body, GC forced after the second write', () {
    final counts = <String, int>{'throws': 0, 'returns': 0};
    for (var i = 0; i < iterations; i++) {
      final realm = getRealm(newConfig());
      realm.freeze();
      realm.write(() => realm.add(Dog("Foxi1")));
      realm.freeze();
      realm.write(() => realm.add(Dog("Foxi2")));
      forceGc();
      final key = finalWriteThrows(realm) ? 'throws' : 'returns';
      counts[key] = counts[key]! + 1;
      realm.close();
    }
    report('D', counts);
  });

  test('probe E: frozen realms held with freezeRealm, GC forced after each freeze', () {
    final counts = <String, int>{'throws': 0, 'returns': 0};
    for (var i = 0; i < iterations; i++) {
      final realm = getRealm(newConfig());
      freezeRealm(realm);
      forceGc();
      realm.write(() => realm.add(Dog("Foxi1")));
      freezeRealm(realm);
      forceGc();
      realm.write(() => realm.add(Dog("Foxi2")));
      final key = finalWriteThrows(realm) ? 'throws' : 'returns';
      counts[key] = counts[key]! + 1;
    }
    report('E', counts);
  });

  test('probe F: first frozen realm closed explicitly before the second write (no GC involved)', () {
    final counts = <String, int>{'throws': 0, 'returns': 0};
    for (var i = 0; i < iterations; i++) {
      final realm = getRealm(newConfig());
      final frozen1 = freezeRealm(realm);
      realm.write(() => realm.add(Dog("Foxi1")));
      final frozen2 = freezeRealm(realm);
      frozen1.close();
      realm.write(() => realm.add(Dog("Foxi2")));
      final key = finalWriteThrows(realm) ? 'throws' : 'returns';
      counts[key] = counts[key]! + 1;
      expect(frozen2.isClosed, isFalse);
    }
    report('F', counts);
  });

  test('probe G: second frozen realm closed explicitly before the second write (no GC involved)', () {
    final counts = <String, int>{'throws': 0, 'returns': 0};
    for (var i = 0; i < iterations; i++) {
      final realm = getRealm(newConfig());
      final frozen1 = freezeRealm(realm);
      realm.write(() => realm.add(Dog("Foxi1")));
      final frozen2 = freezeRealm(realm);
      frozen2.close();
      realm.write(() => realm.add(Dog("Foxi2")));
      final key = finalWriteThrows(realm) ? 'throws' : 'returns';
      counts[key] = counts[key]! + 1;
      expect(frozen1.isClosed, isFalse);
    }
    report('G', counts);
  });

  test('probe H: original body, weak references observe collection of each frozen realm', () {
    // key = "<first collected><second collected>-><outcome>"
    final counts = <String, int>{};
    for (var i = 0; i < iterations * 10; i++) {
      final realm = getRealm(newConfig());
      final weak1 = WeakReference(realm.freeze());
      if (i.isOdd) forceGc();
      realm.write(() => realm.add(Dog("Foxi1")));
      final weak2 = WeakReference(realm.freeze());
      realm.write(() => realm.add(Dog("Foxi2")));
      final collected1 = weak1.target == null;
      final collected2 = weak2.target == null;
      final outcome = finalWriteThrows(realm) ? 'throws' : 'returns';
      final key = 'first=${collected1 ? "collected" : "alive"},second=${collected2 ? "collected" : "alive"}->$outcome';
      counts[key] = (counts[key] ?? 0) + 1;
      realm.close();
    }
    report('H', counts);
  });
}
