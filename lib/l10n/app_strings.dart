/// Localized UI strings for English (default), Uzbek, and Russian.
library;

import 'package:flutter/widgets.dart';

import '../app.dart';
import '../domain/bindings.dart';
import '../domain/command.dart';
import '../domain/gesture.dart';
import '../domain/observation.dart';
import '../engine/engine.dart';
import '../state/app_settings.dart';

class AppStrings {
  const AppStrings._(this.lang);

  final UiLanguage lang;

  static const en = AppStrings._(UiLanguage.english);
  static const uz = AppStrings._(UiLanguage.uzbek);
  static const ru = AppStrings._(UiLanguage.russian);

  static AppStrings forLanguage(UiLanguage language) => switch (language) {
        UiLanguage.english => en,
        UiLanguage.uzbek => uz,
        UiLanguage.russian => ru,
      };

  static AppStrings of(BuildContext context) =>
      forLanguage(SettingsScope.of(context).language);

  String _t(String enText, String uzText, String ruText) => switch (lang) {
        UiLanguage.english => enText,
        UiLanguage.uzbek => uzText,
        UiLanguage.russian => ruText,
      };

  // --- Chrome & navigation -------------------------------------------------
  String get appTitle => _t('Hand Controller', 'Hand Controller', 'Hand Controller');
  String get minimizeTooltip => _t('Minimise', 'Yig‘ish', 'Свернуть');
  String get miniOverlayTooltip =>
      _t('Mini overlay', 'Ixcham oyna', 'Мини-оверлей');
  String get expandWindowTooltip =>
      _t('Expand window', 'Oynani kattalashtirish', 'Развернуть окно');
  String get overlayHelpTooltip =>
      _t('Command guide', 'Buyruqlar qo‘llanmasi', 'Справка по командам');
  String get overlayDpadTooltip =>
      _t('D-Pad visualizer', 'D-Pad ko‘rsatkichi', 'Визуализатор D-Pad');
  String get maximizeTooltip => _t('Maximise', 'Kattalashtirish', 'Развернуть');
  String get restoreTooltip => _t('Restore', 'Tiklash', 'Восстановить');
  String get closeTooltip => _t('Close', 'Yopish', 'Закрыть');

  String sectionLabel(AppSection section) => switch (section) {
        AppSection.live => _t('Live View', 'Jonli ko‘rinish', 'Обзор'),
        AppSection.bindings => _t('Commands', 'Buyruqlar', 'Команды'),
        AppSection.settings => _t('Settings', 'Sozlamalar', 'Настройки'),
        AppSection.diagnostics => _t('Diagnostics', 'Diagnostika', 'Диагностика'),
      };

  String lifecycleLabel(EngineLifecycle lifecycle) => switch (lifecycle) {
        EngineLifecycle.stopped => _t('Stopped', 'To‘xtagan', 'Остановлено'),
        EngineLifecycle.starting => _t('Starting…', 'Ishga tushmoqda…', 'Запуск…'),
        EngineLifecycle.running => _t('Active', 'Faol', 'Активно'),
        EngineLifecycle.paused => _t('Paused', 'Pauzada', 'Пауза'),
        EngineLifecycle.failed => _t('Failed', 'Xatolik', 'Ошибка'),
      };

  String sinkLabel(SinkStatus sink) => switch (sink) {
        SinkStatus.active => _t('Input active', 'Kiritish faol', 'Ввод активен'),
        SinkStatus.observeOnly => _t(
            'Tracking only — input not sent',
            'Faqat kuzatish — kiritish yuborilmaydi',
            'Только отслеживание — ввод отключён',
          ),
        SinkStatus.unavailable =>
          _t('Input unavailable', 'Kiritish mavjud emas', 'Ввод недоступен'),
      };

  // --- Domain labels -------------------------------------------------------
  String handednessLabel(Handedness h) => switch (h) {
        Handedness.left => _t('Left', 'Chap', 'Левая'),
        Handedness.right => _t('Right', 'O‘ng', 'Правая'),
        Handedness.unknown => _t('Unlabelled', 'Aniqlanmagan', 'Не определена'),
      };

  String handednessTitle(Handedness h) => switch (h) {
        Handedness.left => _t('Left hand', 'Chap qo‘l', 'Левая рука'),
        Handedness.right => _t('Right hand', 'O‘ng qo‘l', 'Правая рука'),
        Handedness.unknown => _t('Unlabelled hand', 'Noma’lum qo‘l', 'Неизвестная рука'),
      };

  String get unknownHandTooltip => _t(
        'The model could not tell which hand this is',
        'Model bu qaysi qo‘l ekanini aniqlay olmadi',
        'Модель не смогла определить руку',
      );

  String gestureLabel(GestureKind k) => switch (k) {
        GestureKind.none => _t('None', 'Yo‘q', 'Нет'),
        GestureKind.pinch => _t(
            'Thumb + index pinch',
            'Bosh + ko‘rsatkich chimchilash',
            'Щипок большой + указательный',
          ),
        GestureKind.fist => _t('Fist', 'Musht', 'Кулак'),
        GestureKind.openPalm => _t('Open palm', 'Ochiq kaft', 'Открытая ладонь'),
        GestureKind.pointIndex =>
          _t('Index finger only', 'Faqat ko‘rsatkich barmoq', 'Только указательный'),
        GestureKind.twoFingers =>
          _t('Index + middle', 'Ko‘rsatkich + o‘rta', 'Указательный + средний'),
        GestureKind.thumbUp =>
          _t('Thumb only', 'Faqat bosh barmoq', 'Только большой'),
        GestureKind.pinkyOnly =>
          _t('Pinky only', 'Faqat jimjiloq', 'Только мизинец'),
        GestureKind.fourFingers => _t(
            'Four fingers, thumb folded',
            'To‘rt barmoq, bosh barmoq bukilgan',
            'Четыре пальца, большой согнут',
          ),
        GestureKind.middlePinch => _t(
            'Thumb + middle pinch',
            'Bosh + o‘rta barmoq chimchilash',
            'Щипок большой + средний',
          ),
      };

  String gestureShortLabel(GestureKind k) => switch (k) {
        GestureKind.none => _t('None', 'Yo‘q', 'Нет'),
        GestureKind.pinch => _t('Pinch', 'Chimchilash', 'Щипок'),
        GestureKind.fist => _t('Fist', 'Musht', 'Кулак'),
        GestureKind.openPalm => _t('Open palm', 'Ochiq kaft', 'Ладонь'),
        GestureKind.pointIndex =>
          _t('Index only', 'Ko‘rsatkich', 'Указательный'),
        GestureKind.twoFingers =>
          _t('Two fingers', 'Ikki barmoq', 'Два пальца'),
        GestureKind.thumbUp => _t('Thumb', 'Bosh barmoq', 'Большой'),
        GestureKind.pinkyOnly => _t('Pinky', 'Jimjiloq', 'Мизинец'),
        GestureKind.fourFingers =>
          _t('Four fingers', 'To‘rt barmoq', 'Четыре пальца'),
        GestureKind.middlePinch =>
          _t('Mid pinch', 'O‘rta chimchilash', 'Средний щипок'),
      };

