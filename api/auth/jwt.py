# JWT 토큰 생성 & 검증 모듈

import jwt
from datetime import datetime, timedelta, timezone
from fastapi import HTTPException, status
from dotenv import load_dotenv
import os

# JWT(JSON Web Token): 서버가 사용자를 인식할 수 있도록 발급하는 서명된 토큰, 세션 방식(쿠키)과 달리 서버가 상태를 저장하지 않는다
# JWT 구조: 헤더 (Base64 인코딩).페이로드 (Base64 인코딩).서명 (SECRET_KEY로 서명)
# 헤더 : 알고리즘 정보(HS256)
# 페이로드 : user_id, role, exp (만료 시각) 등 실제 데이터
# 서명 : 헤더 + 페이로드를 SECRET_KEY로 서명한 값 → 서버만 검증 가능, 위조 방지

# 인증 흐름: 로그인 → 서버가 JWT 발급(access_token) → 클라이언트 localStorage 저장
#   → 이후 API 요청마다 Authorization: Bearer {JWT} 헤더 전송

load_dotenv()

SECRET_KEY = os.getenv("SECRET_KEY", "road-hazard-secret-key")
ALGORITHM  = "HS256" # SECRET_KEY 하나로 서명 생성과 검증을 모두 한다

# JWT 액세스 토큰을 생성
def create_access_token(user_id: int, role: str, expires_minutes: int = 60) -> str:

    payload = {
        "user_id": user_id,
        "role"   : role,

        "exp"    : datetime.now(timezone.utc) + timedelta(minutes=expires_minutes), # 지금으로부터 60분 후가 만료 시각
    }

    return jwt.encode(payload, SECRET_KEY, algorithm=ALGORITHM)

# JWT 토큰을 검증하고 페이로드를 추출
def decode_access_token(token: str) -> dict:
    try:
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        # 서명 검증: SECRET_KEY로 서명이 유효한지 확인
        # 만료 시각 검사: exp가 현재 시각보다 과거이면 만료 오류
        # 위 두가지 통과 시 페이로드(dict) 반환
        return {
            "user_id": payload["user_id"],
            "role"   : payload.get("role", "user"), # role이 없으면 기본값 "user"
        }

    except jwt.ExpiredSignatureError: # 토큰의 exp가 현재 시각보다 과거 → 만료된 토큰, 재로그인 필요
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token expired",
        )

    except jwt.InvalidTokenError: # 서명이 맞지 않거나 형식이 잘못된 토큰
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid token",
        )
