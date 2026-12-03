
from fastapi import APIRouter, HTTPException, Depends
from sqlalchemy import select
from sqlalchemy.orm import Session
from starlette import status

from database.db_connection import get_session
from models.models import Hazard
from schema.request  import DirectReport, ReportSubmit, StatusUpdate
from schema.response import HazardResponse

from routers.admin import get_admin_user_id
from auth.jwt import decode_access_token
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials

bearer = HTTPBearer(auto_error=False)

router = APIRouter(tags=["위험"])

VALID_STATUSES = ["접수", "처리중", "완료"]

@router.get(
    "/hazards",
    status_code=status.HTTP_200_OK,
    response_model=list[HazardResponse],
)
def get_hazards_handler(session: Session = Depends(get_session)):
    hazards = session.scalars(
        select(Hazard).order_by(Hazard.id.desc())
    ).all()

    return hazards

@router.get(
    "/hazards/my",
    status_code=status.HTTP_200_OK,
    response_model=list[HazardResponse],
)
def get_my_hazards_handler(
    session: Session = Depends(get_session),
    authorization: HTTPAuthorizationCredentials | None = Depends(bearer),
):
    if not authorization:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="로그인이 필요합니다",
        )
    token_data = decode_access_token(authorization.credentials)
    user_id    = token_data["user_id"]

    rows = session.scalars(
        select(Hazard)
        .where(Hazard.user_id == user_id)
        .order_by(Hazard.id.desc())
    ).all()

    return rows

@router.get(
    "/hazards/{hazard_id}",
    status_code=status.HTTP_200_OK,
    response_model=HazardResponse,
)
def get_hazard_handler(
    hazard_id: int,
    session  : Session = Depends(get_session),
):
    hazard = session.scalar(select(Hazard).where(Hazard.id == hazard_id))

    if hazard:
        return hazard

    raise HTTPException(
        status_code=status.HTTP_404_NOT_FOUND,
        detail="위험을 찾을 수 없습니다",
    )

@router.post(
    "/hazards",
    status_code=status.HTTP_201_CREATED,
)
def create_hazard_handler(
    body   : DirectReport,
    session: Session = Depends(get_session),
    authorization: HTTPAuthorizationCredentials | None = Depends(bearer),
):
    user_id = None
    if authorization:
        try:
            token_data = decode_access_token(authorization.credentials)
            user_id    = token_data["user_id"]
        except HTTPException:
            user_id = None

    hazard = Hazard(
        type      =body.type,
        severity  =body.severity,
        confidence=1.0,
        latitude  =body.latitude,
        longitude =body.longitude,
        memo      =body.memo,
        status    ="접수",
        reported  =True,
        user_id   =user_id,
    )
    session.add(hazard)
    session.commit()
    session.refresh(hazard)

    return {
        "success": True,
        "id"     : hazard.id,
        "message": "신고 접수됨",
    }

@router.post("/reports", status_code=status.HTTP_200_OK)
def submit_report_handler(
    body   : ReportSubmit,
    session: Session = Depends(get_session),
    authorization: HTTPAuthorizationCredentials | None = Depends(bearer),
):
    user_id = None
    if authorization:
        try:
            user_id = decode_access_token(authorization.credentials)["user_id"]
        except HTTPException:
            user_id = None

    hazard = session.scalar(select(Hazard).where(Hazard.id == body.hazard_id))
    if hazard is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="위험을 찾을 수 없습니다",
        )

    hazard.reported = True
    hazard.status   = "접수"

    if hazard.user_id is None and user_id is not None:
        hazard.user_id = user_id

    description = body.report_draft.get("description")
    if description:
        hazard.memo = str(description)[:255]

    session.commit()

    return {"success": True, "id": body.hazard_id, "message": "신고 접수됨"}

@router.patch(
    "/hazards/{hazard_id}/status",
    status_code=status.HTTP_200_OK,
)
def update_status_handler(
    hazard_id: int,
    body     : StatusUpdate,
    session  : Session = Depends(get_session),
    admin_id : int     = Depends(get_admin_user_id),
):
    if body.status not in VALID_STATUSES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"상태는 {', '.join(VALID_STATUSES)} 중 하나여야 합니다",
        )

    stmt   = select(Hazard).where(Hazard.id == hazard_id)
    hazard = session.scalar(stmt)

    if hazard:
        hazard.status = body.status
        session.commit()
        return {"success": True, "id": hazard_id, "status": body.status}

    raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="위험을 찾을 수 없습니다")
