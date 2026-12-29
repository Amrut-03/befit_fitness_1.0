import 'dart:io';

import 'package:fitness_app/core/ai/cloud_ai_consent.dart';
import 'package:fitness_app/core/di/storage_module.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory dir;
  late Box<dynamic> box;
  String? uid;

  CloudAiConsentStore store() => CloudAiConsentStore(box, () => uid);

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('hive_consent');
    Hive.init(dir.path);
    box = await Hive.openBox('consent');
    uid = 'alice';
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  test('off by default, and every request is refused', () {
    expect(store().isAllowed, isFalse);
    expect(
      store().ensureAllowed,
      throwsA(isA<CloudAiConsentRequiredException>()),
    );
  });

  test('can be turned on and off again', () async {
    await store().setAllowed(true);
    expect(store().isAllowed, isTrue);
    expect(store().ensureAllowed, returnsNormally);

    await store().setAllowed(false);
    expect(
      store().ensureAllowed,
      throwsA(isA<CloudAiConsentRequiredException>()),
    );
  });

  test('belongs to one account: a new uid starts with it off', () async {
    await store().setAllowed(true);
    uid = 'bob';
    expect(store().isAllowed, isFalse);
    uid = 'alice';
    expect(store().isAllowed, isTrue);
  });

  test('signed out: off, and nothing can be stored', () async {
    await store().setAllowed(true);
    uid = null;
    expect(store().isAllowed, isFalse);
    await store().setAllowed(true);
    expect(box.length, 1);
  });

  test('survives closing and reopening the box', () async {
    await store().setAllowed(true);
    await Hive.close();
    Hive.init(dir.path);
    box = await Hive.openBox('consent');

    expect(store().isAllowed, isTrue);
    uid = 'bob';
    expect(store().isAllowed, isFalse);
  });

  test('its box is cleared on logout and account deletion', () {
    expect(StorageModule.userScoped, contains(StorageModule.aiInsights));
  });

  test('the cubit starts from the stored choice and saves changes', () async {
    await store().setAllowed(true);
    final cubit = CloudAiConsentCubit(store());
    expect(cubit.state, isTrue);

    await cubit.setAllowed(false);
    expect(cubit.state, isFalse);
    expect(store().isAllowed, isFalse);
    await cubit.close();
  });

  test('the cubit stays off when nobody is signed in', () async {
    uid = null;
    final cubit = CloudAiConsentCubit(store());
    await cubit.setAllowed(true);
    expect(cubit.state, isFalse);
    await cubit.close();
  });
}
