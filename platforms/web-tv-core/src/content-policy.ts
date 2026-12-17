const ADULT_LABELS = ["adult", "xxx", "porn", "pornography", "erotic", "18+", "18plus"];

function containsAdultLabel(value: string | null | undefined): boolean {
  if (!value?.trim()) return false;
  const normalized = value.toLocaleLowerCase();
  return ADULT_LABELS.some((label) => normalized.includes(label));
}

export function isAdultContent(title: string | null | undefined, category: string | null | undefined): boolean {
  return containsAdultLabel(title) || containsAdultLabel(category);
}

export function filterAdultContent<T>(
  items: readonly T[],
  hideAdult: boolean,
  title: (item: T) => string | null | undefined,
  category: (item: T) => string | null | undefined,
): T[] {
  return hideAdult ? items.filter((item) => !isAdultContent(title(item), category(item))) : [...items];
}
