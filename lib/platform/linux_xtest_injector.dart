/// Linux X11/XTest input injector via `dart:ffi` (`libX11.so.6` + `libXtst.so.6`).
///
/// Always performs an empirical move-and-readback check at startup so a Wayland
/// session (where XTest reports success while moving nothing) is rejected cleanly.
library;

import 'dart:ffi';

import '../domain/command.dart';
import '../domain/observation.dart';
import '../tracker/ht_loader.dart';
import 'input_injector.dart';

typedef _XOpenDisplayNative = Pointer<Void> Function(Pointer<Uint8> name);
typedef _XOpenDisplayDart = Pointer<Void> Function(Pointer<Uint8> name);
typedef _XCloseDisplayNative = Int32 Function(Pointer<Void> display);
typedef _XCloseDisplayDart = int Function(Pointer<Void> display);
typedef _XFlushNative = Int32 Function(Pointer<Void> display);
typedef _XFlushDart = int Function(Pointer<Void> display);
typedef _XSyncNative = Int32 Function(Pointer<Void> display, Int32 discard);
typedef _XSyncDart = int Function(Pointer<Void> display, int discard);
typedef _XDefaultRootWindowNative = UnsignedLong Function(Pointer<Void> display);
typedef _XDefaultRootWindowDart = int Function(Pointer<Void> display);
typedef _XDefaultScreenNative = Int32 Function(Pointer<Void> display);
typedef _XDefaultScreenDart = int Function(Pointer<Void> display);
typedef _XDisplaySizeNative = Int32 Function(
    Pointer<Void> display, Int32 screen);
typedef _XDisplaySizeDart = int Function(Pointer<Void> display, int screen);
typedef _XQueryPointerNative = Int32 Function(
  Pointer<Void> display,
  UnsignedLong window,
  Pointer<UnsignedLong> rootRet,
  Pointer<UnsignedLong> childRet,
  Pointer<Int32> rootX,
  Pointer<Int32> rootY,
  Pointer<Int32> winX,
  Pointer<Int32> winY,
  Pointer<Uint32> mask,
);
typedef _XQueryPointerDart = int Function(
  Pointer<Void> display,
  int window,
  Pointer<UnsignedLong> rootRet,
  Pointer<UnsignedLong> childRet,
  Pointer<Int32> rootX,
  Pointer<Int32> rootY,
  Pointer<Int32> winX,
  Pointer<Int32> winY,
  Pointer<Uint32> mask,
);
typedef _XKeysymToKeycodeNative = Uint8 Function(
    Pointer<Void> display, UnsignedLong keysym);
typedef _XKeysymToKeycodeDart = int Function(
    Pointer<Void> display, int keysym);
typedef _XTestQueryExtensionNative = Int32 Function(
  Pointer<Void> display,
  Pointer<Int32> evBase,
  Pointer<Int32> errBase,
  Pointer<Int32> major,
  Pointer<Int32> minor,
);
typedef _XTestQueryExtensionDart = int Function(
  Pointer<Void> display,
  Pointer<Int32> evBase,
  Pointer<Int32> errBase,
  Pointer<Int32> major,
  Pointer<Int32> minor,
);
typedef _XTestFakeMotionNative = Int32 Function(
  Pointer<Void> display,
  Int32 screen,
  Int32 x,
  Int32 y,
  UnsignedLong delay,
);
typedef _XTestFakeMotionDart = int Function(
  Pointer<Void> display,
  int screen,
  int x,
  int y,
  int delay,
);
typedef _XTestFakeButtonNative = Int32 Function(
  Pointer<Void> display,
  Uint32 button,
  Int32 isPress,
  UnsignedLong delay,
);
typedef _XTestFakeButtonDart = int Function(
  Pointer<Void> display,
  int button,
  int isPress,
  int delay,
);
typedef _XTestFakeKeyNative = Int32 Function(
  Pointer<Void> display,
  Uint32 keycode,
  Int32 isPress,
  UnsignedLong delay,
);
typedef _XTestFakeKeyDart = int Function(
  Pointer<Void> display,
  int keycode,
  int isPress,
  int delay,
);

