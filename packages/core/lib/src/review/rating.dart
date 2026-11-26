/// Mangrove rechnet Bewertungen als ganze Zahl von 0 bis 100, und der Maßstab
/// beginnt bei null: 1★ = 0, 3★ = 50, 5★ = 100. Also 25 Punkte je Stern,
/// nicht Sterne × 20 (so beschreibt es der Open-Reviews-Standard).
int starsToRating(int stars) => 25 * (stars - 1);

/// Umkehrung der Skala: 0 → 1★, 50 → 3★, 100 → 5★. Zwischenwerte sind
/// gültige Bewertungen und ergeben Teilstufen.
double ratingToStars(int rating) => rating / 25 + 1;
