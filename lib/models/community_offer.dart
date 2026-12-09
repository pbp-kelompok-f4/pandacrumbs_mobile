import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:pbp_django_auth/pbp_django_auth.dart';

import '../main.dart';

class CommunityOffer {
  const CommunityOffer({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.portions,
    required this.remainingPortions,
    required this.pickupLocation,
    required this.contactInfo,
    required this.pickupDeadline,
    required this.status,
    required this.donorUsername,
    required this.isOwner,
    required this.claimsCount,
    this.latitude,
    this.longitude,
  });

  final int id;
  final String title;
  final String category;
  final String description;
  final int portions;
  final int remainingPortions;
  final String pickupLocation;
  final String contactInfo;
  final DateTime pickupDeadline;
  final String status;
  final String donorUsername;
  final bool isOwner;
  final int claimsCount;
  final double? latitude;
  final double? longitude;

  bool get hasCoordinates => latitude != null && longitude != null;

  bool get isExpired => pickupDeadline.isBefore(DateTime.now());

  bool get isAvailable {
    final normalized = status.toUpperCase();
    return (normalized == 'AVAILABLE' || normalized == 'TERSEDIA') &&
        remainingPortions > 0 &&
        !isExpired;
  }

  String get displayStatus {
    if (isExpired &&
        (status.toUpperCase() == 'AVAILABLE' ||
            status.toUpperCase() == 'TERSEDIA')) {
      return 'Kedaluwarsa';
    }
    switch (status.toUpperCase()) {
      case 'AVAILABLE':
      case 'TERSEDIA':
        return remainingPortions > 0 ? 'Tersedia' : 'Habis diklaim';
      case 'FULLY_CLAIMED':
      case 'CLAIMED':
      case 'DIKLAIM':
        return 'Habis diklaim';
      case 'COMPLETED':
      case 'SELESAI':
        return 'Selesai';
      case 'CANCELLED':
      case 'DIBATALKAN':
        return 'Dibatalkan';
      default:
        return status;
    }
  }

  factory CommunityOffer.fromJson(
    Map<String, dynamic> json, {
    String? currentUsername,
  }) {
    final totalPortions = _parseInt(json['portions'] ?? json['quantity'], 1);
    final remPortions = _parseInt(
      json['remaining_portions'] ?? json['portions'] ?? json['quantity'],
      totalPortions,
    );
    final donor =
        (json['donor_username'] ??
                json['owner_username'] ??
                json['donor'] ??
                json['username'] ??
                'Warga PandaCrumbs')
            .toString();

    final explicitOwner = json['is_owner'];
    final inferredOwner = explicitOwner is bool
        ? explicitOwner
        : (currentUsername != null &&
              currentUsername.isNotEmpty &&
              donor.toLowerCase() == currentUsername.toLowerCase());

    final rawDeadline =
        (json['pickup_deadline'] ?? json['deadline'] ?? '').toString();
    final parsedDeadline =
        DateTime.tryParse(rawDeadline)?.toLocal() ??
        DateTime.now().add(const Duration(hours: 6));

    return CommunityOffer(
      id: _parseInt(json['id'], 0),
      title: (json['title'] ?? json['food_name'] ?? 'Makanan Berbagi')
          .toString(),
      category: (json['category'] ?? 'Makanan Siap Santap').toString(),
      description: (json['description'] ?? '').toString(),
      portions: totalPortions,
      remainingPortions: remPortions,
      pickupLocation:
          (json['pickup_location'] ?? json['location'] ?? '-').toString(),
      contactInfo: (json['contact_info'] ?? json['contact'] ?? '').toString(),
      pickupDeadline: parsedDeadline,
      status: (json['status'] ?? 'AVAILABLE').toString(),
      donorUsername: donor,
      isOwner: inferredOwner,
      claimsCount: _parseInt(json['claims_count'], 0),
      latitude: _parseDouble(json['latitude']),
      longitude: _parseDouble(json['longitude']),
    );
  }

