# 도로 위험 감지 서비스

도로 위 위험 요소(포트홀, 균열, 맨홀, 낙하물, 결빙)를 사진으로 찍어 올리면 YOLO로 감지하고, 지도에서 신고 현황을 확인할 수 있는 서비스입니다. LLM·RAG 기반 챗봇과 관리자 웹을 함께 제공합니다.

## 저장소 구조

| 폴더 | 내용 | 기술 |
|---|---|---|
| [`api/`](api/) | API 서버, 관리자 웹(`static/`), YOLO 감지, 챗봇(LLM·RAG·Agent) | Python · FastAPI · SQLAlchemy · YOLO |
| [`app/`](app/) | 사용자 앱 — 사진 업로드·감지 결과, 지도, 신고 작성·내 신고, 관련 규정, 챗봇 | Flutter · Firebase |

## 실행 전 준비

서버는 `api/.env` 파일에서 환경변수를 읽습니다(`python-dotenv`). 이 파일은 저장소에 포함하지 않으니 직접 만들어 주세요. Railway 배포에서는 서비스의 Variables에 같은 값을 넣습니다.

```
DB_HOST=
DB_PORT=
DB_USER=
DB_PASSWORD=
DB_NAME=
SECRET_KEY=
KAKAO_API_KEY=
```

## 이력

기존 [road_hazard](https://github.com/hjiwoong/road_hazard)(서버)와 [road_hazard_app](https://github.com/hjiwoong/road_hazard_app)(앱)을 커밋 기록을 유지한 채 하나로 합쳤습니다.
