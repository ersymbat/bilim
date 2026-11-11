import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:home_learn/app/app.dart';
import 'package:home_learn/core/network/api_client.dart';
import 'package:home_learn/services/auth_session.dart';
import 'package:home_learn/shared/widgets/profile_avatar.dart';

import 'live_support.dart';

/// 18 міндетті сценарий интерфейс арқылы: әкімші → мұғалім → оқушы → мұғалім.
/// Нақты сервер қолданылады; тек галерея мен сыртқы URL ашу алмастырылған.
/// Запуск: flutter test test/live --concurrency=1 --dart-define=API_BASE_URL=http://localhost:8080
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final skip = liveSkip;
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final digits = '$stamp'.substring('$stamp'.length - 8);
  final openedUrls = <String>[];
  var pickedImage = '';

  // Имена уникальны: сервер не очищается между запусками.
  final className = '8 А $stamp';
  final subjectName = 'Алгебра $stamp';
  final firstStudent = 'Алихан Бірінші $stamp';
  final secondStudent = 'Дана Екінші $stamp';
  final thirdStudent = 'Ерлан Үшінші $stamp';
  final teacherName = 'Мұғалім Математика $stamp';
  final teacherTwoName = 'Мұғалім Екінші $stamp';
  final newsTitle = 'Жаңалық $stamp';
  final firstPhone = '791$digits';
  final teacherPhone = '794$digits';

  Future<void> settle(WidgetTester tester, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 200; i++) {
      if (finder.evaluate().isNotEmpty) {
        await settle(tester, 2);
        return;
      }
      await settle(tester, 1);
    }
    final visible = tester
        .widgetList<Text>(find.byType(Text))
        .map((item) => item.data)
        .whereType<String>()
        .join(' | ');
    throw TestFailure('Табылмады: $finder\nЭкранда: $visible');
  }

  /// Поле докручивается к экрану, а во время прокрутки список не принимает касания.
  Future<void> scrollIdle(WidgetTester tester) async {
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      final busy = find.byType(Scrollable).evaluate().any((element) {
        final state = (element as StatefulElement).state as ScrollableState;
        return state.position.activity is! IdleScrollActivity;
      });
      if (!busy) return;
    }
  }

  /// Длинный список строит элементы по мере прокрутки, как и на телефоне.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 30; i++) {
      if (finder.evaluate().isNotEmpty) return;
      await settle(tester, 1);
    }
    final lists = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    if (lists.evaluate().isEmpty) return;
    // Жергілікті базада деректер жиналады, форма ұзарады: қадам мен шек үлкен.
    await tester.scrollUntilVisible(
      finder,
      400,
      maxScrolls: 300,
      scrollable: lists.first,
    );
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await reveal(tester, find.text(text));
    await waitFor(tester, find.text(text));
    await tester.ensureVisible(find.text(text).last);
    await scrollIdle(tester);
    await tester.tap(find.text(text).last);
    await settle(tester);
  }

  Future<void> enter(WidgetTester tester, String label, String value) async {
    final field = find.widgetWithText(TextFormField, label);
    await reveal(tester, field);
    await waitFor(tester, field);
    await tester.ensureVisible(field.first);
    await scrollIdle(tester);
    await tester.enterText(field.first, value);
    await scrollIdle(tester);
  }

  Future<void> search(WidgetTester tester, String value) async {
    final field = find.widgetWithText(TextField, 'Аты-жөні бойынша іздеу');
    await waitFor(tester, field);
    await tester.enterText(field.first, value);
    await settle(tester, 2);
  }

  /// Кіру деректері диалогынан уақытша құпия сөзді алады.
  Future<String> readPasswordAndClose(WidgetTester tester) async {
    final finder = find.byType(SelectableText);
    await waitFor(tester, finder);
    final data = tester.widget<SelectableText>(finder.first).data!;
    await tapText(tester, 'Дайын');
    return RegExp(r'Құпия сөз: (\S+)').firstMatch(data)!.group(1)!;
  }

  Future<void> login(
    WidgetTester tester,
    String role,
    String phone,
    String password,
  ) async {
    await waitFor(tester, find.widgetWithText(ElevatedButton, 'Кіру'));
    await enter(tester, 'Телефон нөмірі', phone);
    await enter(tester, 'Құпия сөз', password);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Кіру'));
    await settle(tester);
    // Нөмірде бірнеше профиль болса, керек рөлді таңдаймыз.
    if (find.text('Профильді таңдаңыз').evaluate().isNotEmpty) {
      await tapText(tester, role);
    }
    await waitFor(tester, find.text('Сәлеметсіз бе!'));
  }

  Future<void> logout(WidgetTester tester) async {
    await tapText(tester, 'Профиль');
    await tapText(tester, 'Жүйеден шығу');
    await waitFor(tester, find.widgetWithText(ElevatedButton, 'Кіру'));
  }

  Future<void> goBack(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await settle(tester);
  }

  testWidgets(
    '18 міндетті сценарий интерфейс арқылы өтеді',
    (tester) async {
      HttpOverrides.global = null;
      FlutterSecureStorage.setMockInitialValues({});
      tester.view.physicalSize = const Size(1080, 7200);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (call) async {
          if (call.method == 'launch') {
            openedUrls.add((call.arguments as Map)['url'] as String);
          }
          return true;
        },
      );
      messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/image_picker'),
        (call) async => pickedImage,
      );
      late Directory temp;
      await tester.runAsync(() async {
        temp = await Directory.systemTemp.createTemp('home-learn-live-');
        await ApiClient.instance.clearSession();
      });
      AuthSession.clear();

      await tester.pumpWidget(const HomeLearnApp());

      // Сценарий 1: әкімшіні сервер жасайды, әкімші кіреді.
      await tapText(tester, 'Кіру');
      await login(tester, 'Әкімші', '77000000001', 'Admin123!');
      late String curator;

      // Сценарий 2–3: үш оқушы, бірінші екеуі бір сыныпта.
      await tapText(tester, 'Оқушылар');
      final passwords = <String, String>{};
      final students = [
        (
          firstStudent,
          firstPhone,
          'Алматы, Абай даңғылы, 10',
          '43.24',
          '76.92',
          true,
        ),
        (
          secondStudent,
          '792$digits',
          'Алматы, Достық даңғылы, 20',
          '',
          '',
          false,
        ),
        (thirdStudent, '793$digits', '', '', '', false),
      ];
      for (final (name, phone, address, lat, lon, newClass) in students) {
        await tapText(tester, 'Оқушы қосу');
        await enter(tester, 'Аты-жөні', name);
        await enter(tester, 'Кіруге арналған телефон', phone);
        await enter(tester, 'Мектеп', '№1 мектеп');
        if (newClass) {
          await tester.tap(find.byTooltip('Жаңа сынып'));
          await settle(tester);
          await tester.enterText(find.byType(TextField).last, className);
          await tapText(tester, 'Сақтау');
          await waitFor(tester, find.text(className));
        } else {
          await tester.tap(
            find.widgetWithText(DropdownButtonFormField<String>, 'Сынып'),
          );
          await settle(tester);
          await tester.tap(find.text(className).last);
          await settle(tester);
        }
        await enter(tester, 'Тұратын мекенжайы', address);
        await enter(tester, 'Ендік (lat)', lat);
        await enter(tester, 'Бойлық (lon)', lon);
        await tapText(tester, 'Сақтау');
        passwords[name] = await readPasswordAndClose(tester);
        await search(tester, '$stamp');
        await waitFor(tester, find.text(name));
      }
      for (final student in students) {
        expect(find.text(student.$1), findsOneWidget);
      }

      // Запрос идёт через клиент экранов, поэтому ответ обрабатывается кадрами.
      List<dynamic>? classes;
      ApiClient.instance.get('/admin/classes').then((value) {
        classes = value as List<dynamic>;
      });
      while (classes == null) {
        await settle(tester, 1);
      }
      curator =
          classes!.cast<Map<String, dynamic>>().firstWhere(
                (item) => item['name'] == className,
              )['curatorName']
              as String;

      // Форма өзгерту: тізімде жоқ өрістер (мектеп, мекенжай) жоғалмауы керек.
      await search(tester, firstStudent);
      await settle(tester);
      await tester.tap(find.byTooltip('Әрекеттер').first);
      await settle(tester);
      await tapText(tester, 'Өзгерту');
      await waitFor(tester, find.text('Оқушыны өзгерту'));
      // Заголовок есть сразу, а поля появляются после загрузки формы.
      await waitFor(tester, find.text('№1 мектеп'));
      expect(find.text('№1 мектеп'), findsOneWidget);
      expect(find.text('Алматы, Абай даңғылы, 10'), findsOneWidget);
      await tapText(tester, 'Сақтау');
      await waitFor(tester, find.text('Басқару'));
      await search(tester, '');

      // Сценарий 4–6: екі мұғалім, біріншісіне пән және сынып тағайындалады.
      await tapText(tester, 'Мұғалімдер');
      await tapText(tester, 'Мұғалім қосу');
      await enter(tester, 'Аты-жөні', teacherName);
      await enter(tester, 'Кіруге арналған телефон', teacherPhone);
      await tapText(tester, 'Жаңа пән');
      await tester.enterText(find.byType(TextField).last, subjectName);
      await tapText(tester, 'Сақтау');
      await waitFor(tester, find.text(subjectName));
      await tapText(tester, className);
      await tapText(tester, thirdStudent);
      await tapText(tester, 'Сақтау');
      final teacherPassword = await readPasswordAndClose(tester);

      await tapText(tester, 'Мұғалім қосу');
      await enter(tester, 'Аты-жөні', teacherTwoName);
      await enter(tester, 'Кіруге арналған телефон', '795$digits');
      await tapText(tester, 'Сақтау');
      await readPasswordAndClose(tester);
      await search(tester, '$stamp');
      await waitFor(tester, find.text(teacherName));
      expect(find.text(teacherTwoName), findsOneWidget);

      // Әкімшілер бөлімі: тізім мен жаңа әкімші. Іздеу барлық қойындыға ортақ.
      await search(tester, '');
      await tapText(tester, 'Әкімшілер');
      await waitFor(tester, find.text('77000000001'));
      await tapText(tester, 'Әкімші қосу');
      await enter(tester, 'Аты-жөні', 'Екінші Әкімші $stamp');
      await enter(tester, 'Телефон нөмірі', '796$digits');
      await tapText(tester, 'Сақтау');
      await readPasswordAndClose(tester);
      await waitFor(tester, find.text('Екінші Әкімші $stamp'));
      await goBack(tester);

      // Жаңалық: әкімші жариялайды.
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushNamed('/news');
      await tapText(tester, 'Хабарландыру қосу');
      await enter(tester, 'Тақырып', newsTitle);
      await enter(tester, 'Мәтін', 'Сабақ кестесі өзгерді');
      await tapText(tester, 'Жариялау');
      await waitFor(tester, find.text(newsTitle));
      await goBack(tester);
      await logout(tester);

      // Сценарий 7–8: мұғалім бір ғана оқушыны емес, тағайындалған үшеуін де көреді.
      await login(
        tester,
        'Мұғалім',
        '8${teacherPhone.substring(1)}',
        teacherPassword,
      );
      await tapText(tester, 'Оқушылар');
      await waitFor(tester, find.text('Менің оқушыларым (3)'));
      for (final student in students) {
        expect(find.text(student.$1), findsOneWidget);
      }

      // Сценарий 9–11: профиль, мекенжай, «Маршрут» координатамен 2GIS-ке.
      await tapText(tester, firstStudent);
      await waitFor(tester, find.text('Алматы, Абай даңғылы, 10'));
      await tapText(tester, 'Маршрут');
      expect(
        openedUrls.last,
        'dgis://2gis.ru/routeSearch/rsType/car/to/76.920000,43.240000',
      );
      await goBack(tester);

      // Координатасыз: мекенжай бойынша 2GIS іздеуі.
      await tapText(tester, secondStudent);
      await tapText(tester, 'Маршрут');
      expect(openedUrls.last, startsWith('dgis://2gis.ru/search/'));
      expect(
        Uri.decodeComponent(openedUrls.last),
        contains('Алматы, Достық даңғылы, 20'),
      );
      await goBack(tester);

      // Мекенжайы жоқ оқушы: түсінікті хабар, маршрут батырмасы жоқ.
      await tapText(tester, thirdStudent);
      await waitFor(tester, find.textContaining('Мекенжай көрсетілмеген'));
      expect(find.text('Маршрут'), findsNothing);
      await goBack(tester);
      await goBack(tester);

      // Мұғалім таңдаған оқушыларға тапсырма береді.
      await tapText(tester, 'Тапсырмалар');
      await tapText(tester, 'Тапсырма беру');
      await enter(tester, 'Тапсырма атауы', 'Теңдеулер');
      await enter(tester, 'Сипаттама', '№5 есеп');
      await tapText(tester, 'Барлығын таңдау');
      await tapText(tester, 'Тапсырманы беру');
      // Тізім сақтаудан кейін серверден қайта жүктеледі.
      for (var i = 0; i < 100; i++) {
        if (find.text('Теңдеулер').evaluate().length == 3) break;
        await settle(tester, 1);
      }
      expect(find.text('Теңдеулер'), findsNWidgets(3));
      await goBack(tester);
      await logout(tester);

      // Сценарий 12–14: оқушы кіреді, пәнін, мұғалімін, тапсырмасын көреді, жауап береді.
      await login(tester, 'Оқушы', firstPhone, passwords[firstStudent]!);
      await tapText(tester, 'Пәндер');
      await waitFor(tester, find.text(subjectName));
      expect(find.text(teacherName), findsOneWidget);
      await goBack(tester);
      await tapText(tester, 'Профиль');
      await waitFor(tester, find.text('Пәндер мен мұғалімдер'));
      expect(find.text(className), findsWidgets);
      expect(find.text(curator), findsOneWidget);
      await tapText(tester, 'Басты бет');
      await tapText(tester, 'Тапсырмалар');
      await tapText(tester, 'Теңдеулер');
      await waitFor(tester, find.text('Жауапты жіберу'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Жауабыңыз'),
        'x = 5',
      );
      await tapText(tester, 'Жауапты жіберу');
      await waitFor(tester, find.text('Мәртебесі: Тексерілуде'));
      await goBack(tester);
      await goBack(tester);

      // Жаңалық оқушыға да жетеді.
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pushNamed('/news');
      await waitFor(tester, find.text(newsTitle));
      expect(find.text('Хабарландыру қосу'), findsNothing);
      await goBack(tester);

      // Сценарий 16–17: фото серверге сақталады, бірден және қайта кіргенде жаңа.
      late File first;
      late File second;
      await tester.runAsync(() async {
        first = File('${temp.path}/first.png')..writeAsBytesSync(_png);
        second = File('${temp.path}/second.png')..writeAsBytesSync(_png);
      });
      Future<String> changePhoto(String path) async {
        pickedImage = path;
        await tapText(tester, 'Профиль');
        await tapText(tester, 'Профильді өңдеу');
        await tester.tap(find.byTooltip('Фотоны таңдау'));
        await settle(tester);
        await tester.tap(find.text('Сақтау'));
        await waitFor(tester, find.text('Пәндер мен мұғалімдер'));
        await settle(tester);
        final saved = AuthSession.current!.avatarPath!;
        expect(saved, startsWith('/api/v1/files/avatars/'));
        expect(
          tester
              .widgetList<ProfileAvatar>(find.byType(ProfileAvatar))
              .map((item) => item.path),
          contains(saved),
        );
        await tapText(tester, 'Басты бет');
        expect(
          tester
              .widgetList<ProfileAvatar>(find.byType(ProfileAvatar))
              .map((item) => item.path),
          contains(saved),
        );
        return saved;
      }

      final firstPath = await changePhoto(first.path);
      final secondPath = await changePhoto(second.path);
      // Кэш ескі суретті көрсетпеуі үшін адрес әр сақтауда жаңа.
      expect(secondPath, isNot(firstPath));
      await logout(tester);

      await login(tester, 'Оқушы', firstPhone, passwords[firstStudent]!);
      expect(AuthSession.current!.avatarPath, secondPath);

      // Сценарий 18: оқушыға мұғалім/әкімші бөлімдері жабық, басқаның тапсырмасы жоқ.
      await tapText(tester, 'Тапсырмалар');
      await waitFor(tester, find.text('Теңдеулер'));
      expect(find.text('Теңдеулер'), findsOneWidget);
      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      navigator.pushNamed('/admin-directory');
      await waitFor(tester, find.text('Бұл бөлімге кіруге рұқсат жоқ'));
      await tapText(tester, 'Жеке кабинетке қайту');
      navigator.pushNamed('/student-details', arguments: 'any');
      await waitFor(tester, find.text('Бұл бөлімге кіруге рұқсат жоқ'));
      await tapText(tester, 'Жеке кабинетке қайту');
      await logout(tester);

      // Сценарий 15: мұғалім жауапты көреді және бағалайды, оқушыға баға жетеді.
      await login(tester, 'Мұғалім', teacherPhone, teacherPassword);
      await tapText(tester, 'Тапсырмалар');
      await tapText(tester, 'Тексеруге');
      await waitFor(tester, find.textContaining(firstStudent));
      await tapText(tester, 'Теңдеулер');
      await waitFor(tester, find.text('x = 5'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Баға (0–100)'),
        '95',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Пікір'),
        'Жарайсың',
      );
      await tapText(tester, 'Бағаны сақтау');
      await waitFor(tester, find.text('Бағасы: 95/100'));
      await goBack(tester);
      await goBack(tester);
      await logout(tester);

      await login(tester, 'Оқушы', firstPhone, passwords[firstStudent]!);
      await tapText(tester, 'Бағалар');
      await waitFor(tester, find.text('Мұғалім пікірлері'));
      expect(find.textContaining('Жарайсың'), findsOneWidget);
      expect(find.text('95/100'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
      await tester.runAsync(() => temp.delete(recursive: true));
    },
    skip: skip != null,
    timeout: const Timeout(Duration(minutes: 6)),
  );
}

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M/wHwAEBgIApD5fRAAAAABJRU5ErkJggg==',
);
