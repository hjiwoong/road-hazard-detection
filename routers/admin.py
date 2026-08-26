
import os
import requests
from datetime import datetime, date

from fastapi import APIRouter, HTTPException, Depends, Query
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy import select, func
from sqlalchemy.orm import Session
from starlette import status
from dotenv import load_dotenv

from database.db_connection import get_session
from models.models import Hazard, User
from auth.jwt import decode_access_token

load_dotenv()

router = APIRouter(tags=["관리자"])

bearer = HTTPBearer(auto_error=False)

def get_admin_user_id(
    authorization: HTTPAuthorizationCredentials | None = Depends(bearer),
) -> int:
    if not authorization:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="로그인이 필요합니다",
        )
    token_data = decode_access_token(authorization.credentials)
    if token_data["role"] != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="관리자 권한이 필요합니다",
        )
    return token_data["user_id"]

KAKAO_API_KEY = os.getenv("KAKAO_API_KEY", "")

_addr_cache: dict[tuple, str | None] = {}

def get_road_address(lat: float | None, lng: float | None) -> str | None:
    if lat is None or lng is None or not KAKAO_API_KEY:
        return None

    key = (round(float(lat), 5), round(float(lng), 5))
    if key in _addr_cache:
        return _addr_cache[key]

    try:
        response = requests.get(
            "https://dapi.kakao.com/v2/local/geo/coord2address.json",
            params ={"x": key[1], "y": key[0]},
            headers={"Authorization": f"KakaoAK {KAKAO_API_KEY}"},
            timeout=3,
        )
        documents = response.json().get("documents", [])

        address = None
        if documents:
            road   = documents[0].get("road_address")
            jibeon = documents[0].get("address")
            if road and road.get("address_name"):
                address = road["address_name"]
            elif jibeon and jibeon.get("address_name"):
                address = jibeon["address_name"]

        _addr_cache[key] = address
        return address

    except Exception as e:
        print(f"⚠️ 도로명 주소 변환 실패: {e}")
        return None

@router.get("/admin/stats/summary", status_code=status.HTTP_200_OK)
def get_summary_stats_handler(
    session : Session = Depends(get_session),
    admin_id: int     = Depends(get_admin_user_id),
):
    total_hazards = session.scalar(select(func.count(Hazard.id)))

    total_users = session.scalar(select(func.count(User.id)))

    today_start  = datetime.combine(date.today(), datetime.min.time())
    today_hazards = session.scalar(
        select(func.count(Hazard.id))
        .where(Hazard.created_at >= today_start)
    )

    urgent_hazards = session.scalar(
        select(func.count(Hazard.id))
        .where(Hazard.severity >= 4)
    )

    return {
        "total_hazards" : total_hazards or 0,
        "total_users"   : total_users or 0,
        "today_hazards" : today_hazards or 0,
        "urgent_hazards": urgent_hazards or 0,
    }

@router.get("/admin/stats/by-type", status_code=status.HTTP_200_OK)
def get_by_type_stats_handler(
    session : Session = Depends(get_session),
    admin_id: int     = Depends(get_admin_user_id),
):
    stmt = (
        select(
            Hazard.type.label("type"),
            func.count(Hazard.id).label("count"),
        )
        .group_by(Hazard.type)
        .order_by(func.count(Hazard.id).desc())
    )
    result = session.execute(stmt).all()

    return [
        {
            "type" : r.type or "미상",
            "count": int(r.count),
        }
        for r in result
    ]

@router.get("/admin/stats/by-status", status_code=status.HTTP_200_OK)
def get_by_status_stats_handler(
    session : Session = Depends(get_session),
    admin_id: int     = Depends(get_admin_user_id),
):
    counts = {"접수": 0, "처리중": 0, "완료": 0}

    stmt = (
        select(
            Hazard.status.label("status"),
            func.count(Hazard.id).label("count"),
        )
        .group_by(Hazard.status)
    )
    result = session.execute(stmt).all()

    for r in result:
        if r.status:
            counts[r.status] = int(r.count)

    return [
        {"status": status_name, "count": count}
        for status_name, count in counts.items()
    ]

@router.get("/admin/users", status_code=status.HTTP_200_OK)
def get_users_handler(
    page    : int        = Query(default=1,  ge=1),
    size    : int        = Query(default=20, ge=1, le=100),
    search  : str | None = Query(default=None, description="이메일 또는 이름 검색"),
    session : Session    = Depends(get_session),
    admin_id: int        = Depends(get_admin_user_id),
):
    stmt = select(User)

    if search:
        like = f"%{search}%"
        stmt = stmt.where(User.email.like(like) | User.name.like(like))

    total = session.scalar(select(func.count()).select_from(stmt.subquery()))

    users = session.execute(
        stmt.order_by(User.created_at.desc())
            .offset((page - 1) * size)
            .limit(size)
    ).scalars().all()

    return {
        "total": total or 0,
        "page" : page,
        "size" : size,
        "items": [
            {
                "id"        : u.id,
                "email"     : u.email,
                "name"      : u.name,
                "role"      : u.role,
                "provider"  : u.provider,
                "created_at": u.created_at,
            }
            for u in users
        ],
    }

@router.get("/admin/hazards", status_code=status.HTTP_200_OK)
def get_admin_hazards_handler(
    page    : int        = Query(default=1,  ge=1),
    size    : int        = Query(default=20, ge=1, le=100),
    filter_status: str | None = Query(default=None, alias="status"),
    session : Session = Depends(get_session),
    admin_id: int     = Depends(get_admin_user_id),
):
    if filter_status is not None and filter_status not in ["접수", "처리중", "완료"]:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="status는 접수, 처리중, 완료 중 하나여야 합니다",
        )

    count_stmt = select(func.count(Hazard.id))
    list_stmt  = select(Hazard)

    if filter_status is not None:
        count_stmt = count_stmt.where(Hazard.status == filter_status)
        list_stmt  = list_stmt.where(Hazard.status == filter_status)

    total = session.scalar(count_stmt)

    hazards = session.execute(
        list_stmt
        .order_by(Hazard.created_at.desc())
        .offset((page - 1) * size)
        .limit(size)
    ).scalars().all()

    return {
        "total": total or 0,
        "page" : page,
        "size" : size,
        "items": [
            {
                "id"        : h.id,
                "type"      : h.type,
                "severity"  : h.severity,
                "latitude"  : float(h.latitude)  if h.latitude  is not None else None,
                "longitude" : float(h.longitude) if h.longitude is not None else None,
                "memo"      : h.memo,
                "status"    : h.status,
                "created_at": h.created_at,
                "reporter_email": h.user.email if h.user else None,
                "reporter_name" : h.user.name  if h.user else None,
                "road_address"  : get_road_address(h.latitude, h.longitude),
            }
            for h in hazards
        ],
    }