  String phaseLabel(GesturePhase p) => switch (p) {
        GesturePhase.began => _t('on start', 'boshlanganda', 'при начале'),
        GesturePhase.held => _t('while held', 'ushlab turganda', 'при удержании'),
        GesturePhase.ended =>
          _t('on release', 'qo‘yib yuborganda', 'при отпускании'),
      };

  String mouseButtonLabel(MouseButton b) => switch (b) {
        MouseButton.left => _t('Left', 'Chap', 'Левая'),
        MouseButton.right => _t('Right', 'O‘ng', 'Правая'),
        MouseButton.middle => _t('Middle', 'O‘rta', 'Средняя'),
      };

  String keyLabel(HcKey k) => switch (k) {
        HcKey.arrowUp => _t('Up arrow', 'Yuqori strelka', 'Стрелка вверх'),
        HcKey.arrowDown => _t('Down arrow', 'Pastki strelka', 'Стрелка вниз'),
        HcKey.arrowLeft => _t('Left arrow', 'Chap strelka', 'Стрелка влево'),
        HcKey.arrowRight => _t('Right arrow', 'O‘ng strelka', 'Стрелка вправо'),
        HcKey.printScreen => _t('Print Screen', 'Skrinshot', 'Снимок экрана'),
        HcKey.escape => _t('Escape', 'Escape', 'Escape'),
        HcKey.enter => _t('Enter', 'Enter', 'Enter'),
        HcKey.space => _t('Space', 'Probel', 'Пробел'),
        HcKey.tab => _t('Tab', 'Tab', 'Tab'),
        HcKey.keyW => 'W',
        HcKey.keyA => 'A',
        HcKey.keyS => 'S',
        HcKey.keyD => 'D',
      };

  String commandKindLabel(CommandKind k) => switch (k) {
        CommandKind.none => _t('Nothing', 'Hech narsa', 'Ничего'),
        CommandKind.moveCursor =>
          _t('Move cursor', 'Kursorni siljitish', 'Двигать курсор'),
        CommandKind.click => _t('Click', 'Bosish', 'Клик'),
        CommandKind.doubleClick =>
          _t('Double click', 'Ikki marta bosish', 'Двойной клик'),
        CommandKind.mousePress =>
          _t('Hold click', 'Bosib turish', 'Удерживать клик'),
        CommandKind.mouseRelease =>
          _t('Release click', 'Qo‘yib yuborish', 'Отпустить клик'),
        CommandKind.scroll => _t('Scroll', 'Aylantirish', 'Прокрутка'),
        CommandKind.keyPress =>
          _t('Hold key', 'Tugmani bosib turish', 'Удерживать клавишу'),
        CommandKind.keyRelease =>
          _t('Release key', 'Tugmani qo‘yib yuborish', 'Отпустить клавишу'),
      };

  String commandLabel(HcCommand cmd) => switch (cmd.kind) {
        CommandKind.none => commandKindLabel(CommandKind.none),
        CommandKind.moveCursor => commandKindLabel(CommandKind.moveCursor),
        CommandKind.scroll => commandKindLabel(CommandKind.scroll),
        CommandKind.click => switch (lang) {
            UiLanguage.english => '${cmd.button.label} click',
            UiLanguage.uzbek => '${mouseButtonLabel(cmd.button)} bosish',
            UiLanguage.russian => switch (cmd.button) {
                MouseButton.left => 'Левый клик',
                MouseButton.right => 'Правый клик',
                MouseButton.middle => 'Средний клик',
              },
          },
        CommandKind.doubleClick => commandKindLabel(CommandKind.doubleClick),
        CommandKind.mousePress => switch (lang) {
            UiLanguage.english => 'Hold ${cmd.button.label} click',
            UiLanguage.uzbek => '${mouseButtonLabel(cmd.button)} bosib turish',
            UiLanguage.russian => switch (cmd.button) {
                MouseButton.left => 'Удерживать левую',
                MouseButton.right => 'Удерживать правую',
                MouseButton.middle => 'Удерживать среднюю',
              },
          },
        CommandKind.mouseRelease => switch (lang) {
            UiLanguage.english => 'Release ${cmd.button.label} click',
            UiLanguage.uzbek =>
              '${mouseButtonLabel(cmd.button)} qo‘yib yuborish',
            UiLanguage.russian => switch (cmd.button) {
                MouseButton.left => 'Отпустить левую',
                MouseButton.right => 'Отпустить правую',
                MouseButton.middle => 'Отпустить среднюю',
              },
          },
        CommandKind.keyPress => switch (lang) {
            UiLanguage.english => 'Hold ${cmd.key?.label ?? '—'}',
            UiLanguage.uzbek =>
              '${cmd.key == null ? '—' : keyLabel(cmd.key!)} bosib turish',
            UiLanguage.russian =>
              'Удерживать ${cmd.key == null ? '—' : keyLabel(cmd.key!)}',
          },
        CommandKind.keyRelease => switch (lang) {
            UiLanguage.english => 'Release ${cmd.key?.label ?? '—'}',
            UiLanguage.uzbek =>
              '${cmd.key == null ? '—' : keyLabel(cmd.key!)} qo‘yib yuborish',
            UiLanguage.russian =>
              'Отпустить ${cmd.key == null ? '—' : keyLabel(cmd.key!)}',
          },
      };

  // --- Live View -----------------------------------------------------------
  String trackingHandsSubtitle(int count) => switch (lang) {
        UiLanguage.english => 'Tracking $count hand${count == 1 ? '' : 's'}',
        UiLanguage.uzbek => '$count ta qo‘l kuzatilmoqda',
        UiLanguage.russian => switch (count) {
            0 => 'Отслеживается 0 рук',
            1 => 'Отслеживается 1 рука',
            _ => 'Отслеживается $count руки',
          },
      };

  String get engineNotRunning => _t(
        'The engine is not running',
        'Dvigatel ishlamayapti',
        'Движок не запущен',
      );

