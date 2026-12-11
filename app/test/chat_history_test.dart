import 'package:flutter_test/flutter_test.dart';
import 'package:ingenium_edu_ai/chat_history.dart';
void main(){
  test('keeps newest 100 messages in order',(){
    final messages=List.generate(130,(i)=>'message $i');
    final result=ChatHistory.bounded(messages);
    expect(result.length,100);
    expect(result.first,'message 30');
    expect(result.last,'message 129');
  });
  test('limits text retained in memory and storage',(){
    final message=List.filled(300000,'a').join();
    expect(ChatHistory.bounded([message,message]).length,1);
    final huge=List.filled(600000,'b').join();
    expect(ChatHistory.bounded([huge]).single.length,ChatHistory.maxCharacters);
  });
}
