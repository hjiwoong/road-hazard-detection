// 위험 직접 신고
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../theme.dart';
import '../services/api_service.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  String _selectedType = '포트홀';
  int _severity = 3;
  final _memoController = TextEditingController();

  Position? _position;
  bool _isLoading = false;
  String? _message;

  final List<String> _types = ['포트홀', '균열', '맨홀', '낙하물', '결빙'];

  @override
  void dispose() {
    _memoController.dispose();
    super.dispose();
  }

  // 내 위치 가져오기 (3단계: GPS서비스 켜기 -> 권한 요청 -> 위치 가져온다) 순서대로
  Future<void> _getLocation() async {
    setState(() {
      _isLoading = true;
      _message = null;
    });
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw '위치 서비스가 꺼져 있습니다. 켜주세요.';
      }
      // 2. 권한 확인 -> 없으면 사용자에게 요청
      var permission = await Geolocator.checkPermission();//지금 상태를 본다
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();//사용자에게 물어본다 (창이 뜬다)
      }
      if (permission == LocationPermission.denied || // 거부
          permission == LocationPermission.deniedForever) {//앱에서는 더 물어볼 수 없다. 설정으로 안내
        throw '위치 권한이 거부되었습니다.';
      }
      // 3. 현재 위치 가져오기 (타임아웃 15초)
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,//높은 정확도로 위치(GPS)를 조회
          timeLimit: Duration(seconds: 15),//제한 시간
        ),
      );
      if (!mounted) return;
      setState(() {
        _position = pos; // 현재 위치
        _message = null;
      });

    } catch (e) {
      if (!mounted) return;
      setState(() {
        _message = '❌ $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  //서버로 신고 전송
  Future<void> _submitReport() async {
    if (_position == null) {
      setState(() {
        _message = '먼저 위치를 가져오세요';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _message = null;
    });

    try {
      final url = Uri.parse('$baseUrl/hazards'); //직접 신고 ,새 위험 생성 (POST /hazards)
      final response = await http.post(
        url,
        headers: await ApiService.authHeaders(),
        body: jsonEncode({
          'type': _selectedType,
          'severity': _severity,
          'latitude': _position!.latitude,
          'longitude': _position!.longitude,
          'memo': _memoController.text.isEmpty ? null : _memoController.text,
        }),
      );

      if (!mounted) return;
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        setState(() {
          _message = '✅ ${data['message']}';
        });
        // 신고 완료 -> 안내 후 홈으로
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: AppColors.success, size: 22),
                SizedBox(width: 8),
                Text('신고 완료', style: TextStyle(fontSize: 17)),
              ],
            ),
            content: const Text(
              '신고가 접수되었습니다.\n처리 상황은 [내 신고] 탭에서 확인할 수 있습니다.',
              style: TextStyle(fontSize: 14, height: 1.5),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('확인'),
              ),
            ],
          ),
        );

        if (!mounted) return;
        Navigator.pop(context); // 홈으로 복귀
      } else {
        setState(() {
          _message = '❌ 실패: ${response.statusCode}';
        });
      }

    } catch (e) {
      if (!mounted) return;
      setState(() {
        _message = '❌ 오류: $e\n서버가 켜져 있나요?';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('위험 신고'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('위험 종류', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _types.map((type) {
                return ChoiceChip(
                  label: Text(type),
                  selected: _selectedType == type,
                  onSelected: (_) => setState(() => _selectedType = type),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Text('심각도: $_severity',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Slider(
              value: _severity.toDouble(),
              min: 1,
              max: 5,
              divisions: 4,
              label: '$_severity',
              onChanged: (v) => setState(() => _severity = v.toInt()),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _memoController,
              decoration: const InputDecoration(
                labelText: '메모 (선택)',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            _buildLocationSection(),
            const SizedBox(height: 16),

            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_message!,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _submitReport,
                icon: const Icon(Icons.send),
                label: const Text('신고하기'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildLocationSection() {
    if (_position == null) { // 사용자 위치 정보가 없을때
      return OutlinedButton.icon(
        onPressed: _isLoading ? null : _getLocation,
        icon: _isLoading
            ? const SizedBox(
            width: 18, height: 18,
            child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.my_location),
        label: const Text('내 위치 가져오기'),
      );
    }
    final lat = _position!.latitude;
    final lon = _position!.longitude;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(' 위도 ${lat.toStringAsFixed(5)}, 경도 ${lon.toStringAsFixed(5)}',
            style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: useKakaoMap
              ? _buildKakaoMap(lat, lon) // 카카오맵 웹뷰
              : _buildStaticMap(lat, lon), // 정적 지도
        ),
        TextButton(
            onPressed: _getLocation, child: const Text('위치 다시 가져오기')),
      ],
    );
  }
  // 카카오맵 웹뷰
  Widget _buildKakaoMap(double lat, double lon) {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFFEEEEEE))
      ..setNavigationDelegate(
        NavigationDelegate(
          onWebResourceError: (error) {
            debugPrint(' WebView 오류: ${error.description}');
          },
        ),
      )
      ..setOnConsoleMessage((msg) {
        debugPrint(' WebView JS: ${msg.message}');
      })
      ..loadHtmlString(
        _kakaoMapHtml(lat, lon),
        baseUrl: 'http//10.0.2.2:8000',
      );
    return SizedBox(
      height: 220,
      width: double.infinity,
      child: WebViewWidget(controller: controller),
    );
  }

  // 정적 지도 폴백 (애뮬레이터에서 카카오맵이 안 뜰 때)
  Widget _buildStaticMap(double lat, double lon) {
    final mapUrl = 'https://staticmap.openstreetmap.de/staticmap.php'
        '?center=$lat,$lon&zoom=16&size=600x300&markers=$lat,$lon,red';
    return Image.network(
      mapUrl,
      height: 180,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (c, e, s) => Container(
        height: 180,
        color: Colors.grey[300],
        child: const Center(child: Text('지도를 불러올 수 없습니다')),
      ),
    );
  }

  // 카카오맵 HTML
  String _kakaoMapHtml(double lat, double lon) {
    return '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <!--  autoload=false : SDK 자동 실행을 끄고, 로딩 완료 후 직접 부른다 -->
  <script src="https://dapi.kakao.com/v2/maps/sdk.js?appkey=$kakaoJsKey&autoload=false"></script>
</head>
<body style="margin:0; padding:0;">
  <!--  height 를 WebView(220) 와 똑같이 고정 (100vh 는 WebView 안에서 0이 될 수 있음) -->
  <div id="map" style="width:100%; height:220px;"></div>
  <script>
    kakao.maps.load(function() {
      var container = document.getElementById('map');
      var options = { center: new kakao.maps.LatLng($lat, $lon), level: 3 };
      var map = new kakao.maps.Map(container, options);
      var marker = new kakao.maps.Marker({
        position: new kakao.maps.LatLng($lat, $lon)
      });
      marker.setMap(map);
    });
  </script>
</body>
</html>
    ''';
  }
}