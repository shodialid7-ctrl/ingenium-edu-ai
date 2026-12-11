import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:ingenium_edu_ai/local_model_manager.dart';

void main(){
  test('download validation and progress bounds',() async {
    final manager=LocalModelManager();
    addTearDown(manager.close);
    await expectLater(manager.pull('qwen3:1.7b',consent:false),emitsError(isA<ArgumentError>()));
    await expectLater(manager.pull('https://example.com/a',consent:true),emitsError(isA<ArgumentError>()));
    expect(const PullProgress('pulling',2,4).fraction,0.5);
    expect(const PullProgress('pulling',9,4).fraction,1);
    expect(const PullProgress('pulling',0,0).fraction,isNull);
  });
  test('local discovery and successful pull use bounded loopback requests',() async {
    final server=await HttpServer.bind(InternetAddress.loopbackIPv4,0);
    addTearDown(()=>server.close(force:true));
    final manager=LocalModelManager(port:server.port);
    addTearDown(manager.close);
    Map<String,dynamic>? body;
    server.listen((req) async {
      if(req.uri.path=='/api/tags'){
        req.response.write(jsonEncode({'models':[{'name':'qwen3:1.7b'}]}));
      }else if(req.uri.path=='/api/pull'){
        body=jsonDecode(await utf8.decoder.bind(req).join()) as Map<String,dynamic>;
        req.response.write('{"status":"pulling","completed":2,"total":4}\n{"status":"success"}\n');
      }else{req.response.statusCode=404;}
      await req.response.close();
    });
    expect(await manager.installed(),['qwen3:1.7b']);
    final events=await manager.pull('qwen3:1.7b',consent:true).toList();
    expect(events.first.fraction,0.5);
    expect(events.last.success,isTrue);
    expect(body,{'model':'qwen3:1.7b','stream':true});
  });
  test('failed download is not treated as installed',() {
    expect(()=>PullProgress.fromJson({'error':'disk full'}),throwsStateError);
  });
}
