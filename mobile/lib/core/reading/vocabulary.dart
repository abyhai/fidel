class VocabularyWord {
  const VocabularyWord(this.word, this.meaning);
  final String word;
  final String meaning;
  List<String> get letters => word.runes.map(String.fromCharCode).toList();
}

const vocabulary = [
  VocabularyWord('ማር', 'Honey'),
  VocabularyWord('ቤት', 'House'),
  VocabularyWord('ውሃ', 'Water'),
  VocabularyWord('ፀሐይ', 'Sun'),
  VocabularyWord('ወተት', 'Milk'),
  VocabularyWord('እናት', 'Mother'),
  VocabularyWord('አባት', 'Father'),
  VocabularyWord('መጽሐፍ', 'Book'),
];
