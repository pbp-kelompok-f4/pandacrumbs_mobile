class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.ingredients,
    required this.steps,
    required this.portions,
    required this.minutes,
    required this.authorName,
    required this.imageUrl,
    required this.isSaved,
    required this.isOwner,
  });

  final int id, portions, minutes;
  final String title, ingredients, steps, authorName, imageUrl;
  final bool isSaved, isOwner;

  factory Recipe.fromJson(Map<String, dynamic> json) => Recipe(
    id: json['id'] as int,
    title: json['title'] as String,
    ingredients: json['ingredients'] as String,
    steps: json['steps'] as String,
    portions: json['portions'] as int,
    minutes: json['minutes'] as int,
    authorName: json['author_name'] as String,
    imageUrl: json['image_url'] as String,
    isSaved: json['is_saved'] as bool,
    isOwner: json['is_owner'] as bool? ?? false,
  );

  List<String> get ingredientLines =>
      ingredients.split('\n').where((s) => s.trim().isNotEmpty).toList();
  List<String> get stepLines =>
      steps.split('\n').where((s) => s.trim().isNotEmpty).toList();
}
