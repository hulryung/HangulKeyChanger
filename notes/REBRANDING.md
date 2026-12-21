# Hangul Key Changer → 한영딱 (HanTtak)

소스 내 새 이름은 **HanTtak**, 한국어 표시 이름은 **한영딱**이다. v2.6.0(2026-12-20)에서 릴리스 전환을 실행했다: 서명·공증 빌드, tap 갱신, 새 스크린샷, 문서의 이전 이름 안내 제거까지 반영했다. 아래 목록 중 남은 것은 4번의 실제 업그레이드 경로 검증(`brew upgrade`, 이전 로그인 항목 잔존 여부)이다.

## 반영한 범위

- `PRODUCT_NAME`, 빌드 제품 참조, Info.plist: `HanTtak.app`.
- 한국어/영어 앱 이름과 소개 문구, 창 제목, 메뉴 이름.
- `build.sh`: `HanTtak` 이름으로 아카이브·DMG·ZIP 생성.
- 홈페이지와 두 언어 README: 새 이름, 기존 배포 이름 안내.

`com.hangulcommand.app` bundle ID와 설정 키, Xcode scheme `HangulCommandApp`, 공증 자격증명 프로필은 유지한다. 사용자의 저장 설정과 기존 개발 환경을 이어받기 위해서다.

## 릴리스 시 함께 반영할 내용

1. Xcode가 설치된 환경에서 Release 빌드·서명·공증을 검증한다. 새 앱에서 KO/EN 이름과 로그인 항목 재등록을 확인한다.
2. 실제 앱 화면을 새로 촬영해 `screenshot_ko.png`, `screenshot_en.png` 및 `docs/`의 해당 이미지를 갱신한다. 현재 이미지는 이전 배포 버전이고 문서에 명시했다.
3. `hulryung/homebrew-tap`의 기존 `hangulkeychanger` cask를 같은 릴리스에서 갱신한다. `name`, 다운로드 URL·SHA256, `app "HanTtak.app"`을 수정하고 이전 앱 번들의 업그레이드 제거 동작을 검증한다. 이 저장소에는 tap 소스가 없어 변경하지 않았다.
4. 기존 앱을 비활성화하고 종료한 후 새 앱을 설치·활성화하는 수동 이전 경로를 안내한다. 기존 로그인 항목이 남거나 두 앱이 동시에 설정을 적용하지 않는지 확인한다.
5. 릴리스와 tap 검증 후 홈페이지를 배포하고 “현재 배포 버전은 이전 이름” 안내를 제거한다.

GitHub 저장소명이나 도메인은 아직 변경하지 않았다. 외부 주소를 바꿀 때는 이전 링크의 리디렉션, README·앱 링크·공유 URL·canonical·OG 이미지 URL·tap URL도 함께 검증한다. 존재하지 않는 새 설치 명령이나 도메인은 안내하지 않는다.
