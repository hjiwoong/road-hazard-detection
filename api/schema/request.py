# API 요청 본문 검증 모델, 요청 모델(Request) = 클라이언트 → 서버로 보내는 데이터 구조
import re
from pydantic import BaseModel, EmailStr, Field, field_validator
#Pydantic이 자동으로 타입 검증, 규칙 검증, JSON ↔ Python 객체 자동 변환

class UserSignUpRequest(BaseModel):
    email   : EmailStr = Field(..., description="사용자 이메일 주소") # EmailStr: pydantic 이메일 전용 타입
    password: str      = Field(..., min_length=8, description="비밀번호(평문 입력)")
    name    : str      = Field(..., min_length=1, max_length=50, description="이름")

    @field_validator("password") # password 필드에 값이 입력될 때 이 함수를 자동으로 실행
    def validate_password(cls, value): # cls: 클래스 자신, value: password 필드에 실제 입력된 값
        if not re.search(r"[A-Z]", value):
            raise ValueError("비밀번호에는 대문자가 최소 1개 포함되어야 합니다.") # 검증 실패 시 422 Unprocessable Entity 자동 반환
        if not re.search(r"[a-z]", value):
            raise ValueError("비밀번호에는 소문자가 최소 1개 포함되어야 합니다.")
        if not re.search(r"[0-9]", value):
            raise ValueError("비밀번호에는 숫자가 최소 1개 포함되어야 합니다.")
        if not re.search(r"[!@#$%^&*(),.?\":{}|<>]", value):
            raise ValueError("비밀번호에는 특수문자가 최소 1개 포함되어야 합니다.")
        return value

# 로그인 요청 모델
class UserLoginRequest(BaseModel):
    email   : EmailStr = Field(..., description="사용자 이메일 주소")
    password: str      = Field(..., min_length=8, description="비밀번호(평문 입력)")

# 구글 로그인 연동 요청 모델, 앱에서 구글 로그인(Firebase 인증) 성공 후, 사용자 정보를 서버로 전송
class GoogleLoginRequest(BaseModel):
    email       : EmailStr = Field(..., description="구글 계정 이메일")
    name        : str      = Field(..., min_length=1, max_length=50,  description="이름")
    firebase_uid: str      = Field(..., min_length=1, max_length=128, description="Firebase UID")

class DirectReport(BaseModel):
    type     : str        = Field(..., min_length=1, max_length=50, description="포트홀 / 균열 / 맨홀 / 낙하물 / 결빙")
    severity : int        = Field(..., ge=1,    le=5,   description="심각도 (1~5)")
    latitude : float      = Field(..., ge=-90,  le=90,  description="위도 (-90 ~ 90)")
    longitude: float      = Field(..., ge=-180, le=180, description="경도 (-180 ~ 180)")
    memo     : str | None = Field(None, max_length=255, description="메모 (선택)")

class ReportSubmit(BaseModel): # 신고 확정 요청 모델 (POST /reports)
    hazard_id   : int  = Field(..., ge=1, description="확정할 위험 ID") # Field(...) 이 필드가 필수 입력값
    report_draft: dict = Field(..., description="Agent가 만든 신고서 (사용자 수정 가능)")

class StatusUpdate(BaseModel):
    status: str = Field(..., min_length=1, max_length=20, description="접수 / 처리중 / 완료")

class ChatMessage(BaseModel):
    role: str = Field(..., description="'user' 또는 'bot'")
    text: str = Field(..., max_length=2000, description="메시지 내용")

# 고객센터 질문 요청 모델 (POST /chat)
class ChatRequest(BaseModel):
    message: str = Field(..., min_length=1, max_length=500, description="사용자 질문")
    history: list[ChatMessage] | None = Field(
        default=None, description="이전 대화 (최근 것만 보내면 됨)"
    )
