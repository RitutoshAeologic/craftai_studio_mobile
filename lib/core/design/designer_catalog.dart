import 'package:flutter/material.dart';
import '../../../data/models/explore_card_model.dart';

enum ImageJob { create, edit, identity, stylize, scene, poster, detail, cutout }

/// Placeholder content shown until a real API feeds these lists.
/// A one-tap template with its own screen: the user picks their photo(s)
/// and [prompt] is applied behind the scenes — never shown. The engine is
/// picked for [job] by ModelRouter, which switches engines on failure.
class TrendingIdea {
  const TrendingIdea(
    this.label,
    this.image, {
    required this.prompt,
    required this.reference,
    required this.tagline,
    required this.action,
    required this.job,
    this.maxPhotos = 1,
    this.retro = false,
    this.working = 'Creating your look…',
    this.layout = TemplateLayout.retro,
    this.choiceTitle = '',
    this.choices = const [],
    this.initialChoice = 0,
    this.faceLock = false,
  });

  /// The uploaded photo is the face reference: the result must keep each
  /// face identical to it (only hair, clothes and scene change).
  final bool faceLock;

  /// Which feature screen the template uses.
  final TemplateLayout layout;

  /// Heading over [choices] ("Target age", "Choose a scene"…).
  final String choiceTitle;

  /// Variations the user can pick; each brings its own hidden prompt. Empty
  /// means [prompt] is always used.
  final List<TemplateChoice> choices;
  final int initialChoice;

  /// The hidden prompt for choice [i] (or [prompt] when there are none).
  String promptFor(int i) => choices.isEmpty ? prompt : choices[i].prompt;

  /// One line under the template's title.
  final String tagline;

  /// The template screen's button ("Create my 80’s look").
  final String action;

  /// What kind of edit it is, which decides the engines used.
  final ImageJob job;

  /// People per result (more than one makes a group photo).
  final int maxPhotos;

  /// Preview the photo as an 80s film print.
  final bool retro;

  /// Status while it runs.
  final String working;

  final String label;

  /// Round thumbnail in the Trending Ideas row.
  final String image;

  /// Edit instruction applied to the reference image.
  final String prompt;

  /// The example shown before the user picks a photo.
  final String reference;
}

/// How a template's screen is laid out, to suit what it does.
enum TemplateLayout {
  /// Photo(s) developed as an 80s print (AI 80’s).
  retro,

  /// Photo(s) plus a target age.
  age,

  /// One face plus a scene to put it in.
  swap,

  /// A die-cut sticker on a transparent sheet, in a chosen style.
  sticker,

  /// A photo plus a preset look or the user's own instruction.
  edit,
}

/// One variation of a template (an age, a scene, a sticker style, a look).
class TemplateChoice {
  const TemplateChoice(
    this.label, {
    required this.prompt,
    required this.icon,
    required this.colors,
    this.image,
  });

  final String label;

  /// Sent to the model; never shown.
  final String prompt;
  final IconData icon;

  /// Card gradient (top-left → bottom-right); also the preview's tint.
  final List<Color> colors;

  /// Example picture for the card, if there is one.
  final String? image;
}

const _keep =
    'Keep the person’s exact face, identity, skin tone and recognisable '
    'features. Photorealistic.';

/// A community post in the home feed.
class FeedItem {
  const FeedItem(this.id, this.post, this.height);

  /// Unique per card (the same post can appear more than once).
  final String id;
  final FeedPost post;

  /// Card height from the design; width follows the column.
  final double height;

  String get image => post.image;
}

/// The image of a post, who made it, and the prompt behind it.
class FeedPost {
  const FeedPost({
    required this.image,
    required this.title,
    required this.author,
    required this.prompt,
    required this.category,
    required this.model,
    required this.style,
    required this.likes,
    required this.views,
    required this.daysAgo,
    this.downloads = 0,
    this.width = 1376,
    this.height = 768,
    this.seed = 0,
    this.remixFee = 4.0,
    this.creatorRoyaltyCut = 1.6,
    this.sourceCard,
  });

  final String image;
  final String title;
  final String author;

  /// Used by "Generate" to start a creation from this post.
  final String prompt;

  /// One of [feedCategories] (after "All").
  final String category;

  /// Engine name, as in the Create screen's engine picker.
  final String model;
  final String style;
  final int likes;

  /// Recent views; drives "Trending now".
  final int views;
  final int daysAgo;
  final int downloads;
  final int width, height, seed;
  final double remixFee;
  final double creatorRoyaltyCut;
  final ExploreCardModel? sourceCard;