  static int _parseInt(dynamic value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

class FoodClaimItem {
  const FoodClaimItem({
    required this.id,
    required this.claimerUsername,
    required this.portionsClaimed,
    required this.note,
    required this.status,
  });

  final int id;
  final String claimerUsername;
  final int portionsClaimed;
  final String note;
  final String status;

  factory FoodClaimItem.fromJson(Map<String, dynamic> json) {
    return FoodClaimItem(
      id: CommunityOffer._parseInt(json['id'], 0),
      claimerUsername:
          (json['claimer_username'] ??
                  json['recipient_username'] ??
                  json['username'] ??
                  'Pengguna')
              .toString(),
      portionsClaimed: CommunityOffer._parseInt(
        json['portions_claimed'] ?? json['portions'],
        1,
      ),
      note: (json['note'] ?? json['notes'] ?? '').toString(),
      status: (json['status'] ?? 'APPROVED').toString(),
    );
  }
}

class CommunityApiService {
  static String get _baseEndpoint => '$pandaBaseUrl/community/api';

  static Map<String, String> _authHeaders(CookieRequest request) {
    final cookieHeader = request.cookies.entries
        .map((e) => '${e.key}=${e.value.value}')
        .join('; ');
    final csrfToken = request.cookies['csrftoken']?.value ?? '';
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (cookieHeader.isNotEmpty) 'Cookie': cookieHeader,
      if (csrfToken.isNotEmpty) 'X-CSRFToken': csrfToken,
    };
  }

  static String _extractErrorMessage(dynamic response, String fallback) {
    if (response is Map) {
      if (response['detail'] != null) {
        return response['detail'].toString();
      }
      final messages = <String>[];
      response.forEach((key, value) {
        if (value is List && value.isNotEmpty) {
          messages.add('$key: ${value.join(', ')}');
        } else if (value != null && key != 'status') {
          messages.add('$key: $value');
        }
      });
      if (messages.isNotEmpty) {
        return messages.join('\n');
      }
    }
    return fallback;
  }

  static Future<List<CommunityOffer>> fetchOffers(CookieRequest request) async {
    final response = await request.get('$_baseEndpoint/');
    final currentUsername = request.jsonData['username']?.toString();

    final List<dynamic> rawList;
    if (response is List) {
      rawList = response;
    } else if (response is Map && response['results'] is List) {
      rawList = response['results'] as List<dynamic>;
    } else if (response is Map && response['offers'] is List) {
      rawList = response['offers'] as List<dynamic>;
    } else {
      rawList = const [];
    }

    return rawList
        .whereType()
        .map(
          (item) => CommunityOffer.fromJson(
            Map<String, dynamic>.from(item),
            currentUsername: currentUsername,
          ),
        )
        .toList();
  }

  static Future<List<FoodClaimItem>> fetchClaims(
    CookieRequest request,
    int offerId,
  ) async {
    final response = await request.get('$_baseEndpoint/$offerId/claims/');
    final List<dynamic> rawList;
    if (response is List) {
      rawList = response;
    } else if (response is Map && response['results'] is List) {
      rawList = response['results'] as List<dynamic>;
    } else if (response is Map && response['claims'] is List) {
      rawList = response['claims'] as List<dynamic>;
    } else {
      rawList = const [];
    }

    return rawList
        .whereType()
        .map((item) => FoodClaimItem.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  static Future<void> createOffer(
    CookieRequest request,
    Map<String, dynamic> payload,
  ) async {
    final response = await request.postJson(
      '$_baseEndpoint/',
      jsonEncode(payload),
    );
    if (response is! Map || response['id'] == null) {
      throw Exception(
        _extractErrorMessage(response, 'Gagal membuat penawaran makanan.'),
      );
    }
  }

  static Future<void> updateOffer(
    CookieRequest request,
    int offerId,
    Map<String, dynamic> payload,
  ) async {
    final res = await http.patch(
      Uri.parse('$_baseEndpoint/$offerId/'),
      headers: _authHeaders(request),
      body: jsonEncode(payload),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Gagal memperbarui penawaran (${res.statusCode}).');
    }
  }

  static Future<void> deleteOffer(CookieRequest request, int offerId) async {
    final res = await http.delete(
      Uri.parse('$_baseEndpoint/$offerId/'),
      headers: _authHeaders(request),
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Gagal menghapus penawaran (${res.statusCode}).');
    }
  }

  static Future<void> claimOffer(
    CookieRequest request,
    int offerId, {
    required int portions,
    String note = '',
  }) async {
    final response = await request.postJson(
      '$_baseEndpoint/$offerId/claim/',
      jsonEncode({
        'portions': portions,
        'portions_claimed': portions,
        'note': note,
      }),
    );
    if (response is! Map || response['id'] == null) {
      throw Exception(
        _extractErrorMessage(response, 'Gagal mengklaim penawaran makanan.'),
      );
    }
  }
}