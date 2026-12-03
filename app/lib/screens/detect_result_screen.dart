// 감지 결과 - YOLO 결과, 멀티모달 (상황 설명)
import 'dart:io';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../models/detection_response.dart';
import 'regulation_screen.dart';

class DetectResultScreen extends StatelessWidget { // 앞 화면에서 받은 결과를 보여주기만 한다. 서버를 부르지 않는다
  final DetectionResponse result;
  final File? imageFile; // 촬영한 사진 (박스를 그릴 배경)

  const DetectResultScreen({
    super.key,
    required this.result,
    this.imageFile,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AI 감지 결과'),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // YOLO: 사진 + 바운딩 박스
            _buildImageWithBoxes(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 멀티모달 LLM 해석
                  if (result.analysis != null) _buildAnalysis(result.analysis!),
                  const SizedBox(height: 16),
                  // YOLO 감지 목록
                  Text('감지된 위험 ${result.detections.length}건',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ...result.detections.map(_buildDetectionCard),
                  const SizedBox(height: 16),
                  // 다음: RAG 규정 보기
                  if (result.regulations.isNotEmpty)
                    SizedBox(
                      width: double.infinity, // 부모 위젯 최대 가로까지 꽉 채우기
                      child: ElevatedButton.icon(
                        onPressed: () =>
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    RegulationScreen(result: result),
                              ),
                            ),
                        icon: const Icon(Icons.menu_book),
                        label: const Text('관련 규정/대처법 보기'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }


  // YOLO: 사진 위에 바운딩 박스
  Widget _buildImageWithBoxes() {
    // 1. LayoutBuilder - 실제 크기 알아내기
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth; // 쓸 수 있는 가로 폭
        // final height = constraints.maxHeight; // 쓸 수 있는 세로 높이
        final height = width * 0.66;
        return SizedBox(
          width: width,
          height: height,
          child: Stack( // children의 순서가 곧 쌓이는 순서, 배경 사진이 맨 아래
            children: [
              // 배경 사진
              if (imageFile != null)
                Image.file(imageFile!,
                    width: width, height: height, fit: BoxFit.cover)
              else
                Container(
                  width: width, height: height, color: Colors.grey[400],
                  child: const Center(child: Text('도로 사진')),
                ),
              // 바운딩 박스를 (비율 x 실제 크기)
              ...result.detections.map((d) { // ... Spread연산자: 항목을 하나하나 펼쳐서 가져온다
                final box = d.box;
                return Positioned(
                  // 비율 좌표 x 실제 크기 = 픽셀
                  left: box.x * width,
                  top: box.y * height,
                  width: box.w * width,
                  height: box.h * height,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: d.isUrgent ? Colors.red : Colors.orange,
                        width: 3,
                      ),
                    ),
                    child: Align( // 라벨
                      alignment: Alignment.topLeft,
                      child: Container(
                        color: d.isUrgent ? Colors.red : Colors.orange,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          '${d.type} ${(d.confidence * 100).toInt()}%',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 11),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAnalysis(Analysis analysis) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.aiLight, // 보라(멀티모달 테마)
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 14,
                backgroundColor: AppColors.ai,
                child: Text('AI', style: TextStyle(color: Colors.white, fontSize: 11)),
              ),
              const SizedBox(width: 8),
              const Text('멀티모달 AI 해석',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const Spacer(), // 남은 공간을 모두 차지
              // AI 판정 심각도
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: analysis.aiSeverity >= 4 ? Colors.red : Colors.orange,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('심각도 ${analysis.aiSeverity}',
                    style: const TextStyle(
                      color: Colors.white, fontSize: 12,
                      fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(analysis.description, style: const TextStyle(height: 1.4)),
          if(analysis.riskFactors.isNotEmpty) ...[ // ... Spread연산자, 리스트 안의 위젯 요소들(SizedBox, Wrap)을 부모 위젯(Column)의 자식 리스트로 펼쳐서 삽입
            const SizedBox(height: 12),
            Wrap( // Row와 유사하지만 화면 가로 폭을 초과할 경우 자동으로 다음 줄로 넘어가는 위젯
              spacing: 6, // 침들 사이의 가로 간격
              runSpacing: 6, // 줄바굼 시 줄 간격
              children: analysis.riskFactors.map((f) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text('⚠️ $f', style: const TextStyle(fontSize: 11)),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
  // YOLO 감지 카드
  Widget _buildDetectionCard(Detection d) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(Icons.warning, // 리스트 항목의 맨 왼쪽 위젯
            color: d.isUrgent ? Colors.red : Colors.orange),
        title: Text(d.type,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('심각도 ${d.severity}/5 , 신뢰도 ${(d.confidence * 100).toInt()}%'),
        trailing: d.isUrgent // 리스트 항목의 맨 오른쪽 위젯
            ? const Text('긴급',
            style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))
            : null,
      ),
    );
  }
}