  String get aspect {
    int gcd(int a, int b) => b == 0 ? a : gcd(b, a % b);
    final g = gcd(width, height);
    final w = width ~/ g, h = height ~/ g;
    // 1376×768 reduces to 43:24; show the familiar near ratio.
    if ((width / height - 16 / 9).abs() < 0.03) return '16:9';
    return '$w:$h';
  }
}

class CreateTool {
  const CreateTool(this.label, this.image);
  final String label;
  final String image;
}

const trendingIdeas = [
  TrendingIdea(
    'AI 80’s',
    'assets/images/trend_ai90s.png',
    tagline: 'See yourself in a real 1985 snapshot',
    action: 'Create my 80’s look',
    job: ImageJob.identity,
    maxPhotos: 3,
    retro: true,
    faceLock: true,
    working: 'Travelling back to 1985…',
    // The example shown before a photo is chosen.
    reference: 'assets/images/feed_woman.jpg',
    prompt:
        'Using my uploaded photo, show me what I would have looked like '
        'around 1985. Preserve my identity, facial features, skin tone, age, '
        'and recognizable appearance.  Reimagine my hair, clothing, '
        'accessories, and surroundings with bold, unmistakably mid-1980s desi '
        'styling—expressive silhouettes, statement accessories, layered '
        'details, distinctive colors, and textures. Make it feel like a '
        'genuine 1985 photograph with analog grain, faded color, direct '
        'flash, and subtle softness. Add a period-accurate 1980s red-orange '
        'date stamp in the lower corner. No recognizable posters. No modern '
        'objects or text.',
  ),
  TrendingIdea(
    'AI Age',
    'assets/images/trend_ai_age.png',
    tagline: 'See yourself at any age',
    action: 'Age my photo',
    job: ImageJob.identity,
    maxPhotos: 3,
    working: 'Turning back the clock…',
    reference: 'assets/images/feed_woman.jpg',
    layout: TemplateLayout.age,
    choiceTitle: 'Target age',
    initialChoice: 3,
    prompt: _age60,
    choices: [
      TemplateChoice(
        'Child',
        icon: Icons.child_care_rounded,
        colors: [Color(0xFF7FD3FF), Color(0xFF5A7CFF)],
        prompt:
            'Show this person as a young child of about 7 years old: '
            'rounder softer face, smooth skin, child proportions, '
            'age-appropriate hair and clothing, same pose, lighting and '
            'background. $_keep',
      ),
      TemplateChoice(
        'Teen',
        icon: Icons.school_rounded,
        colors: [Color(0xFF8CF5C6), Color(0xFF2BB6A8)],
        prompt:
            'Show this person as a teenager of about 16: youthful skin, '
            'slimmer face, teenage hairstyle, same pose, lighting and '
            'background. $_keep',
      ),
      TemplateChoice(
        '40s',
        icon: Icons.work_outline_rounded,
        colors: [Color(0xFFFFD27A), Color(0xFFFF8A4C)],
        prompt:
            'Age this person naturally to their mid-40s: first fine lines, '
            'slightly fuller face, a few grey strands, same pose, clothing, '
            'lighting and background. $_keep',
      ),
      TemplateChoice(
        '60s',
        icon: Icons.elderly_rounded,
        colors: [Color(0xFFFF9AC1), Color(0xFFB56CFF)],
        prompt: _age60,
      ),
      TemplateChoice(
        '80s',
        icon: Icons.hourglass_bottom_rounded,
        colors: [Color(0xFFC9B8FF), Color(0xFF6A5ACD)],
        prompt:
            'Age this person naturally to about 85 years old: deep '
            'wrinkles, thin white hair, age spots, softer jawline, same '
            'smile, pose, clothing, lighting and background. $_keep',
      ),
    ],
  ),
  TrendingIdea(
    'Face Swap',
    'assets/images/trend_face_swap.png',
    tagline: 'Put your face into a movie-style scene',
    action: 'Swap my face',
    job: ImageJob.identity,
    working: 'Setting the scene…',
    reference: 'assets/images/tpl_face_swap.jpg',
    layout: TemplateLayout.swap,
    choiceTitle: 'Choose a scene',
    prompt: _astronaut,
    choices: [
      TemplateChoice(
        'Astronaut',
        icon: Icons.rocket_launch_rounded,
        colors: [Color(0xFF3A6BFF), Color(0xFF0B1A4A)],
        prompt: _astronaut,
      ),
      TemplateChoice(
        'Royal',
        icon: Icons.workspace_premium_rounded,
        colors: [Color(0xFFFFC857), Color(0xFF8A3B12)],
        prompt:
            'Swap this person into a regal royal oil-portrait: ornate '
            'velvet robe, gold crown and jewellery, palace hall, soft '
            'Rembrandt lighting. Same face and expression. $_keep',
      ),
      TemplateChoice(
        'Superhero',
        icon: Icons.bolt_rounded,
        colors: [Color(0xFFFF5A5A), Color(0xFF4A0D2E)],
        prompt:
            'Swap this person into an epic superhero poster shot: sleek '
            'armoured suit, flowing cape, city skyline at dusk, dramatic rim '
            'light. Same face and expression. $_keep',
      ),
      TemplateChoice(
        'Film noir',
        icon: Icons.movie_filter_rounded,
        colors: [Color(0xFFBDBDBD), Color(0xFF1A1A1A)],
        prompt:
            'Swap this person into a 1940s film-noir still: black-and-white, '
            'fedora and trench coat, venetian-blind shadows, smoky jazz '
            'club. Same face and expression. $_keep',
      ),
      TemplateChoice(
        'Wild West',
        icon: Icons.landscape_rounded,
        colors: [Color(0xFFFFA55C), Color(0xFF6B2E12)],
        prompt:
            'Swap this person into a cinematic Wild West scene: cowboy hat, '
            'leather duster, dusty desert town at sunset, warm film grade. '
            'Same face and expression. $_keep',
      ),
      TemplateChoice(
        'Cyberpunk',
        icon: Icons.memory_rounded,
        colors: [Color(0xFFFF4FD8), Color(0xFF1B0F5A)],
        prompt:
            'Swap this person into a cyberpunk city at night: neon-lit rain, '
            'glowing jacket details, holographic signs, teal and magenta '
            'light. Same face and expression. $_keep',
      ),
    ],
  ),
  TrendingIdea(
    'AI Stickers',
    'assets/images/trend_stickers.png',
    tagline: 'Turn your photo into a die-cut sticker',
    action: 'Make my sticker',
    job: ImageJob.stylize,
    working: 'Cutting your sticker…',
    reference: 'assets/images/tpl_stickers.jpg',
    layout: TemplateLayout.sticker,
    choiceTitle: 'Sticker style',
    prompt: _cartoon,
    choices: [
      TemplateChoice(
        'Cartoon',
        icon: Icons.emoji_emotions_rounded,
        colors: [Color(0xFFFFD84D), Color(0xFFFF8A3D)],
        prompt: _cartoon,
      ),
      TemplateChoice(
        '3D toy',
        icon: Icons.toys_rounded,
        colors: [Color(0xFF7FD3FF), Color(0xFF4A6CFF)],
        prompt:
            'Turn the main subject into a glossy 3D vinyl-toy sticker: soft '
            'rounded shapes, big friendly eyes, smooth plastic shading, '
            'thick white die-cut border, centred on a plain light grey '
            'background.',
      ),
      TemplateChoice(
        'Anime',
        icon: Icons.auto_awesome_rounded,
        colors: [Color(0xFFFF9AC1), Color(0xFF9B5CFF)],
        prompt:
            'Turn the main subject into a chibi anime sticker: clean ink '
            'lines, big sparkling eyes, pastel cel shading, thick white '
            'die-cut border, centred on a plain light grey background.',
      ),
      TemplateChoice(
        'Pixel',
        icon: Icons.grid_view_rounded,
        colors: [Color(0xFF8CF5C6), Color(0xFF1E8A6E)],
        prompt:
            'Turn the main subject into a retro 16-bit pixel-art sticker: '
            'crisp square pixels, limited bright palette, thick white '
            'die-cut border, centred on a plain light grey background.',
      ),
      TemplateChoice(
        'Badge',
        icon: Icons.verified_rounded,
        colors: [Color(0xFFFF6A6A), Color(0xFF8A1E3C)],
        prompt:
            'Turn the main subject into a vintage embroidered patch badge '
            'sticker: stitched edges, textured thread, bold flat colours, '
            'round badge shape with thick white die-cut border, centred on '
            'a plain light grey background.',
      ),
    ],
  ),
  TrendingIdea(
    'AI Edit',
    'assets/images/trend_ai_edit.png',
    tagline: 'Pick a look or describe your own edit',
    action: 'Edit my photo',
    job: ImageJob.scene,
    working: 'Applying your edit…',
    reference: 'assets/images/tpl_ai_edit.jpg',
    layout: TemplateLayout.edit,
    choiceTitle: 'Choose a look',
    prompt: _golden,
    choices: [
      TemplateChoice(
        'Golden hour',
        icon: Icons.wb_twilight_rounded,
        colors: [Color(0xFFFFC46B), Color(0xFFFF6A3D)],
        prompt: _golden,
      ),
      TemplateChoice(
        'Cinematic',
        icon: Icons.movie_creation_rounded,
        colors: [Color(0xFF3FD0C9), Color(0xFFFF8A4C)],
        prompt:
            'Edit this image: cinematic teal-and-orange colour grade, deeper '
            'contrast, soft film grain and a gentle anamorphic glow. $_same',
      ),
      TemplateChoice(
        'Neon night',
        icon: Icons.nightlife_rounded,
        colors: [Color(0xFFFF4FD8), Color(0xFF3A3AFF)],
        prompt:
            'Edit this image: turn it into a rainy neon night, magenta and '
            'blue neon light reflecting on wet surfaces, dark moody sky. '
            '$_same',
      ),
      TemplateChoice(
        'Snowfall',
        icon: Icons.ac_unit_rounded,
        colors: [Color(0xFFE6F4FF), Color(0xFF7FA8D9)],
        prompt:
            'Edit this image: a quiet winter scene with gently falling '
            'snow, a light snow cover on surfaces, cool soft daylight. '
            '$_same',
      ),
      TemplateChoice(
        'Studio',
        icon: Icons.light_mode_rounded,
        colors: [Color(0xFFFFFFFF), Color(0xFF9A9A9A)],
        prompt:
            'Edit this image: clean professional studio lighting with a '
            'soft key light, crisp detail and a smooth neutral backdrop '
            'behind the subject. $_same',
      ),
      TemplateChoice(
        'Dreamy',
        icon: Icons.cloud_rounded,
        colors: [Color(0xFFFFC1E3), Color(0xFFB8A6FF)],
        prompt:
            'Edit this image: dreamy pastel look, soft hazy glow, lifted '
            'shadows, pink and lavender tones. $_same',
      ),
    ],
  ),
];

