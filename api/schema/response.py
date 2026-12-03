# schema/response.py
# API 응답 본문 모델
#
# ✅ 핵심: model_config = ConfigDict(from_attributes=True)
#
# 📌 from_attributes=True 가 필요한 이유:
#   FastAPI는 라우터 함수에서 ORM 객체(User 등)를 반환합니다.
#   Pydantic v2는 기본적으로 dict만 받을 수 있습니다.
#   from_attributes=True 를 설정해야 ORM 객체의 속성을 읽어서
#   자동으로 JSON으로 변환할 수 있습니다.
#
#   ❌ 없을 때: "Input should be a valid dictionary or instance of ..."
#   ✅ 있을 때: ORM 객체 → Pydantic 모델 → JSON 자동 변환
#
# 📌 위험(Hazard) 응답도 프로젝트1의 ReservationDetailResponse처럼
#   response_model 방식을 사용합니다. Pydantic이 타입을 보고
#   Decimal → float, datetime → ISO 문자열 변환을 자동으로 처리합니다.

from datetime import datetime
from pydantic import BaseModel, ConfigDict, field_validator


# =============================================================
# 공통 기반 클래스 (프로젝트1과 동일)
# =============================================================
class BaseResponse(BaseModel):
    """
    모든 응답 모델의 부모 클래스
    from_attributes=True: ORM 객체를 Pydantic이 직접 읽을 수 있게 허용
    여기 한 번만 설정하면 상속받는 모든 클래스에 자동 적용됩니다.
    """
    model_config = ConfigDict(from_attributes=True)
    # ConfigDict: Pydantic v2의 모델 설정 방식
    # from_attributes=True:
    #   obj.id, obj.email 처럼 객체의 속성(attribute)으로 값을 읽도록 허용
    #   SQLAlchemy ORM 객체와 함께 사용할 때 필수


# =============================================================
# 회원 응답 모델 (프로젝트1과 동일)
# =============================================================

class UserSignUpResponse(BaseResponse):
    """
    회원가입 성공 응답 모델
    hashed_password 등 민감 정보는 절대 포함하지 않음

    📌 이 클래스의 진짜 목적은 '무엇을 뺄지'입니다.
      routers/user.py의 회원가입은 return user (ORM 객체)로 끝나는데,
      이 스키마에 없는 필드(hashed_password, role, provider, firebase_uid)는
      FastAPI가 응답을 만들 때 자동으로 제외합니다.
    """
    id        : int
    email     : str
    name      : str
    created_at: datetime


# =============================================================
# 위험 신고 응답 모델
# 프로젝트1의 ReservationDetailResponse와 같은 방식
# =============================================================
class HazardResponse(BaseResponse):
    """
    위험 목록/상세 응답 모델 — 앱의 Hazard.fromJson과 짝을 이룹니다.

    📌 타입 선언만으로 자동 변환되는 것들 (from_attributes=True 덕분):
      latitude/longitude : DB의 Numeric(Decimal) → float
      created_at         : datetime → "2026-07-06T14:30:00" ISO 문자열
    """
    id        : int
    type      : str
    severity  : int
    confidence: float = 0.0
    latitude  : float | None    # 위치 없이 신고한 경우 null
    longitude : float | None
    memo      : str | None
    status    : str             # "접수" / "처리중" / "완료"
    reported  : bool
    user_id   : int | None      # 비로그인 신고면 null
    created_at: datetime

    # DB에 confidence가 NULL(직접 신고)이면 0.0으로 바꿔서 응답
    # (앱이 confidence를 숫자로 기대하므로 null 대신 0.0을 보냄)
    @field_validator("confidence", mode="before")
    @classmethod
    def none_to_zero(cls, v):
        return 0.0 if v is None else v