  String get liveBadge => _t('LIVE', 'JONLI', 'LIVE');
  String get previewCaption => _t('1280x720 - HD', '1280x720 - HD', '1280x720 - HD');
  String get sendInputLabel => _t('Send input', 'Kiritishni yuborish', 'Отправлять ввод');
  String get sendInputTooltipOn => _t(
        'Gestures move the real cursor',
        'Imo-ishoralar haqiqiy kursorni boshqaradi',
        'Жесты управляют настоящим курсором',
      );
  String get sendInputTooltipOff => _t(
        'Gestures are shown but nothing is sent',
        'Imo-ishoralar ko‘rinadi, lekin kiritish yuborilmaydi',
        'Жесты отображаются, но ввод не отправляется',
      );

  String get resume => _t('Resume', 'Davom etish', 'Продолжить');
  String get pause => _t('Pause', 'Pauza', 'Пауза');
  String get start => _t('Start', 'Boshlash', 'Старт');
  String get stopEverythingShortcut => _t(
        'Stop everything (Esc)',
        'Hammasini to‘xtatish (Esc)',
        'Остановить всё (Esc)',
      );
  String get stopEverything =>
      _t('Stop everything', 'Hammasini to‘xtatish', 'Остановить всё');

  String get lookingForCameras =>
      _t('Looking for cameras', 'Kameralar qidirilmoqda', 'Поиск камер');
  String get noCameraFound =>
      _t('No camera found', 'Kamera topilmadi', 'Камера не найдена');

  String get pipelineLabel => _t('PIPELINE', 'KONVEYER', 'КОНВЕЙЕР');
  String get below15Fps => _t('below 15 fps', '15 fps dan past', 'ниже 15 fps');
  String get frameRateLabel => _t('FRAME RATE', 'KADR TEZLIGI', 'ЧАСТОТА КАДРОВ');
  String get latencyLabel => _t('LATENCY', 'KECHIKISH', 'ЗАДЕРЖКА');
  String get droppedLabel => _t('DROPPED', 'TASHLANGAN', 'ПРОПУЩЕНО');

  String get noHandInFrame =>
      _t('No hand in frame', 'Kadrda qo‘l yo‘q', 'Нет руки в кадре');
  String get noGesture => _t('No gesture', 'Imo-ishora yo‘q', 'Нет жеста');
  String get lowConfidence =>
      _t('low confidence', 'past ishonch', 'низкая точность');
  String get tracked => _t('tracked', 'kuzatilmoqda', 'отслеживается');
  String get gestureColumnLabel => _t('GESTURE', 'IMO-ISHORA', 'ЖЕСТ');
  String get handLabelColumn => _t('HAND LABEL', 'QO‘L BELGISI', 'ОПРЕДЕЛЕНИЕ');
  String get presenceColumnLabel => _t('PRESENCE', 'MAVJUDLIK', 'НАЛИЧИЕ');

  String get commandLogLabel => _t('COMMAND LOG', 'BUYRUQLAR JURNALI', 'ЖУРНАЛ КОМАНД');
  String get notSentPill => _t('not sent', 'yuborilmagan', 'не отправлено');
  String get nothingYet => _t('Nothing yet', 'Hozircha hech narsa', 'Пока ничего');

  // --- Commands / Bindings screen -----------------------------------------
  String get commandsTitle =>
      _t('Commands & Bindings', 'Buyruqlar va bog‘lamalar', 'Команды и привязки');
  String get commandsSubtitle => _t(
        'What each pose does. Changes apply on save.',
        'Har bir imo-ishora nima qilishi. O‘zgarishlar saqlanganda qo‘llanadi.',
        'Действия для каждого жеста. Изменения применяются после сохранения.',
      );
  String get rightHandTitle => _t('Right hand', 'O‘ng qo‘l', 'Правая рука');
  String get rightHandCaption =>
      _t('Pointer control', 'Kursor boshqaruvi', 'Управление курсором');
  String get leftHandTitle => _t('Left hand', 'Chap qo‘l', 'Левая рука');
  String get leftHandCaption =>
      _t('Keyboard control', 'Klaviatura boshqaruvi', 'Управление клавиатурой');
  String get eitherHandTitle => _t('Either hand', 'Istalgan qo‘l', 'Любая рука');
  String get eitherHandCaption => _t(
        'Also matches a hand the model could not label',
        'Model aniqlay olmagan qo‘lga ham mos keladi',
        'Также срабатывает для неопределённой руки',
      );

  String get unsaved => _t('unsaved', 'saqlanmagan', 'не сохранено');
  String get revert => _t('Revert', 'Bekor qilish', 'Отменить');
  String get save => _t('Save', 'Saqlash', 'Сохранить');
  String get fixProblemsFirst => _t(
        'Fix the problems listed above first',
        'Avval yuqoridagi muammolarni hal qiling',
        'Сначала исправьте указанные выше ошибки',
      );
  String get bindingsSaved =>
      _t('Bindings saved', 'Bog‘lamalar saqlandi', 'Привязки сохранены');

  String get confirmDropTitle => _t(
        'Disabled bindings will be removed',
        'O‘chirilgan bog‘lamalar olib tashlanadi',
        'Отключённые привязки будут удалены',
      );
  String confirmDropBody(int count) => switch (lang) {
        UiLanguage.english =>
          'The configuration file has no way to store a binding that is '
              'switched off, so saving deletes '
              '${count == 1 ? 'the 1 disabled row' : 'all $count disabled rows'}. '
              'Re-enable them first if you want to keep them.',
        UiLanguage.uzbek =>
          'Sozlama faylida o‘chirilgan bog‘lamani saqlash imkoni yo‘q, shuning uchun '
              'saqlash ${count == 1 ? '1 ta o‘chirilgan qatorni' : 'barcha $count ta o‘chirilgan qatorni'} '
              'o‘chiradi. Saqlab qolmoqchi bo‘lsangiz, avval ularni yoqing.',
        UiLanguage.russian =>
          'Файл конфигурации не хранит выключенные привязки, поэтому сохранение '
              'удалит ${count == 1 ? '1 отключённую строку' : 'все $count отключённых строк'}. '
              'Включите их заранее, если хотите сохранить.',
      };

  String get cancel => _t('Cancel', 'Bekor qilish', 'Отмена');
  String get saveAndRemove =>
      _t('Save and remove', 'Saqlash va o‘chirish', 'Сохранить и удалить');

  String problemsCountTitle(int count) => switch (lang) {
        UiLanguage.english =>
          count == 1 ? '1 problem to fix' : '$count problems to fix',
        UiLanguage.uzbek => '$count ta muammoni hal qilish kerak',
        UiLanguage.russian =>
          count == 1 ? '1 проблема для исправления' : 'Проблем к исправлению: $count',
      };
  String engineRefused(String message) => _t(
        'The engine refused this: $message',
        'Dvigatel buni rad etdi: $message',
        'Движок отклонил изменения: $message',
      );

