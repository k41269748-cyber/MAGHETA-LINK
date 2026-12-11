# MAGHETA LINK — Windows x64

Это Flutter-проект MAGHETA LINK с отдельной автоматической сборкой для Windows.

## Что получится

После успешной сборки GitHub Actions создаст артефакт `MAGHETA-LINK-Windows-x64.zip`.
Внутри будет `magheta_link.exe` и необходимые рядом файлы Flutter-приложения (`.dll`, `data` и другие runtime-файлы).

Это портативный комплект: распакуйте архив в отдельную папку и запускайте `magheta_link.exe`.
Не переносите EXE отдельно от остальных файлов.

## Как получить готовую Windows-сборку

1. Создайте репозиторий на GitHub.
2. Загрузите в него всё содержимое этого проекта, включая скрытую папку `.github`.
3. Откройте вкладку **Actions**.
4. Выберите workflow **Build MAGHETA LINK for Windows**.
5. Нажмите **Run workflow**.
6. Дождитесь зелёного статуса выполнения.
7. Внизу страницы запуска скачайте артефакт **MAGHETA-LINK-Windows-x64**.
8. Распакуйте ZIP и запустите `magheta_link.exe`.

## Сборка локально на Windows

Нужны Flutter SDK, Visual Studio с workload **Desktop development with C++** и Windows 10/11 SDK.

В терминале из корня проекта:

```powershell
flutter create . --platforms=windows
flutter pub get
flutter build windows --release
```

Исполняемый файл будет в:

```text
build\windows\x64\runner\Release\magheta_link.exe
```

Копируйте/распространяйте всю папку `Release`, а не только EXE.

## Ограничение текущей среды

В среде подготовки архива Flutter SDK и Windows-компилятор отсутствуют. Поэтому настоящий Windows EXE здесь не скомпилирован. Добавленный workflow собирает его на Windows runner GitHub Actions.