class _X11Api {
  _X11Api(DynamicLibrary x11, DynamicLibrary xtst)
      : xOpenDisplay =
            x11.lookupFunction<_XOpenDisplayNative, _XOpenDisplayDart>(
                'XOpenDisplay'),
        xCloseDisplay =
            x11.lookupFunction<_XCloseDisplayNative, _XCloseDisplayDart>(
                'XCloseDisplay'),
        xFlush = x11.lookupFunction<_XFlushNative, _XFlushDart>('XFlush'),
        xSync = x11.lookupFunction<_XSyncNative, _XSyncDart>('XSync'),
        xDefaultRootWindow = x11.lookupFunction<_XDefaultRootWindowNative,
            _XDefaultRootWindowDart>('XDefaultRootWindow'),
        xDefaultScreen =
            x11.lookupFunction<_XDefaultScreenNative, _XDefaultScreenDart>(
                'XDefaultScreen'),
        xDisplayWidth =
            x11.lookupFunction<_XDisplaySizeNative, _XDisplaySizeDart>(
                'XDisplayWidth'),
        xDisplayHeight =
            x11.lookupFunction<_XDisplaySizeNative, _XDisplaySizeDart>(
                'XDisplayHeight'),
        xQueryPointer =
            x11.lookupFunction<_XQueryPointerNative, _XQueryPointerDart>(
                'XQueryPointer'),
        xKeysymToKeycode =
            x11.lookupFunction<_XKeysymToKeycodeNative, _XKeysymToKeycodeDart>(
                'XKeysymToKeycode'),
        xTestQueryExtension = xtst.lookupFunction<_XTestQueryExtensionNative,
            _XTestQueryExtensionDart>('XTestQueryExtension'),
        xTestFakeMotionEvent = xtst.lookupFunction<_XTestFakeMotionNative,
            _XTestFakeMotionDart>('XTestFakeMotionEvent'),
        xTestFakeButtonEvent = xtst.lookupFunction<_XTestFakeButtonNative,
            _XTestFakeButtonDart>('XTestFakeButtonEvent'),
        xTestFakeKeyEvent =
            xtst.lookupFunction<_XTestFakeKeyNative, _XTestFakeKeyDart>(
                'XTestFakeKeyEvent');

  final _XOpenDisplayDart xOpenDisplay;
  final _XCloseDisplayDart xCloseDisplay;
  final _XFlushDart xFlush;
  final _XSyncDart xSync;
  final _XDefaultRootWindowDart xDefaultRootWindow;
  final _XDefaultScreenDart xDefaultScreen;
  final _XDisplaySizeDart xDisplayWidth;
  final _XDisplaySizeDart xDisplayHeight;
  final _XQueryPointerDart xQueryPointer;
  final _XKeysymToKeycodeDart xKeysymToKeycode;
  final _XTestQueryExtensionDart xTestQueryExtension;
  final _XTestFakeMotionDart xTestFakeMotionEvent;
  final _XTestFakeButtonDart xTestFakeButtonEvent;
  final _XTestFakeKeyDart xTestFakeKeyEvent;
}

class XtestInjector implements InputInjector {
  XtestInjector._(
    this._api,
    this._display,
    this._screen,
    this._root,
    this._width,
    this._height,
    this._arena,
    this._retRoot,
    this._retChild,
    this._rootX,
    this._rootY,
    this._winX,
    this._winY,
    this._mask,
  );

  final _X11Api _api;
  Pointer<Void> _display;
  final int _screen;
  final int _root;
  final int _width;
  final int _height;
  final NativeArena _arena;
  final Pointer<UnsignedLong> _retRoot;
  final Pointer<UnsignedLong> _retChild;
  final Pointer<Int32> _rootX;
  final Pointer<Int32> _rootY;
  final Pointer<Int32> _winX;
  final Pointer<Int32> _winY;
  final Pointer<Uint32> _mask;

  double _residualX = 0.0;
  double _residualY = 0.0;
  double _residualWheel = 0.0;
  final Set<HcKey> _heldKeys = {};
  final Set<MouseButton> _heldButtons = {};

  @override
  String get name => 'xtest';

  @override
  bool get isAvailable => _display != nullptr;

