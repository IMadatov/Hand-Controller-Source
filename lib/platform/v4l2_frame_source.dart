/// Linux V4L2 YUYV webcam capture via `libc` `dart:ffi` (zero OpenCV).
library;

import 'dart:ffi';
import 'dart:typed_data';

import '../tracker/ht_loader.dart';
import 'frame_source.dart';

// Linux x86_64 constants verified against <fcntl.h>, <sys/mman.h>, <poll.h>,
// and <linux/videodev2.h>.
const int _oRdwr = 0x2;
const int _oNonblock = 0x800;
const int _protRw = 0x3;
const int _mapShared = 0x1;
const int _pollin = 0x1;
const int _eintr = 4;
const int _eagain = 11;

const int _vidiocSFmt = 0xc0d05605;
const int _vidiocReqbufs = 0xc0145608;
const int _vidiocQuerybuf = 0xc0585609;
const int _vidiocQbuf = 0xc058560f;
const int _vidiocDqbuf = 0xc0585611;
const int _vidiocStreamon = 0x40045612;
const int _vidiocStreamoff = 0x40045613;

const int _bufTypeCapture = 1;
const int _pixFmtYuyv = 0x56595559; // 'YUYV'
const int _memoryMmap = 1;
const int _fieldAny = 0;

const int _sizeofPollfd = 8;
const int _sizeofV4l2Format = 208;
const int _sizeofV4l2Reqbufs = 20;
const int _sizeofV4l2Buffer = 88;

typedef _OpenNative = Int32 Function(Pointer<Uint8> path, Int32 flags);
typedef _OpenDart = int Function(Pointer<Uint8> path, int flags);
typedef _CloseNative = Int32 Function(Int32 fd);
typedef _CloseDart = int Function(int fd);
typedef _IoctlNative = Int32 Function(
    Int32 fd, UnsignedLong req, Pointer<Void> arg);
typedef _IoctlDart = int Function(int fd, int req, Pointer<Void> arg);
typedef _MmapNative = Pointer<Uint8> Function(
    Pointer<Void> addr, Size len, Int32 prot, Int32 flags, Int32 fd, Int64 off);
typedef _MmapDart = Pointer<Uint8> Function(
    Pointer<Void> addr, int len, int prot, int flags, int fd, int off);
typedef _MunmapNative = Int32 Function(Pointer<Void> addr, Size len);
typedef _MunmapDart = int Function(Pointer<Void> addr, int len);
typedef _PollNative = Int32 Function(
    Pointer<Uint8> fds, UnsignedLong nfds, Int32 timeoutMs);
typedef _PollDart = int Function(Pointer<Uint8> fds, int nfds, int timeoutMs);
typedef _ErrnoLocationNative = Pointer<Int32> Function();
typedef _ErrnoLocationDart = Pointer<Int32> Function();
typedef _StrerrorNative = Pointer<Uint8> Function(Int32 errnum);
typedef _StrerrorDart = Pointer<Uint8> Function(int errnum);

final _libc = DynamicLibrary.process();
final _open = _libc.lookupFunction<_OpenNative, _OpenDart>('open');
final _close = _libc.lookupFunction<_CloseNative, _CloseDart>('close');
final _ioctl = _libc.lookupFunction<_IoctlNative, _IoctlDart>('ioctl');
final _mmap = _libc.lookupFunction<_MmapNative, _MmapDart>('mmap');
final _munmap = _libc.lookupFunction<_MunmapNative, _MunmapDart>('munmap');
final _poll = _libc.lookupFunction<_PollNative, _PollDart>('poll');
final _errnoPtr =
    _libc.lookupFunction<_ErrnoLocationNative, _ErrnoLocationDart>(
        '__errno_location');
final _strerror =
    _libc.lookupFunction<_StrerrorNative, _StrerrorDart>('strerror');

int _lastErrno() => _errnoPtr().value;

String _errText(int err) => fromNativeUtf8(_strerror(err), 256);

int _xioctl(int fd, int req, Pointer<Void> arg) {
  int r;
  do {
    r = _ioctl(fd, req, arg);
  } while (r == -1 && _lastErrno() == _eintr);
  return r;
}

class _MmapBuffer {
  _MmapBuffer(this.start, this.length);
  final Pointer<Uint8> start;
  final int length;
}

class V4l2FrameSource implements FrameSource {
  V4l2FrameSource._(
    this._fd,
    this._srcWidth,
    this._srcHeight,
    this._decimate,
    this._bytesPerLine,
    this._buffers,
    this._scratchArena,
    this._bufPtr,
    this._nextBufPtr,
    this._pollPtr,
  )   : width = _decimate ? (_srcWidth >> 1) : _srcWidth,
        height = _decimate ? (_srcHeight >> 1) : _srcHeight;

