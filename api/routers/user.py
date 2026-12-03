# 회원 관리 API - 회원가입, 로그인, 구글 로그인, 내 정보, 프로필 사진
import os
import uuid

from fastapi import (
    APIRouter, status, HTTPException, Depends, BackgroundTasks,
    UploadFile, File,
)
from fastapi.responses import FileResponse
from sqlalchemy import select
from sqlalchemy.orm import Session

from schema.request  import UserSignUpRequest, UserLoginRequest, GoogleLoginRequest
from schema.response import UserSignUpResponse
from database.db_connection import get_session
from models.models import User
from auth.password import hash_password, verify_password
from auth.jwt      import create_access_token
from auth.jwt      import decode_access_token
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials

bearer = HTTPBearer(auto_error=False) # HTTPBearer(): 'Authorization: Bearer <토큰>' 헤더를 파싱하는 객체
# auto_error=False: 헤더가 없어도 예외 대신 None 반환

router = APIRouter(tags=["User"]) # app 대신 라우터에 API를 등록, Swagger UI(/docs)에서 "User" 그룹으로 묶임

PROFILE_DIR = os.path.join("uploads", "profiles") # 프로필 사진 저장 폴더
os.makedirs(PROFILE_DIR, exist_ok=True) # exist_ok=True: 이미 있어도 오류 없음

# 업로드 규칙, 아무 파일이나 올라가는 것을 차단
PROFILE_ALLOWED_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".heic"}
PROFILE_MAX_BYTES    = 5 * 1024 * 1024 # 5MB이하만

# 백그라운드 태스크 - 회원가입 환영 이메일, API 응답을 먼저 클라이언트에 보내고, 그 뒤에 이 함수가 백그라운드에서 실행
def send_welcome_email(email: str):
    import time
    time.sleep(5)
    print(f"Send Welcome Email to {email}...")

# 회원가입 POST /users/signup
@router.post(
    "/users/signup",
    status_code=status.HTTP_201_CREATED,
    response_model=UserSignUpResponse,
)
def signup_user_handler(
    body            : UserSignUpRequest,
    background_tasks: BackgroundTasks,
    session         : Session = Depends(get_session),
):
    # 1. 이메일 중복 검사
    stmt          = select(User).where(User.email == body.email)
    # SQL: SELECT * FROM users WHERE email = '{body.email}' LIMIT 1;
    existing_user = session.scalar(stmt) # 단일 결과 반환 - 있으면 User 객체, 없으면 None

    if existing_user:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="이미 사용중인 이메일입니다",
        )
    # 2. 비밀번호 해시 생성
    hashed_password = hash_password(body.password)

    # 3. User 객체 생성 & DB 저장
    user = User(
        email          =str(body.email),
        hashed_password=hashed_password,
        name           =body.name,
        role           ="user",
        provider       ="email",
    )
    session.add(user) # 세션에 등록 (아직 SQL INSERT 실행 전)
    session.commit() # SQL INSERT 실행 → DB에 실제 저장
    session.refresh(user) # DB가 생성한 id, created_at 값을 user 객체에 반영

    # 4. 백그라운드 태스크 등록
    background_tasks.add_task(send_welcome_email, user.email) # 응답 반환 후 백그라운드에서 실행될 함수 등록

    # 5. 응답 반환
    return user

@router.post(
    "/users/login",
    status_code=status.HTTP_200_OK,
)
def login_user_handler(
    body   : UserLoginRequest,
    session: Session = Depends(get_session),
):

    stmt = select(User).where(User.email == body.email)
    user = session.scalar(stmt)

    if not user or not user.hashed_password:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="이메일 또는 비밀번호가 올바르지 않습니다",
        )

    if not verify_password(body.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="이메일 또는 비밀번호가 올바르지 않습니다",
        )

    access_token = create_access_token(
        user_id        =user.id,
        role           =user.role,
        expires_minutes=60,
    )

    return {"access_token": access_token}

# 구글 로그인 연동
@router.post(
    "/users/google",
    status_code=status.HTTP_200_OK,
)
def google_login_handler(
    body   : GoogleLoginRequest,
    session: Session = Depends(get_session),
):

    # 1. 생성
    stmt = select(User).where(User.email == body.email)
    user = session.scalar(stmt)

    # 2. 없으면 새로 생성
    if user is None:
        user = User(
            email          =str(body.email),
            hashed_password=None,
            name           =body.name,
            role           ="user",
            provider       ="google",
            firebase_uid   =body.firebase_uid,
        )
        session.add(user)
        session.commit()
        session.refresh(user)

    else: # 3. 있으면 - 계정 탈취 차단
        if user.provider != "google": # 이메일로 가입한 계정(관리자 포함)은 provider가 "email이므로
                                        # 이 API로는 절대 토큰을 받을 수 없다
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="이미 이메일로 가입된 계정입니다. 이메일 로그인을 이용해주세요",
            )

        if not user.firebase_uid:
            user.firebase_uid = body.firebase_uid
            session.commit()

    access_token = create_access_token(
        user_id        =user.id,
        role           =user.role,
        expires_minutes=60,
    )
    return {"access_token": access_token}

