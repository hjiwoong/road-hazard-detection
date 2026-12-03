// 서버 통신 기본

import 'dart:async'; // 비동기 작업 Future, Timer
import 'dart:convert'; // 데이터 포맷 변환 (JSON 문자열을 Dart의 Map으로 변환)
import 'dart:io'; // 파일 시스템 접근 및 입출력
import 'package:http_parser/http_parser.dart'; // 이미지, 파일을 서버로 업로드할 때 파일의 미디어 타입 지정
import 'package:http/http.dart' as http; // 외부 서버와 HTTP 통신
import 'package:flutter_secure_storage/flutter_secure_storage.dart'; // 앱 내부의 암호화된 안전한 저장소(Secure Storage)에 접근
import '../models/hazard.dart';

// 1. baseUrl - 서버 주소는 여기 한 곳만
const String baseUrl = 'http://10.0.2.2:8000'; // 안드로이드 에뮬레이터에서 개발용 컴퓨터를 가리키는 주소
// 안드로이드 에뮬레이터 안에서 127.0.0.1이나 localhost를 호출하면 에뮬레이터 자신을 가리킨다
const bool useKakaoMap = true; // 에뮬레이터에서 안 뜨면 false로 정적지도 사용
const String kakaoJsKey = 'f376b1cdde0be8fedf8dd0fe86c05cfa';

class ApiService {
  static const _storage = FlutterSecureStorage();
  // 2. 타임아웃, 서버가 응답을 안 주면 앱이 영원히 기다린다
  static const _timeout = Duration(seconds: 10); // '다시 시도' 버튼이 나온다
  // 3. JWT를 포함한 헤더 만들기 (로그인 상태면 토큰 첨부)
  static Future<Map<String, String>> authHeaders() async { // 다른 화면에서도 쓸 수 있게 공개 함수로
    final token = await _storage.read(key: 'jwt_token');
    final headers = {'Content-Type': 'application/json'};
    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }
  // 4. 서버 호출
  // 위험 목록 조회(전체 - 위험 지도에서 사용)
  static Future<List<Hazard>> fetchHazards() async{ // ApiService.fetchHazards() 형태로 바로 호출하는 정적(static) 메서드
    final url = Uri.parse('$baseUrl/hazards');
    final response = await http
        .get(url, headers: await authHeaders())
        .timeout(_timeout);
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(utf8.decode(response.bodyBytes));
      // 한글 디코딩된 'JSON 문자열'을 Dart의 'List<Map>' 형태로 변환
      return data.map((json) => Hazard.fromJson(json)).toList();
      // JSON 리스트 내의 각 요소(Map)를 순회해서 팩토리 생성자를 호출하여 Hazard 객체로 변환
    } else {
      throw Exception('서버 오류: ${response.statusCode}');
    }
  }
  // 내 정보 조회 (GET /users/me)
  static Future<Map<String, dynamic>> fetchMe() async {
    final url = Uri.parse('$baseUrl/users/me');
    final response = await http
        .get(url, headers: await authHeaders())
        .timeout(_timeout);
    if (response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      throw Exception('로그인이 필요합니다');
    } else if (response.statusCode == 404) {
      throw Exception('사용자 정보를 찾을 수 없습니다. 다시 로그인해주세요');
    } else {
      throw Exception('서버 오류: ${response.statusCode}');
    }
  }

  // 1. 프로필 사진 주소 만들기 : 캐시 무효화 - 주소 뒤에 파일명을 붙인다
  // ?v= 캐시 무효화
  // Flutter의 Image.network는 "같은 URL = 같은 이미지"라고 보고
  // 한 번 받은 사진을 메모리에 저장해 둔다 (캐시)
  // 서버 주소는 항상 같다: GET /users/me/photo
  // 파일명이 바뀌니 URL도 바뀐다 → 캐시가 갱신된다
  static String profilePhotoUrl(String photoFileName) =>
      '$baseUrl/users/me/photo?v=$photoFileName';


  // 2. 프로필 사진 업로드(POST /users/me/photo)
  static Future<void> uploadProfilePhoto(File file) async{
    final url = Uri.parse('$baseUrl/users/me/photo');
    final request = http.MultipartRequest('POST', url);

    final headers = await authHeaders();
    final auth = headers['Authorization'];
    if (auth != null) request.headers['Authorization'] = auth;

    request.files.add(
      await http.MultipartFile.fromPath(
        'file',
        file.path,
        contentType: _imageMediaType(file.path),
      ),
    );
    final streamed = await request.send().timeout(_timeout);
    final response = await http.Response.fromStream(streamed);

    if (response.statusCode == 200) return;
    if (response.statusCode == 401) throw Exception('로그인이 필요합니다');

    try {
      final err = jsonDecode(utf8.decode(response.bodyBytes));
      throw Exception(err['detail']?.toString() ?? '사진 업로드 실패');
    } on FormatException {
      throw Exception('사진 업로드 실패 (${response.statusCode})');
    }
  }
  // 3. 프로필 사진 삭제(DELETE /users/me/photo) - 기본 아바타로
  static Future<void> deleteProfilePhoto() async {
    final url = Uri.parse('$baseUrl/users/me/photo');
    final response =
    await http.delete(url, headers: await authHeaders()).timeout(_timeout);
    if (response.statusCode != 200) {
      throw Exception('사진 삭제 실패 (${response.statusCode})');
    }
  }

  static MediaType _imageMediaType(String path) {
    final ext = path.toLowerCase().split('.').last;
    switch (ext) {
      case 'png':
        return MediaType('image', 'png');
      case 'gif':
        return MediaType('image', 'gif');
      case 'webp':
        return MediaType('image', 'webp');
      case 'heic':
        return MediaType('image', 'heic'); // 아이폰 사진 형식
      case 'jpg':
      case 'jpeg':
      default:
        return MediaType('image', 'jpeg');
    }
  }


  // 내 신고 목록 조회 (GET /hazards/my)
  static Future<List<Hazard>> fetchMyHazards() async { // ApiService.fetchMyHazards()
    final url = Uri.parse('$baseUrl/hazards/my');
    final response = await http
        .get(url, headers: await authHeaders())
        .timeout(_timeout);

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(utf8.decode(response.bodyBytes));
      return data.map((json) => Hazard.fromJson(json)).toList();
    } else if (response.statusCode == 401) {
      throw Exception('로그인이 필요합니다');
    } else {
      throw Exception('서버 오류: ${response.statusCode}');
    }
  }

  // 고객센터 첫 인사 (GET /chat/hello)
  static Future<Map<String, dynamic>> chatHello() async {
    final url = Uri.parse('$baseUrl/chat/hello');
    final response = await http.get(url).timeout(_timeout);

    if(response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    }
    throw Exception('서버 오류: ${response.statusCode}');
  }

  // 고객센터 질문(POST /chat) 질문 보내기 - 토큰이 있으면 신고 현황도 함께
  static Future<Map<String, dynamic>> sendChat({
    required String message,
    List<Map<String, String>>? history,
  }) async {
    final url = Uri.parse('$baseUrl/chat');
    final response = await http
        .post(
      url,
      headers: await authHeaders(),
      body: jsonEncode({
        'message': message,
        'history': history ?? [],
      }),
    )
        .timeout(_timeout);
    if(response.statusCode == 200) {
      return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } else if (response.statusCode == 422){
      throw Exception('질문이 너무 길거나 비어 있습니다');
    }
    throw Exception('서버 오류: ${response.statusCode}');
  }
}