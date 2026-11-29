import 'package:flutter_test/flutter_test.dart';
import 'package:tworivo/vault.dart';
void main(){
 test('AES-GCM authenticates workspace contents and context',()async{
  final key=await CipherBox.key();final e=await CipherBox.seal('private note',key,context:'a');
  expect(await CipherBox.open(e,key,context:'a'),'private note');
  await expectLater(CipherBox.open(e,key,context:'b'),throwsA(anything));
  await expectLater(CipherBox.open(e,await CipherBox.key(),context:'a'),throwsA(anything));
 });
}
