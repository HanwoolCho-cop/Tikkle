# 하루 일본어 Android

Flutter 앱의 첫 주를 구현한 테스트 버전이다. 7일 본학습, 세 가지 퀴즈, 기본 가나 92자와 오프라인 예문 음성을 제공한다. 단원 진도, 진행 중인 퀴즈 답변, 최근 학습, 가나 저장은 기기에 기록한다.

## 실행 및 테스트

```sh
flutter pub get
flutter test
flutter run
```

‘내 기록과 알림’에서 **시험 알림 보내기**를 누른 뒤 안드로이드 알림창의 알림을 누르면 해당 퀴즈가 열린다. 시험 알림은 앱에서 즉시 표시하는 알림이다. 기기에 설치해 확인할 빌드는 `flutter build apk --release`로 만들 수 있으며, 현재 설정은 테스트 서명을 사용한다.

## 예약 푸시 연결

1. Firebase에 Android 앱 `app.harunihongo.daily`를 등록하고 받은 `google-services.json`을 `android/app/`에 둔다. 파일이 있으면 Gradle이 Firebase 설정을 포함한다.
2. Supabase 테스트 프로젝트에서 익명 로그인을 켜고 루트의 `supabase/migrations/`를 적용한다. 앱에는 프로젝트 URL과 공개 키만 전달한다.

```sh
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

3. Supabase에 `dispatch-quiz` Edge Function을 배포한다. 서버 환경에 FCM 발송 권한을 가진 서비스 계정의 `FCM_SERVICE_ACCOUNT_JSON`과 `HARU_CRON_KEY`를 설정한다. 이 값은 앱에 포함하지 않는다.
4. Vault에 `haru_project_url`과 같은 `haru_cron_key` 값을 등록하고, Supabase Cron과 pg_net을 활성화한 뒤 `supabase/cron.sql`을 적용한다.
5. 앱에서 예약 알림을 켜고 가까운 시간으로 설정한다. 네트워크에 연결한 실기기에서 푸시 도착 및 퀴즈 진입을 검증한다.

현재 클라우드 동기화는 알림 등록과 일일 퀴즈 완료 전송을 대상으로 한다. 계정 연결과 전체 학습 진도 동기화는 이후 단계다.

## 연습 음성

직접 작성한 예문 및 단어를 Open JTalk과 HTS Voice Mei로 합성했다. Mei의 제공자는 MMDAgent Project Team과 Nagoya Institute of Technology이며, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) 조건은 [VOICE-LICENSE.txt](assets/VOICE-LICENSE.txt)에 포함돼 있다. 개발용 음성을 다시 만들려면 Python에 `pyopenjtalk-plus`를 설치하고 ffmpeg가 있는 환경에서 `python tool/generate_audio.py`를 실행한다.
