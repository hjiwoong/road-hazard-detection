# 도로 위험 감지 서비스

> 국비교육 Flutter·AI 연동 수업에서 배운 내용을 혼자 직접 구현해 본 개인 실습 프로젝트입니다.

도로 위 위험 요소(포트홀, 균열, 맨홀, 낙하물, 결빙)를 사진으로 찍어 올리면 YOLO로 감지하고, 지도에서 신고 현황을 확인할 수 있는 서비스입니다. LLM·RAG 기반 챗봇과 관리자 웹을 함께 제공합니다.

## 주요 화면

#### AI 감지 → 규정 안내 → 자동 신고서

사진을 올리면 YOLO가 위험 요소를 찾고, 멀티모달 AI가 상황과 심각도를 해석합니다. RAG로 관련 규정·대처법을 찾아 보여 주고, AI Agent가 감지 결과·해석·규정을 묶어 신고서를 자동으로 작성합니다.

| AI 감지 결과 | 관련 규정·대처법 | AI 자동 신고서 |
|:---:|:---:|:---:|
| <img src="docs/images/detect-result.jpg" width="200" alt="AI 감지 결과"> | <img src="docs/images/regulation.jpg" width="200" alt="관련 규정·대처법"> | <img src="docs/images/ai-report.jpg" width="200" alt="AI 자동 신고서"> |

#### 직접 신고 · 위험 지도 · 내 신고

| 위험 직접 신고 | 위험 지도 | 내 신고 내역 |
|:---:|:---:|:---:|
| <img src="docs/images/manual-report.jpg" width="200" alt="위험 직접 신고"> | <img src="docs/images/hazard-map.jpg" width="200" alt="위험 지도"> | <img src="docs/images/my-reports.jpg" width="200" alt="내 신고 내역"> |

#### 로그인 · 홈 · AI 고객센터

| 로그인 (이메일·Google) | 홈 | AI 고객센터 챗봇 |
|:---:|:---:|:---:|
| <img src="docs/images/login.jpg" width="200" alt="로그인 (이메일·Google)"> | <img src="docs/images/home.jpg" width="200" alt="홈"> | <img src="docs/images/chatbot.jpg" width="200" alt="AI 고객센터 챗봇"> |

## 저장소 구조

| 폴더 | 내용 | 기술 |
|---|---|---|
| [`api/`](api/) | API 서버, 관리자 웹(`static/`), YOLO 감지, 챗봇(LLM·RAG·Agent) | Python · FastAPI · SQLAlchemy · YOLO |
| [`app/`](app/) | 사용자 앱 — 사진 감지·결과, 관련 규정, AI 신고서, 직접 신고(카카오맵 위치), 위험 지도, 내 신고, AI 고객센터 | Flutter · Firebase(Google 로그인) |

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