const _same = 'Keep the subject, its shape and the composition unchanged.';

const _age60 =
    'Age this person naturally to their mid-60s: realistic wrinkles and skin '
    'texture, silver-grey hair, same face shape and smile, same pose, '
    'clothing, lighting and background. $_keep';

const _astronaut =
    'Swap this person into a cinematic astronaut portrait: white space suit, '
    'helmet off, inside a spaceship cockpit with soft blue panel light. Same '
    'face and expression. $_keep';

const _cartoon =
    'Turn the main subject into a cute die-cut sticker: bold clean outline, '
    'thick white border around the shape, flat vibrant colours, simple cel '
    'shading, centred on a plain light grey background.';

const _golden =
    'Edit this image: bathe the whole scene in dramatic golden-hour light, '
    'warm rim light on the main subject, richer colours, a glowing sky and a '
    'soft lens flare. $_same';

const _woman = FeedPost(
  image: 'assets/images/feed_woman.jpg',
  title: 'Female wedding guest portrait',
  author: 'Sachin Stark',
  prompt:
      'Candid portrait of a smiling woman with curly hair in a cream knit '
      'sweater at a wedding party, warm indoor lights, shallow depth of field',
  category: 'Portrait',
  model: 'FLUX Schnell',
  style: 'Realistic',
  likes: 2480,
  views: 18200,
  daysAgo: 1,
  seed: 418202,
);
const _mountain = FeedPost(
  image: 'assets/images/feed_mountain.jpg',
  title: 'Alpine lake reflection',
  author: 'Sachin Stark',
  prompt:
      'Snow-capped mountain reflected in a still alpine lake at sunrise, pine '
      'forest shoreline, pastel pink sky',
  category: 'Landscape',
  model: 'Z-Image Turbo',
  style: 'Realistic',
  likes: 3125,
  views: 9400,
  daysAgo: 4,
  seed: 77031,
);
const _turtle = FeedPost(
  image: 'assets/images/feed_turtle.jpg',
  title: 'Sea turtle over the reef',
  author: 'Sachin Stark',
  prompt:
      'Sea turtle gliding over a colourful coral reef, sun rays through clear '
      'turquoise water, underwater photography',
  category: 'Animals',
  model: 'FLUX.2 Klein',
  style: 'Realistic',
  likes: 1890,
  views: 22600,
  daysAgo: 2,
  seed: 990417,
);
const _car = FeedPost(
  image: 'assets/images/feed_car.jpg',
  title: 'Classic car on the coast road',
  author: 'Sachin Stark',
  prompt:
      'Red vintage sports car on a winding coastal road at golden hour, cliffs '
      'and calm sea in the background',
  category: 'Vehicles',
  model: 'FLUX Schnell',
  style: 'Cinematic',
  likes: 4210,
  views: 12800,
  daysAgo: 6,
  seed: 31559,
);

