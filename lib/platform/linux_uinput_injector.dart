/// Linux `/dev/uinput` virtual mouse + keyboard injector via `libc` `dart:ffi`.
///
/// Works on both Wayland and X11. Requires write permission on `/dev/uinput`;
/// refuses with the exact `udev` setup steps when denied.
library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import '../domain/command.dart';
import '../domain/observation.dart';
import '../tracker/ht_loader.dart';
import 'input_injector.dart';
import 'screen_size.dart';

const int _oWronly = 0x1;
const int _oNonblock = 0x800;
const int _eacces = 13;
const int _eperm = 1;
const int _enoent = 2;

const int _uiSetEvbit = 0x40045564;
const int _uiSetKeybit = 0x40045565;
const int _uiSetRelbit = 0x40045566;
const int _uiDevSetup = 0x405c5503;
const int _uiDevCreate = 0x5501;
const int _uiDevDestroy = 0x5502;

const int _sizeofUinputSetup = 92;
const int _sizeofInputEvent = 24;

const int _busVirtual = 0x6;
const int _evSyn = 0;
const int _evKey = 1;
const int _evRel = 2;
const int _synReport = 0;
const int _relX = 0;
const int _relY = 1;
const int _relWheel = 8;

const int _btnLeft = 0x110;
const int _btnRight = 0x111;
const int _btnMiddle = 0x112;

const List<int> _relAxes = [_relX, _relY, _relWheel];
const List<int> _keyCodes = [
  _btnLeft,
  _btnRight,
  _btnMiddle,
  103, // KEY_UP
  108, // KEY_DOWN
  105, // KEY_LEFT
  106, // KEY_RIGHT
  99, // KEY_SYSRQ
  1, // KEY_ESC
  28, // KEY_ENTER
  57, // KEY_SPACE
  15, // KEY_TAB
  17, // KEY_W
  30, // KEY_A
  31, // KEY_S
  32, // KEY_D
];

const String _kUdevAdvice =
    '/dev/uinput is root-only by default. Grant access once:\n'
    '  echo \'KERNEL=="uinput", GROUP="input", MODE="0660", '
    'OPTIONS+="static_node=uinput"\' | '
    'sudo tee /etc/udev/rules.d/99-hand-controller-uinput.rules\n'
    '  sudo usermod -aG input "\$USER"\n'
    '  sudo udevadm control --reload-rules && sudo udevadm trigger';

typedef _OpenNative = Int32 Function(Pointer<Uint8> path, Int32 flags);
typedef _OpenDart = int Function(Pointer<Uint8> path, int flags);
typedef _CloseNative = Int32 Function(Int32 fd);
typedef _CloseDart = int Function(int fd);
typedef _WriteNative = IntPtr Function(
    Int32 fd, Pointer<Uint8> buf, Size count);
typedef _WriteDart = int Function(int fd, Pointer<Uint8> buf, int count);
typedef _IoctlValNative = Int32 Function(
    Int32 fd, UnsignedLong req, Int32 val);
typedef _IoctlValDart = int Function(int fd, int req, int val);
typedef _IoctlPtrNative = Int32 Function(
    Int32 fd, UnsignedLong req, Pointer<Void> arg);
typedef _IoctlPtrDart = int Function(int fd, int req, Pointer<Void> arg);
typedef _ErrnoLocationNative = Pointer<Int32> Function();
typedef _ErrnoLocationDart = Pointer<Int32> Function();
typedef _StrerrorNative = Pointer<Uint8> Function(Int32 errnum);
typedef _StrerrorDart = Pointer<Uint8> Function(int errnum);

final _libc = DynamicLibrary.process();
final _open = _libc.lookupFunction<_OpenNative, _OpenDart>('open');
final _close = _libc.lookupFunction<_CloseNative, _CloseDart>('close');
final _write = _libc.lookupFunction<_WriteNative, _WriteDart>('write');
final _ioctlVal =
    _libc.lookupFunction<_IoctlValNative, _IoctlValDart>('ioctl');
final _ioctlPtr =
    _libc.lookupFunction<_IoctlPtrNative, _IoctlPtrDart>('ioctl');