  String get add => _t('Add', 'Qo‘shish', 'Добавить');
  String get nothingBoundToHand => _t(
        'Nothing bound to this hand',
        'Bu qo‘lga hech narsa bog‘lanmagan',
        'К этой руке ничего не привязано',
      );
  String get everyGestureBound => _t(
        'Every gesture is already bound here',
        'Barcha imo-ishoralar allaqachon bog‘langan',
        'Все жесты для этой руки уже привязаны',
      );
  String get autoRelease => _t('auto-release', 'avto-qo‘yish', 'автоотпускание');
  String get rebind => _t('Rebind', 'O‘zgartirish', 'Изменить');
  String get removeBindingTooltip =>
      _t('Remove this binding', 'Ushbu bog‘lamani o‘chirish', 'Удалить привязку');

  String get whichPose => _t('Which pose?', 'Qaysi imo-ishora?', 'Какой жест?');
  String get whatShouldPoseDo =>
      _t('What should this pose do?', 'Bu imo-ishora nima qilsin?', 'Что должен делать жест?');
  String get commandSectionLabel => _t('COMMAND', 'BUYRUQ', 'КОМАНДА');
  String get buttonSectionLabel => _t('BUTTON', 'TUGMA', 'КНОПКА');
  String get keySectionLabel => _t('KEY', 'KLAVISHA', 'КЛАВИША');
  String get keyHoldNote => _t(
        'The key is held while the pose is, and released automatically when it stops.',
        'Imo-ishora ushlab turilganda tugma bosilib turadi, to‘xtaganda avtomatik qo‘yib yuboriladi.',
        'Клавиша удерживается, пока активен жест, и автоматически отпускается.',
      );
  String firesOnPhase(GesturePhase phase) => switch (lang) {
        UiLanguage.english => 'Fires ${phaseLabel(phase)}.',
        UiLanguage.uzbek => 'Ishlash vaqti: ${phaseLabel(phase)}.',
        UiLanguage.russian => 'Срабатывает ${phaseLabel(phase)}.',
      };
  String get apply => _t('Apply', 'Qo‘llash', 'Применить');

  String get dpadCardTitle => _t(
        '4-way D-Pad (Open palm)',
        '4 tomonli D-Pad (Ochiq kaft)',
        '4-сторонний D-Pad (Открытая ладонь)',
      );
  String dpadDirectionLabel(DpadDirection dir) => switch (dir) {
        DpadDirection.up => _t('Up', 'Yuqoriga', 'Вверх'),
        DpadDirection.down => _t('Down', 'Pastga', 'Вниз'),
        DpadDirection.left => _t('Left', 'Chapga', 'Влево'),
        DpadDirection.right => _t('Right', 'O‘ngga', 'Вправо'),
      };
  String get dpadPresetsLabel => _t('PRESETS', 'ANDOZALAR', 'ПРЕСЕТЫ');
  String get dpadPresetArrows => _t(
        'Arrows (↑↓←→)',
        'Strelkalar (↑↓←→)',
        'Стрелки (↑↓←→)',
      );
  String get dpadPresetWasd => 'WASD';
  String get chooseKeyTitle =>
      _t('Choose key', 'Tugmani tanlang', 'Выберите клавишу');

  // --- Settings screen -----------------------------------------------------
  String get settingsTitle => _t('Settings', 'Sozlamalar', 'Настройки');
  String get settingsSubtitle => _t(
        'Not saved between runs yet',
        'Hozircha ilova qayta ishga tushganda saqlanmaydi',
        'Пока не сохраняется между запусками',
      );

  String get catCamera => _t('Camera', 'Kamera', 'Камера');
  String get catInput => _t('Input & Cursor', 'Kiritish va kursor', 'Ввод и курсор');
  String get catDetection => _t('Detection', 'Aniqlash', 'Распознавание');
  String get catSystem => _t('System', 'Tizim', 'Система');
  String get catLanguage => _t('Language', 'Til', 'Язык');

  String get cameraSectionTitle => _t('Camera', 'Kamera', 'Камера');
  String get appliedOnStartNote => _t(
        'Applied when tracking starts. Not stored.',
        'Kuzatish boshlanganda qo‘llanadi. Saqlanmaydi.',
        'Применяется при запуске отслеживания. Не сохраняется.',
      );
  String get deviceLabel => _t('Device', 'Qurilma', 'Устройство');
  String get noVideoDeviceHelp => _t(
        'No /dev/video* device is present on this machine.',
        'Ushbu kompyuterda /dev/video* qurilmasi topilmadi.',
        'На этом устройстве не найдено /dev/video*.',
      );
  String get resolutionLabel => _t('Resolution', 'O‘lcham', 'Разрешение');
  String get resolutionHelp => _t(
        'Lowering this is the first thing to try when the frame rate is too low.',
        'Kadr tezligi past bo‘lsa, avvalo buni pasaytirib ko‘ring.',
        'При низком FPS попробуйте уменьшить этот параметр в первую очередь.',
      );

  String get cursorSectionTitle => _t('Cursor', 'Kursor', 'Курсор');
  String get partOfBindingsNote => _t(
        'Part of the bindings configuration. Save applies them.',
        'Bog‘lamalar sozlamasining bir qismi. Saqlash orqali qo‘llanadi.',
        'Часть конфигурации привязок. Применяется кнопкой «Сохранить».',
      );
  String get cursorSensitivityLabel =>
      _t('Cursor sensitivity', 'Kursor sezgirligi', 'Чувствительность курсора');
  String get cursorSensitivityHelp => _t(
        'Multiplies hand movement. Above 1 so a small movement can cross a wide display. Chosen, not measured — tune it.',
        'Qo‘l harakatini ko‘paytiradi. 1 dan katta qiymat kichik harakat bilan keng ekranni bosib o‘tishga imkon beradi.',
        'Множитель движения руки. Значения выше 1 позволяют пересечь широкий экран небольшим движением.',
      );
  String get smoothingLabel => _t('Smoothing', 'Silliqlash', 'Сглаживание');
  String get smoothingHelp => _t(
        '0 is raw and jittery. Near 1 the cursor barely responds.',
        '0 — xom va titroq. 1 ga yaqinlashgan sari kursor sekinlashadi.',
        '0 — без фильтрации и с дрожанием. Около 1 — курсор почти не реагирует.',
      );