# 내 정보 조회(로그인 필요), 로그인한 사용자의 정보를 반환
@router.get("/users/me", status_code=status.HTTP_200_OK)
def get_me_handler(
    session: Session = Depends(get_session),
    authorization: HTTPAuthorizationCredentials | None = Depends(bearer),
    # Depends(bearer): 요청 처리 전에 Authorization 헤더 파싱
):
    # 로그인 확인
    if not authorization:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="로그인이 필요합니다",
        )
    token_data = decode_access_token(authorization.credentials) # access_token {"user_id":, "role":}
    user_id    = token_data["user_id"]

    user = session.scalar(select(User).where(User.id == user_id))

    if user is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="사용자를 찾을 수 없습니다. 다시 로그인해주세요",
        )

    return { # 필요한 필드만 골라 담았다
        "id"        : user.id,
        "email"     : user.email,
        "name"      : user.name,
        "role"      : user.role,
        "provider"  : user.provider,
        "photo_url" : user.photo_url,
        "created_at": user.created_at.isoformat() if user.created_at else None,
    }

# 프로필 사진 업로드 (로그인 필요)
@router.post("/users/me/photo", status_code=status.HTTP_200_OK)
async def upload_my_photo_handler(
    file   : UploadFile = File(...),
    session: Session    = Depends(get_session),
    authorization: HTTPAuthorizationCredentials | None = Depends(bearer),
):
    if not authorization:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="로그인이 필요합니다",
        )
    token_data = decode_access_token(authorization.credentials)
    user_id    = token_data["user_id"]

    # 1. 확장자 검증, splitext('photo.JPG') -> .jpg
    ext = os.path.splitext(file.filename or "photo.jpg")[1].lower() or ".jpg"
    if ext not in PROFILE_ALLOWED_EXTS:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=f"이미지 파일만 올릴 수 있습니다 ({', '.join(sorted(PROFILE_ALLOWED_EXTS))})",
        )

    # 2. 파일 크기 검증
    content = await file.read()
    if not content:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="빈 파일입니다")
    if len(content) > PROFILE_MAX_BYTES:
        raise HTTPException(
            status_code=status.HTTP_413_REQUEST_ENTITY_TOO_LARGE,
            detail=f"사진이 너무 큽니다 (최대 {PROFILE_MAX_BYTES // (1024*1024)}MB)",
        )

    # 3. 사용자 조회
    user = session.scalar(select(User).where(User.id == user_id))
    if user is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="사용자를 찾을 수 없습니다")

    # 4. 서버에 파일 저장
    new_name = f"u{user_id}_{uuid.uuid4().hex[:12]}{ext}"
    with open(os.path.join(PROFILE_DIR, new_name), "wb") as f: # "wb": 바이너리 쓰기, 이미지는 byte
        f.write(content)

    # 5. 옛 사진 삭제, DB를 먼저 바꾸고 파일을 지운다.
    old_name = user.photo_url
    user.photo_url = new_name
    session.commit()

    if old_name:
        try:
            os.remove(os.path.join(PROFILE_DIR, old_name))
        except OSError:
            pass

    return {"success": True, "photo_url": new_name}

# 프로필 사진 조회 (로그인 필요)
@router.get("/users/me/photo")
def get_my_photo_handler(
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

    user = session.scalar(select(User).where(User.id == user_id))
    if user is None or not user.photo_url:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="프로필 사진이 없습니다")

    path = os.path.join(PROFILE_DIR, user.photo_url)
    if not os.path.exists(path):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="사진 파일을 찾을 수 없습니다")

    return FileResponse(path) # 파일 자체를 응답으로 반환, 내 프로필 사진 파일을 그대로 전송

# 프로필 사진 삭제 (로그인 필요), 사진을 지우고 기본 아바타(이름 첫 글자)로 되돌림
@router.delete("/users/me/photo", status_code=status.HTTP_200_OK)
def delete_my_photo_handler(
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

    user = session.scalar(select(User).where(User.id == user_id))
    if user is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="사용자를 찾을 수 없습니다")

    old_name = user.photo_url
    user.photo_url = None
    session.commit()

    if old_name:
        try:
            os.remove(os.path.join(PROFILE_DIR, old_name))
        except OSError:
            pass

    return {"success": True}