  static InjectorCreationResult create() {
    final DynamicLibrary x11;
    final DynamicLibrary xtst;
    try {
      x11 = DynamicLibrary.open('libX11.so.6');
    } catch (e) {
      return InjectorCreationResult(
        injector: null,
        reason: 'Could not load libX11.so.6: $e',
      );
    }
    try {
      xtst = DynamicLibrary.open('libXtst.so.6');
    } catch (e) {
      return InjectorCreationResult(
        injector: null,
        reason: 'Could not load libXtst.so.6: $e',
      );
    }

    final _X11Api api;
    try {
      api = _X11Api(x11, xtst);
    } catch (e) {
      return InjectorCreationResult(
        injector: null,
        reason: 'Missing X11/XTest symbol: $e',
      );
    }

    final display = api.xOpenDisplay(nullptr);
    if (display == nullptr) {
      return const InjectorCreationResult(
        injector: null,
        reason: 'No X11 display reachable (DISPLAY unset or Wayland-only).',
      );
    }

    final arena = NativeArena();
    try {
      final evBase = arena.allocate<Int32>(byteSize: 4);
      final errBase = arena.allocate<Int32>(byteSize: 4);
      final major = arena.allocate<Int32>(byteSize: 4);
      final minor = arena.allocate<Int32>(byteSize: 4);

      if (api.xTestQueryExtension(display, evBase, errBase, major, minor) ==
          0) {
        api.xCloseDisplay(display);
        arena.releaseAll();
        return const InjectorCreationResult(
          injector: null,
          reason: 'XTest extension is not present on this X server.',
        );
      }

      final screen = api.xDefaultScreen(display);
      final width = api.xDisplayWidth(display, screen);
      final height = api.xDisplayHeight(display, screen);
      if (width <= 0 || height <= 0) {
        api.xCloseDisplay(display);
        arena.releaseAll();
        return InjectorCreationResult(
          injector: null,
          reason: 'Invalid X11 screen dimensions: ${width}x$height',
        );
      }

      final root = api.xDefaultRootWindow(display);
      final retRoot = arena.allocate<UnsignedLong>(byteSize: 8);
      final retChild = arena.allocate<UnsignedLong>(byteSize: 8);
      final rootX = arena.allocate<Int32>(byteSize: 4);
      final rootY = arena.allocate<Int32>(byteSize: 4);
      final winX = arena.allocate<Int32>(byteSize: 4);
      final winY = arena.allocate<Int32>(byteSize: 4);
      final mask = arena.allocate<Uint32>(byteSize: 4);

      api.xQueryPointer(
          display, root, retRoot, retChild, rootX, rootY, winX, winY, mask);
      final origX = rootX.value;
      final origY = rootY.value;

      final centreX = width ~/ 2;
      final centreY = height ~/ 2;
      final alreadyAtCentre =
          (origX - centreX).abs() < 5 && (origY - centreY).abs() < 5;
      final targetX = alreadyAtCentre ? centreX - 50 : centreX;
      final targetY = centreY;

      api.xTestFakeMotionEvent(display, screen, targetX, targetY, 0);
      api.xFlush(display);
      api.xSync(display, 0);

      api.xQueryPointer(
          display, root, retRoot, retChild, rootX, rootY, winX, winY, mask);
      final movedX = rootX.value;
      final movedY = rootY.value;

      api.xTestFakeMotionEvent(display, screen, origX, origY, 0);
      api.xFlush(display);
      api.xSync(display, 0);

      const minVerifyFraction = 0.6;
      final reqDx = targetX - origX;
      final reqDy = targetY - origY;
      final actDx = movedX - origX;
      final actDy = movedY - origY;

      final xOk = reqDx == 0
          ? (movedX - targetX).abs() <= 2
          : (actDx / reqDx) >= minVerifyFraction;
      final yOk = reqDy == 0
          ? (movedY - targetY).abs() <= 2
          : (actDy / reqDy) >= minVerifyFraction;

      if (!xOk || !yOk) {
        api.xCloseDisplay(display);
        arena.releaseAll();
        return InjectorCreationResult(
          injector: null,
          reason: 'XTest reported success but pointer did not move '
              '(asked $targetX,$targetY, read $movedX,$movedY — Wayland trap).',
        );
      }

      return InjectorCreationResult(
        injector: XtestInjector._(
          api,
          display,
          screen,
          root,
          width,
          height,
          arena,
          retRoot,
          retChild,
          rootX,
          rootY,
          winX,
          winY,
          mask,
        ),
      );
    } catch (e) {
      api.xCloseDisplay(display);
      arena.releaseAll();
      return InjectorCreationResult(
        injector: null,
        reason: 'XTest initialization failed: $e',
      );
    }
  }

  @override
  void send(HcCommand command) {
    if (_display == nullptr) return;
    switch (command.kind) {
      case CommandKind.moveCursor:
        _moveRelative(command.delta);
      case CommandKind.scroll:
        _scroll(command.delta);
      case CommandKind.click:
        _clickOnce(command.button);
      case CommandKind.doubleClick:
        _clickOnce(command.button);
        _clickOnce(command.button);
      case CommandKind.mousePress:
        _buttonDown(command.button);
      case CommandKind.mouseRelease:
        _buttonUp(command.button);
      case CommandKind.keyPress:
        if (command.key != null) _keyDown(command.key!);
      case CommandKind.keyRelease:
        if (command.key != null) _keyUp(command.key!);
      case CommandKind.none:
        break;
    }
  }