/// Two-column masonry feed, in the order and heights used in the design.
const feedLeft = [
  FeedItem('L0', _woman, 310),
  FeedItem('L1', _mountain, 240),
  FeedItem('L2', _woman, 310),
  FeedItem('L3', _mountain, 240),
  FeedItem('L4', _woman, 310),
];

const feedRight = [
  FeedItem('R0', _turtle, 240),
  FeedItem('R1', _car, 279),
  FeedItem('R2', _turtle, 270),
  FeedItem('R3', _car, 310),
  FeedItem('R4', _turtle, 240),
];

const createTools = [
  CreateTool('AI Generation', 'assets/images/menu_ai_generation.png'),
  CreateTool('Edit Image', 'assets/images/menu_edit_image.png'),
  CreateTool('Remove Background', 'assets/images/menu_remove_bg.png'),
  CreateTool('AI Backgrounds', 'assets/images/menu_ai_backgrounds.png'),
  CreateTool('Marketing Poster', 'assets/images/menu_marketing_poster.png'),
  CreateTool('Upscale 4K', 'assets/images/menu_upscale.png'),
];

const feedFilters = ['Category', 'Trending', 'Models'];

/// Category filter options ("All" shows everything).
const feedCategories = ['All', 'Portrait', 'Landscape', 'Animals', 'Vehicles'];