final _errnoPtr =
    _libc.lookupFunction<_ErrnoLocationNative, _ErrnoLocationDart>(
        '__errno_location');
final _strerror =
    _libc.lookupFunction<_StrerrorNative, _StrerrorDart>('strerror');

int _lastErrno() => _errnoPtr().value;
String _errText(int err) => fromNativeUtf8(_strerror(err), 256);

class UinputInjector implements InputInjector {
  UinputInjector._(
    this._fd,
    this._screenWidth,
    this._screenHeight,
    this._arena,
    this._evPtr,
  );

  int _fd;
  final int _screenWidth;
  final int _screenHeight;
  final NativeArena _arena;
  final Pointer<Uint8> _evPtr;

  double _residualX = 0.0;
  double _residualY = 0.0;
  double _residualWheel = 0.0;
  final Set<HcKey> _heldKeys = {};
  final Set<MouseButton> _heldButtons = {};

  @override
  String get name => 'uinput';

  @override
  bool get isAvailable => _fd >= 0;

  static InjectorCreationResult create() {
    final screen = detectLinuxScreenSize() ?? (width: 1920, height: 1080);
    final arena = NativeArena();
    var fd = -1;
    try {
      fd = _open(arena.toUtf8('/dev/uinput'), _oWronly | _oNonblock);
      if (fd < 0) {
        final err = _lastErrno();
        final buf = StringBuffer(
            'Could not open /dev/uinput: ${_errText(err)}');
        if (err == _eacces || err == _eperm) {
          buf.write('\n$_kUdevAdvice');
        } else if (err == _enoent) {
          buf.write('\nLoad module with: sudo modprobe uinput');
        }
        arena.releaseAll();
        return InjectorCreationResult(injector: null, reason: buf.toString());
      }

      for (final bit in [_evKey, _evRel, _evSyn]) {
        if (_ioctlVal(fd, _uiSetEvbit, bit) < 0) {
          final err = _lastErrno();
          _close(fd);
          arena.releaseAll();
          return InjectorCreationResult(
            injector: null,
            reason: 'UI_SET_EVBIT failed: ${_errText(err)}',
          );
        }
      }
      for (final bit in _relAxes) {
        _ioctlVal(fd, _uiSetRelbit, bit);
      }
      for (final bit in _keyCodes) {
        _ioctlVal(fd, _uiSetKeybit, bit);
      }

      final setupPtr = arena.allocateBytes(_sizeofUinputSetup);
      final setupBytes = setupPtr.asTypedList(_sizeofUinputSetup);
      final setup = ByteData.sublistView(setupBytes);
      setup.setUint16(0, _busVirtual, Endian.host);
      setup.setUint16(2, 0x1d6b, Endian.host);
      setup.setUint16(4, 0x0001, Endian.host);
      setup.setUint16(6, 1, Endian.host);
      final devName = utf8.encode('hand-controller virtual input');
      setupBytes.setRange(8, 8 + devName.length, devName);

      if (_ioctlPtr(fd, _uiDevSetup, setupPtr.cast()) < 0) {
        final err = _lastErrno();
        _close(fd);
        arena.releaseAll();
        return InjectorCreationResult(
          injector: null,
          reason: 'UI_DEV_SETUP failed: ${_errText(err)}',
        );
      }
      if (_ioctlVal(fd, _uiDevCreate, 0) < 0) {
        final err = _lastErrno();
        _close(fd);
        arena.releaseAll();
        return InjectorCreationResult(
          injector: null,
          reason: 'UI_DEV_CREATE failed: ${_errText(err)}',
        );
      }

      // Let udev/libinput register the new virtual device before emitting.
      sleep(const Duration(milliseconds: 400));

      final runtimeArena = NativeArena();
      final evPtr = runtimeArena.allocateBytes(_sizeofInputEvent);
      arena.releaseAll();
      return InjectorCreationResult(
        injector: UinputInjector._(
          fd,
          screen.width,
          screen.height,
          runtimeArena,
          evPtr,
        ),
      );
    } catch (e) {
      if (fd >= 0) _close(fd);
      arena.releaseAll();
      return InjectorCreationResult(
        injector: null,
        reason: 'uinput setup failed: $e',
      );
    }
  }

