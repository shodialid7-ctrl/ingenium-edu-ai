import 'package:flutter_test/flutter_test.dart';
import 'package:ingenium_edu_ai/model_profiles.dart';
import 'package:ingenium_edu_ai/ai_engine.dart';

void main() {
  test('free RAM and NVIDIA VRAM are optional and validated', () {
    const gib=1024*1024*1024;
    final hardware=WindowsHardware.fromJson({
      'ram':8*gib,'cpu':'CPU','gpus':['GPU'],'freeRam':4*gib,
      'nvidiaMemory':['NVIDIA GeForce RTX 2050, 4096','GPU, N/A','GPU, 0']
    });
    expect(hardware.freeRamBytes,4*gib);
    expect(hardware.nvidiaMemory,['NVIDIA GeForce RTX 2050, 4096']);
    expect(WindowsHardware.fromJson({'ram':8*gib,'cpu':'','gpus':[],'freeRam':9*gib}).freeRamBytes,isNull);
  });
  test('free memory advice preserves a conservative budget', () {
    const gib=1024*1024*1024;
    expect(LocalModelRecommendation.hasFreeMemory(8,3*gib-1),isFalse);
    expect(LocalModelRecommendation.hasFreeMemory(8,3*gib),isTrue);
    expect(LocalModelRecommendation.hasFreeMemory(16,4*gib),isFalse);
    expect(LocalModelRecommendation.hasFreeMemory(16,null),isTrue);
  });
  test('Windows hardware parser accepts multiple adapters and preserves RAM', () {
    final hardware = WindowsHardware.fromJson({
      'ram': 8 * 1024 * 1024 * 1024,
      'cpu': ' Intel Core i5 ',
      'gpus': [' Intel UHD ', ' NVIDIA GeForce RTX 2050 ', ''],
    });
    expect(hardware.cpu, 'Intel Core i5');
    expect(hardware.gpus, ['Intel UHD', 'NVIDIA GeForce RTX 2050']);
    expect(DeviceMemory.tierForBytes(hardware.ramBytes), 8);
  });
  test('Windows hardware parser permits unknown CPU and GPU but rejects invalid RAM', () {
    final hardware = WindowsHardware.fromJson({'ram': 4096, 'cpu': '', 'gpus': []});
    expect(hardware.gpus, isEmpty);
    expect(hardware.cpu, isEmpty);
    expect(() => WindowsHardware.fromJson({'ram': 0, 'cpu': '', 'gpus': []}), throwsFormatException);
    expect(() => WindowsHardware.fromJson({'ram': 8, 'cpu': '', 'gpus': 'invalid'}), throwsFormatException);
  });
  test('installed RAM maps conservatively to supported tiers', () {
    const gb=1024*1024*1024;
    for(final pair in {2:4,4:4,6:4,8:8,12:12,16:16,24:16,32:32,48:32,64:64,128:64}.entries){
      expect(DeviceMemory.tierForBytes(pair.key*gb),pair.value);
    }
    expect(DeviceMemory.tierForBytes(8*gb-1),4);
    expect(()=>DeviceMemory.tierForBytes(0),throwsFormatException);
  });
  test('4 GB is below every local AI recommendation', () {
    for (final task in ModelTask.values) {
      expect(LocalModelRecommendation.forDevice(4, task), isEmpty);
    }
  });
  test('RAM and task filter never selects a higher tier', () {
    for (final ram in [8, 12, 16, 32, 64]) {
      for (final task in ModelTask.values) {
        final models = LocalModelRecommendation.forDevice(ram, task);
        expect(models, isNotEmpty);
        expect(models.first.ramGb, ram);
        for (final model in models) {
          expect(model.ramGb, lessThanOrEqualTo(ram));
          expect(model.task, task);
          final profile = model.toProfile();
          expect(profile.provider, AiProvider.local);
          expect(profile.model, model.model);
          expect(profile.endpoint, 'http://127.0.0.1:11434/v1/chat/completions');
          expect(profile.validate, returnsNormally);
        }
      }
    }
  });
}
