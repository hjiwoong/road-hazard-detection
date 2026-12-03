// 앱 전체 색, 스타일

// 1. AppColors - 색 이름표
// 2. AppTheme - 위젯 기본 스타일
// 3. StatusStyle, StatusBadge - 상태 색

import 'package:flutter/material.dart'; // Color, ThemeData, Widget

// 1. AppColors - 색 이름표
class AppColors {
  static const primary = Color(0xFFFF6B35);
  static const primaryDark = Color(0xFFD85A30);
  static const primaryLight = Color(0xFFFDE8D8);

  static const ai = Color(0xFF534AB7);
  static const aiLight = Color(0xFFEEEDFE);
  static const aiMid = Color(0xFFCECBF6);

  static const danger = Color(0xFFE24B4A);
  static const warning = Color(0xFFEF9F27);
  static const success = Color(0xFF1D9E75);
  static const grey = Color(0xFF888780);

  static const dangerLight = Color(0xFFFCEBEB);
  static const warningLight = Color(0xFFFAEEDA);
  static const successLight = Color(0xFFEAF3DE);

  static const sidebarBg = Color(0xFF1E2530);

  static const bg = Color(0xFFF7F8FA);
  static const cardBorder = Color(0xFFE3E6EA);
  static const textPrimary = Color(0xFF1A1A1A);
  static const textSecondary = Color(0xFF6B7280);
  static const textMuted = Color(0xFF9AA5B5);
}

// 2. AppTheme - 위젯 기본 스타일
class AppTheme { // AppTheme.theme처럼 사용 가능
  static ThemeData get theme => ThemeData( // Flutter가 기본으로 제공하는 테마 데이터 객체
    useMaterial3: true, // 구글의 최신 디자인 규칙 사용
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
    ), // 대표 색상 1개만 지정하면 그에 어울리는 전체 색상 팔레트를 자동으로 만들어주는 기능
    scaffoldBackgroundColor: AppColors.bg, //
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 0, // 그림자 없음
      centerTitle: false, // 제목 왼쪽
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 50), // 가로를 꽉 채운다, 높이 50
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.cardBorder),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: AppColors.primary, width:1.5),
      ),
    ),
  );
}

// 3. StatusStyle, StatusBadge - 상태 색
class StatusStyle { // 배지, 아이콘용
  static Color color(String status){ // StatusStyle.color()로 사용됨
    switch (status){
      case '처리중':
        return AppColors.warning;
      case '완료':
        return AppColors.success;
      case '취소됨':
        return AppColors.grey;
      case '접수':
      case '긴급':
      default:
        return AppColors.danger; // 점수, 긴급도 동일한 값 리턴
    }
  }
  static String hex(String status){ // HTML 카카오맵 마커용
    switch (status){
      case '처리중':
        return '#EF9F27';
      case '완료':
        return '#1D9E75';
      case '취소됨':
        return '#888780';
      case '접수':
      case '긴급':
      default:
        return '#E24B4A';
    }
  }
}

class StatusBadge extends StatelessWidget { // 상태 배지 위젯
  final String status;
  const StatusBadge(this.status, {super.key}); // StatusBadge('점수')

  Color get _color => StatusStyle.color(status); // _로 시작하면 '이 파일 안에서만 쓴다'

  @override
  Widget build(BuildContext context){
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: _color,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: Colors.white,
        ),
      ),
    );
  }
}