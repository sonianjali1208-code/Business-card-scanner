import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'card_layout.dart';

class OcrService {
  Future<String> extractText(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);

    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      final recognizedText = await textRecognizer.processImage(inputImage);

      final fragments = <CardFragment>[
        for (final block in recognizedText.blocks)
          for (final line in block.lines)
            ...CardLayout.splitLine(
              (text: line.text, box: line.boundingBox),
              [
                for (final word in line.elements)
                  (text: word.text, box: word.boundingBox),
              ],
            ),
      ];
      return CardLayout.readingOrder(fragments, recognizedText.text).trim();
    } finally {
      await textRecognizer.close();
    }
  }
}
