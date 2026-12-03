//  관련 규정 (RAG)
import 'package:flutter/material.dart';
import '../models/detection_response.dart';
import 'report_draft_screen.dart';

class RegulationScreen extends StatelessWidget { // 앞 화면에서 받은 결과를 보여주기만 한다. 서버를 부르지 않는다
  final DetectionResponse result;
  const RegulationScreen({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('관련 규정 , 대처법'),
        // backgroundColor: const Color(0xFFCFFAFE),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Agent 안내문
            if(result.guidance.isNotEmpty) _buildGuidance(result.guidance),
            const SizedBox(height: 16),
            // RAG 검색 결과 헤더
            Row(
              children: [
                const Icon(Icons.search, color: Color(0xFF0891B2)),
                const SizedBox(width: 8),
                Text('관련 문서 ${result.regulations.length}건',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 12),
            // RAG 규정 카드들
            ...result.regulations.map(_buildRegulationCard),
            const SizedBox(height: 16),
            // 다음: Agent 신고서 작성
            if(result.reportDraft != null)
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReportDraftScreen(result: result),
                    ),
                  ),
                  icon: const Icon(Icons.description),
                  label: const Text('AI 신고서 작성'),
                  style: ElevatedButton.styleFrom(
                    // backgroundColor: const Color(0xFF16A34A), // green(Agent)
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
  // Agent 안내문
  Widget _buildGuidance(String guidance) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.orange[50], // 밝기 50~900 어둡게
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            radius: 16,
            backgroundColor: Color(0xFFFF6B35),
            child: Text('🤖', style: TextStyle(fontSize: 14)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('AI 안내',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 4),
                Text(guidance, style: const TextStyle(height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
  // RAG 규정 카드
  Widget _buildRegulationCard(Regulation reg) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsetsGeometry.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.article, color: Color(0xFF0891B2), size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(reg.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // 출처 배지
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFCFFAFE),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(reg.source,
                  style: const TextStyle(
                      color: Color(0xFF0891B2), fontSize: 11)),
            ),
            const SizedBox(height: 8),
            Text(reg.content,
                style: TextStyle(color: Colors.grey[700], height: 1.4)),
          ],
        ),
      ),
    );
  }
}
