// 회원가입/로그인/토큰
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api_service.dart';

class AuthService {
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'jwt_token';

  // 1. 회원가입 (POST /users/signup) JSON 보내기
  static Future<void> signup({
    required String email,
    required String password,
    required String name,
  }) async {
    final url = Uri.parse('$baseUrl/users/signup');
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({ // 서버에 보낼 때 : Dart Map을 JSON 문자열로
        'email': email,
        'password': password,
        'name': name,
      }),
    );
    if (response.statusCode == 201) {
      return;
    } else if (response.statusCode == 409) {
      throw Exception('이미 사용중인 이메일입니다');
    } else if (response.statusCode == 422) { // 서버의 비밀번호 규칙에 걸린 경우
      throw Exception(_parseValidationError(response.bodyBytes));
    } else {
      throw Exception('회원가입 실패: ${response.statusCode}');
    }
  }
  // FastAPI 검증 오류(422)에서 사람이 읽을 메시지 꺼내기
  static String _parseValidationError(List<int> bodyByres) {
    try {
      final data = jsonDecode(utf8.decode(bodyByres)); // 받을 때 JSON → Dart
      final detail = data['detail'];
      if (detail is List && detail.isNotEmpty) {
        final msg = detail[0]['msg']?.toString() ?? ''; // ?. 는 Null이 올 수 있고 Null이 아니면 .toString() 한다
        if (msg.isNotEmpty) {                           // ?? 값이 Null이면 '' 값으로 대체
          return msg.replaceFirst('Value error, ', '');
        }
      }
    } catch (_) {
    }
    return '입력값을 확인해주세요 (비밀번호는 대소문자/숫자/특수문자 포함 8자리 이상)';
  }

  // 2. 로그인 (POST /users/login) JWT 저장
  static Future<void> login({ // AuthService.login()
    required String email,
    required String password,
  }) async {
    final url = Uri.parse('$baseUrl/users/login');
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final token = data['access_token'] as String;
      await _storage.write(key: _tokenKey, value: token); // 앱은 secure_storage에 토큰을 안전하게 암호화 저장
    } else if (response.statusCode == 401) {
      throw Exception('이메일 또는 비밀번호가 올바르지 않습니다');
    } else if (response.statusCode == 422) {
      throw Exception('이메일 또는 비밀번호가 올바르지 않습니다');
    } else {
      throw Exception('로그인 실패: ${response.statusCode}');
    }
  }

  // 구글 로그인 연동 (POST /users/google) 서버 JWT 저장
  // Firebase 구글 인증 후, 유저 정보를 서버에 보내 등록 + JWT 받기
  static Future<void> loginWithGoogle({
    required String email,
    required String name,
    required String firebaseUid,
  }) async {
    final url = Uri.parse('$baseUrl/users/google');
    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email,
        'name': name,
        'firebase_uid': firebaseUid,
      }),
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final token = data['access_token'] as String;
      await _storage.write(key: _tokenKey, value: token);
    } else {
      throw Exception('구글 로그인 서버 연동 실패: ${response.statusCode}');
    }
  }

  // 저장된 JWT 읽기
  static Future<String?> getToken() async { // AuthService.getToken()
    return await _storage.read(key: _tokenKey);
  }

  // 로그인 상태 확인 - 자동 로그인의 판단 기준
  static Future<bool> isLoggedIn() async { // AuthService.isLoggedIn()
    final token = await _storage.read(key: _tokenKey);
    return token != null;
  }

  // 4. 로그아웃 (JWT 삭제)
  static Future<void> logout() async { // AuthService.logout()
    await _storage.delete(key: _tokenKey);
  }
}