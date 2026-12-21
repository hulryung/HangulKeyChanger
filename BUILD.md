# 한영딱 (HanTtak) 빌드 가이드

제품 이름은 `HanTtak.app`이며 Xcode 프로젝트와 scheme은 `HangulCommandApp`을 유지합니다. 이름 변경 릴리스 절차는 [REBRANDING.md](notes/REBRANDING.md)를 참고하세요.

## 🔨 빌드 방법

### 방법 1: 자동 빌드 스크립트 사용
```bash
# 실행 권한 부여
chmod +x build.sh

# 빌드 실행
./build.sh
```

### 방법 2: 수동 빌드
```bash
# 1. Xcode 프로젝트 정리
xcodebuild clean -project HangulCommandApp.xcodeproj -scheme HangulCommandApp

# 2. Release 빌드
xcodebuild -project HangulCommandApp.xcodeproj \
    -scheme HangulCommandApp \
    -configuration Release \
    -derivedDataPath build/DerivedData \
    CODE_SIGN_IDENTITY="Developer ID Application: Your Name" \
    CODE_SIGN_ENTITLEMENTS="HangulCommandApp/HangulCommandApp.entitlements"

# 3. 앱 아카이브 생성
xcodebuild -project HangulCommandApp.xcodeproj \
    -scheme HangulCommandApp \
    -configuration Release \
    -derivedDataPath build/DerivedData \
    -archivePath build/Archive.xcarchive

# 4. 배포용 익스포트
xcodebuild -exportArchive \
    -archivePath build/Archive.xcarchive \
    -exportPath build/Export \
    -exportOptionsPlist exportOptions.plist
```

## 📋 필수 준비물

1. **Apple 개발자 계정**: Xcode 및 코드 사인에 필요
2. **Xcode**: 15.0 이상 설치
3. **macOS**: 14.0 이상 (Sonoma 이상)

## 📦 빌드 결과물

빌드 성공 시 다음 파일들이 생성됩니다:
- `build/HanTtak-<버전>.zip` - GitHub 릴리즈용
- `build/HanTtak-<버전>.dmg` - 직접 배포용

## 🐛 트러블슈팅

### 빌드 오류
```bash
# 권한 문제 확인
ls -la /dev/null

# Xcode 경로 확인
xcode-select -p

# 시스템 정보 확인
sw_vers -productVersion
```

### 코드 사인 오류
```bash
# 개발자 인증서 목록
security find-identity -v -p codesigning

# 수동 사인 테스트
codesign --verify --verbose build/Export/HanTtak.app
```

## 🚀 자동화

```bash
# GitHub Actions에 추가할 수 있는 빌드 스크립트
# .github/workflows/build.yml 파일 참고
```

## 즉시 전환 회귀 테스트

ABC와 세벌식 390을 등록하고 macOS의 ‘이전 입력 소스 선택’이 F18인지 확인합니다. 텍스트 편집기와 Safari의 빈 텍스트 영역에서 각각 테스트합니다.

1. 기본 모드에서 ABC로 시작해 전환 키를 짧게 누릅니다. `nn ibt i9t`를 입력하면 `ㅆ 뭐 뭐`가 나와야 합니다.
2. 즉시 전환을 켜고 같은 동작을 반복합니다. 한글로 표시돼도 `ᄉᄉ` 또는 `무ᅥ`처럼 분리되면 실패입니다. 완성된 글자의 코드 포인트는 각각 U+3146과 U+BB50입니다.
3. ABC에서 전환 키를 누른 채 1초 이상 유지하면서 같은 문자열을 입력합니다. 손을 떼기 전에 한글이 입력되고, 뗀 후에도 한글 상태여야 합니다. 다시 한 번 누르면 `nn ibt`가 영문으로 입력돼야 합니다.
4. 손쉬운 사용 권한을 허용하지 않은 환경에서 즉시 전환 체크가 해제되고 기본 모드로 짧게 눌러 전환할 수 있는지 확인합니다.

---

이 가이드를 사용하여 직접 앱을 빌드하고 배포할 수 있습니다.