  String get leftDpadSectionTitle =>
      _t('Left hand D-Pad', 'Chap qo‘l D-Pad', 'Левый D-Pad');
  String get triggerDistanceXLabel => _t(
        'Horizontal distance (X)',
        'Gorizontal masofa (X)',
        'Горизонтальная дистанция (X)',
      );
  String get triggerDistanceXHelp => _t(
        'How far your left palm must move left or right from center before pressing Left or Right arrow.',
        'Chap yoki O‘ng strelka tugmasini bosish uchun chap kaft markazdan gorizontal qanchalik siljishi kerakligi.',
        'Насколько левая ладонь должна сместиться влево или вправо от центра для нажатия стрелок «Влево» или «Вправо».',
      );
  String get triggerDistanceYLabel => _t(
        'Vertical distance (Y)',
        'Vertikal masofa (Y)',
        'Вертикальная дистанция (Y)',
      );
  String get triggerDistanceYHelp => _t(
        'How far your left palm must move up or down from center before pressing Up or Down arrow.',
        'Yuqori yoki Pastki strelka tugmasini bosish uchun chap kaft markazdan vertikal qanchalik siljishi kerakligi.',
        'Насколько левая ладонь должна сместиться вверх или вниз от центра для нажатия стрелок «Вверх» или «Вниз».',
      );
  String get dpadHoldDelayLabel => _t(
        'Hold delay',
        'Ushlab turish vaqti',
        'Задержка удержания',
      );
  String get dpadHoldDelayHelp => _t(
        'How long your left palm must hold outside the deadzone before triggering a direction key.',
        'Yo‘nalish tugmasi bosilishi uchun chap kaft markazdan tashqarida qancha ushlab turilishi kerakligi.',
        'Сколько нужно удерживать левую ладонь за пределами мёртвой зоны для нажатия клавиши.',
      );
  String get dpadDeadzoneLabel => _t('DEADZONE', 'MARKAZ', 'ЦЕНТР');
  String dpadHoldCaption(int ms) => ms <= 0
      ? _t('instant', 'darhol', 'сразу')
      : _t('$ms ms hold', '$ms ms ushlash', '$ms мс удерж.');
  String dpadTriggeredCaption(String glyph) => _t(
        'Triggered $glyph',
        'Bosildi $glyph',
        'Нажато $glyph',
      );

  String get scrollSectionTitle => _t('Scroll', 'Aylantirish', 'Прокрутка');
  String get scrollSpeedLabel =>
      _t('Scroll speed', 'Aylantirish tezligi', 'Скорость прокрутки');
  String get scrollSpeedHelp => _t(
        'Scroll uses the cursor sensitivity above. The engine applies one scale and one jitter filter to both, so there is nothing separate to set.',
        'Aylantirish yuqoridagi kursor sezgirligidan foydalanadi. Dvigatel ikkalasiga ham bir xil masshtab va filtr qo‘llaydi.',
        'Прокрутка использует чувствительность курсора выше. Оба действия разделяют один масштаб и фильтр.',
      );

  String get detectionSectionTitle => _t('Detection', 'Aniqlash', 'Распознавание');
  String get thresholdLabel => _t('Threshold', 'Chegara', 'Порог');
  String thresholdLabelValue(DetectionThreshold t) => switch (t) {
        DetectionThreshold.low => _t('Low', 'Past', 'Низкий'),
        DetectionThreshold.medium => _t('Medium', 'O‘rtacha', 'Средний'),
        DetectionThreshold.high => _t('High', 'Yuqori', 'Высокий'),
      };
  String thresholdNote(DetectionThreshold t) => switch (t) {
        DetectionThreshold.low => _t(
            'Triggers easily. More false positives.',
            'Oson ishga tushadi. Noto‘g‘ri aniqlashlar ko‘proq bo‘lishi mumkin.',
            'Срабатывает легко. Возможны ложные срабатывания.',
          ),
        DetectionThreshold.medium =>
          _t('The default.', 'Standart qiymat.', 'По умолчанию.'),
        DetectionThreshold.high => _t(
            'Needs a clear pose. Fewer accidental commands.',
            'Aniqroq imo-ishora talab qiladi. Tasodifiy buyruqlar kamroq.',
            'Требует чёткого жеста. Меньше случайных срабатываний.',
          ),
      };
  String get showNumericValuesLabel =>
      _t('Show numeric values', 'Raqamli qiymatlarni ko‘rsatish', 'Показывать числа');
  String get showNumericValuesHelp => _t(
        'Print the raw number beside each slider and score.',
        'Har bir slayder va ko‘rsatkich yonida raqamni ko‘rsatish.',
        'Отображать точные числовые значения рядом со слайдерами и шкалами.',
      );

  String get setupSectionTitle => _t('Setup', 'Sozlash', 'Настройка');
  String get setupSectionNote => _t(
        'The first-run wizard. Safe to re-run at any time.',
        'Birinchi ishga tushirish ustasi. Istalgan vaqtda qayta ochish mumkin.',
        'Мастер первоначальной настройки. Можно запустить в любое время.',
      );
  String get guidedSetupLabel =>
      _t('Guided setup', 'Bosqichma-bosqich sozlash', 'Пошаговая настройка');
  String get guidedSetupHelp => _t(
        'Pick a camera, check your hand range, and practice Right-hand mouse and Left-hand D-Pad commands.',
        'Kamerani tanlang, qo‘l diapazonini tekshiring hamda o‘ng va chap qo‘l buyruqlarini mashq qiling.',
        'Выберите камеру, проверьте диапазон руки и потренируйте команды правой и левой руки.',
      );
  String get runSetup => _t('Run setup', 'Sozlashni boshlash', 'Запустить мастер');
  String get compactOverlayLabel =>
      _t('Compact overlay', 'Ixcham oyna', 'Компактный оверлей');
  String get compactOverlayHelp => _t(
        'The small heads-up display meant to sit beside your work. It is shown here in a dialog; giving it its own always-on-top window is a platform change.',
        'Ishingiz yonida turadigan kichik ko‘rsatkich oynasi.',
        'Небольшой индикатор состояния поверх рабочей области.',
      );
  String get showOverlay => _t('Show overlay', 'Oynani ko‘rsatish', 'Показать оверлей');

  String get systemSectionTitle => _t('System', 'Tizim', 'Система');
  String get launchAtStartupLabel =>
      _t('Launch at startup', 'Tizim bilan ishga tushirish', 'Запуск при входе');
  String get launchAtStartupHelp => _t(
        'Start tracking when you log in.',
        'Tizimga kirganingizda kuzatishni avtomatik boshlash.',
        'Запускать отслеживание при входе в систему.',
      );
  String get panicHotkeyLabel =>
      _t('Panic hotkey', 'Favqulodda to‘xtatish tugmasi', 'Аварийная клавиша');
  String get panicHotkeyHelp => _t(
        'Stops everything from the keyboard alone. Gesture input can fail in ways you cannot click your way out of — a key stuck down, or the cursor being driven away from the stop button.',
        'Faqat klaviatura orqali hammasini to‘xtatadi (agar kursor qochib ketsa yoki tugma bosilib qolsa).',
        'Останавливает всё с клавиатуры, если курсор уводит от кнопки остановки.',
      );
  String get change => _t('Change', 'O‘zgartirish', 'Изменить');

