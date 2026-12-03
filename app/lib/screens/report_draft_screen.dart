// AI 신고서
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../theme.dart';
import '../models/detection_response.dart';
import '../services/api_service.dart';
import 'main_screen.dart';

class ReportDraftScreen extends StatefulWidget {
  final DetectionResponse result;
  const ReportDraftScreen({super.key, required this.result});

  @override
  State<ReportDraftScreen> createState() => _ReportDraftScreenState();
}

class _ReportDraftScreenState extends State<ReportDraftScreen> {
  // 1. 상태 변수 - 화면이 기억하는 값
  late TextEditingController _descController; // 지금은 비어있지만 쓰기 전에 채운다
  bool _isSubmitting = false;
  String? _message;

  // 2. 화면이 만들어질때 딱 한번 실행
  @override
  void initState() {
    super.initState();
    _descController = // Agent가 만든 설명을 수정 가능하게 컨트롤러에 넣음
        TextEditingController(text: widget.result.reportDraft?.description ?? '');
        // 서버가 심각도 3미만이면 report_draft를 null로 주고 신고 안함. Agent의 판단
  }

  // 3. dispose - 컨트롤러 정리, 화면이 꺼질 때 메모리 정리
  @override
  void dispose() {
    _descController.dispose();
    super.dispose();
  }

  // Agent 신고서를 서버로 제출
  Future<void> _submitReport() async {
    final draft = widget.result.reportDraft!;
    setState(() {
      _isSubmitting = true;
      _message = null;
    });
    try {
      // 사용자가 수정한 설명을 반영
      final reportData = draft.toJson();
      reportData['description'] = _descController.text; // AI 초안 + 사람 검토 수정

      final response = await http.post(
        Uri.parse('$baseUrl/reports'),
        headers: await ApiService.authHeaders(),
        body: jsonEncode({
          'hazard_id': widget.result.hazardId,
          'report_draft': reportData,
        }),
      );
      if (!mounted) return;
      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        setState(() => _message = '✅ ${data['message']}' );
        // 제출 완료 안내 후 홈으로 (AI 흐름 종료)
        await showDialog( // 팝업창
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
              '신고가 접수되었습니다. \n처리 상황은 [내 신고] 탭에서 확인할 수 있습니다.',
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
        // 홈(탭바 메인)으로 - 감지 흐름 화면들을 모두 정리
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const MainScreen()),
              (route) => false,
        );
      } else {
        setState(() => _message = '❌ 실패: ${response.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _message = '❌ 오류: $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.result.reportDraft; // 상위 StatefulWidget 클래스의 멤버 변수에 접근할 때
    if (draft == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('신고서')),
        body: const Center(child: Text('신고할 위험이 없습니다.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 자동 신고서', style: TextStyle(fontSize: 16)),
        leading: IconButton( // 이전 화면에서 Navigator.push()를 하면 자동으로 만들어진다
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Agent 배너
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 18,
                      backgroundColor: Color(0xFFFF6B35),
                      child: Text('🤖', style: TextStyle(fontSize: 16)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text('AI Agent가 신고서를 작성했습니다.',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 14)),
                          Text('감지, 해석, 규정을 종합해 자동 생성',
                              style: TextStyle(color: Colors.grey, fontSize: 12)),
                        ],
                      ),
                    )
                  ],
              ),
            ),
            const SizedBox(height: 16),
            // 신고서 내용
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('📄 도로 위험 신고서',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold)),
                    const Divider(),
                    _row('위험 종류', draft.hazardType),
                    _row('위치', draft.location),
                    _row('심각도', '${draft.severity}/5'),
                    _row('근거 규정', draft.regulation),
                    _row('권고 조치', draft.recommendedAction),
                    const SizedBox(height: 12),
                    const Text('상황 설명 (수정 가능)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _descController,
                      maxLines: 3, // 보이는 최대 줄 수
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.all(10),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // 메시지
            if(_message != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_message!,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            // 버튼
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: const Text('취소'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submitReport,
                    style: ElevatedButton.styleFrom(
                      // backgroundColor: const Color(0xFFFF6B35),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                        width: 20, height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                        : const Text('신고 제출'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Center(
              child: Text('✓ 제출 시 관할 기관으로 전송됩니다.',
                  style: TextStyle(color: Colors.green, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
  Widget _row(String label, String value) {
    return Padding( // 하위 위젯에 여백을 적용하기 위해 padding와 짝꿍
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(label,
                style: const TextStyle(
                    color: Colors.grey, fontWeight: FontWeight.bold, fontSize: 13)),
          ),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }
}
