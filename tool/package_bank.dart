import 'dart:io';
import 'package:exampro/core/offline/content_key.dart';
import 'package:exampro/core/offline/question_cipher.dart';

Future<void> main() async {
  final source = File('tool/content_sources/uk-bank.json');
  final output = File('assets/content/uk_questions.enc');
  await output.parent.create(recursive: true);
  await output.writeAsBytes(await QuestionCipher.seal(await source.readAsBytes(), bundledContentKey()));
  stdout.writeln('Encrypted UK question bank: ${await output.length()} bytes.');
}
