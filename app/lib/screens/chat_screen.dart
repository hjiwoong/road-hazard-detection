// AI 고객센터
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../services/api_service.dart';

// 메시지 한 줄
class ChatMessage {
  final String text;
  final bool isMine;

  ChatMessage(this.text, {required this.isMine});

  Map<String, String> toJson() => {
    'role': isMine ? 'user' : 'bot',
    'text' : text,
  };
}

class ChatScreen extends StatefulWidget{
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messages = <ChatMessage>[];
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  List<String> _suggestions = [];
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _loadGreeting();
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // 첫 인사 불러오기
  Future<void> _loadGreeting() async {
    try {
      final res = await ApiService.chatHello();
      if(!mounted) return;
      setState(() {
        _messages.add(ChatMessage(res['reply'] as String, isMine: false));
        _suggestions = List<String>.from(res['suggestions'] as List); // List<String> 타입으로 안전하게 변환
      });
    } catch (_) {
      if(!mounted) return;
      setState(() {
        _messages.add(ChatMessage(
          '안녕하세요! 무엇을 도와드릴까요?',
          isMine: false,
        ));
      });
    }
    _scrollToBottom();
  }

  // 메시지 보내기 - 이전 대화를 함께
  Future<void> _send(String text) async {
    final message = text.trim();
    if(message.isEmpty || _isSending) return;

    final history = _messages.length > 6
        ? _messages.sublist(_messages.length - 6) // 맨 뒤에서 6개 항목만 잘라내어, LLM:이전 대화(최근 6개만)를 서버에 함께 보낸다 (맥락 유지)
        : List<ChatMessage>.from(_messages); // 원본 리스트를 직접 참조하지 않고 리스트의 모든 항목을 복사하여 새로운 리스트를 만든다

    setState(() {
      _messages.add(ChatMessage(message, isMine: true));
      _suggestions = [];
      _isSending = true;
    });
    _inputController.clear();
    _scrollToBottom();

    try {
      final res = await ApiService.sendChat(
        message: message,
        history: history.map((m) => m.toJson()).toList(),
      );
      if(!mounted) return;
      setState(() {
        _messages.add(ChatMessage(res['reply'] as String, isMine: false));
        _suggestions = List<String>.from(res['suggestions'] as List);
      });
    } catch (e) {
      if(!mounted) return;
      final msg = e is TimeoutException
          ? '응답이 너무 늦습니다. 잠시 후 다시 시도해 주세요.'
          : '연결에 문제가 있습니다. 네트워크를 확인해 주세요.';
      setState(() {
        _messages.add(ChatMessage('⚠️ $msg', isMine: false));
      });
    } finally {
      if(mounted) setState(() => _isSending = false);
      _scrollToBottom();
    }
  }

  // 자동 스크롤 - 맨 아래로 스크롤
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) { // addPostFrameCallback는 화면이 다 그려진 '다음 프레임'에 실행
      if (!_scrollController.hasClients) return; // 채팅 목록이 아직 화면에 없으면, scrollController가 스크롤 가능한 위젯에 현재 연결되어 있는지
      _scrollController.animateTo( // 스크롤 부드럽게 이동, jumpTo 즉시 이동
        _scrollController.position.maxScrollExtent, // 스크롤 가능한 최댓값(맨 아래 위치)
        duration: const Duration(milliseconds: 250), // 0.25초
        curve: Curves.easeOut, // 가속도
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.support_agent, size: 20),
            SizedBox(width: 8),
            Text('AI 고객센터', style: TextStyle(fontSize: 16)),
          ],
        ),
      ),
      resizeToAvoidBottomInset: true, // 키보드가 올라올 때 화면을 밀어 올린다 (기본값)
      body: Column(
        children: [
          // 대화 목록
          Expanded(
            child: ListView.builder( // 보이는 것만 만든다 (긴 목록)
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length + (_isSending ? 1 : 0), // 봇이 응답을 생성, 전송 중 일때 '입력 중' 표시 버블
              itemBuilder: (context, i) {
                if(i == _messages.length) return _typingBubble(); // 현재 인덱스 i가 메시지 개수와 같으면 '응답 대기 중' 버블 출력
                return _bubble(_messages[i]); // 해당 인덱스의 데이터를 가져와 일반 메시지 버블 출력
              },
            ),
          ),
          // 추천 질문
          if (_suggestions.isNotEmpty && !_isSending) _suggestionBar(),
          // 입력창
          _inputBar(),
        ],
      ),
    );
  }

  // '입력 중...' 표시
  Widget _typingBubble() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          const CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.primary,
            child: Text('🤖', style: TextStyle(fontSize: 13)),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.cardBorder),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const SizedBox( // 크기 고정
              width: 16, height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ],
      ),
    );
  }
  // 말풀선 - 내 말은 오른쪽, AI는 왼쪽
  Widget _bubble(ChatMessage m) {
    final isMine = m.isMine;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
        isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if(!isMine) ...[ // Spread 연산자 : 조건이 참일 때 [] 안의 위젯들을 풀어내어 부모 위젯내부로 병합
            const CircleAvatar(
              radius: 14,
              backgroundColor: AppColors.primary,
              child: Text('🤖', style: TextStyle(fontSize: 13)),
            ),
            const SizedBox(width: 8),
          ],
          Flexible( // 말풍선이 화면을 꽉 채우지 않게 최대 폭을 제한
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.72,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isMine ? AppColors.primary : Colors.white,
                border: isMine
                    ? null
                    : Border.all(color: AppColors.cardBorder),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(14),
                  topRight: const Radius.circular(14),
                  bottomLeft: Radius.circular(isMine ? 14 : 4),
                  bottomRight: Radius.circular(isMine ? 4 : 14),
                ),
              ),
              child: Text(
                m.text,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: isMine ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 추천 질문 - 타이핑 없이 질문
  Widget _suggestionBar() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 8, // 가로 간격
        runSpacing: 8, // 줄 간격
        children: _suggestions.map((q) {
          return InkWell(
            onTap: () => _send(q),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(q,
                  style: const TextStyle(
                    fontSize: 12, color: AppColors.primaryDark)),
            ),
          );
        }).toList(),
      ),
    );
  }

  // 입력창
  Widget _inputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.cardBorder, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _inputController,
                enabled: !_isSending,
                textInputAction: TextInputAction.send, // 키보드의 엔터키 아이콘을 '전송'으로 변경
                onSubmitted: _send,
                maxLength: 500,
                decoration: const InputDecoration(
                  hintText: '궁금한 점을 입력하세요',
                  counterText: '',
                  contentPadding:
                    EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Material(
              color: _isSending ? AppColors.textMuted : AppColors.primary,
              borderRadius: BorderRadius.circular(22),
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: _isSending
                    ? null
                    : () => _send(_inputController.text),
                child: const SizedBox(
                  width: 44, height: 44,
                  child: Icon(Icons.send, size: 20, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}