  final int _fd;
  final int _srcWidth;
  final int _srcHeight;
  final bool _decimate;
  @override
  final int width;
  @override
  final int height;
  final int _bytesPerLine;
  final List<_MmapBuffer> _buffers;
  final NativeArena _scratchArena;
  final Pointer<Uint8> _bufPtr;
  final Pointer<Uint8> _nextBufPtr;
  final Pointer<Uint8> _pollPtr;
  int _lastDroppedCount = 0;
  bool _closed = false;

  int get lastDroppedCount => _lastDroppedCount;

  static V4l2FrameSource open(
    String devicePath, {
    int requestedWidth = 1280,
    int requestedHeight = 720,
  }) {
    final arena = NativeArena();
    var fd = -1;
    final buffers = <_MmapBuffer>[];
    try {
      fd = _open(arena.toUtf8(devicePath), _oRdwr | _oNonblock);
      if (fd < 0) {
        throw StateError(
            'Could not open $devicePath: ${_errText(_lastErrno())}');
      }

      final fmtPtr = arena.allocateBytes(_sizeofV4l2Format);
      final fmtBytes = fmtPtr.asTypedList(_sizeofV4l2Format);
      final fmt = ByteData.sublistView(fmtBytes);
      fmt.setUint32(0, _bufTypeCapture, Endian.host);
      fmt.setUint32(8, requestedWidth, Endian.host);
      fmt.setUint32(12, requestedHeight, Endian.host);
      fmt.setUint32(16, _pixFmtYuyv, Endian.host);
      fmt.setUint32(20, _fieldAny, Endian.host);

      if (_xioctl(fd, _vidiocSFmt, fmtPtr.cast()) < 0) {
        throw StateError(
            'VIDIOC_S_FMT failed on $devicePath: ${_errText(_lastErrno())}');
      }
      if (fmt.getUint32(16, Endian.host) != _pixFmtYuyv) {
        throw StateError('$devicePath does not support YUYV pixel format');
      }

      final srcWidth = fmt.getUint32(8, Endian.host);
      final srcHeight = fmt.getUint32(12, Endian.host);
      var bytesPerLine = fmt.getUint32(24, Endian.host);
      if (bytesPerLine < srcWidth * 2) bytesPerLine = srcWidth * 2;
      final decimate = srcWidth >= 1280 &&
          srcHeight >= 720 &&
          (srcWidth & 1) == 0 &&
          (srcHeight & 1) == 0;

      final reqPtr = arena.allocateBytes(_sizeofV4l2Reqbufs);
      final req = ByteData.sublistView(reqPtr.asTypedList(_sizeofV4l2Reqbufs));
      req.setUint32(0, 4, Endian.host);
      req.setUint32(4, _bufTypeCapture, Endian.host);
      req.setUint32(8, _memoryMmap, Endian.host);
      if (_xioctl(fd, _vidiocReqbufs, reqPtr.cast()) < 0 ||
          req.getUint32(0, Endian.host) < 2) {
        throw StateError(
            'VIDIOC_REQBUFS failed on $devicePath: ${_errText(_lastErrno())}');
      }

      final bufCount = req.getUint32(0, Endian.host);
      final bufPtr = arena.allocateBytes(_sizeofV4l2Buffer);
      final bufBytes = bufPtr.asTypedList(_sizeofV4l2Buffer);
      final bufData = ByteData.sublistView(bufBytes);

      for (var i = 0; i < bufCount; i++) {
        bufBytes.fillRange(0, _sizeofV4l2Buffer, 0);
        bufData.setUint32(0, i, Endian.host);
        bufData.setUint32(4, _bufTypeCapture, Endian.host);
        bufData.setUint32(60, _memoryMmap, Endian.host);
        if (_xioctl(fd, _vidiocQuerybuf, bufPtr.cast()) < 0) {
          throw StateError(
              'VIDIOC_QUERYBUF failed: ${_errText(_lastErrno())}');
        }
        final length = bufData.getUint32(72, Endian.host);
        final offset = bufData.getUint32(64, Endian.host);
        final mapped =
            _mmap(nullptr, length, _protRw, _mapShared, fd, offset);
        if (mapped.address == -1) {
          throw StateError('mmap failed: ${_errText(_lastErrno())}');
        }
        buffers.add(_MmapBuffer(mapped, length));
      }

      for (var i = 0; i < bufCount; i++) {
        bufBytes.fillRange(0, _sizeofV4l2Buffer, 0);
        bufData.setUint32(0, i, Endian.host);
        bufData.setUint32(4, _bufTypeCapture, Endian.host);
        bufData.setUint32(60, _memoryMmap, Endian.host);
        if (_xioctl(fd, _vidiocQbuf, bufPtr.cast()) < 0) {
          throw StateError('VIDIOC_QBUF failed: ${_errText(_lastErrno())}');
        }
      }

      final typePtr = arena.allocate<Int32>(byteSize: 4);
      typePtr.value = _bufTypeCapture;
      if (_xioctl(fd, _vidiocStreamon, typePtr.cast()) < 0) {
        throw StateError('VIDIOC_STREAMON failed: ${_errText(_lastErrno())}');
      }

      final scratch = NativeArena();
      final runtimeBuf = scratch.allocateBytes(_sizeofV4l2Buffer);
      final nextRuntimeBuf = scratch.allocateBytes(_sizeofV4l2Buffer);
      final pollPtr = scratch.allocateBytes(_sizeofPollfd);
      final pollData = ByteData.sublistView(pollPtr.asTypedList(_sizeofPollfd));
      pollData.setInt32(0, fd, Endian.host);
      pollData.setInt16(4, _pollin, Endian.host);
      pollData.setInt16(6, 0, Endian.host);

      arena.releaseAll();
      return V4l2FrameSource._(
        fd,
        srcWidth,
        srcHeight,
        decimate,
        bytesPerLine,
        buffers,
        scratch,
        runtimeBuf,
        nextRuntimeBuf,
        pollPtr,
      );
    } catch (_) {
      for (final b in buffers) {
        _munmap(b.start.cast(), b.length);
      }
      if (fd >= 0) _close(fd);
      arena.releaseAll();
      rethrow;
    }
  }

