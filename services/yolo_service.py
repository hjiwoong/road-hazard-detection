"""
============================================================
services/yolo_service.py — YOLO 감지 서비스  [수정본]
============================================================
🟥 [AI] 딥러닝 11차시(YOLO 커스텀 학습) 코드가 들어가는 곳

🔧 이번 수정에서 고친 것
   ① 🔴 출력 형식 보증 — 앱이 죽지 않게 타입을 강제로 맞춘다
   ② 🔴 진짜 AI 실패 시 폴백 — 모델 파일이 없어도 서버가 500 을 내지 않는다
   ③ 죽은 import 제거 (_real_detect 안의 중복 YOLO import)
   ④ 모델 경로를 상수로 분리

🔴 왜 ①이 중요한가 — 앱의 Detection.fromJson 을 보자
     severity: json['severity'] as int      ← 기본값이 '없다'
     type    : json['type'] as String       ← 기본값이 '없다'
     box     : BoundingBox.fromJson(...)    ← 없으면 바로 터진다

   서버가 severity 를 "4"(문자열)로 주거나 box 를 빠뜨리면
   앱이 그 자리에서 예외로 죽는다. 서버에서 막는 게 맞다.

📤 출력 형식 (반드시 지킬 것 — 앱이 이 형식을 기대)
   [
     {
       "type": "포트홀",        # 위험 종류 (str)
       "confidence": 0.92,      # 신뢰도 0~1 (float)
       "severity": 4,           # 심각도 1~5 (int)
       "box": {"x":0.15,"y":0.55,"w":0.25,"h":0.20}  # 비율 좌표 0~1
     }, ...
   ]
============================================================
"""

USE_REAL_AI = False

FALLBACK_ON_ERROR = True

MODEL_PATH = "models/road_hazard.pt"

SEVERITY_MAP = {"포트홀": 4, "균열": 2, "맨홀": 5, "낙하물": 3, "결빙": 4}

def _as_float(v, default=0.0):
    try:
        return float(v)
    except (TypeError, ValueError):
        return default

def _as_int(v, default=3, lo=1, hi=5):
    try:
        n = int(float(v))
    except (TypeError, ValueError):
        return default
    return max(lo, min(hi, n))

def _normalize(detections):
    out = []
    for d in detections or []:
        if not isinstance(d, dict):
            continue

        box = d.get("box")
        if not isinstance(box, dict):
            print(f"⚠️ [YOLO] box 없는 감지 결과를 건너뜁니다: {d}")
            continue

        t = d.get("type")
        if not t:
            print(f"⚠️ [YOLO] type 없는 감지 결과를 건너뜁니다: {d}")
            continue

        def clamp01(v):
            n = _as_float(v, 0.0)
            return max(0.0, min(1.0, n))

        out.append({
            "type": str(t),
            "confidence": max(0.0, min(1.0, _as_float(d.get("confidence"), 0.0))),
            "severity": _as_int(d.get("severity"), default=3),
            "box": {
                "x": round(clamp01(box.get("x")), 3),
                "y": round(clamp01(box.get("y")), 3),
                "w": round(clamp01(box.get("w")), 3),
                "h": round(clamp01(box.get("h")), 3),
            },
        })
    return out

def _mock_detect(image_path: str):
    return [
        {"type": "포트홀", "confidence": 0.92, "severity": 4,
         "box": {"x": 0.15, "y": 0.55, "w": 0.25, "h": 0.20}},
        {"type": "맨홀", "confidence": 0.85, "severity": 5,
         "box": {"x": 0.40, "y": 0.70, "w": 0.15, "h": 0.15}},
    ]

_model = None

def _get_model():
    global _model
    if _model is None:
        from ultralytics import YOLO
        _model = YOLO(MODEL_PATH)
    return _model

def _real_detect(image_path: str):
    model = _get_model()
    results = model(image_path)

    detections = []
    for r in results:
        for box in r.boxes:
            cls_id = int(box.cls[0])
            cls_name = model.names[cls_id]
            conf = float(box.conf[0])
            x1, y1, x2, y2 = box.xyxyn[0].tolist()
            detections.append({
                "type": cls_name,
                "confidence": round(conf, 2),
                "severity": SEVERITY_MAP.get(cls_name, 3),
                "box": {
                    "x": round(x1, 3), "y": round(y1, 3),
                    "w": round(x2 - x1, 3), "h": round(y2 - y1, 3),
                },
            })
    return detections

def detect_hazards(image_path: str):
    if not USE_REAL_AI:
        return _normalize(_mock_detect(image_path))

    try:
        return _normalize(_real_detect(image_path))
    except Exception as e:
        print(f"❌ [YOLO] 감지 실패: {type(e).__name__}: {e}")
        if not FALLBACK_ON_ERROR:
            raise
        print("↩️  [YOLO] 가짜 결과로 대체합니다 (FALLBACK_ON_ERROR=True)")
        return _normalize(_mock_detect(image_path))