  String get languageSectionTitle => _t('Language', 'Til', 'Язык');
  String get interfaceLanguageLabel =>
      _t('Interface language', 'Interfeys tili', 'Язык интерфейса');

  // --- Diagnostics screen --------------------------------------------------
  String get diagnosticsTitle => _t('Diagnostics', 'Diagnostika', 'Диагностика');
  String get nothingToReport =>
      _t('Nothing to report', 'Hammasi joyida', 'Проблем не обнаружено');
  String issuesDetected(int count) => switch (lang) {
        UiLanguage.english =>
          '$count issue${count == 1 ? '' : 's'} detected',
        UiLanguage.uzbek => '$count ta muammo aniqlandi',
        UiLanguage.russian => 'Обнаружено проблем: $count',
      };
  String get whatToDoLabel => _t('WHAT TO DO', 'NIMA QILISH KERAK', 'ЧТО ДЕЛАТЬ');

  String get sevCritical => _t('CRITICAL', 'KRITIK', 'КРИТИЧНО');
  String get sevWarning => _t('WARNING', 'OGOHLANTIRISH', 'ВНИМАНИЕ');
  String get sevOk => _t('OK', 'OK', 'ОК');

  String get diagInputUnavailableTitle => _t(
        'Input backend unavailable',
        'Kiritish tizimi mavjud emas',
        'Подсистема ввода недоступна',
      );
  String get diagInputUnavailableDetail => _t(
        'Commands are being produced and discarded. Nothing you do with your hands will reach the desktop.',
        'Buyruqlar yaratilmoqda, lekin yuborilmayapti. Qo‘l harakatlari ish stoliga yetib bormaydi.',
        'Команды создаются, но сбрасываются и не доходят до рабочего стола.',
      );
  String get diagInputUnavailableFix => _t(
        'Tracking still works. Live View shows exactly what WOULD be sent.',
        'Kuzatish ishlamoqda. Jonli ko‘rinishda nima yuborilishi ko‘rsatiladi.',
        'Отслеживание работает. В разделе «Обзор» видно, что было бы отправлено.',
      );

  String get diagObserveOnlyTitle =>
      _t('Tracking only', 'Faqat kuzatish', 'Только отслеживание');
  String get diagObserveOnlyDetail => _t(
        'Input injection is switched off, so commands are shown but not sent. This is a normal mode, not a fault.',
        'Kiritish o‘chirilgan, shuning uchun buyruqlar faqat ko‘rsatiladi, yuborilmaydi. Bu normal holat.',
        'Ввод отключён: команды показываются, но не отправляются. Это штатный режим.',
      );

  String get diagInputWorkingTitle =>
      _t('Input backend working', 'Kiritish tizimi ishlamoqda', 'Подсистема ввода работает');
  String get diagInputWorkingDetail => _t(
        'Commands reach the desktop.',
        'Buyruqlar ish stoliga yetib bormoqda.',
        'Команды доставляются на рабочий стол.',
      );

  String get diagLowFpsTitle =>
      _t('Low frame rate', 'Past kadr tezligi', 'Низкая частота кадров');
  String diagLowFpsDetail(double fps) => switch (lang) {
        UiLanguage.english =>
          '${fps.toStringAsFixed(1)} fps. Gestures will feel late and short ones may be missed entirely.',
        UiLanguage.uzbek =>
          '${fps.toStringAsFixed(1)} fps. Imo-ishoralar kechikib sezilishi yoki o‘tkazib yuborilishi mumkin.',
        UiLanguage.russian =>
          '${fps.toStringAsFixed(1)} fps. Жесты будут срабатывать с задержкой или пропускаться.',
      };
  String diagLowFpsFix1(String resolution) => _t(
        'Settings -> Camera: drop the resolution to $resolution.',
        'Sozlamalar -> Kamera: o‘lchamni $resolution ga tushiring.',
        'Настройки -> Камера: снизьте разрешение до $resolution.',
      );
  String get diagLowFpsFix2 => _t(
        'Settings -> Detection: set the threshold to Low.',
        'Sozlamalar -> Aniqlash: chegarani Past ga o‘rnating.',
        'Настройки -> Распознавание: выберите низкий порог.',
      );
  String get diagLowFpsFix3 => _t(
        'Close other CPU-heavy applications.',
        'Protsessorni band qiluvchi boshqa ilovalarni yoping.',
        'Закройте другие ресурсоёмкие приложения.',
      );

  String get diagFramesDroppedTitle =>
      _t('Frames dropped', 'Kadrlar tashlab ketildi', 'Пропущены кадры');
  String diagFramesDroppedDetail(int count) => switch (lang) {
        UiLanguage.english =>
          '$count frames were skipped because the pipeline could not keep up. A gesture that started and ended inside a gap was never seen.',
        UiLanguage.uzbek =>
          'Konveyer ulgura olmagani uchun $count ta kadr o‘tkazib yuborildi.',
        UiLanguage.russian =>
          'Пропущено кадров: $count (конвейер не успевает обрабатывать поток).',
      };

  String get diagLookingCamerasDetail => _t(
        'Enumerating video devices.',
        'Video qurilmalar ro‘yxati olinmoqda.',
        'Поиск видеоустройств.',
      );
  String get diagNoCameraTitle => _t('No camera', 'Kamera yo‘q', 'Нет камеры');
  String get diagNoCameraDetail => _t(
        'No /dev/video* device is present. There is nothing to track.',
        '/dev/video* qurilmasi mavjud emas. Kuzatish uchun kamera kerak.',
        'Нет устройств /dev/video*. Отслеживание невозможно.',
      );
  String get diagNoCameraFix => _t(
        'Plug in a camera, or check that the kernel module for the built-in one is loaded.',
        'Kamerani ulang yoki o‘rnatilgan kamera drayveri yuklanganini tekshiring.',
        'Подключите камеру или проверьте модуль ядра для встроенной камеры.',
      );
  String get diagCameraOkTitle =>
      _t('Camera available', 'Kamera mavjud', 'Камера доступна');
  String diagCameraOkDetail(String name, String path, String res) => switch (lang) {
        UiLanguage.english => '$name - $path at $res',
        UiLanguage.uzbek => '$name - $path ($res)',
        UiLanguage.russian => '$name - $path ($res)',
      };