  @override
  bool grabRgb(
    Pointer<Uint8> dst, {
    bool mirror = true,
    Pointer<Int32>? stopFlag,
  }) {
    if (_closed) return false;

    final bufBytes = _bufPtr.asTypedList(_sizeofV4l2Buffer);
    final bufData = ByteData.sublistView(bufBytes);
    final nextBytes = _nextBufPtr.asTypedList(_sizeofV4l2Buffer);
    final nextData = ByteData.sublistView(nextBytes);
    final dstBytes = dst.asTypedList(width * height * 3);

    void prepareBuf(Uint8List bytes, ByteData data, [int index = 0]) {
      bytes.fillRange(0, _sizeofV4l2Buffer, 0);
      data.setUint32(0, index, Endian.host);
      data.setUint32(4, _bufTypeCapture, Endian.host);
      data.setUint32(60, _memoryMmap, Endian.host);
    }

    while (true) {
      if (stopFlag != null && stopFlag.value != 0) return false;

      final pr = _poll(_pollPtr, 1, 20);
      if (pr < 0) {
        final err = _lastErrno();
        if (err == _eintr) continue;
        throw StateError('poll failed: ${_errText(err)}');
      }
      if (pr == 0) continue;

      prepareBuf(bufBytes, bufData);
      if (_xioctl(_fd, _vidiocDqbuf, _bufPtr.cast()) < 0) {
        final err = _lastErrno();
        if (err == _eagain) continue;
        throw StateError('VIDIOC_DQBUF failed: ${_errText(err)}');
      }

      var currentIndex = bufData.getUint32(0, Endian.host);
      var dropped = 0;

      // Drain any already-queued newer frames so tracking stays on the
      // freshest hardware image without waiting behind old buffers.
      for (var n = 0; n < _buffers.length; n++) {
        prepareBuf(nextBytes, nextData);
        if (_xioctl(_fd, _vidiocDqbuf, _nextBufPtr.cast()) < 0) {
          final err = _lastErrno();
          if (err == _eagain) break;
          prepareBuf(bufBytes, bufData, currentIndex);
          _xioctl(_fd, _vidiocQbuf, _bufPtr.cast());
          throw StateError('VIDIOC_DQBUF drain failed: ${_errText(err)}');
        }

        prepareBuf(bufBytes, bufData, currentIndex);
        if (_xioctl(_fd, _vidiocQbuf, _bufPtr.cast()) < 0) {
          final nextIndex = nextData.getUint32(0, Endian.host);
          prepareBuf(nextBytes, nextData, nextIndex);
          _xioctl(_fd, _vidiocQbuf, _nextBufPtr.cast());
          throw StateError(
              'VIDIOC_QBUF drop requeue failed: ${_errText(_lastErrno())}');
        }
        currentIndex = nextData.getUint32(0, Endian.host);
        dropped++;
      }

      final mapped = _buffers[currentIndex];
      final srcBytes = mapped.start.asTypedList(_bytesPerLine * _srcHeight);
      if (_decimate) {
        _convertYuyvToRgbHalf(
          srcBytes,
          width,
          height,
          _bytesPerLine,
          mirror,
          dstBytes,
        );
      } else {
        _convertYuyvToRgb(
          srcBytes,
          _srcWidth,
          _srcHeight,
          _bytesPerLine,
          mirror,
          dstBytes,
        );
      }

      prepareBuf(bufBytes, bufData, currentIndex);
      if (_xioctl(_fd, _vidiocQbuf, _bufPtr.cast()) < 0) {
        throw StateError('VIDIOC_QBUF requeue failed: ${_errText(_lastErrno())}');
      }
      _lastDroppedCount = dropped;
      return true;
    }
  }