  void _emit(int type, int code, int value) {
    if (_fd < 0) return;
    final bytes = _evPtr.asTypedList(_sizeofInputEvent);
    bytes.fillRange(0, _sizeofInputEvent, 0);
    final data = ByteData.sublistView(bytes);
    data.setUint16(16, type, Endian.host);
    data.setUint16(18, code, Endian.host);
    data.setInt32(20, value, Endian.host);
    _write(_fd, _evPtr, _sizeofInputEvent);
  }

  void _syn() => _emit(_evSyn, _synReport, 0);

  @override
  void send(HcCommand command) {
    if (_fd < 0) return;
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
    final (dx, nextX) = _takeWhole(_residualX, delta.x * _screenWidth);
    final (dy, nextY) = _takeWhole(_residualY, delta.y * _screenHeight);
    _residualX = nextX;
    _residualY = nextY;
    if (dx == 0 && dy == 0) return;
    if (dx != 0) _emit(_evRel, _relX, dx);
    if (dy != 0) _emit(_evRel, _relY, dy);
    _syn();
  }

  void _scroll(NormPoint delta) {
    const notchesPerScreen = 15.0;
    final (notches, nextW) =
        _takeWhole(_residualWheel, -delta.y * notchesPerScreen);
    _residualWheel = nextW;
    if (notches == 0) return;
    _emit(_evRel, _relWheel, notches);
    _syn();
  }

  void _clickOnce(MouseButton button) {
    final code = _toButtonCode(button);
    _emit(_evKey, code, 1);
    _syn();
    _emit(_evKey, code, 0);
    _syn();
  }

  void _buttonDown(MouseButton button) {
    _emit(_evKey, _toButtonCode(button), 1);
    _syn();
    _heldButtons.add(button);
  }

  void _buttonUp(MouseButton button) {
    _emit(_evKey, _toButtonCode(button), 0);
    _syn();
    _heldButtons.remove(button);
  }

  void _keyDown(HcKey key) {
    _emit(_evKey, _toKeyCode(key), 1);
    _syn();
    _heldKeys.add(key);
  }

  void _keyUp(HcKey key) {
    _emit(_evKey, _toKeyCode(key), 0);
    _syn();
    _heldKeys.remove(key);
  }

  @override
  void releaseAll() {
    if (_fd < 0) return;
    for (final key in _heldKeys.toList()) {
      _keyUp(key);
    }
    for (final button in _heldButtons.toList()) {
      _buttonUp(button);
    }
    for (final button in MouseButton.values) {
      _emit(_evKey, _toButtonCode(button), 0);
      _syn();
    }
    _heldButtons.clear();
  }

  @override
  void dispose() {
    if (_fd < 0) return;
    releaseAll();
    sleep(const Duration(milliseconds: 30));
    _ioctlVal(_fd, _uiDevDestroy, 0);
    _close(_fd);
    _fd = -1;
    _arena.releaseAll();
  }
}

(int, double) _takeWhole(double residual, double amount) {
  final total = residual + amount;
  if (!total.isFinite) return (0, 0.0);
  final whole = total.truncate();
  return (whole, total - whole);
}

int _toButtonCode(MouseButton button) => switch (button) {
      MouseButton.left => _btnLeft,
      MouseButton.right => _btnRight,
      MouseButton.middle => _btnMiddle,
    };

int _toKeyCode(HcKey key) => switch (key) {
      HcKey.arrowUp => 103,
      HcKey.arrowDown => 108,
      HcKey.arrowLeft => 105,
      HcKey.arrowRight => 106,
      HcKey.printScreen => 99,
      HcKey.escape => 1,
      HcKey.enter => 28,
      HcKey.space => 57,
      HcKey.tab => 15,
      HcKey.keyW => 17,
      HcKey.keyA => 30,
      HcKey.keyS => 31,
      HcKey.keyD => 32,
    };
