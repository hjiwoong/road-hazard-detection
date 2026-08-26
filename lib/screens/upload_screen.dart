// 사진 업로드
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart'; //위치 함께 전송
import '../theme.dart';
import '../models/detection_response.dart';
import '../services/api_service.dart';
import 'detect_result_screen.dart';

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  File? _selectedImage;
  bool _isUploading = false;
  String? _error;

  // 1. image_picker - 갤러리, 카메라 촬영
  Future<void> _pickImage(ImageSource source) async { // 사용자의 조작을 기다림
    // ImageSource.gallery 앨범에서 고르기, ImageSource.camera 카메라 촬영하기
    final picker = ImagePicker();
    final XFile? picked = await picker.pickImage(source: source, imageQuality: 70); // 이미지 한 장을 가져온다
    if (picked == null) return; // 취소 처리
    setState(() {
      _selectedImage = File(picked.path); // image_picker는 XFile을 준다. 경로를 들고 있는 껍데기
      _error = null; // http로 보낼 때는 dart:io의 File이 필요
    });
  }

  // 위치 가져오기 - 실패해도 조용히 넘어간다
  Future<Position?> _tryGetPosition() async {
    try {

      if(!await Geolocator.isLocationServiceEnabled()) return null;


      //
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || // 거부
          permission == LocationPermission.deniedForever) {//앱에서는 더 물어볼 수 없다.
        return null;
      }
      // 3. 현재 위치 가져오기 (타임아웃 10초안에 못 잡으면 포기)
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,//높은 정확도로 위치(GPS)를 조회
          timeLimit: Duration(seconds: 10),//제한 시간
        ),
      );
    } catch (_) {
      return null; //위치 없이 진행
    }
  }

  // 2. MediaType - 파일 형식 알려주기
  // 서버(routers/detect.py)가 확정자를 검사한다. Content-Type: image/png
  MediaType _imageMediaType(String path) {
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

  // 3. MultipartRequest - 파일 보내기, 감지 요청 결과 메시지 표시
  Future<void> _detect() async {
    if(_selectedImage == null) return;
    setState(() { _isUploading = true; _error = null;});
    try {
      final url = Uri.parse('$baseUrl/detect');
      final request = http.MultipartRequest('POST', url); // 여러 부분으로 나눠 보낸다
      // 토큰 첨부
      final headers = await ApiService.authHeaders();
      final auth = headers['Authorization'];
      if(auth != null) {
        request.headers['Authorization'] = auth; //MultipartRequest는 headers를 직접 넣어줘야 한다
      }
      // 위치 함께 보내기
      final pos = await _tryGetPosition();
      if(pos != null) {
        request.fields['latitude'] = pos.latitude.toString(); // fields는 글자 담는 곳
        request.fields['longitude'] = pos.longitude.toString(); // multipart 요청에 파일과 글자를 같이 넣을 수 있다
      }

      request.files.add( // 파일 첨부
        await http.MultipartFile.fromPath(
          // 지정된 파일 경로(path)로부터 바이너리 데이터를 비동기로 읽어와
          // Multipart 형태로 인코딩 된 객체를 생성
          'file', // 필드 이름을 서버와 맞춰야 한다
          _selectedImage!.path, // 업로드할 파일의 실제 로컬 저장소 경로 문자열
          contentType: _imageMediaType(_selectedImage!.path), // Content-Type: image/png
        ),
      );
      final streamedResponse = await request.send(); // 서버로 요청을 전송
      final response = await http.Response.fromStream(streamedResponse);
      if (!mounted) return;

      if(response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final result = DetectionResponse.fromJson(data);
        if (result.detections.isEmpty) {
          setState(() => _error = '감지된 위험이 없습니다., 안전한 도로입니다.');
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(
              // 감지 성공 → 결과 화면으로 이동
              builder: (_) => DetectResultScreen(
                result: result,
                imageFile: _selectedImage,
              ),
            ),
          );
        }
      } else{
        String reason = '';
        try {
          final err = jsonDecode(utf8.decode(response.bodyBytes));
          reason = err['detail']?.toString() ?? '';
        } catch (_) {
          reason = utf8.decode(response.bodyBytes);
        }
        setState(() => _error = '감지 실패 (${response.statusCode})\n$reason');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '오류: 서버가 켜져 있나요? (10.0.2.2:8000');
    }finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('사진으로 위험 감지',
          style: TextStyle(fontSize: 16))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 250,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _selectedImage == null ? AppColors.textMuted : AppColors.cardBorder,
                  width: _selectedImage == null ? 1.5 : 0.5,
                ),
              ),
              child: _selectedImage == null
                ? Column( // 선택 전: 안내 문구
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 60, height: 60,
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(Icons.add_photo_alternate, size: 30,
                                          color: AppColors.primaryDark),
                      ),
                      const SizedBox(height: 14),
                      const Text('사진을 선택하세요', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                      const SizedBox(height: 4),
                      Text('도로 위험이 보이는 사진', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ],
              )
                :ClipRRect( // 선택 후: 사진 미리보기, 자식을 둥글게 자르기
                    borderRadius: BorderRadius.circular(14),
                    child: Image.file(_selectedImage!, fit: BoxFit.cover, width: double.infinity),
                    // dart:io 패키지의 File 객체로부터 이미지를 불러와 화면에 그리는 위젯 생성자
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isUploading ? null : () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library, size: 18),
                    label: const Text('갤러리'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.cardBorder),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isUploading ? null : () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt, size: 18),
                    label: const Text('촬영'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      foregroundColor: AppColors.textPrimary,
                      side: const BorderSide(color: AppColors.cardBorder),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: (_selectedImage == null || _isUploading) ? null : _detect,
              icon: _isUploading
                  ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.search, size: 18),
              label: Text(_isUploading ? '감지 중...' : '감지하기'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
