// Apple 二進位 plist（bplist00）解析器，只做讀取。
// Procreate 筆刷裡的 Brush.archive 就是這種格式（NSKeyedArchiver）。

import 'dart:convert';
import 'dart:typed_data';

/// NSKeyedArchiver 用來指向 $objects 裡某個物件的參照。
class PlistUid {
  final int value;
  const PlistUid(this.value);

  @override
  bool operator ==(Object other) => other is PlistUid && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'UID($value)';
}

/// 解析失敗會丟 FormatException。
Object? parseBinaryPlist(Uint8List bytes) {
  if (bytes.length < 40 || ascii.decode(bytes.sublist(0, 6), allowInvalid: true) != 'bplist') {
    throw const FormatException('not a binary plist');
  }
  final data = ByteData.sublistView(bytes);
  final t = bytes.length - 32;
  final offsetSize = bytes[t + 6];
  final refSize = bytes[t + 7];
  final numObjects = _uint(data, t + 8, 8);
  final topObject = _uint(data, t + 16, 8);
  final tableOffset = _uint(data, t + 24, 8);
  if (numObjects <= 0 || tableOffset + numObjects * offsetSize > t) {
    throw const FormatException('bad plist trailer');
  }
  final offsets = [for (var i = 0; i < numObjects; i++) _uint(data, tableOffset + i * offsetSize, offsetSize)];

  final cache = <int, Object?>{};
  final inProgress = <int>{};

  Object? read(int index) {
    if (index < 0 || index >= numObjects) throw const FormatException('bad object ref');
    if (cache.containsKey(index)) return cache[index];
    if (!inProgress.add(index)) throw const FormatException('cyclic plist');
    var pos = offsets[index];
    final marker = bytes[pos];
    final type = marker >> 4;
    final info = marker & 0x0f;

    int length() {
      if (info != 0x0f) {
        pos += 1;
        return info;
      }
      final intMarker = bytes[pos + 1];
      final n = 1 << (intMarker & 0x0f);
      final v = _uint(data, pos + 2, n);
      pos += 2 + n;
      return v;
    }

    Object? value;
    switch (type) {
      case 0x0:
        value = switch (info) { 0x8 => false, 0x9 => true, _ => null };
      case 0x1:
        final n = 1 << info;
        value = n == 8 ? data.getInt64(pos + 1) : _uint(data, pos + 1, n);
      case 0x2:
        value = info == 2 ? data.getFloat32(pos + 1) : data.getFloat64(pos + 1);
      case 0x3:
        // 從 2001-01-01 起算的秒數。
        value = DateTime.utc(2001).add(Duration(microseconds: (data.getFloat64(pos + 1) * 1e6).round()));
      case 0x4:
        final n = length();
        value = Uint8List.fromList(bytes.sublist(pos, pos + n));
      case 0x5:
        final n = length();
        value = latin1.decode(bytes.sublist(pos, pos + n));
      case 0x6:
        final n = length();
        final units = [for (var i = 0; i < n; i++) data.getUint16(pos + i * 2)];
        value = String.fromCharCodes(units);
      case 0x8:
        value = PlistUid(_uint(data, pos + 1, info + 1));
      case 0xA:
      case 0xC:
        final n = length();
        value = [for (var i = 0; i < n; i++) read(_uint(data, pos + i * refSize, refSize))];
      case 0xD:
        final n = length();
        final map = <String, Object?>{};
        for (var i = 0; i < n; i++) {
          final k = read(_uint(data, pos + i * refSize, refSize));
          final v = read(_uint(data, pos + (n + i) * refSize, refSize));
          map['$k'] = v;
        }
        value = map;
      default:
        throw FormatException('unsupported plist type 0x${type.toRadixString(16)}');
    }
    inProgress.remove(index);
    cache[index] = value;
    return value;
  }

  return read(topObject);
}

int _uint(ByteData d, int offset, int size) {
  switch (size) {
    case 1:
      return d.getUint8(offset);
    case 2:
      return d.getUint16(offset);
    case 4:
      return d.getUint32(offset);
    case 8:
      return d.getInt64(offset);
  }
  var v = 0;
  for (var i = 0; i < size; i++) {
    v = (v << 8) | d.getUint8(offset + i);
  }
  return v;
}

/// 把 NSKeyedArchiver 的根物件攤開成一般的 Map（只往下解一層，值是數字／字串／布林）。
Map<String, Object?> unarchiveRoot(Object? plist) {
  if (plist is! Map<String, Object?>) throw const FormatException('not a keyed archive');
  final objects = plist[r'$objects'];
  final top = plist[r'$top'];
  if (objects is! List || top is! Map) throw const FormatException('not a keyed archive');
  final rootRef = top['root'] ?? top.values.whereType<PlistUid>().firstOrNull;

  Object? resolve(Object? v, [int depth = 0]) {
    if (v is PlistUid) {
      if (v.value < 0 || v.value >= objects.length) return null;
      final o = objects[v.value];
      if (o == r'$null') return null;
      if (depth > 2) return o;
      if (o is Map<String, Object?>) {
        if (o.containsKey('NS.string')) return o['NS.string'];
        if (o.containsKey('NS.bytes')) return o['NS.bytes'];
        if (o.containsKey('NS.objects') && !o.containsKey('NS.keys')) {
          return [for (final e in o['NS.objects'] as List) resolve(e, depth + 1)];
        }
      }
      return o;
    }
    return v;
  }

  final root = resolve(rootRef);
  if (root is! Map<String, Object?>) throw const FormatException('archive root is not an object');
  return {
    for (final e in root.entries)
      if (!e.key.startsWith(r'$')) e.key: resolve(e.value),
  };
}
