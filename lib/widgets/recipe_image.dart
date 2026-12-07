import 'package:material_ui/material_ui.dart';

import '../theme/panda_theme.dart';

class RecipeImage extends StatelessWidget {
  const RecipeImage({super.key, required this.url, this.height = 178});
  final String url;
  final double height;
  @override
  Widget build(BuildContext context) {
    final placeholder = ColoredBox(
      color: PandaColors.sagePale,
      child: Center(
        child: Icon(
          Icons.restaurant_rounded,
          size: 54,
          color: PandaColors.olive,
        ),
      ),
    );
    return SizedBox(
      height: height,
      width: double.infinity,
      child: url.isEmpty
          ? placeholder
          : Image.network(
              url,
              fit: BoxFit.cover,
              errorBuilder: (_, error, stackTrace) => placeholder,
              loadingBuilder: (_, child, progress) =>
                  progress == null ? child : placeholder,
            ),
    );
  }
}
