// 서버 데이터를 담는 그릇

// 1. 모델 클래스 - 필드 선언
class Hazard {
  // 필드(멤버 변수) 선언
  final int id;
  final String type;
  final int severity;
  final double confidence;
  final double? latitude; // ? 가 붙은 필드들 Null Safety, 즉 NULL 허용
  final double? longitude;
  final String? memo;
  final String status;
  final bool reported;
  final String? createdAt;

  // 일반 생성자(Constructor) 정의
  // 호출되는 순간 무조건 새로운 인스턴스(객체) 메모리를 할당하고 this를 반환
  // 생성자 내부에서 return 키워드로 다른 객체를 반환할 수 없다
  Hazard({
    required this.id,
    required this.type,
    required this.severity,
    required this.confidence,
    this.latitude,
    this.longitude,
    this.memo,
    this.status = '접수',
    this.reported = false,
    this.createdAt,
  });

  // 서버나 로컬 DB에서 받아오는 JSON 형태의 Map 데이터를 Flutter 앱 내부에서 사용할 수 있는 Dart 객체로 변환할 때

  // factory 생성자:
  // 새로운 객체를 만들지 않고 기존에 만들어둔 객체를 재사용
  // 생성자 내부에서 return 키워드를 사용해 원하는 객체를 직접 리턴
  // JSON 파싱 및 데이터 변환
  // 조건에 따라 자식 클래스의 객체를 대신 반환

  // Hazard.fromJson 생성자 이름, 서버 JSON(Map) → Hazard 객체
  // JSON 변환용 생성자는 이름 뒤에 .fromJson을 붙이는 것이 관례
  factory Hazard.fromJson(Map<String, dynamic> json) {
    return Hazard(
      id: json['id'] as int,
      type: json['type'] as String,
      severity: json['severity'] as int,
      confidence: (json['confidence'] as num).toDouble(),
      latitude: json['latitude'] != null
        ? (json['latitude'] as num).toDouble() // num은 int와 double 둘 다 받는다
        : null,
      longitude: json['longitude'] != null
        ? (json['longitude'] as num).toDouble()
        : null,
      memo: json['memo'] as String?,
      status: (json['status'] as String?) ?? '접수',
      reported: (json['reported'] as bool?) ?? false, // null이면 기본값인 false를 사용
      createdAt: json['created_at'] as String?,
    );
  }

  String getSeverityLabel() {
    if (severity >= 4) return '긴급';
    if (severity >= 2) return '주의';
    return '경미';
  }

  // hazard.getSeverityLabel() 메서드 사용
  // getter 게터는 메서드지만 속성처럼 사용한다. hazard.isUrgent
  bool get isUrgent => severity >= 4; // 긴급이면 True
  String get confidencePercent => '${(confidence * 100).toStringAsFixed(1)}%';
  String get locationText {
    if (latitude != null && longitude != null) {
      return '${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}';
    }
    return '위치 없음';
  }
}