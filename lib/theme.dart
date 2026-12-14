/// 全局字体常量。
///
/// Canvas 里的 TextPainter 不走 ThemeData，必须显式指定 fontFamily；
/// Text widget 则通过 ThemeData.fontFamily 统一。二者用同一个常量，
/// 才能保证「画布文字」和「界面文字」字形一致，不再出现有的粗有的细。
const String kFontFamily = 'Microsoft YaHei';
