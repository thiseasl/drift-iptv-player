export interface XmltvProgramme {
  readonly channelId: string;
  readonly title: string;
  readonly description: string;
  readonly start: number;
  readonly stop: number;
}

export interface XmltvNowNext {
  readonly now: XmltvProgramme | null;
  readonly next: XmltvProgramme | null;
}

function decodeCodePoint(value: string, radix: number): string {
  const codePoint = Number.parseInt(value, radix);
  if (!Number.isInteger(codePoint) || codePoint < 1 || codePoint > 0x10ffff
    || (codePoint >= 0xd800 && codePoint <= 0xdfff)) return "";
  return String.fromCodePoint(codePoint);
}

function decodeXmlText(value: string): string {
  return value.split(/(<!\[CDATA\[[\s\S]*?\]\]>)/g).map((part) => {
    if (part.startsWith("<![CDATA[") && part.endsWith("]]>")) {
      return part.slice(9, -3);
    }
    return part
      .replace(/&#x([0-9a-f]+);/gi, (_match, code: string) => decodeCodePoint(code, 16))
      .replace(/&#(\d+);/g, (_match, code: string) => decodeCodePoint(code, 10))
      .replace(/&amp;/g, "&")
      .replace(/&lt;/g, "<")
      .replace(/&gt;/g, ">")
      .replace(/&quot;/g, '"')
      .replace(/&apos;/g, "'");
  }).join("").trim();
}

function attributes(tag: string): Map<string, string> {
  const result = new Map<string, string>();
  const pattern = /([\w:-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/g;
  for (const match of tag.matchAll(pattern)) {
    const key = match[1];
    const value = match[2] ?? match[3];
    if (key && value !== undefined) result.set(key, decodeXmlText(value));
  }
  return result;
}

/** Parse an XMLTV timestamp, including its optional signed HHMM timezone offset. */
export function parseXmltvTimestamp(value: string): number | null {
  const input = value.trim();
  const withOffset = /^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})?\s*([+-])(\d{2})(\d{2})$/.exec(input);
  const withoutOffset = /^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})?$/.exec(input);
  const match = withOffset ?? withoutOffset;
  if (!match) return null;

  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const hour = Number(match[4]);
  const minute = Number(match[5]);
  const second = Number(match[6] ?? "0");
  if (month < 1 || month > 12 || day < 1 || day > 31 || hour > 23 || minute > 59 || second > 59) return null;

  const utc = Date.UTC(year, month - 1, day, hour, minute, second);
  const calendar = new Date(utc);
  if (!Number.isFinite(utc)
    || calendar.getUTCFullYear() !== year
    || calendar.getUTCMonth() !== month - 1
    || calendar.getUTCDate() !== day) return null;
  if (!withOffset) return utc;
  const offsetHours = Number(match[8]);
  const offsetMinutes = Number(match[9]);
  if (offsetHours > 23 || offsetMinutes > 59) return null;
  const offset = (offsetHours * 60 + offsetMinutes) * 60_000;
  return utc - (match[7] === "+" ? offset : -offset);
}

/**
 * Parse XMLTV programmes into a per-channel schedule. Provider XML is treated as
 * untrusted text; no HTML is injected.
 */
export function parseXmltvSchedule(
  xml: string,
  maximumProgrammes = 250_000,
): Map<string, XmltvProgramme[]> {
  if (!Number.isSafeInteger(maximumProgrammes) || maximumProgrammes <= 0) {
    throw new RangeError("Maximum XMLTV programmes must be a positive safe integer.");
  }
  let parsedProgrammeCount = 0;
  const programmes = new Map<string, XmltvProgramme[]>();
  const pattern = /<programme\b([^>]*)>([\s\S]*?)<\/programme\s*>/gi;

  for (const match of xml.matchAll(pattern)) {
    const attrs = attributes(match[1] ?? "");
    const channelId = attrs.get("channel")?.trim() ?? "";
    const start = attrs.get("start");
    const stop = attrs.get("stop");
    const body = match[2] ?? "";
    const titleMatch = /<title\b[^>]*>([\s\S]*?)<\/title\s*>/i.exec(body);
    const title = titleMatch ? decodeXmlText(titleMatch[1] ?? "") : "";
    const descriptionMatch = /<desc\b[^>]*>([\s\S]*?)<\/desc\s*>/i.exec(body);
    const description = descriptionMatch ? decodeXmlText(descriptionMatch[1] ?? "") : "";
    if (!channelId || !start || !stop || !title) continue;

    const startMs = parseXmltvTimestamp(start);
    const stopMs = parseXmltvTimestamp(stop);
    if (startMs === null || stopMs === null || stopMs <= startMs) continue;

    if (parsedProgrammeCount >= maximumProgrammes) {
      throw new RangeError(`XMLTV feed exceeds the maximum of ${maximumProgrammes} programmes.`);
    }
    parsedProgrammeCount += 1;
    const entries = programmes.get(channelId) ?? [];
    entries.push({ channelId, title, description, start: startMs, stop: stopMs });
    programmes.set(channelId, entries);
  }

  for (const entries of programmes.values()) {
    entries.sort((left, right) => left.start - right.start);
  }
  return programmes;
}

/**
 * Parse XMLTV programmes and return the current and next programme for each
 * channel. Provider XML is treated as untrusted text; no HTML is injected.
 */
export function parseXmltvNowNext(
  xml: string,
  now: number | Date = Date.now(),
  maximumProgrammes = 250_000,
): Map<string, XmltvNowNext> {
  const nowMs = now instanceof Date ? now.getTime() : now;
  const programmes = parseXmltvSchedule(xml, maximumProgrammes);
  const result = new Map<string, XmltvNowNext>();
  for (const [channelId, entries] of programmes) {
    const currentIndex = entries.findIndex((entry) => entry.start <= nowMs && nowMs < entry.stop);
    const current = currentIndex >= 0 ? entries[currentIndex] ?? null : null;
    const next = currentIndex >= 0
      ? entries.slice(currentIndex + 1).find((entry) => entry.start >= (current?.stop ?? nowMs)) ?? null
      : entries.find((entry) => entry.start > nowMs) ?? null;
    result.set(channelId, { now: current, next });
  }
  return result;
}
