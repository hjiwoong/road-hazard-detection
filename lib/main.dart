import 'package:flutter/material.dart'; // Flutter의 기본 위젯 꾸러미, Scaffold, AppBar, Text, Container
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'theme.dart';
import 'screens/splash_screen.dart';

void main() async{
  WidgetsFlutterBinding.ensureInitialized(); // Flutter 엔진과 위젯 바인딩을 결합(초기화)
  await Firebase.initializeApp(); // Firebase 서비스를 연결
  // 구글 로그인 초기화(serverClientId 채우기 - client_type: 3(웹용)의 client_id)
  // 구글이 발급한 토큰을 '서버'가 검증할 수 있어야 한다.
  // 그래서 서버(웹) 클라이언트 ID를 쓴다.
  await GoogleSignIn.instance.initialize(
    serverClientId: '212400611897-dupb7d1bhs782fcb0c7fnumpr03b9otn.apps.googleusercontent.com',
  );
  runApp(const RoadHazardApp()); // 위젯을 화면에 띄우는 함수
}

class RoadHazardApp extends StatelessWidget { // 앱 전체를 감싸는 위젯
  const RoadHazardApp({super.key}); // 생성자, key는 Flutter가 위젯을 구분하는 이름표
  // super.key는 부모(StatelessWidget)에게 그대로 넘긴다

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) { // Flutter가 화면을 그려야 할 때마다 이 함수를 부른다
    // context는 이 위젯이 위젯 트리의 어디에 있는지
    return MaterialApp( // 앱 전체를 감싸는 위젯
      title: '도로 위험 감지',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: const SplashScreen(), // 앱을 켜면 가장 먼저 보일 화면
    );
  }
}
