import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import '../lib/study_core.dart';
import '../lib/study_backup.dart';
import '../lib/study_statistics.dart';
import '../lib/ai_engine.dart';
import '../lib/model_profiles.dart';

void main(){
  test('review intervals and exact exam scoring',(){
    final now=DateTime.utc(2026,1,1);
    final c=StudyCard(question:'Q',answer:'A',subject:'S',now:now);
    c.review(true,now:now);
    expect(c.due,now.add(const Duration(days:1)));
    c.review(false,now:now);
    expect(c.due,now.add(const Duration(minutes:10)));
    final exam=ExamSession([c]);exam.submit(' a ');
    expect(exam.score,100);
    expect(ExamRecord.completed(exam).total,1);
  });
  test('backup round trip and duplicate prevention',(){
    final c=importCards('Q|A','S').single;
    c.review(true);
    final backup=StudyBackup([c],[]);
    final restored=StudyBackup.decode(backup.encode());
    expect(restored.cards.single.correct,1);
    expect(backup.merge(restored).cards.length,1);
    expect(()=>StudyBackup.decode(Uint8List.fromList([0])),throwsA(isA<FormatException>()));
  });
  test('AI disabled and consent missing reject before network',()async{
    for(final provider in [AiProvider.offline,AiProvider.openai]){
      await expectLater(AiEngine.ask(provider:provider,model:'test',message:'test',language:'en',consent:false),throwsStateError);
    }
  });
  test('non-loopback local profiles and arbitrary cloud URLs rejected',(){
    expect(()=>const ModelProfile('bad',AiProvider.local,'test','http://192.168.1.10/v1/chat/completions').validate(),throwsFormatException);
    expect(()=>const ModelProfile('bad',AiProvider.openai,'test','https://example.com').validate(),throwsFormatException);
    const ModelProfile('ok',AiProvider.local,'test','http://127.0.0.1:11434/v1/chat/completions').validate();
  });
}