  @override
  void close() {
    if (_closed) return;
    _closed = true;
    final typePtr = _scratchArena.allocate<Int32>(byteSize: 4);
    typePtr.value = _bufTypeCapture;
    _xioctl(_fd, _vidiocStreamoff, typePtr.cast());
    for (final b in _buffers) {
      _munmap(b.start.cast(), b.length);
    }
    _buffers.clear();
    _close(_fd);
    _scratchArena.releaseAll();
  }
}

@pragma('vm:prefer-inline')
int _clampByte(int v) => v < 0 ? 0 : (v > 255 ? 255 : v);

void _convertYuyvToRgbHalf(
  Uint8List src,
  int dstWidth,
  int dstHeight,
  int bytesPerLine,
  bool mirror,
  Uint8List dst,
) {
  for (var dstY = 0; dstY < dstHeight; dstY++) {
    final rowOffset = (dstY * 2) * bytesPerLine;
    final outRowOffset = dstY * dstWidth * 3;
    for (var dstX = 0; dstX < dstWidth; dstX++) {
      final p = rowOffset + dstX * 4;
      final y = (src[p] + src[p + 2]) >> 1;
      final u = src[p + 1];
      final v = src[p + 3];

      final c = y - 16;
      final d = u - 128;
      final e = v - 128;

      final r = _clampByte((298 * c + 409 * e + 128) >> 8);
      final g = _clampByte((298 * c - 100 * d - 208 * e + 128) >> 8);
      final b = _clampByte((298 * c + 516 * d + 128) >> 8);

      final outX = mirror ? (dstWidth - 1 - dstX) : dstX;
      final o = outRowOffset + outX * 3;
      dst[o] = r;
      dst[o + 1] = g;
      dst[o + 2] = b;
    }
  }
}

void _convertYuyvToRgb(
  Uint8List src,
  int width,
  int height,
  int bytesPerLine,
  bool mirror,
  Uint8List dst,
) {
  for (var y = 0; y < height; y++) {
    final rowOffset = y * bytesPerLine;
    final outRowOffset = y * width * 3;
    for (var x = 0; x + 1 < width; x += 2) {
      final p = rowOffset + x * 2;
      final y0 = src[p];
      final u = src[p + 1];
      final y1 = src[p + 2];
      final v = src[p + 3];

      final c0 = y0 - 16;
      final c1 = y1 - 16;
      final d = u - 128;
      final e = v - 128;

      final r0 = _clampByte((298 * c0 + 409 * e + 128) >> 8);
      final g0 = _clampByte((298 * c0 - 100 * d - 208 * e + 128) >> 8);
      final b0 = _clampByte((298 * c0 + 516 * d + 128) >> 8);

      final r1 = _clampByte((298 * c1 + 409 * e + 128) >> 8);
      final g1 = _clampByte((298 * c1 - 100 * d - 208 * e + 128) >> 8);
      final b1 = _clampByte((298 * c1 + 516 * d + 128) >> 8);

      final dstX0 = mirror ? (width - 1 - x) : x;
      final dstX1 = mirror ? (width - 2 - x) : (x + 1);

      final o0 = outRowOffset + dstX0 * 3;
      dst[o0] = r0;
      dst[o0 + 1] = g0;
      dst[o0 + 2] = b0;

      final o1 = outRowOffset + dstX1 * 3;
      dst[o1] = r1;
      dst[o1 + 1] = g1;
      dst[o1 + 2] = b1;
    }
  }
}
