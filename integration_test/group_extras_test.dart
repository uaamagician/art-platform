// 群組新功能：私人群組、邀請碼、用邀請碼加入、探索不顯示私人群組。
// 跑法（模擬器要先開 Firebase 模擬器並 ./reset.sh）：
//   flutter test integration_test/group_extras_test.dart -d emulator-5554
import 'package:art_platform/firebase_options.dart';
import 'package:art_platform/main.dart' show MyApp;
import 'package:art_platform/services/content_filter_service.dart';
import 'package:art_platform/services/firestore_service.dart';
import 'package:art_platform/services/group_service.dart';
import 'package:art_platform/services/id_set_store.dart';
import 'package:art_platform/services/session_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _host = '10.0.2.2';

Future<void> _pumpFor(WidgetTester t, [int ms = 600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}

Future<void> _pumpUntil(WidgetTester t, Finder finder, {int seconds = 25}) async {
  for (var i = 0; i < seconds * 5; i++) {
    await t.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  final texts = find
      .byType(Text)
      .evaluate()
      .map((e) => (e.widget as Text).data ?? '')
      .where((x) => x.isNotEmpty)
      .join(' | ');
  throw TestFailure('Timed out waiting for: $finder\nOn screen: $texts');
}

Future<void> _tapText(WidgetTester t, String text, {bool first = false}) async {
  await _pumpUntil(t, find.text(text));
  await t.tap(first ? find.text(text).first : find.text(text));
  await _pumpFor(t, 500);
}

Future<void> _signIn(String uid) async {
  await FirebaseAuth.instance.signOut();
  await FirebaseAuth.instance.signInWithEmailAndPassword(email: '$uid@test.com', password: 'password');
}

Future<void> _launch(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(const MyApp());
  await _pumpFor(t, 3500); // 開場動畫播完
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // 第一次開 App 會跳使用教學，測試時先當作已經看過。
    SharedPreferences.setMockInitialValues({'tutorialSeen_v1': true});
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await FirebaseAuth.instance.useAuthEmulator(_host, 9099);
    appFirestore.settings = const Settings(persistenceEnabled: false);
    appFirestore.useFirestoreEmulator(_host, 8085);
    await FirebaseStorage.instance.useStorageEmulator(_host, 9199);
    ContentFilterService.instance.init();
    UserStores.init();
    SessionService.init();
  });

  testWidgets('private group: create, get a code, join by code, hidden from explore', (t) async {
    // 1. alice 在畫面上建立私人群組。
    await _signIn('alice');
    await _launch(t);
    await _tapText(t, '群組');
    await _pumpUntil(t, find.text('我的群組'));
    await _tapText(t, '建立', first: true);
    await _pumpUntil(t, find.text('建立群組'));
    expect(find.text('公開'), findsOneWidget);
    expect(find.text('私人'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '祕密畫室');
    await t.pump();
    // 鍵盤開著時畫面很小，先把「私人」捲到看得到的地方再點。
    FocusManager.instance.primaryFocus?.unfocus();
    await _pumpFor(t, 500);
    await t.ensureVisible(find.text('私人'));
    await _tapText(t, '私人');
    expect(find.textContaining('私人群組不會出現在'), findsOneWidget);
    await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(TextButton, '建立')));
    await _pumpUntil(t, find.text('傳訊息給大家…'));

    final created = await appFirestore.collection('groups').where('name', isEqualTo: '祕密畫室').get();
    expect(created.docs.length, 1);
    final gid = created.docs.first.id;
    expect(created.docs.first.data()['isPrivate'], true);
    expect(created.docs.first.data()['ownerId'], 'alice');

    // 2. 邀請碼已經產生，對照表和碼本體都有。
    final secret = await appFirestore.doc('groups/$gid/secrets/invite').get();
    final code = secret.data()!['code'] as String;
    expect(code.length, 6);
    final lookup = await appFirestore.doc('groupInvites/$code').get();
    expect(lookup.data()!['groupId'], gid);

    // 3. 私人群組不出現在探索。
    final service = GroupService();
    final discover = await service.discover('erin');
    expect(discover.map((g) => g.id), isNot(contains(gid)));
    expect(discover.map((g) => g.name), contains('速寫小聚'), reason: '公開群組還是看得到');

    // 4. bob 沒有碼就加不進去，輸入錯的碼找不到，輸入對的碼就進去。
    await _signIn('bob');
    await expectLater(
      () => appFirestore.doc('groups/$gid').update({'memberIds': FieldValue.arrayUnion(['bob'])}),
      throwsA(isA<FirebaseException>()),
    );
    await expectLater(() => service.joinByCode('ZZZZZZ', 'bob'), throwsA(isA<GroupCodeNotFound>()));
    final joined = await service.joinByCode(code.toLowerCase(), 'bob');
    expect(joined, gid);
    expect((await appFirestore.doc('groups/$gid').get()).data()!['memberIds'], containsAll(['alice', 'bob']));
    // 通行證用完就收掉。
    expect((await appFirestore.doc('groups/$gid/joins/bob').get()).exists, false);

    // 5. 成員在畫面上看得到邀請碼和群組資料。
    await _launch(t);
    await _tapText(t, '群組');
    await _pumpUntil(t, find.text('祕密畫室'));
    await _tapText(t, '祕密畫室');
    await _pumpUntil(t, find.text('傳訊息給大家…'));
    await t.tap(find.byTooltip('成員'));
    await _pumpFor(t, 600);
    await _pumpUntil(t, find.text(code));
    expect(find.text('私人群組'), findsWidgets);
    expect(find.byTooltip('複製'), findsOneWidget);
    expect(find.text('換頭像'), findsNothing, reason: '一般成員不能換頭像');
  });

  testWidgets('join by typing the code on screen', (t) async {
    await _signIn('bob'); // 速寫小聚的服主
    final svc = GroupService();
    final secret = await svc.inviteCode('g1');
    // 舊群組（沒有邀請碼）由服主補產生。
    final code = secret ?? await svc.ensureInviteCode('g1');
    expect(code.length, 6);

    await _signIn('alice'); // 還沒加入速寫小聚
    await _launch(t);
    await _tapText(t, '群組');
    await _pumpUntil(t, find.text('我的群組'));
    await t.tap(find.byTooltip('用邀請碼加入'));
    await _pumpUntil(t, find.text('用邀請碼加入'));
    await t.enterText(find.byType(TextField).last, 'nope00');
    await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(TextButton, '加入')));
    await _pumpUntil(t, find.text('找不到這組邀請碼，請確認有沒有輸入錯'));

    await t.tap(find.byTooltip('用邀請碼加入'));
    await _pumpUntil(t, find.text('用邀請碼加入'));
    await t.enterText(find.byType(TextField).last, code);
    await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(TextButton, '加入')));
    await _pumpUntil(t, find.text('傳訊息給大家…'));
    expect((await appFirestore.doc('groups/g1').get()).data()!['memberIds'], contains('alice'));
  });
}