  void _moveRelative(NormPoint delta) {
    _api.xQueryPointer(_display, _root, _retRoot, _retChild, _rootX, _rootY,
        _winX, _winY, _mask);
    final curX = _rootX.value;
    final curY = _rootY.value;

    final (dx, nextResX) = _takeWhole(_residualX, delta.x * _width);
    final (dy, nextResY) = _takeWhole(_residualY, delta.y * _height);
    _residualX = nextResX;
    _residualY = nextResY;
    if (dx == 0 && dy == 0) return;

    final targetX = (curX + dx).clamp(0, _width - 1);
    final targetY = (curY + dy).clamp(0, _height - 1);
    _api.xTestFakeMotionEvent(_display, _screen, targetX, targetY, 0);
    _api.xFlush(_display);
  }

  void _scroll(NormPoint delta) {
    const notchesPerScreen = 15.0;
    final (notches, nextRes) =
        _takeWhole(_residualWheel, -delta.y * notchesPerScreen);
    _residualWheel = nextRes;
    if (notches == 0) return;

    final button = notches > 0 ? 4 : 5;
    final count = notches.abs();
    for (var i = 0; i < count; i++) {
      _api.xTestFakeButtonEvent(_display, button, 1, 0);
      _api.xTestFakeButtonEvent(_display, button, 0, 0);
    }
    _api.xFlush(_display);
    _api.xSync(_display, 0);
  }

  void _clickOnce(MouseButton button) {
    final code = _toButtonNumber(button);
    _api.xTestFakeButtonEvent(_display, code, 1, 0);
    _api.xFlush(_display);
    _api.xSync(_display, 0);
    _api.xTestFakeButtonEvent(_display, code, 0, 0);
    _api.xFlush(_display);
    _api.xSync(_display, 0);
  }

  void _buttonDown(MouseButton button) {
    final code = _toButtonNumber(button);
    _api.xTestFakeButtonEvent(_display, code, 1, 0);
    _api.xFlush(_display);
    _heldButtons.add(button);
  }

  void _buttonUp(MouseButton button) {
    final code = _toButtonNumber(button);
    _api.xTestFakeButtonEvent(_display, code, 0, 0);
    _api.xFlush(_display);
    _heldButtons.remove(button);
  }

  void _keyDown(HcKey key) {
    final keycode = _api.xKeysymToKeycode(_display, _toKeysym(key));
    if (keycode == 0) return;
    _api.xTestFakeKeyEvent(_display, keycode, 1, 0);
    _api.xFlush(_display);
    _heldKeys.add(key);
  }

  void _keyUp(HcKey key) {
    final keycode = _api.xKeysymToKeycode(_display, _toKeysym(key));
    if (keycode != 0) {
      _api.xTestFakeKeyEvent(_display, keycode, 0, 0);
      _api.xFlush(_display);
    }
    _heldKeys.remove(key);
  }

  @override
  void releaseAll() {
    if (_display == nullptr) return;
    for (final key in _heldKeys.toList()) {
      _keyUp(key);
    }
    for (final button in _heldButtons.toList()) {
      _buttonUp(button);
    }
    for (final button in MouseButton.values) {
      _api.xTestFakeButtonEvent(_display, _toButtonNumber(button), 0, 0);
    }
    _heldButtons.clear();
    _api.xFlush(_display);
    _api.xSync(_display, 0);
  }

  @override
  void dispose() {
    if (_display == nullptr) return;
    releaseAll();
    _api.xCloseDisplay(_display);
    _display = nullptr;
    _arena.releaseAll();
  }
}

(int, double) _takeWhole(double residual, double amount) {
  final total = residual + amount;
  if (!total.isFinite) return (0, 0.0);
  final whole = total.truncate();
  return (whole, total - whole);
}

int _toButtonNumber(MouseButton button) => switch (button) {
      MouseButton.left => 1,
      MouseButton.right => 3,
      MouseButton.middle => 2,
    };

int _toKeysym(HcKey key) => switch (key) {
      HcKey.arrowUp => 0xff52,
      HcKey.arrowDown => 0xff54,
      HcKey.arrowLeft => 0xff51,
      HcKey.arrowRight => 0xff53,
      HcKey.printScreen => 0xff61,
      HcKey.escape => 0xff1b,
      HcKey.enter => 0xff0d,
      HcKey.space => 0x0020,
      HcKey.tab => 0xff09,
      HcKey.keyW => 0x0077,
      HcKey.keyA => 0x0061,
      HcKey.keyS => 0x0073,
      HcKey.keyD => 0x0064,
    };
