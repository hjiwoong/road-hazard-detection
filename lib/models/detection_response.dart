// AI 응답 담는 그릇
// 중첩 모델 - 모델 안에 모델

// 응답 결과 JSON 문자열 이 중 첩되어 있으면 모델도 중첩
// 가장 바깥 모델 - 안에 다른 모델들을 담는다
class DetectionResponse {
  // 필드(멤버 변수) 선언
  final int hazardId;
  final List<Detection> detections; // YOLO
  final Analysis? analysis; // 멀티모달 LLM
  final List<Regulation> regulations; // RAG
  final String guidance; // Agent 안내
  final ReportDraft? reportDraft; // Agent 신고서

  DetectionResponse({
    required this.hazardId,
    required this.detections,
    this.analysis,
    required this.regulations,
    required this.guidance,
    this.reportDraft,
  });

  // factory 생성자
  // 생성자 내부에서 return 키워드를 사용해 원하는 객체를 직접 리턴
  // JSON 파싱 및 데이터 변환
  // JSON(Map) 형태의 데이터를 받아 DetectionResponse 모델 클래스의 인스턴스(객체)를 생성
  factory DetectionResponse.fromJson(Map<String, dynamic> json){
    return DetectionResponse(
      hazardId: json['hazard_id'] as int? ?? 0,
      detections: (json['detections'] as List<dynamic>? ?? [])
        .map((d) => Detection.fromJson(d as Map<String, dynamic>))
        .toList(),
      analysis: json['analysis'] == null
        ? null
        : Analysis.fromJson(json['analysis'] as Map<String, dynamic>),
      regulations: (json['regulations'] as List<dynamic>? ??[])
        .map((r) => Regulation.fromJson(r as Map<String, dynamic>))
        .toList(), // .toList()를 빼먹으면 목록이 아니라 '계산 예약'이 남는다
      guidance: json['guidance'] as String? ?? '',
      reportDraft: json['report_draft'] == null
        ? null
        : ReportDraft.fromJson(json['report_draft'] as Map<String, dynamic>),
    );
  }
}

// Detection - YOLO가 찾은 위험 하나
class Detection {
  final String type;
  final double confidence;
  final int severity;
  final BoundingBox box;

  Detection({
    required this.type,
    required this.confidence,
    required this.severity,
    required this.box,
  });

  factory Detection.fromJson(Map<String, dynamic> json) {
    return Detection(
      type: json['type'] as String,
      confidence: (json['confidence'] as num).toDouble(),
      severity: json['severity'] as int,
      box: BoundingBox.fromJson(json['box'] as Map<String, dynamic>),
    );
  }

  bool get isUrgent => severity >= 4;
}

// 바운딩 박스(0~1 비율 좌표) - 폰마다 화면이 다르기 때문에 픽셀이 아니라 비율로 준다
class BoundingBox {
  final double x, y, w, h;

  BoundingBox({required this.x, required this.y, required this.w, required this.h});

  factory BoundingBox.fromJson(Map<String, dynamic> json) {
    return BoundingBox(
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      w: (json['w'] as num).toDouble(),
      h: (json['h'] as num).toDouble(),
    );
  }
}

// Analysis - 멀티모달 LLM 이 사진을 보고 쓴 해석
class Analysis {
  final String description; // 상황 설명
  final int aiSeverity; // AI 판정 심각도
  final String locationHint; // 위치 힌드
  final List<String> riskFactors; // 위험 요인

  Analysis({
    required this.description,
    required this.aiSeverity,
    required this.locationHint,
    required this.riskFactors,
  });

  factory Analysis.fromJson(Map<String, dynamic> json) {
    return Analysis(
        description: json['description'] as String? ?? '',
        aiSeverity: json['ai_severity'] as int? ?? 3,
        locationHint: json['location_hint'] as String? ?? '',
        riskFactors: (json['risk_factors'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(), // 서버가 숫자를 섞어 보내도 문자열로 바꿔 처리
    );
  }
}

// RAG 규정 하나
class Regulation {
  final String title; // 문서 제목
  final String source; // 출처
  final String content; // 내용

  Regulation({required this.title, required this.source, required this.content});

  factory Regulation.fromJson(Map<String, dynamic> json) {
    return Regulation(
      title: json['title'] as String? ?? '관련 규정',
      source: json['source'] as String? ?? '',
      content: json['content'] as String? ?? '',
    );
  }
}

// Agent 자동 신고서
class ReportDraft {
  final String hazardType;
  final String location;
  final int severity;
  final String description;
  final String regulation;
  final String recommendedAction;

  ReportDraft({
    required this.hazardType,
    required this.location,
    required this.severity,
    required this.description,
    required this.regulation,
    required this.recommendedAction,
  });

  factory ReportDraft.fromJson(Map<String, dynamic> json) {
    return ReportDraft(
      hazardType: json['hazard_type'] as String? ?? '',
      location: json['location'] as String? ?? '',
      severity: json['severity'] as int? ?? 3,
      description: json['description'] as String? ?? '',
      regulation: json['regulation'] as String? ?? '',
      recommendedAction: json['recommended_action'] as String? ?? '',
    );
  }

  // 신고 제출 시 서버로 다시 보낼 형식 (수정 가능하게 Map으로)
  Map<String, dynamic> toJson() => {
    'hazard_type': hazardType,
    'location': location,
    'severity': severity,
    'description': description,
    'regulation': regulation,
    'recommended_action': recommendedAction,
  };
}