  String get diagEngineFailedTitle =>
      _t('Engine failed to start', 'Dvigatel ishga tushmadi', 'Ошибка запуска движка');
  String get diagEngineFailedFallback =>
      _t('No reason was reported.', 'Sabab ko‘rsatilmagan.', 'Причина не указана.');

  // --- Onboarding wizard ---------------------------------------------------
  String get onboardStepCamera => _t('Camera', 'Kamera', 'Камера');
  String get onboardStepCameraTitle =>
      _t('Pick a camera', 'Kamerani tanlang', 'Выберите камеру');
  String get onboardStepCalibrate => _t('Calibrate', 'Kalibrlash', 'Калибровка');
  String get onboardStepCalibrateTitle =>
      _t('Calibrate your hand', 'Qo‘lingizni kalibrlang', 'Откалибруйте руку');
  String get onboardStepRightHand =>
      _t('Right hand', 'O‘ng qo‘l', 'Правая рука');
  String get onboardStepRightHandTitle => _t(
        'Right hand: mouse & scroll',
        'O‘ng qo‘l: sichqoncha va aylantirish',
        'Правая рука: мышь и прокрутка',
      );
  String get onboardStepLeftHand =>
      _t('Left hand', 'Chap qo‘l', 'Левая рука');
  String get onboardStepLeftHandTitle => _t(
        'Left hand: 4-way D-Pad',
        'Chap qo‘l: 4 tomonli D-Pad',
        'Левая рука: 4-сторонний D-Pad',
      );
  String get onboardStepStart => _t('Start', 'Boshlash', 'Старт');
  String get onboardStepStartTitle => _t('Ready', 'Tayyor', 'Готово');

  String onboardStepOf(int step, int total) => switch (lang) {
        UiLanguage.english => 'Step $step of $total',
        UiLanguage.uzbek => '$total bosqichdan $step-si',
        UiLanguage.russian => 'Шаг $step из $total',
      };
  String get setupPreviewCaption =>
      _t('Setup preview', 'Sozlash ko‘rinishi', 'Предпросмотр настройки');
  String get onboardCameraLabel => _t('CAMERA', 'KAMERA', 'КАМЕРА');
  String get onboardNoCamera => _t(
        'No camera was found. You can finish setup and pick one later, but nothing will be tracked until there is one.',
        'Kamera topilmadi. Sozlashni yakunlab keyinroq tanlashingiz mumkin, lekin kamerasiz kuzatish ishlamaydi.',
        'Камера не найдена. Настройку можно завершить и выбрать камеру позже.',
      );
  String get handDetected =>
      _t('Hand detected', 'Qo‘l aniqlandi', 'Рука обнаружена');
  String get showYourHand =>
      _t('Show your hand', 'Qo‘lingizni ko‘rsating', 'Покажите руку');
  String get calibrateBody => _t(
        'Open and close your hand slowly a few times. This measures how far your fingers travel, which is what the pinch and open-palm thresholds are scaled against.',
        'Qo‘lingizni sekin bir necha marta oching va yuming. Bu barmoqlaringiz harakat diapazonini o‘lchaydi.',
        'Медленно откройте и закройте ладонь несколько раз для калибровки диапазона.',
      );
  String get rangeLabel => _t('RANGE', 'DIAPAZON', 'ДИАПАЗОН');
  String get rangeMeasured =>
      _t('range measured', 'diapazon o‘lchandi', 'диапазон измерен');
  String get tryTheseLabel => _t('TRY THESE', 'SINAB KO‘RING', 'ПОПРОБУЙТЕ');
  String get onboardRightMoveTitle =>
      _t('Move cursor', 'Kursorni siljitish', 'Движение курсора');
  String get onboardRightMoveHint => _t(
        'Hold an upright open palm and move your hand to steer the cursor.',
        'Ochiq kaftni tik tutib, qo‘lingizni harakatlantiring.',
        'Держите открытую ладонь вертикально и двигайте рукой.',
      );
  String get onboardRightFistTitle =>
      _t('Pause cursor (Clutch)', 'Kursorni to‘xtatish (Musht)', 'Пауза курсора (Кулак)');
  String get onboardRightFistHint => _t(
        'Make a fist to freeze the cursor while you reposition your hand.',
        'Qo‘lingizni qulay joyga qaytarish uchun musht qiling.',
        'Сожмите кулак, чтобы остановить курсор и переставить руку.',
      );
  String get onboardRightLeftClickTitle =>
      _t('Left click & drag', 'Chap bosish va sudrash', 'Левый клик и перетаскивание');
  String get onboardRightLeftClickHint => _t(
        'Pinch thumb + index finger. Quick pinch clicks; hold and move to drag.',
        'Bosh va ko‘rsatkich barmoqni chimchilang. Tez chimchilash bosadi, ushlab turish sudraydi.',
        'Щипок большим и указательным пальцами: короткий — клик, удержание — перетаскивание.',
      );
  String get onboardRightRightClickTitle =>
      _t('Right click', 'O‘ng bosish', 'Правый клик');
  String get onboardRightRightClickHint => _t(
        'Pinch thumb + middle finger to trigger a right click.',
        'O‘ng tugmani bosish uchun bosh va o‘rta barmoqni chimchilang.',
        'Щипок большим и средним пальцами вызывает правый клик.',
      );
  String get onboardRightScrollTitle =>
      _t('Scroll up / down', 'Yuqoriga / pastga aylantirish', 'Прокрутка вверх / вниз');
  String get onboardRightScrollHint => _t(
        'Tilt your open palm flat toward the camera and move up or down.',
        'Ochiq kaftni kameraga qaratib yotiq tuting va yuqoriga-pastga harakatlantiring.',
        'Наклоните открытую ладонь плоско к камере и двигайте вверх или вниз.',
      );
  String get onboardLeftIntro => _t(
        'Hold your left open palm upright as center, then shift it in each direction to hold the mapped key:',
        'Chap ochiq kaftni markazda tik tuting va tugmani bosib turish uchun har tomonga siljiting:',
        'Держите левую открытую ладонь вертикально в центре и смещайте её в стороны для удержания клавиши:',
      );
  String get onboardLeftTip => _t(
        'Customize keys (Arrows / WASD) in Commands and X/Y trigger distance in Settings.',
        'Tugmalarni (Strelkalar / WASD) Buyruqlarda, X/Y masofasini Sozlamalarda o‘zgartirishingiz mumkin.',
        'Клавиши (Стрелки / WASD) настраиваются в «Командах», а дистанция X/Y — в «Настройках».',
      );
  String get onboardLeftDisabledNote => _t(
        'Left-hand D-Pad is currently switched off in Commands. Enable it there to use these keys.',
        'Chap qo‘l D-Pad hozir Buyruqlarda o‘chirilgan. Ishlatish uchun o‘sha yerdan yoqing.',
        'Левый D-Pad сейчас отключён в «Командах». Включите его там, чтобы использовать.',
      );
  String onboardTriedProgress(int done, int total) => switch (lang) {
        UiLanguage.english => '$done of $total tried',
        UiLanguage.uzbek => '$total tadan $done tasi sinaldi',
        UiLanguage.russian => 'Выполнено $done из $total',
      };
  String get onboardAllTried => _t(
        'All commands tried',
        'Barcha buyruqlar sinaldi',
        'Все команды проверены',
      );
  String get onboardDemoBadge => _t('DEMO', 'NAMUNA', 'ДЕМО');
  String get onboardTapToPreview => _t(
        'Click any command to replay its demo.',
        'Namunasini ko‘rish uchun buyruqni bosing.',
        'Нажмите на команду, чтобы посмотреть пример.',
      );
  String get gesturesNote => _t(
        'Nothing is being sent to your desktop yet. Input stays off until you turn it on in Live View.',
        'Hozircha ish stoliga hech narsa yuborilmayapti. Jonli ko‘rinishda yoqmaguningizcha kiritish o‘chiq qoladi.',
        'Ввод на рабочий стол пока отключён до включения на экране «Обзор».',
      );
  String get readyLabel => _t('READY', 'TAYYOR', 'ГОТОВО');
  String get readyRightSummary => _t(
        'Right hand: upright open palm moves the cursor, fist pauses it, thumb + index pinch clicks or drags, thumb + middle pinch right-clicks, and a flat palm scrolls.',
        'O‘ng qo‘l: tik ochiq kaft kursorni siljitadi, musht to‘xtatadi, bosh+ko‘rsatkich chimchilash chap bosadi/sudraydi, bosh+o‘rta o‘ng bosadi, yotiq kaft aylantiradi.',
        'Правая рука: вертикальная ладонь двигает курсор, кулак ставит на паузу, щипок указательным — левый клик/перетаскивание, средним — правый клик, плоская ладонь — прокрутка.',
      );
  String get readyLeftSummary => _t(
        'Left hand: upright open palm shifts Up, Down, Left, or Right to hold your D-Pad keys (rebindable in Commands, X/Y distance in Settings).',
        'Chap qo‘l: tik ochiq kaftni yuqori, past, chap yoki o‘ngga siljitish D-Pad tugmalarini bosib turadi (Buyruqlar va Sozlamalarda moslash mumkin).',
        'Левая рука: смещение вертикальной ладони вверх, вниз, влево или вправо удерживает клавиши D-Pad (настраивается в «Командах» и «Настройках»).',
      );
  String get readySub => _t(
        'Input is still off. Turn it on from Live View when you want gestures to reach your desktop — and remember the panic hotkey in Settings before you do.',
        'Kiritish hali ham o‘chiq. Tayyor bo‘lganingizda Jonli ko‘rinishdan yoqing va Sozlamalardagi favqulodda tugmani eslab qoling.',
        'Ввод всё ещё выключен. Включите его в разделе «Обзор» и запомните аварийную клавишу в «Настройках».',
      );
  String get keyboardHint => _t(
        "Can't use your hands? Arrow keys move between steps, Enter continues, Escape closes.",
        'Qo‘lingiz bandmi? Strelka tugmalari bosqichlar orasida yuradi, Enter davom etadi, Escape yopadi.',
        'Стрелки переключают шаги, Enter — далее, Escape — закрыть.',
      );
  String get back => _t('Back', 'Orqaga', 'Назад');
  String get finish => _t('Finish', 'Tugatish', 'Готово');
  String get next => _t('Continue', 'Davom etish', 'Далее');
  String get skipTooltip => _t(
        'You can come back to this later',
        'Bunga keyinroq qaytishingiz mumkin',
        'К этому можно вернуться позже',
      );

