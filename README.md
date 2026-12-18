# HomeLearn

Үйде оқытуға арналған онлайн-платформа. Барлық деректер серверде сақталады (backend: `bilim_al_back`).

## Рөлдер

- **Әкімші (сынып жетекшісі)** — мұғалімдер мен оқушыларды, сыныптарды, пәндерді, кестені және аккаунттарды басқарады.
- **Мұғалім** — тағайындалған оқушыларды көреді, тапсырма береді, жауаптарды бағалайды, 2GIS арқылы маршрут құрады.
- **Оқушы** — оқушы мен ата-ана бір аккаунтты пайдаланады.

## Іске қосу

```powershell
flutter pub get
flutter run --dart-define-from-file=config/emulator.json
```

Сервер адресі міндетті: онсыз қолданба іске қосылмайды. Алғашқы әкімшіні сервер жасайды,
мұғалім мен оқушының аккаунтын әкімші құрады: уақытша құпия сөз бір рет көрсетіледі.

`config/windows.json` Windows үшін, ал нақты телефон үшін компьютердің желідегі
адресі бар өз файлыңыз қажет. Бұл файлдарда тек адрес бар: құпия деректер жазылмайды.

Нақты сервермен тексеру (тек жергілікті серверде, тесттер пайдаланушыларды жасайды).
Екі құрылғыдағы қолмен тексеру: [docs/manual-test-two-devices.md](docs/manual-test-two-devices.md).

```powershell
flutter test test/live --concurrency=1 --dart-define=API_BASE_URL=http://localhost:8080
```

## 2GIS

API кілті қажет емес. Маршрут `dgis://2gis.ru/routeSearch/rsType/car/to/<бойлық>,<ендік>`
сілтемесімен ашылады, қолданба орнатылмаса — 2gis.kz веб-нұсқасында. Координатасыз
оқушы үшін мекенжай бойынша іздеу ашылады.

## Шектеу

## Скриншоттар

![HomeLearn қолданбасының белгішесі](assets/app_icon.png)

## Тәуелділіктер

### Flutter қолданбасы

- **Flutter/Dart** — қолданба интерфейсі және платформалық логика
- **provider** — қолданба күйін басқару
- **http** — сервермен байланыс
- **flutter_secure_storage** — кіру деректерін қауіпсіз сақтау
- **shared_preferences** — жергілікті баптаулар
- **geolocator** — геолокация
- **flutter_map** және **latlong2** — карта және координаттар
- **url_launcher** — сыртқы сілтемелер мен 2GIS маршруттарын ашу
- **image_picker** — сурет таңдау
- **app_links** — терең сілтемелерді өңдеу
- **intl** және **flutter_localizations** — локализация мен күн форматтары

Толық тізім және нұсқалар: [`pubspec.yaml`](pubspec.yaml).

### Сервер

- **Java 21** және **Spring Boot 4.1.2**
- **Spring Data JPA** — деректерге қатынау
- **Spring Security** — authentication және authorization
- **Spring Web MVC** — REST API
- **Liquibase** — дерекқор миграциялары
- **Lombok** — сервер үлгілерін қысқарту
- **PostgreSQL** — негізгі дерекқор

Толық Maven тізімі: [`pom.xml`](pom.xml).

## Тексеру және APK

```powershell
flutter analyze
flutter test
flutter build apk --release --dart-define=API_BASE_URL=https://сервер-адресі
```
