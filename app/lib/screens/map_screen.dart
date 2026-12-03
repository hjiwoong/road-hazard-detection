// 위험 지도 웹 화면
import 'dart:convert';
import 'package:flutter/material.dart'; // 안드로이드,ios 스타일의 기본 디자인 UI 요소가 들어있는 Flutter 공식 핵심 라이브러리
import 'package:webview_flutter/webview_flutter.dart';
import '../theme.dart'; // 앱 전체에 적용할 디자인 시스템
import '../models/hazard.dart';
import '../services/api_service.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  List<Hazard> _hazards =[];
  bool _isLoading = true;
  String? _error;
  Hazard? _selected;
  WebViewController? _mapController; // 컨트롤러를 State에 둔다. build안에 두면 지도가 다시 로드된다.

  @override
  void initState() {
    super.initState();
    _initWebView();
    _loadHazards();
  }

  // WebViewController는 dispose()가 필요 없다.

  // 웹뷰를 한 번만 준비한다.
  void _initWebView() {
    if (!useKakaoMap) return; // 폴백 모드면 웹뷰가 필요 없다
    _mapController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted) // 웹뷰 내에서 자바스크립트가 동작하도록 제한을 해제
      ..addJavaScriptChannel( // 마커 클릭, 웹에서 Dart로 신고 id가 넘어온다
        'MarkerTap',
        onMessageReceived: (JavaScriptMessage message) {
          final id = int.tryParse(message.message);
          if(id == null) return;
          final hit = _hazards.where((h) => h.id == id); // 앱이 가지고 있는 위험 목록에서 클릭된 마커의 id와 일치하는 항목을 검색
          if (hit.isEmpty) return;
          setState(() => _selected = hit.first); // 찾은 첫 번째 위험 데이터
        },
      )
      ..setNavigationDelegate( // 지도가 안 뜰 때 원인을 터미널에서 볼 수 있게
        NavigationDelegate(
          onWebResourceError: (error) {
            debugPrint('지도 WebView 오류: ' + error.description);
          },
        ),
      )
      ..setOnConsoleMessage((msg) {
        debugPrint('지도 JS: ' + msg.message);
      });
  }
  // 위험 목록 불러오기
  Future<void> _loadHazards() async {
    setState(() { _isLoading = true; _error = null;});
    try {
      final list = await ApiService.fetchHazards();
      if(!mounted) return;
      setState(() {
        _hazards = list.where((h) => h.latitude != null && h.longitude != null).toList();
        _hazards.sort((a,b) => b.id.compareTo(a.id)); // 최근 신고가 앞으로 오게 정렬
        _isLoading = false;
        _selected = _hazards.isNotEmpty ? _hazards.first : null; // 처음에는 가장 최근 신고를 선택해 둔다 (마커를 누르면 바뀐다)
      });
      if (useKakaoMap && _hazards.isNotEmpty) {
        _mapController?.loadHtmlString(
          _kakaoMapHtml(),
          baseUrl: baseUrl,
        );
      }
    } catch (e) {
      if(!mounted) return;
      setState(() {
        _error = '위험 목록을 불러올 수 없습니다. \n 서버가 켜져있나요?';
        _isLoading = false;
      });
    }
  }

  Color _statusColor(String status) => StatusStyle.color(status);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.map, size: 18),
            SizedBox(width: 8),
            Text('위험 지도', style: TextStyle(fontSize: 15)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, size: 20),
            onPressed: _loadHazards,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if(_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if(_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 40, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(_error!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: _loadHazards, child: const Text('다시 시도')),
          ],
        ),
      );
    }
    if(_hazards.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.location_off, size: 40, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text('아직 신고된 위험이 없습니다',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
          ],
        ),
      );
    }
    // 카카오맵 or 폴백 목록
    return useKakaoMap ? _buildKakaoMap() : _buildListFallback();
  }
  // 카카오맵 (WebView + 마커)
  Widget _buildKakaoMap() {
    final controller = _mapController;
    if(controller == null) return _buildListFallback();
    return Stack(
      children: [
        WebViewWidget(controller: controller), // 실제 웹페이지 화면을 렌더링하여 화면에 보여주는
        // 범례
        Positioned(
          top: 12, right: 12,
          child: _legend(),
        ),
        Positioned(
          top: 96, right: 12,
          child: _zoomButtons(), // 확대, 축소, 전체보기 버튼
        ),
        if(_selected != null)
          Positioned(
            bottom: 12, left: 12, right: 12,
            child: _infoCard(_selected!), // 선택된 위험 정보 카드(마커를 누르면 바뀐다)
          ),
      ],
    );
  }
  // 폴백: 위험 목록 (에뮬레이터에서 카카오맵 안 뜰 때)
  Widget _buildListFallback() {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: AppColors.primaryLight,
          child: Row(
            children: [
              const Icon(Icons.info_outline, size: 16, color: AppColors.primaryDark),
              const SizedBox(width: 8),
              Expanded(
                child: Text('신고된 위험 ${_hazards.length}건 (지도는 실기기에서 표시)',
                    style: TextStyle(fontSize: 12, color: AppColors.primaryDark)),
              ),
            ],
          ),
        ),
        _legendRow(), // 범례 영역
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: _hazards.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10), // 각 항목 사이 간격
            itemBuilder: (_, i) => _hazardTile(_hazards[i]),
          ),
        ),
      ],
    );
  }

  Widget _hazardTile(Hazard h) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.cardBorder),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: _statusColor(h.status),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.warning_amber_rounded, size: 22, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(h.type, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text('심각도 ${h.severity} ${h.latitude?.toStringAsFixed(4)}, ${h.longitude?.toStringAsFixed(4)}',
                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ),
          StatusBadge(h.status),
        ],
      ),
    );
  }

  Widget _legend() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 4)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _legendItem(StatusStyle.color('접수'), '접수'),
          const SizedBox(height: 4),
          _legendItem(StatusStyle.color('처리중'), '처리중'),
          const SizedBox(height: 4),
          _legendItem(StatusStyle.color('완료'), '완료'),
        ],
      ),
    );
  }

  Widget _legendRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          _legendItem(StatusStyle.color('접수'), '접수'),
          const SizedBox(height: 4),
          _legendItem(StatusStyle.color('처리중'), '처리중'),
          const SizedBox(height: 4),
          _legendItem(StatusStyle.color('완료'), '완료'),
        ],
      ),
    );
  }

  Widget _legendItem(Color color, String label){
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
      ],
    );
  }
  // 앱과 웹이 대화한다. 하이브리드 앱(웹뷰로 만든 앱)이 동작하는 원리
  // 웹 → Dart : addJavaScriptChannel (마커를 누르면 id가 온다)
  // Dart → 웹 : runJavaScript (버튼을 누르면 지도를 조작한다)
  // 확대, 축소 - Dart에서 웹으로
  Future<void> _runMapJs(String js) async {
    try{
      await _mapController?.runJavaScript(js); // runJavaScript('zoomIn()')은 웹에서 zoomIn()을 실행해라
    } catch (e) {
      // 지도가 아직 로딩 중이면 함수가 없을 수 있다 → 조용히 넘어간다
      debugPrint(' 지도 JS 실행 실해: $e');
    }
  }

  Widget _zoomButtons() { // 확대, 축소, 전체보기 버튼 묶음
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        // 지도 위에 더 있으므로 그림자로 띄운다 (범례와 같은 방식)
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 4),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min, // 내용 높이만큼만
        children: [
          _zoomButton(Icons.add, '확대', () => _runMapJs('zoomIn()')),
          _divider(),
          _zoomButton(Icons.remove, '축소', () => _runMapJs('zoomOut()')),
          _divider(),
          _zoomButton(Icons.fullscreen, '전체보기', () => _runMapJs('fitAll()')),
        ],
      ),
    );
  }
  Widget _divider() =>
      Container(width: 26, height: 0.5, color: AppColors.cardBorder);

  Widget _zoomButton(IconData icon, String tip, VoidCallback onTap) {
    return Tooltip(
      message: tip, // 길게 누르면 설명이 뜬다
      child: InkWell( // 터치시 물결 효과
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 40, height: 40, // 손가락으로 누르기 편한 크기
          child: Icon(icon, size: 20, color: AppColors.textPrimary),
        ),
      ),
    );
  }

  Widget _infoCard(Hazard h) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.12), blurRadius: 8)],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(h.type, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text('심각도 ${h.severity}',
                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              ],
            ),
          ),
          StatusBadge(h.status),
        ],
      ),
    );
  }

  String _statusHex(String status) => StatusStyle.hex(status); // hex(16진수): CSS 색 문자열이 필요
  // 카카오맵 HTML (위험 마커들)
  String _kakaoMapHtml() {
    final markersJs = _hazards.map((h) {
      final color = _statusHex(h.status);
      final title = '${h.type} (${h.status})'.replaceAll("'", ''); // 작은 따옴표가 들어가면 JS 문법이 깨지므로 미리 뺀다
      return "      addMarker(${h.id}, ${h.latitude}, ${h.longitude}, '$color', '$title');";
    }).join('\n');

    final centerLat = _hazards.first.latitude;
    final centerLon = _hazards.first.longitude;

    return '''
    <!DOCTYPE html>
    <html>
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <style>html,body,#map{width:100%;height:100%;margin:0;padding:0;}</style>
      <!-- autoload=false : SDK 자동 실행을 끄고 로딩 완료 후 직접 부른다
           없으면 'kakao is not defined' 오류로 지도가 안 뜬다 -->
      <script src="https://dapi.kakao.com/v2/maps/sdk.js?appkey=$kakaoJsKey&autoload=false"></script>
    </head>
    <body>
      <div id="map"></div>
      <script>
        kakao.maps.load(function () {
          var map = new kakao.maps.Map(document.getElementById('map'), {
            center: new kakao.maps.LatLng($centerLat, $centerLon),
            level: 5
          });
    
          var bounds = new kakao.maps.LatLngBounds(); // 모든 마커가 화면에 들어오도록 범위를 모은다
          
          function addMarker(id, lat, lng, color, title) { // 마커 하나를 만드는 함수
            var pos = new kakao.maps.LatLng(lat, lng);
    
            var el = document.createElement('div');
            el.title = title;
            el.style.cssText =
              'width:18px;height:18px;border-radius:50%;background:' + color +
              ';border:2px solid #fff;box-shadow:0 1px 4px rgba(0,0,0,0.4);cursor:pointer;';
    
            el.onclick = function () {
              MarkerTap.postMessage(String(id)); // 마커를 누르면 Dart로 신고 id를 보낸다
            };
    
            new kakao.maps.CustomOverlay({ 
              map: map,
              position: pos,
              yAnchor: 0.5,
              content: el
            });
    
            bounds.extend(pos); // 마커를 추가할 때마다 범위를 넓힌다
          }
    
    $markersJs
    
          var multi = ${_hazards.length} > 1; // 신고가 2건 이상이면 전부 보이도록 지도 범위를 맞춘다
          if (multi) {
            map.setBounds(bounds);
          }
    
          window.zoomIn = function () { // 앱의 (+, -, 전체보기) 버튼이 부르는 함수들
            var lv = map.getLevel();
            if (lv > 1) map.setLevel(lv - 1); // level 1 = 가장 가까이
          };
          window.zoomOut = function () {
            var lv = map.getLevel();
            if (lv < 14) map.setLevel(lv + 1); // level 14 = 가장 멀리
          };
          window.fitAll = function () {
            if (multi) {
              map.setBounds(bounds);
            } else {
              map.setCenter(new kakao.maps.LatLng($centerLat, $centerLon));
              map.setLevel(4);
            }
          };
        });
      </script>
    </body>
    </html>
    ''';
  }
}
