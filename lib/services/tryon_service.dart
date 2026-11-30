import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';

/// Thrown when the backend answers 503 `not_configured` (AI provider not
/// approved / switched on yet). The UI shows the "coming soon" state.
class TryOnNotConfigured implements Exception {}

class SavedLook {
  final String id;
  final int productId;
  final String productName;
  final String color;

  /// Local copy (base64 JPEG) or null when the look lives on the account.
  final Uint8List? bytes;

  /// Absolute URL for account-stored looks.
  final String? url;

  const SavedLook({
    required this.id,
    required this.productId,
    required this.productName,
    this.color = '',
    this.bytes,
    this.url,
  });
}

class SizeAdvice {
  final String? size;
  final bool exact;
  final String? detail;
  final String note;
  const SizeAdvice({this.size, this.exact = false, this.detail, this.note = ''});
}

class TryOnService {
  TryOnService._();
  static final instance = TryOnService._();

  static const _localKey = 'lt_saved_looks_v1';
  static const _maxLocal = 6;

  final _api = ApiService.instance;

  /// Render the garment of [productId] on the shopper's [photo]. The photo is
  /// only held in memory by the backend; nothing is stored.
  Future<Uint8List> generate({
    required Uint8List photo,
    required int productId,
    String color = '',
  }) async {
    final req = http.MultipartRequest('POST', Uri.parse('${_api.apiBaseUrl}/ai/try-on/'))
      ..headers.addAll(await _api.multipartHeaders())
      ..fields['product_id'] = '$productId'
      ..fields['consent'] = 'true'
      ..fields['color'] = color
      ..files.add(http.MultipartFile.fromBytes('photo', photo, filename: 'photo.jpg'));
    final res = await http.Response.fromStream(await req.send());
    if (res.statusCode == 503) throw TryOnNotConfigured();
    if (res.statusCode >= 400) {
      var msg = 'We couldn\'t create this look. Please try again.';
      try {
        final d = jsonDecode(res.body);
        if (d is Map && d['detail'] != null) msg = '${d['detail']}';
      } catch (_) {}
      throw ApiException(msg, res.statusCode);
    }
    return res.bodyBytes;
  }

  Future<SizeAdvice> sizeAdvice({
    required int productId,
    double? heightCm,
    double? weightKg,
    double? ageYears,
  }) async {
    final q = <String, String>{
      'product_id': '$productId',
      if (heightCm != null) 'height_cm': '$heightCm',
      if (weightKg != null) 'weight_kg': '$weightKg',
      if (ageYears != null) 'age_years': '$ageYears',
    };
    final uri = Uri.parse('${_api.apiBaseUrl}/ai/size-recommendation/').replace(queryParameters: q);
    final res = await http.get(uri, headers: {'Accept': 'application/json'});
    if (res.statusCode >= 400) throw ApiException('Size guidance is unavailable right now.', res.statusCode);
    final d = jsonDecode(res.body) as Map<String, dynamic>;
    return SizeAdvice(
      size: d['size'] as String?,
      exact: d['exact'] == true,
      detail: d['detail'] as String?,
      note: (d['note'] as String?) ?? 'Size guidance only — not a guarantee of fit.',
    );
  }

  // ---- saved looks: account when signed in, otherwise this device ----

  Future<List<SavedLook>> savedLooks() async {
    if (_api.isLoggedIn) {
      try {
        final res = await http.get(
          Uri.parse('${_api.apiBaseUrl}/ai/saved-looks/'),
          headers: await _api.multipartHeaders(),
        );
        if (res.statusCode == 200) {
          final rows = jsonDecode(res.body) as List<dynamic>;
          return rows.map((r) {
            final m = r as Map<String, dynamic>;
            return SavedLook(
              id: 'srv-${m['id']}',
              productId: m['product'] as int,
              productName: (m['product_name'] ?? '') as String,
              color: (m['color'] ?? '') as String,
              url: _api.absoluteMediaUrl(m['image_url'] as String?),
            );
          }).toList();
        }
      } catch (_) {/* fall back to the device copy */}
    }
    return _readLocal();
  }

  Future<void> saveLook({
    required int productId,
    required String productName,
    required Uint8List bytes,
    String color = '',
  }) async {
    if (_api.isLoggedIn) {
      try {
        final req = http.MultipartRequest('POST', Uri.parse('${_api.apiBaseUrl}/ai/saved-looks/'))
          ..headers.addAll(await _api.multipartHeaders())
          ..fields['product'] = '$productId'
          ..fields['color'] = color
          ..files.add(http.MultipartFile.fromBytes('image', bytes, filename: 'look.jpg'));
        final res = await http.Response.fromStream(await req.send());
        if (res.statusCode < 300) return;
      } catch (_) {/* fall through to device copy */}
    }
    final all = await _readLocal();
    all.insert(
      0,
      SavedLook(
        id: 'loc-${DateTime.now().millisecondsSinceEpoch}',
        productId: productId,
        productName: productName,
        color: color,
        bytes: bytes,
      ),
    );
    await _writeLocal(all.take(_maxLocal).toList());
  }

  Future<void> deleteLook(SavedLook look) async {
    if (look.id.startsWith('srv-')) {
      await http.delete(
        Uri.parse('${_api.apiBaseUrl}/ai/saved-looks/${look.id.substring(4)}/'),
        headers: await _api.multipartHeaders(),
      );
      return;
    }
    final all = await _readLocal();
    await _writeLocal(all.where((l) => l.id != look.id).toList());
  }

  Future<List<SavedLook>> _readLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_localKey);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List<dynamic>).map((e) {
        final m = e as Map<String, dynamic>;
        return SavedLook(
          id: m['id'] as String,
          productId: m['productId'] as int,
          productName: m['productName'] as String,
          color: (m['color'] ?? '') as String,
          bytes: base64Decode(m['image'] as String),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeLocal(List<SavedLook> looks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _localKey,
      jsonEncode(looks
          .where((l) => l.bytes != null)
          .map((l) => {
                'id': l.id,
                'productId': l.productId,
                'productName': l.productName,
                'color': l.color,
                'image': base64Encode(l.bytes!),
              })
          .toList()),
    );
  }
}
