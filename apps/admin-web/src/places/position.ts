/** Reads "9.6684, 80.0074", the form in which maps copy a position. Null when it is not a position in Sri Lanka. */
export function parsePosition(text: string): { latitude: number; longitude: number } | null {
  const match = /^\s*\(?(\d{1,2}(?:\.\d+)?)\s*[,\s]\s*(\d{2}(?:\.\d+)?)\)?\s*$/.exec(text);
  if (!match) return null;
  const latitude = Number(match[1]);
  const longitude = Number(match[2]);
  return latitude >= 5.8 && latitude <= 10 && longitude >= 79.4 && longitude <= 82 ? { latitude, longitude } : null;
}
