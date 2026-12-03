import 'package:flutter/material.dart'; // 안드로이드,ios 스타일의 기본 디자인 UI 요소가 들어있는 Flutter 공식 핵심 라이브러리
import '../theme.dart'; // 앱 전체에 적용할 디자인 시스템
import 'home_screen.dart';
import 'map_screen.dart';
import 'my_reports_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  // 1. 상태 변수 - 화면이 기억하는 값
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    // 현재 탭 번호를 상태로 기억
    final screens = [
      const HomeScreen(),
      const MapScreen(),
      const MyReportsScreen(),
    ];
    return Scaffold(
      body: screens[_index], // 탭 누를 때 화면 생성, 서버 호출은 그 탭 것만, 탭 되돌아오면 새로 불러옴, 스크롤의 위치가 초기화됨
      // body: IndexedStack(index: _index, children: screens), // 앱 시작할 때 모든 화면 생성, 서버 호출도 시작할 때 한꺼번에, 탭 되돌아오면 아까 그대로, 스크롤 위치도 유지됨
      bottomNavigationBar: BottomNavigationBar( // 하단 탭바
        currentIndex: _index, // currentIndex와 onTap이 짝이다
        onTap: (i) => setState(() => _index = i),
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textMuted, // 없으면 선택된 탭만 글자가 보인다
        showUnselectedLabels: true, // 탭 크기를 고정, 없으면 선택된 탭이 커지면서 다른 탭이 밀린다
        type: BottomNavigationBarType.fixed, // screens[]와 items[] 순서를 반드시 맞춤
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: '홈'),
          BottomNavigationBarItem(icon: Icon(Icons.map), label: '위험 지도'),
          BottomNavigationBarItem(icon: Icon(Icons.assignment), label: '내 신고'),
        ],
      ),
    );
  }
}