  // --- Tray overlay --------------------------------------------------------
  String get noInputPill => _t('no input', 'kiritish yo‘q', 'нет ввода');
  String get notInFrame => _t('Not in frame', 'Kadrda yo‘q', 'Нет в кадре');
  String confidenceForHandTooltip(Handedness side) => switch (lang) {
        UiLanguage.english =>
          'Confidence that this is the ${handednessLabel(side)} hand',
        UiLanguage.uzbek =>
          'Bu ${handednessLabel(side).toLowerCase()} qo‘l ekanligiga ishonch',
        UiLanguage.russian =>
          'Уверенность, что это ${handednessLabel(side).toLowerCase()} рука',
      };
  String get lastCommandLabel =>
      _t('LAST COMMAND', 'OXIRGI BUYRUQ', 'ПОСЛЕДНЯЯ КОМАНДА');
  String overlayHoldKey(HcKey key) => _t(
        'Hold ${key.glyph}',
        '${key.glyph} ushlab turish',
        'Удерж. ${key.glyph}',
      );
  String get overlayRightPaused =>
      _t('Paused (Fist)', 'To‘xtatilgan (Musht)', 'Пауза (Кулак)');
  String get overlayLeftDpadReady =>
      _t('D-Pad ready', 'D-Pad tayyor', 'D-Pad готов');
  String get overlayQuickGuideTitle =>
      _t('QUICK GUIDE', 'QISQA QO‘LLANMA', 'ШПАРГАЛКА');
  String get overlayGuideMove =>
      _t('Palm → Move', 'Kaft → Siljitish', 'Ладонь → Курсор');
  String get overlayGuideFist =>
      _t('Fist → Pause', 'Musht → Pauza', 'Кулак → Пауза');
  String get overlayGuideLeftClick => _t(
        'Index pinch → Click / Drag',
        'Ko‘rsatkich chimch. → Bosish',
        'Указ. щипок → Клик / Тащить',
      );
  String get overlayGuideRightClick => _t(
        'Mid pinch → Right click',
        'O‘rta chimch. → O‘ng bosish',
        'Средн. щипок → ПКМ',
      );
  String get overlayGuideScroll => _t(
        'Flat palm → Scroll',
        'Yotiq kaft → Aylantirish',
        'Плоская ладонь → Скролл',
      );
  String overlayGuideDpad(String keys) => _t(
        'Left palm → D-Pad ($keys)',
        'Chap kaft → D-Pad ($keys)',
        'Левая ладонь → D-Pad ($keys)',
      );
}
