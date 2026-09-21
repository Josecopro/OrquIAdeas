# OrquIAdeas — app Flutter

Frontend movil (mobile first) de OrquIAdeas. La documentacion del proyecto
completo esta en el [README de la raiz](../README.md).

```bash
flutter pub get
flutter run                                   # usa el backend de produccion
flutter run --dart-define=BACKEND_BASE_URL=http://10.0.2.2:8080   # backend local
flutter analyze && flutter test
```

`BACKEND_BASE_URL` por defecto apunta a `https://orquiadeas.onrender.com`
(ver `lib/core/config/app_config.dart`).