/// How the feed is ordered.
enum FeedSort {
  /// The feed as curated (the design's order).
  forYou('For you'),
  trending('Trending now'),
  liked('Most liked'),
  newest('Newest');

  const FeedSort(this.label);
  final String label;
}

/// Model filter options; the rest match the Create screen's engines.
const allModels = 'All models';

/// Every card in the feed, in curated order (left/right columns interleaved).
List<FeedItem> get allFeedItems => [
  for (var i = 0; i < feedLeft.length || i < feedRight.length; i++) ...[
    if (i < feedLeft.length) feedLeft[i],
    if (i < feedRight.length) feedRight[i],
  ],
];

/// The cards matching [category], [model] and the search [query], ordered
/// by [sort].
List<FeedItem> filterFeed({
  String category = 'All',
  String model = allModels,
  FeedSort sort = FeedSort.forYou,
  String query = '',
}) {
  final items = [
    for (final i in allFeedItems)
      if ((category == 'All' || i.post.category == category) &&
          (model == allModels || i.post.model == model) &&
          matchesSearch(i.post, query))
        i,
  ];
  int key(FeedItem a, FeedItem b) => switch (sort) {
    FeedSort.forYou => 0,
    FeedSort.trending => b.post.views.compareTo(a.post.views),
    FeedSort.liked => b.post.likes.compareTo(a.post.likes),
    FeedSort.newest => a.post.daysAgo.compareTo(b.post.daysAgo),
  };
  // Stable: equal posts keep their curated order.
  final indexed = items.indexed.toList()
    ..sort((x, y) {
      final k = key(x.$2, y.$2);
      return k != 0 ? k : x.$1.compareTo(y.$1);
    });
  return [for (final e in indexed) e.$2];
}

/// Lays [items] out in two masonry columns, each card going to the shorter
/// column. The unfiltered curated feed keeps the design's exact columns.
(List<FeedItem>, List<FeedItem>) feedColumns(List<FeedItem> items) {
  if (items.length == allFeedItems.length &&
      [
        for (var i = 0; i < items.length; i++) items[i] == allFeedItems[i],
      ].every((x) => x)) {
    return (feedLeft, feedRight);
  }
  final left = <FeedItem>[], right = <FeedItem>[];
  var lh = 0.0, rh = 0.0;
  for (final i in items) {
    if (lh <= rh) {
      left.add(i);
      lh += i.height + 12;
    } else {
      right.add(i);
      rh += i.height + 12;
    }
  }
  return (left, right);
}

/// Whether [post] matches the search [query]: every word of it appears in
/// the post's title, prompt, category, model or style. "AI" is ignored —
/// everything here is AI-made, so "AI Car" means "car".
bool matchesSearch(FeedPost post, String query) {
  final words = searchWords(query);
  if (words.isEmpty) return true;
  final text = [
    post.title,
    post.prompt,
    post.category,
    post.model,
    post.style,
  ].join(' ').toLowerCase();
  return words.every(text.contains);
}

/// [query]'s words, lower-cased, without "ai".
List<String> searchWords(String query) => [
  for (final w in query.toLowerCase().split(RegExp(r"[^a-z0-9’']+")))
    if (w.isNotEmpty && w != 'ai') w,
];
