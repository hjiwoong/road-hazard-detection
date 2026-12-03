# AI 고객센터 API - 채팅 문의
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy import select, func
from sqlalchemy.orm import Session
from starlette import status

from database.db_connection import get_session
from models.models import Hazard
from schema.request import ChatRequest
from auth.jwt import decode_access_token
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from services.chat_service import chat, GREETING, GREETING_SUGGESTIONS

bearer = HTTPBearer(auto_error=False)

router = APIRouter(tags=["고객센터"])

# 로그인 사용자의 신고 현황 집계
def _build_context(session: Session, user_id: int | None) -> dict:
    if user_id is None:
        return {}

    # 내 신고 전체 수
    total = session.scalar(
        select(func.count(Hazard.id)).where(Hazard.user_id == user_id)
    ) or 0

    if total == 0:
        return {}

    context = {"total": total}

    # 상태별 개수
    rows = session.execute(
        select(Hazard.status, func.count(Hazard.id))
        .where(Hazard.user_id == user_id)
        .group_by(Hazard.status)
    ).all()
    for status_name, count in rows:
        if status_name:
            context[status_name] = count

    return context

# 첫 인사 - 앱이 채팅 화면을 열 때 호출
@router.get("/chat/hello", status_code=status.HTTP_200_OK)
def chat_hello_handler():
    return {
        "reply"      : GREETING,
        "suggestions": GREETING_SUGGESTIONS,
    }

@router.post("/chat", status_code=status.HTTP_200_OK)
def chat_handler(
    body   : ChatRequest,
    session: Session = Depends(get_session),
    authorization: HTTPAuthorizationCredentials | None = Depends(bearer),
):
    user_id = None
    if authorization:
        try:
            user_id = decode_access_token(authorization.credentials)["user_id"]
        except HTTPException:
            user_id = None

    # 로그인했으면 신고 현황을 함께 넘김
    context = _build_context(session, user_id)

    # 답변 생성
    result = chat(
        message=body.message,
        history=[h.model_dump() for h in (body.history or [])],
        context=context,
    )

    return result
