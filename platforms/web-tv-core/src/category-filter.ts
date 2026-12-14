const DELIMITED_PREFIX = /^\s*[|│┃\[(]+\s*([A-Za-z]{2,4})\s*[|│┃\])]+/;
const PLAIN_PREFIX = /^\s*([A-Za-z]{2,4})\s*[:\-|]/;

export function prefixCode(categoryName: string): string | null {
  const match = DELIMITED_PREFIX.exec(categoryName) ?? PLAIN_PREFIX.exec(categoryName);
  return match?.[1]?.toUpperCase() ?? null;
}

export class CategoryFilter {
  private readonly codes: ReadonlySet<string>;

  constructor(codes: Iterable<string>) {
    this.codes = new Set(
      [...codes].map((code) => code.trim().toUpperCase()).filter(Boolean),
    );
  }

  static parse(raw: string): CategoryFilter {
    return new CategoryFilter(raw.split(/[,;\s]+/).filter(Boolean));
  }

  get isEnabled(): boolean {
    return this.codes.size > 0;
  }

  accepts(categoryName: string | null): boolean {
    if (!this.isEnabled) return true;
    if (categoryName === null) return false;
    const code = prefixCode(categoryName);
    return code !== null && this.codes.has(code);
  }
}
