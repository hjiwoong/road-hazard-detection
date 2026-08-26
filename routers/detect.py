# AI 감지 파이프라인 API
# POST /detect → 사진 업로드 → AI 4단계 분석 → DB 저장 + 결과 반환
import os
import uuid
from datetime import datetime

from fastapi import APIRouter, UploadFile, File, Depends, HTTPException, Form
from sqlalchemy.orm import Session
from starlette import status

from database.db_connection import get_session
from models.models import Hazard
from auth.jwt import decode_access_token
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials

from services.yolo_service  import detect_hazards
from services.llm_service   import interpret_situation
from services.rag_service   import search_regulations
from services.agent_service import generate_response

bearer = HTTPBearer(auto_error=False)

router = APIRouter(tags=["감지"]) # 관련 API를 하나의 파일로 묶은 단위

UPLOAD_DIR = "uploads"
os.makedirs(UPLOAD_DIR, exist_ok=True) #이미 있어도 오류 없음

ALLOWED_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".heic"} #허용 확장자
MAX_UPLOAD_BYTES = 10 * 1024 * 1024 # 10MB (앱은 압축해 보내므로 보통 1~2MB)

# DB 저장 헬퍼 함수
def _add_hazard(session: Session, item: dict) -> int:
    hazard = Hazard(
        type      =item.get("type", "미상"),
        severity  =item.get("severity", 1),
        confidence=item.get("confidence", 0.0),
        latitude  =item.get("latitude"),
        longitude =item.get("longitude"),
        memo      =item.get("memo"),
        status    =item.get("status", "접수"),
        reported  =item.get("reported", False),
        user_id   =item.get("user_id"),
    )
    session.add(hazard)
    session.commit()
    session.refresh(hazard)
    return hazard.id

# AI 감지 파이프라인
@router.post(
    "/detect",
    status_code=status.HTTP_200_OK,
)
async def detect_handler(
    file     : UploadFile   = File(...), # 파일 - 앱의 MultipartFile 'file'과 짝
    latitude : float | None = Form(None),
    longitude: float | None = Form(None),
    session  : Session      = Depends(get_session),
    authorization: HTTPAuthorizationCredentials | None = Depends(bearer),
):

    user_id = None
    if authorization:
        try:
            user_id = decode_access_token(authorization.credentials)["user_id"]
        except HTTPException:
            user_id = None

    ext = os.path.splitext(file.filename or "photo.jpg")[1].lower() or ".jpg"

    if ext not in ALLOWED_EXTS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"이미지 파일만 업로드할 수 있습니다 ({', '.join(sorted(ALLOWED_EXTS))})",
        )

    content = await file.read()

    if not content:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="빈 파일입니다")

    if len(content) > MAX_UPLOAD_BYTES:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"파일이 너무 큽니다 (최대 {MAX_UPLOAD_BYTES // (1024*1024)}MB)",
        )

    saved_name = f"detect_{datetime.now():%Y%m%d_%H%M%S}_{uuid.uuid4().hex[:8]}{ext}"
    saved_path = os.path.join(UPLOAD_DIR, saved_name)
    with open(saved_path, "wb") as f:
        f.write(content)

    detections = detect_hazards(saved_path)

    if not detections:
        return {
            "success"     : True,
            "detections"  : [],
            "message"     : "감지된 위험이 없습니다. 안전한 도로입니다.",
            "analysis"    : None,
            "regulations" : [],
            "report_draft": None,
        }

    analysis = interpret_situation(saved_path, detections)

    regulations = search_regulations(detections, analysis)

    agent_result = generate_response(detections, analysis, regulations)

    top = max(detections, key=lambda d: d.get("severity", 0))

    hazard_id = _add_hazard(session, {
        "type"      : top.get("type", "미상"),
        "severity"  : top.get("severity", 1),
        "confidence": top.get("confidence", 0.0),
        "latitude"  : latitude,
        "longitude" : longitude,
        "memo"      : analysis.get("description", "") if analysis else "",
        "reported"  : False,
        "user_id"   : user_id,
    })

    return {
        "success"     : True,
        "hazard_id"   : hazard_id,
        "detections"  : detections,
        "analysis"    : analysis,
        "regulations" : regulations,
        "guidance"    : agent_result.get("guidance", ""),
        "report_draft": agent_result.get("report_draft"),
    }
